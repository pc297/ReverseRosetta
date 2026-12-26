# Snow Leopard compatibility and dependency audit

## Known working reference

- Host: PPC Mac OS X 10.6.8, 10K549_PPC_A5, PowerMac11,2.
- Guest: local Intel 10.6.8 runtime, with compatible resources and frameworks.
- Reference executable: Mac App Store 1.0.2 (63.1).
- Translator SHA-256 from the golden snapshot:
  `dd9081dc3b54e3647d33487cf1907ce5c317508e8a3d2914441c8fe50799c308`.
  A rebuilt executable need not have this identical hash.
- Compatibility milestones: SL7 getattrlist, SL-CG17, RR-FONT-PRIVATE1,
  RR-NET3, RR-CVMS5, and OPT1 INC/DEC carry.

## Donors and provenance

| Local donor | Role | Status |
| --- | --- | --- |
| Experimental PPC 10.6.8 installation | Host operating system, native graphics/font services, SDK/toolchain as appropriate | Required host; exact native modifications not packaged |
| Intel 10.6.8 installed root | Intel framework and dylib inputs, resources, CVMS components and cvmsConfig.plist | Reference inventory available; exact clean-donor matches still to be audited |
| Intel 10.6.8 update | Candidate sources for updated frameworks | Update alone not established as a complete donor |
| Original 10.6.0 DVD (10A432) | Early PPC font service binaries, including fontd-10A432 | Exact extraction and dependent library patch steps incomplete |
| Apple open-source Darwin/Security source checkouts | Native Security build inputs | 19 commit IDs and two tracked diffs recorded |

`manifests/snow-leopard-inventory.tsv` has 3,981 regular files and 4,788 symbolic links from the working Intel root, excluding the old CoreGraphics backup copies. This includes third-party and optional content captured by the original broad root construction. It is a reference inventory, **not an authoritative list of necessary files**. Top-level Library content can be omitted from an audit with `--system-only`; that reduced selection is not a fully tested replacement. Two recorded Ruby links point outside the private guest root and are deliberately skipped.

Run the donor audit using your locally accessible **filesystem root**, not the DMG or package file itself:

    /usr/bin/python scripts/prepare-guest-root.py --system-only "/Volumes/Intel Snow Leopard"

Multiple extracted roots can be supplied in priority order, for example:

    /usr/bin/python scripts/prepare-guest-root.py --system-only "/Volumes/Intel Snow Leopard" "$HOME/sl-update-extracted"

The script checks file data SHA-256, attempts i386 thinning for fat Mach-O files with the local `/usr/bin/lipo`, and can transform a recognized CoreGraphics predecessor. It reports every missing or mismatching input instead of accepting approximate versions. Symbolic links are reconstructed from the inventory, not copied from the donor. An audit does not edit any donor file.

When the audit is complete, assembly can be attempted with a new destination (must not already exist):

    mkdir -p intel
    /usr/bin/python scripts/prepare-guest-root.py --system-only --write --dest "$PWD/intel/root_10.6.8" "/Volumes/Intel Snow Leopard"

Use the same donor arguments that succeeded in the audit. If any selected regular file is missing, the script does not publish a completed guest root. It copies data and ordinary file metadata, not necessarily every extended attribute or resource fork. It has not been run on the G5 itself. The full reference inventory can be audited without `--system-only`.

## Intel CoreGraphics

The consolidated delta recipe recognizes 17 saved revisions and the final binary, by whole-file SHA-256. The earliest available saved revision differs from the final by 322 bytes. This is not proof that the earliest backup is an untouched retail binary.

    /usr/bin/python scripts/patch-coregraphics.py "$PWD/intel/root_10.6.8"

That command is a read-only check. Only add `--write` for a disposable private guest root when a recognized source is present:

    /usr/bin/python scripts/patch-coregraphics.py --write "$PWD/intel/root_10.6.8"

The script checks the original bytes and final hash; it preserves a local pre-patch backup and is idempotent on the final version.

Final SHA-256:
`4f0db1b2c8f61c01c54f217994e3952ed725e46df5ef61be99d148fb8a67ed31`.

The transformation from the saved pre-SL-CG11 Intel input to the golden final image was checked independently during preparation of this repository overlay. The other recipes were checked for consistency against the audit; pristine donor compatibility remains unverified. This script is not for the host's native CoreGraphics.

## Private services and native dependencies

`manifests/compiled-service-inventory.tsv` identifies stage binaries from the successful development setup, including local hashes. These are **not distributable binaries or installation instructions**.

- Font service: the project adapter and tests are source material; the reference uses a private font database/cache, private service labels and an isolated font worker. Some Apple-derived PPC library variants and tracing build sources still have to be recovered and documented. The native ATSServer should remain available.
- Security: `manifests/apple-open-source-revisions.tsv` records 19 source checkouts; `patches/security/` records the two known tracked diffs. Generated headers, SDK inputs and the complete native build recipe remain to be verified. No native security daemon replacement is automated here.
- OpenCL/CVMS: the Intel framework configuration, compiler server and compiler agent were needed for successful CPU kernel compilation. The original Apple sandbox and appropriate service identity are important; the experimental service staging is not yet a portable public setup. No system service changes are performed by the donor or CoreGraphics scripts.
- Host graphics: early runs triggered a kernel panic in the graphics driver stack. Native component differences are not covered by the Intel CoreGraphics recipe; do not apply Intel patches to the host.

Before describing this branch as reproducible, audit the original donors, recover the remaining source/build recipes and private binary deltas, and test a fresh install without modifying the preserved golden tree.

## Regression checklist

Use the source tests staged under `compat/snow-leopard/tests/` to compare native PPC and translated i386 results. Keep each experiment isolated and stop previous test processes by their specific PID.

1. Basic Cocoa window: typing, buttons, dragging, resizing, shadows.
2. Networking: local TCP/HTTP, DNS, reachability for loopback and an external test host, HTTPS.
3. PDF: pixel counts, ordinary and template images, toolbar rendering.
4. OpenCL: CPU platform, context, build, launch and checked buffer readback.
5. Core Image: gradient, imported mask, fused composition and readback.
6. App Store: local UI, menus, icons and error view; compare with native host coexistence.

No online store access or native GPU acceleration is claimed.
