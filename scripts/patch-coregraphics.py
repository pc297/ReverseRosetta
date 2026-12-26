#!/usr/bin/env python
"""Apply a SHA-256-checked CoreGraphics compatibility delta to a private guest root.
Compatible with Python 2.6 and Python 3. No system files are patched.
"""
from __future__ import print_function
import binascii
import hashlib
import json
import os
import shutil
import sys
import tempfile
from optparse import OptionParser

RECIPE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
    'compat', 'snow-leopard', 'patches', 'coregraphics-deltas.json')

def digest(data):
    return hashlib.sha256(data).hexdigest()

def load_recipe():
    with open(RECIPE, 'r') as f:
        return json.load(f)

def transform(data, recipe):
    source = digest(data)
    if source == recipe['target_sha256']:
        return data, 'already patched'
    if len(data) != recipe['target_size']:
        raise ValueError('Unexpected CoreGraphics size: %d' % len(data))
    variants = [v for v in recipe['variants'] if v['source_sha256'] == source]
    if len(variants) != 1:
        raise ValueError('Unrecognized CoreGraphics SHA-256: ' + source)
    v = variants[0]
    pieces = []
    end = 0
    for offset, old_hex, new_hex in v['changes']:
        old = binascii.unhexlify(old_hex.encode('ascii'))
        new = binascii.unhexlify(new_hex.encode('ascii'))
        if offset < end or offset + len(old) > len(data) or len(old) != len(new):
            raise ValueError('Invalid or overlapping patch range')
        if data[offset:offset+len(old)] != old:
            raise ValueError('Original bytes do not match at %d' % offset)
        pieces.extend([data[end:offset], new])
        end = offset + len(old)
    pieces.append(data[end:])
    result = b''.join(pieces)
    if len(result) != len(data) or digest(result) != recipe['target_sha256']:
        raise ValueError('Final hash mismatch: refusing to write')
    return result, v['backup']

def private_root(root):
    root = os.path.realpath(root)
    if root == '/' or any(root == p or root.startswith(p + '/') for p in
                            ('/System', '/usr', '/Library', '/bin', '/sbin')):
        raise ValueError('Specify a private guest root, not a system directory')
    return root

def main():
    parser = OptionParser(usage='%prog [--write] GUEST_ROOT',
                         description='Check or patch the private Intel CoreGraphics file.')
    parser.add_option('--write', action='store_true', default=False,
                      help='write the checked result; default only verifies')
    opts, args = parser.parse_args()
    if len(args) != 1:
        parser.error('specify precisely one private guest root')
    root = private_root(args[0])
    recipe = load_recipe()
    path = os.path.join(root, recipe['path'].split('intel/root_10.6.8/',1)[1])
    if not os.path.realpath(path).startswith(root + os.sep) or os.path.islink(path):
        raise ValueError('Guest file resolves outside root or is a symbolic link')
    with open(path, 'rb') as f:
        old = f.read()
    new, variant = transform(old, recipe)
    print('Matched: ' + variant)
    print('Target SHA-256: ' + digest(new))
    if not opts.write or old == new:
        print('No file modified.')
        return
    backup = path + '.pre-rr-consolidated'
    if os.path.lexists(backup):
        raise ValueError('Backup already exists; refusing to overwrite')
    shutil.copy2(path, backup)
    fd, temporary = tempfile.mkstemp(prefix='.rr-cg-', dir=os.path.dirname(path))
    try:
        with os.fdopen(fd, 'wb') as f:
            f.write(new)
        shutil.copystat(path, temporary)
        os.rename(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)
    print('Patched private guest file; backup: ' + backup)

if __name__ == '__main__':
    try:
        main()
    except (ValueError, IOError, OSError) as exc:
        sys.stderr.write('ERROR: %s\n' % exc)
        sys.exit(1)
