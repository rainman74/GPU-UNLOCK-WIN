# GPU families and machine configuration

**English** | [Compatibility](COMPATIBILITY.md)

The existing transaction and memory-layout implementation is shared by the
recorded GA102, GA104 and GA106 configurations. Machine profiles compose that
implementation with exact card identity, memory size, firmware and console data;
they do not contain a separate unlock implementation for each motherboard.

| Layer | Source | Responsibility |
|---|---|---|
| GPU family | `internal-boot/unlock/gpu-family.h` | Exact chip revision and reviewed PCI-ID/VRAM combinations |
| Shared transaction/layout | `internal-boot/unlock/vendor/unlock_610.c`, `layout_610.c` | Existing guarded transaction and memory-layout calculation |
| Card and platform pins | `internal-boot/unlock/machine-profile.h` | PCI/subsystem, PROM, exact usable VRAM, BAR, root port, display paths and topology |
| Fixed firmware templates | `internal-boot/unlock/firmware-profile.h` | Exact console/EDID/nvgop fingerprint tuples, selected independently of GPU family |
| Generated local data | ignored `profile-local.h` | This machine's captured values, bound to its host-test evidence |

## Current family catalog

| Family | Exact chip revision | Currently admitted card/layout combinations |
|---|---|---|
| GA102 | `0xb72000a1` | RTX 3090 / 3090 Ti (`10de:2204` / `10de:2203`) with `0x6000` or `0x5ff4` MiB; RTX 3080 12GB (`10de:220a`) with `0x3000` MiB; RTX 3080 10GB LHR (`10de:2216`) with `0x2800` MiB; still pinned exactly per machine |
| GA104 | `0xb74000a1` | `10de:2482` / `10de:2484` / `10de:24c9` with `0x2000` MiB; `10de:2487` with `0x3000` MiB |
| GA106 | `0xb76000a1` | `10de:2504` with `0x3000` MiB |

These describe current source admission, not physical verification of every
combination or blanket support for a family. Individual hardware results remain
in the compatibility records. Marketing names do not identify the chip: the recorded
RTX 3060 configurations include both GA104 and GA106. Revision bits are not masked.
Unsupported families, mismatched chip IDs and unreviewed PCI-ID/VRAM combinations
are compile errors in this catalog.

## Read-only capture is wider than write admission

The generic read-only probe separately admits every known desktop GeForce RTX 30
device ID across GA102, GA103, GA104, GA106 and GA107, including RTX 3050,
RTX 3060 8 GB, the LHR/GDDR6X variants and alternate device IDs. The single
source is `internal-boot/boot/probe-readonly-identities.h`; the capture modes
are documented in the [probe guide](../tools/pinned-probe/README.md).
This capture admission grants no write transaction, VRAM layout, firmware pin
or local-profile entry. The table above and `research/profile/proven.json`
remain the write envelope; newly capturable cards stay read-only until their
exact evidence is reviewed.

## Diagnostic family selector

`internal-boot/unlock/ga10x-family.c` is the read-only family-selection spike.
It keeps immutable GPU policies, card records and platform records separate, and
`GuGa10xFamilySelect` accepts exactly one matching explicit binding. The table
currently describes the B760M/Z590 RTX 3080 10 GB LHR pair, B660M RTX 3070 Ti
and RTX 3090 Ti, B650M RTX 3090 FE, B660-PLUS RTX 3060 12 GB (GA104), H610M
RTX 3060 12 GB (GA106) and X870 RTX 3090 Ti. The B650M record carries the
documented three NVIDIA display children. X870 has no published exact child
count, so its record carries the profile's explicit validated 1..4 child mask
instead of guessing one number.
Platform records include board/BIOS, BAR range, location, display path, console
architecture and firmware fingerprints; a successful match has only the
diagnostic tier and never authorizes a write.

