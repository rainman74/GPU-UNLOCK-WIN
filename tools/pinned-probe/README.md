# Exact-pinned read-only probe (Windows CMD)

Phase 1 of the Windows porting workflow. These commands only inspect the PC, build the
existing read-only `build-probe.ps1` image for the exact GPU identity found on this
machine, stage it on a FAT32 USB data volume and count its captures.

**They never call `bcdedit`, never change the firmware boot order, Windows Boot Manager
or the ESP, and never build or stage an unlock image.** See
[`research/profile/build-probe.ps1`](../../research/profile/build-probe.ps1) and
[`docs/NEW-MACHINE.md`](../../docs/NEW-MACHINE.md) for the underlying read-only probe.

## Commands

Run from an **Administrator command prompt**, in this order:

```bat
tools\pinned-probe\00-get-llvm.cmd
tools\pinned-probe\01-status.cmd
tools\pinned-probe\02-build-probe.cmd
tools\pinned-probe\03-stage-usb.cmd -DriveLetter X
```

After the two full-shutdown USB captures:

```bat
tools\pinned-probe\04-list-captures.cmd -DriveLetter X
```

`X` is your FAT32 USB **data** volume (not the Windows ESP, not the installation medium).
Drive letters `A`–`Z` are accepted by the helper; it still refuses every volume whose
bus is not USB, whose filesystem is not FAT32, or which Windows marks as system/boot.

The helper detects the one NVIDIA GPU through `nvidia-smi` and pins its exact device ID,
subsystem ID and PCI bus. It refuses to continue with zero or multiple NVIDIA GPUs, a
non-segment-0 device or a function other than device 0/function 0.

## Toolchain

Building requires **clang and lld-link 20.1.8** and Python 3.10+. The official LLVM
Windows distribution is about 940 MB compressed and several GB extracted, so it is
**not committed to Git**: GitHub rejects files above 100 MB and the repository would
become impractical to clone. Reproducibility is pinned in
`llvm-20.1.8.json` instead: the official LLVM 20.1.8 archive URL, exact byte size
(`939541912`) and SHA-256
(`f229769f11d6a6edc8ada599c0cda964b7dee6ab1a08c6cf9dd7f513e85b107f`).

`00-get-llvm.cmd` downloads that archive into the git-ignored `.cache\llvm`, verifies
the full SHA-256, extracts only `bin\`, `lib\clang\20\include\` and the LLVM license
into `.cache\llvm\toolchain-20.1.8`, and checks that `clang.exe` and `lld-link.exe`
report 20.1.8. It does not install LLVM system-wide, change PATH or touch boot
settings. `02-build-probe.cmd` finds the cached toolchain automatically.
`GPU_UNLOCK_CLANG`/`GPU_UNLOCK_LLD_LINK` or `-Clang`/`-LldLink` still select a
different existing install. `-Python` selects a Python executable not named `python`
in PATH. `01-status.cmd` reports what was found.

## Read-only capture identities

The generic probe admits the desktop GeForce RTX 30 PCI device IDs below for
bounded read-only capture. The list is defined once in
`internal-boot/boot/probe-readonly-identities.h`; mobile and engineering-sample
identities are excluded.

| GPU family | Desktop device IDs |
|---|---|
| GA102 | `2203`, `2204`, `2205`, `2206`, `2207`, `2208`, `220a`, `2216` |
| GA103 | `2414` |
| GA104 | `2482`, `2484`, `2486`, `2487`, `2488`, `2489`, `248c`, `248d`, `248e`, `24c7`, `24c8`, `24c9` |
| GA106 | `2501`, `2503`, `2504`, `2507`, `2508`, `2509`, `2544` |
| GA107 | `2582`, `2583`, `2584` |

Each full ID ends in `10de`; for example, RTX 3050 8 GB GA106 is `250710de`.
All listed identities, including the RTX 3080 10 GB LHR `221610de` (for example
the Gigabyte card with subsystem `1458:403f`), are available to both automatic
discovery and exact-pinned capture under the same bounded
PCI-config/BAR/PROM/driver-image read guards. Exact-pinned builds remain an
optional additional restriction: they add a compile-time subsystem pin and an
explicit PCI bus.
The optional parent-baseline observation uses the same desktop allowlist in the
read-only probe build and does not widen the separate decode-correction path.
For a known catalog identity the probe additionally records a `gpu-policy`
diagnostic line; it does not select a machine profile or unlock.
It also reads the UEFI SMBIOS configuration table and records the Baseboard
Product and System BIOS Version as `smbios-board product="..."` and
`smbios-bios version="..."` lines. These are capture observations for future
platform matching, not proof of a supported machine.

This read-only admission does **not** add a write profile, change
`research/profile/proven.json`, or make local-profile generation accept a new
card. In particular, the RTX 3050 and the other newly listed variants still
need captures and write-path evidence before they can become write-capable.
An unknown ID still fails before any MMIO or PROM read. Run `00-status.cmd` on
the target machine to read its exact `Device` line.

## Safety and capture procedure

- The probe is read-only, but it still runs as unsigned firmware code and reads GPU
  registers and the PROM window. Secure Boot must be off to boot it. A firmware or
  display hang is possible; recovery is a full power-off and the normal Windows Boot
  Manager, which this tool never changes.
- The stick only needs a FAT32 data partition. The staging command keeps an existing
  boot loader under `RTX3090-UNLOCK\backup\` and moves older captures to
  `RTX3090-UNLOCK\old-*`.
- Shut down **fully** (not Restart), power on, select the USB stick in the firmware boot
  menu, let the probe finish and start Windows. Repeat from another full shutdown so two
  complete captures exist. Captures are written under `RTX3090-UNLOCK\DIAGnn.TXT`,
  `PROM.BIN` and `IMGnn.BIN` on the stick.
- Do not commit or upload raw captures, PROM or driver dumps. The next phase is
  offline capture analysis with `research/profile/new-machine.ps1`: it generates
  a machine-local LOCAL profile, runs the required host tests, builds the
  headless USB package and stages it only after the gates pass with explicit
  `-StageUnlock`. A local profile remains machine-local and is not a reviewed
  public profile.
