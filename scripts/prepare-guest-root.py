#!/usr/bin/env python
"""Audit local donor files; optionally assemble a new private guest root.
Python 2.6 / 3 compatible. Never writes to donor installations.
"""
from __future__ import print_function
import hashlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
from optparse import OptionParser

HERE = os.path.dirname(os.path.abspath(__file__))
MANIFEST = os.path.join(HERE, '..', 'manifests', 'snow-leopard-inventory.tsv')
if sys.version_info[0] == 2:
    import imp
    cg = imp.load_source('rr_cg', os.path.join(HERE, 'patch-coregraphics.py'))
else:
    import importlib.util
    spec = importlib.util.spec_from_file_location('rr_cg', os.path.join(HERE, 'patch-coregraphics.py'))
    cg = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(cg)

def file_hash(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        while True:
            data = f.read(1024 * 1024)
            if not data:
                break
            h.update(data)
    return h.hexdigest()

def read_rows(path, system_only):
    paths = set()
    rows = []
    # The inventory is UTF-8; split TSV without Python 2 csv Unicode limitations.
    with io.open(path, 'r', encoding='utf-8') as f:
        header = f.readline().rstrip('\r\n').split('\t')
        if header != ['root', 'path', 'type', 'size', 'sha256_or_target']:
            raise ValueError('Unexpected inventory header')
        for line in f:
            root, rel, kind, size, value = line.rstrip('\r\n').split('\t')
            if system_only and rel.startswith('Library/'):
                continue
            if (root != 'intel/root_10.6.8' or not rel.startswith(('System/', 'usr/', 'Library/'))
                or os.path.normpath(rel) != rel or rel in paths or kind not in ('file', 'symlink')):
                raise ValueError('Invalid inventory path: ' + rel)
            paths.add(rel)
            rows.append((rel, kind, int(size), value))
    for rel, kind, size, value in rows:
        ancestor = os.path.dirname(rel)
        while ancestor:
            if ancestor in paths:
                raise ValueError('Inventory contains a file/link used as a directory: ' + ancestor)
            ancestor = os.path.dirname(ancestor)
    return rows

def mkdir(path):
    if not os.path.isdir(path):
        os.makedirs(path)

def matched_file(path, size, target, recipe, rel, temp):
    if os.path.getsize(path) == size and file_hash(path) == target:
        return path, None
    if rel == recipe['path'].split('intel/root_10.6.8/', 1)[1]:
        with open(path, 'rb') as f:
            data = f.read()
        try:
            result, variant = cg.transform(data, recipe)
            if cg.digest(result) == target:
                return path, result
        except ValueError:
            pass
    with open(path, 'rb') as f:
        magic = f.read(4)
    if magic not in (b'\xca\xfe\xba\xbe', b'\xca\xfe\xba\xbf') or not os.path.isfile('/usr/bin/lipo'):
        return None
    thin = os.path.join(temp, 'thin')
    if os.path.exists(thin):
        os.unlink(thin)
    with open(os.devnull, 'wb') as sink:
        rc = subprocess.call(['/usr/bin/lipo', path, '-thin', 'i386', '-output', thin],
                             stdout=sink, stderr=sink)
    if rc or not os.path.isfile(thin):
        return None
    if os.path.getsize(thin) == size and file_hash(thin) == target:
        shutil.copystat(path, thin)
        return thin, None
    return None

def main():
    parser = OptionParser(usage='%prog [options] DONOR_ROOT [DONOR_ROOT ...]')
    parser.add_option('--manifest', default=MANIFEST)
    parser.add_option('--system-only', action='store_true', default=False,
                      help='omit optional/unclassified top-level Library inventory (not full baseline)')
    parser.add_option('--write', action='store_true', default=False)
    parser.add_option('--dest', help='new private guest directory; required with --write')
    opts, donors = parser.parse_args()
    if not donors or (opts.write and not opts.dest):
        parser.error('specify donor roots; --write also requires --dest')
    donors = [os.path.realpath(d) for d in donors]
    if not all(os.path.isdir(d) for d in donors):
        raise ValueError('Every donor must be a directory')
    rows = read_rows(opts.manifest, opts.system_only)
    recipe = cg.load_recipe()
    dest = None
    stage = None
    temp = tempfile.mkdtemp(prefix='rr-donor-')
    counts = dict(matched=0, missing=0, links=0, skipped=0)
    try:
        if opts.write:
            dest = cg.private_root(os.path.abspath(opts.dest))
            if os.path.lexists(opts.dest) or os.path.lexists(dest):
                raise ValueError('Destination already exists')
            if not os.path.isdir(os.path.dirname(dest)):
                raise ValueError('Destination parent must exist')
            stage = tempfile.mkdtemp(prefix='.rr-stage-', dir=os.path.dirname(dest))
        links = []
        for rel, kind, size, value in rows:
            if kind == 'symlink':
                resolved = os.path.normpath(os.path.join(os.path.dirname(rel), value))
                if os.path.isabs(value) or resolved == '..' or resolved.startswith('../'):
                    print('SKIP escaping link:', rel)
                    counts['skipped'] += 1
                else:
                    links.append((rel, value))
                continue
            match = None
            for donor in donors:
                path = os.path.join(donor, rel)
                if not os.path.isfile(path):
                    continue
                actual = os.path.realpath(path)
                if donor != '/' and not actual.startswith(donor + os.sep):
                    continue
                match = matched_file(path, size, value, recipe, rel, temp)
                if match is not None:
                    break
            if match is None:
                counts['missing'] += 1
                print('MISSING OR DIFFERENT:', rel)
                continue
            counts['matched'] += 1
            if stage:
                source, data = match
                target = os.path.join(stage, rel)
                mkdir(os.path.dirname(target))
                if data is None:
                    shutil.copy2(source, target)
                else:
                    with open(target, 'wb') as f:
                        f.write(data)
                    shutil.copystat(source, target)
                if file_hash(target) != value:
                    raise ValueError('Copied checksum mismatch: ' + rel)
        counts['links'] = len(links)
        print('Matched %(matched)d files; missing/different %(missing)d; recorded links %(links)d; skipped %(skipped)d' % counts)
        if counts['missing']:
            print('No completed guest root produced. Review missing entries.')
            return 1
        if stage:
            for rel, target in links:
                path = os.path.join(stage, rel)
                mkdir(os.path.dirname(path))
                os.symlink(target, path)
            # Check chained links as well as lexical targets.
            for rel, target in links:
                path = os.path.join(stage, rel)
                actual = os.path.realpath(path)
                if actual != stage and not actual.startswith(stage + os.sep):
                    raise ValueError('Link chain escapes stage: ' + rel)
            if os.path.lexists(dest):
                raise ValueError('Destination appeared during assembly')
            os.rename(stage, dest)
            stage = None
            print('Created private guest root:', dest)
        else:
            print('Audit only; no donor or guest files modified.')
        return 0
    finally:
        if stage:
            shutil.rmtree(stage)
        shutil.rmtree(temp)

if __name__ == '__main__':
    try:
        sys.exit(main())
    except (ValueError, IOError, OSError) as exc:
        sys.stderr.write('ERROR: %s\n' % exc)
        sys.exit(1)