The immutable GPU-policy catalog is defined in
`internal-boot/unlock/ga10x-family-policies.c` and can be looked up by PCI
device ID. It includes diagnostic policies for the GA103 RTX 3060 Ti, the
GA106 RTX 3050 8 GB IDs `2507`/`2508` and the GA107 RTX 3050 8 GB/6 GB IDs
`2582`/`2584`, based on the shared-GA10x reports in the Linux research project.
It also records a diagnostic GA102 RTX 3080 10 GB policy for the MSI
`10de:2206` / `1462:3890` identity described by the external Windows report.
That report is evidence for the GPU identity and one machine, not a pinned
platform profile; no 2206 binding or write path is enabled here.
These are not card/platform bindings and do not establish Windows write support.

The selector has no UEFI calls and is not yet linked into the build or runtime.
It is the source-level data model for later dynamic platform/display handling,
not evidence that the current fixed-profile transaction is family-generic.
The generic read-only probe does link the policy lookup for a `gpu-policy`
diagnostic line; that line only names a catalog policy and never selects or
authorizes a write binding.
The same probe records SMBIOS Baseboard Product and System BIOS Version values
for future platform matching. They are not yet consumed by a binding.

## Firmware is independent

GA102 machines already use different console firmware and nvgop builds. A family
selection therefore cannot supply a firmware fingerprint. The fixed templates
share only values captured identically on the recorded machines. For example,
B660M/3070 Ti, B660M/3090 Ti and B660-PLUS/3060 share console fingerprints while
retaining their own GPU/PROM/display-path pins and child-count policies. Five
fixed profiles share the same nvgop `0x60010` tuple.

LOCAL profiles always keep their captured driver hashes, including nvgop
`0x60009`; they inherit no fixed template. Existing generated headers retain their
literal chip/memory values. Family metadata is derived from the exact captured
chip. The [local generator](NEW-MACHINE.md) also admits the exact 12 GiB
GA104 `248710de` and GA106 `250410de` tuples. These require the reviewed nvgop
`60010` code. RTX 3070 `248410de` / 8 GiB uses `60009`, based on
[issue #113](https://github.com/impacifist/Windows-GPU-UNLOCK/issues/113).
RTX 3060 Ti `24c910de` / 8 GiB requires its own reviewed `60015` code hash,
from [issue #105](https://github.com/impacifist/Windows-GPU-UNLOCK/issues/105).
Its contributor reports one restart-based transaction; current-main hardware qualification remains pending.
GA104 requires PCI-specific driver pins; a chip-level match cannot substitute for them.
The GA102 RTX 3080 12GB `220a10de` / `0x3000` MiB LOCAL tuple requires the
reviewed nvgop `60010` code hash. Its [issue #73 evidence](../evidence/b550-3080-12gb-local/README.md)
includes a DisplayPort recovery limitation; this admission does not extend to
RTX 3080 Ti cards or the non-LHR RTX 3080 `2206`. The RTX 3080 10GB LHR
`221610de` / `0x2800` MiB LOCAL tuple is separately admitted with nvgop `6000a`
and the Z590/B760M evidence in [proven.json](../research/profile/proven.json).
Recognized aggregate and
non-aggregate LOCAL topologies require all 22 host jobs, including fresh PCI identity, input policy
and the topology-specific complete driver-release replay. Generated profiles are experimental candidates, not
new physical compatibility reports.

The identity-only H610M probe still has no chip, VRAM or PROM pins and cannot
compile into a write/release image. External overrides of the selected family
or firmware template are refused. All existing runtime ownership, cold-state,
PROM, driver-code, DMA/FLR and cleanup checks remain.

## What this changes for existing users

Existing profile names, build commands and hardware scope stay the same. The six
machine configurations remain exact validation records and compatibility data.
Shared traits and fingerprint tuples are now defined once, reducing repeated code
when investigating another card/platform combination. New hardware is not proven
by selecting a matching family.

New headers participate in source manifests and the LOCAL input digest. Previously
generated LOCAL test evidence becomes stale when the source tree changes; rerun
the required host tests and rebuild before any subsequent staging. This is the
existing provenance gate, not a new authorization to run the unlock.
