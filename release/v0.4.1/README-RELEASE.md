# GPU-UNLOCK-WIN v0.4.1 — machine bundle

This archive is part of the v0.4.1 GitHub release. It belongs to the exact
validated machine:

- Gigabyte Z590 UD AC, BIOS F11b, Intel Core i9-11900K
- Gigabyte RTX 3080 10 GB LHR, PCI `10de:2216`, subsystem `1458:403f`
- dedicated ESP on `Z:`, label `UNLOCK`
- Windows 11 Pro build 28000, NVIDIA driver 621.47

The source code is in the tagged GitHub source archives. Installation and
limitations are documented in the repository README and the Z590 machine
record. The NVIDIA driver installer is a separate release asset, not part of
this archive.

## Contents

- `firmware/`: the five validated NVIDIA GA102 firmware assets and the matching
  `assets.json` hash list.
- `prom/RTX3080-10GB-LHR-PROM.BIN`: the GPU VBIOS/PROM image captured for this
  validated machine.
- `efi/HEADLESS.EFI` and `efi/UNLOCK-HEADLESS.EFI`: the local wrapper and child
  builds from 2026-12-30.
- `manifests/`: the wrapper package manifest and child build manifest.
- `machine/`: `local-config.json`, `platform-config.h`, `headless-state.json`
  and `partition-identifiers.json`.
- `LICENSE`, `LICENSES/` and `THIRD_PARTY_NOTICES.md`: license and attribution
  notices. NVIDIA files remain subject to their applicable license terms.
- `SHA256SUMS.txt`: SHA-256 values for the files in this bundle.

The separate NVIDIA GeForce driver asset is
`621.47-desktop-win10-win11-64bit-international-dch-whql.exe` with SHA-256
`8B85D8D1B3012B98B153FA7709E807656C44FDCCF7EA470F68B02399CD8D7CD5`.

## Scope and publication decision

These files are tied to this one machine. Do not reuse the EFI, configuration,
partition identifiers, PROM or firmware on another computer. The local EFI,
partition identifiers and machine configuration are published here by the
repository owner's explicit decision for v0.4.1. The generated
`platform-config.h` preserves its original generated warning ("never distribute
this file"); its inclusion in this owner-authorized release is intentional. Do
not treat that as permission to publish another machine's identifiers.

The `headless-state.json` file records the original backup path; the backup
contents are not included. Machine-specific backups are intentionally excluded
from this release.
