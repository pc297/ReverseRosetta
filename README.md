# ReverseRosetta — Snow Leopard on PowerPC

Experimental development branch of [DustinHab/ReverseRosetta](https://github.com/DustinHab/ReverseRosetta), a user-mode i386-to-PowerPC binary translator originally targeting Mac OS X Leopard.

This branch extends compatibility to an experimental PowerPC build of Mac OS X 10.6.8. It is not a complete Snow Leopard distribution or a turnkey installer.

## Demonstrated milestone

On a Power Mac G5 Quad (4 × 2.5 GHz, 8 GB RAM), running PPC 10.6.8 (10K549_PPC_A5), the Intel Mac App Store 1.0.2 (63.1) launches and displays its Cocoa interface, toolbar icons, menus, window borders and shadows. Window movement, resizing and input were independently demonstrated in a small Cocoa regression application. The original storefront does not connect, also observed on the Intel comparison machine.

| Area | Demonstrated result |
| --- | --- |
| Translation | i386 application execution; INC/DEC carry optimisation |
| Cocoa / CoreGraphics | Windows, input, dragging, resizing, shadows, compositing |
| Fonts | Isolated experimental font server and worker, alongside native ATSServer |
| Networking | TCP, DNS, HTTP and HTTPS to a test endpoint; route and interface reachability |
| PDF | CoreGraphics bitmap rendering and AppKit image rendering |
| OpenCL | OpenCL 1.0 CPU device, kernel compilation, execution and readback |
| Core Image | Software and default paths render gradients and masks; small colour differences remain |
| Native coexistence | About This Mac opened while translated applications ran in the final tests |

Neither native GPU acceleration nor full application compatibility has been established. Office 2011 and Chrome remain future targets. Earlier tests encountered a host graphics kernel panic; a successful coexistence test does not establish complete host stability.

## Build the translator

On the target PPC machine with the appropriate Xcode / gcc-4.2 toolchain:

    ./build.sh

The translator source includes the Snow Leopard compatibility work. Preserve `OPT1-inc-dec-carry.patch` as a record of the JIT performance change; do not apply it a second time to an already modified `jit.c`.

For upstream architecture, baseline performance results and Leopard-specific setup instructions, see [README-upstream.md](README-upstream.md) and [DESIGN.md](DESIGN.md).

## Preparing dependencies

Start with a working PPC Snow Leopard installation and your own Intel 10.6.8 installation or extracted update files, original 10.6.0 media, and the appropriate SDK and Darwin/Security sources.

The [Snow Leopard compatibility guide](compat/snow-leopard/README.md) records the verified components, limitations and donor preparation commands. In particular:

- `scripts/prepare-guest-root.py` audits local donor files against the reference inventory, and can assemble a new private guest root when all selected files match.
- `scripts/patch-coregraphics.py` verifies and optionally applies the consolidated SL-CG changes to a recognized private Intel CoreGraphics binary.
- `manifests/` contains the reference files, hashes and source revisions.
- `compat/snow-leopard/` contains compatibility patch data and development material.

The full inventory describes the reference installation, not a proven minimal set. Certain private service build inputs and modified binaries still need reproducible extraction/build recipes. The private service configurations must be reviewed and adapted before use on another machine.

Apple-provided proprietary frameworks, executables, installer packages and personal caches are not bundled. Obtain them from your own installation media. The two tracked Darwin Security source diffs are provided as development records; they do not by themselves constitute a complete securityd build or deployment procedure.

## Development status

This is a tested development snapshot from one G5, with a preserved local golden backup, rather than a release certified on arbitrary G4/G5 configurations. See the upstream license for the translator and the respective component licenses for separately acquired sources.
