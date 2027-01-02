# Windows GPU UNLOCK — release notes

## v0.4.2 — Universal GA10x-Family-Unlock (2026-12-31)

This is a repository source release with no separately attached binary assets.
It tracks the five reviewed NVIDIA GA102 firmware inputs under `assets/`; it
does not include a machine-specific EFI/configuration bundle, NVIDIA driver
installer or LLVM archive. The
[README](README.md#start-here-choose-fixed-or-local) now starts with the
read-only local setup check and documents the FIXED and LOCAL paths step by
step.

- Adds shared GA10x GPU policy, card and platform records and a closed-world
  family selector. The selector and policy catalog remain diagnostic-only and
  are not linked into the write runtime.
- Extends generic read-only capture to all 30 known desktop RTX 30 device IDs
  across GA102, GA103, GA104, GA106 and GA107, including RTX 3050 and every
  RTX 3060 variant. Captures record SMBIOS Baseboard Product and System BIOS
  Version, BAR/PROM/driver images and an optional bounded parent-bridge baseline.
- Adds the read-only [route preflight](tools/route-check.ps1): `FIXED`, `LOCAL`,
  `READ_ONLY` and `INCOMPLETE`. The LOCAL USB assistant stops for non-LOCAL
  machines.
- Adds the complete read-only [local setup check](docs/SETUP-CHECK.md). It
  validates the route, platform/security settings, LLVM/Python/MSVC toolchain,
  firmware assets and route-specific internal ESP/BCD/install or USB/LOCAL
  setup, and ends with `READY`, `ATTENTION`, `BLOCKED` or `READ_ONLY`. It
  changes no files, boot settings or firmware.
- Adds the read-only Windows check [`tools\check-unlock.cmd`](tools/check-unlock.cmd).
  It reads the current-boot volatile UEFI state and reports `UNLOCK ACTIVE` only
  for a successful headless handoff; see the
  [README](README.md#check-the-active-unlock-from-windows).
- Tracks the five reviewed firmware inputs in `assets/`, verified against
  [`unlock/assets.json`](unlock/assets.json). Build, probe and USB tools now
  discover LLVM 20.1.8 repo-relatively in `.cache\llvm\...` or on `PATH`
  instead of using host-specific tool paths.
- Removes the optional Windows GUI/CLI management wrapper
  (`tools\gpu_unlock_utility`) and its launchers. It was not part of the EFI
  unlock path; the unlocked runtime, setup check and build/install/USB tools
  remain unchanged.
- Admits the RTX 3080 10 GB LHR `2216` tuple (`0x2800` MiB, nvgop `6000a`) to
  the LOCAL envelope; it was already present in the exact B760M and Z590 fixed
  profiles.
- Adds [LOCAL-to-fixed promotion](research/profile/promote-local.ps1). A LOCAL
  USB profile with its 22 passing host jobs and confirmed supervised hardware
  validation can become a named `promoted-...` fixed profile. The generated
  header keeps the tested LOCAL runtime/compile path; the route checker, internal
  installer, build wrapper and automatic-boot path consume the new registry.
  Promoted profiles start with `HardwareTested=false`.
- Without a promoted profile, LOCAL remains USB-only. The eight reviewed fixed
  profiles, `gpu-family.h` and the Z590 `HardwareTested=true` evidence are
  unchanged.

This release adds no new physical hardware-validation claim for the family
layer. The Z590 / RTX 3080 fixed profile remains the owner-validated
`HardwareTested=true` target from v0.4.1. Read-only coverage is wider than write
admission; other cards remain limited to the reviewed LOCAL envelope or
read-only capture. "Universal" in the release title refers to the family model
and read-only coverage, not universal write authorization.

### Release assets

v0.4.2 has no separately attached GitHub release assets. The tag source
archives include the five reviewed firmware inputs under `assets/`. No new
PROM, driver installer, LLVM archive or machine-specific bundle is attached to
this release. The validated Z590 machine bundle, NVIDIA inputs and LLVM archive
remain available with
[v0.4.1](https://github.com/rainman74/GPU-UNLOCK-WIN/releases/tag/v0.4.1).
The v0.4.1 machine bundle is for that exact Z590 system only.

## v0.4.1 — validated Z590 / RTX 3080 full release (2026-12-30)

This is the next release after upstream v0.3.1 and the first normal
(non-pre-release) release in this fork. It contains the validated Z590 /
RTX 3080 source state and publishes the machine-specific binaries, NVIDIA
inputs and configuration as release assets. The exact installation procedure is
in [README](README.md); hardware, package hashes, validation logs and recovery
notes are in the [Z590 / RTX 3080 machine record](docs/Z590-UD-AC-3080LHR.md).

- Added the reviewed `z590-ud-ac-3080lhr` profile for the Gigabyte Z590 UD AC
  (BIOS F11b) with the Gigabyte RTX 3080 10 GB LHR, using the non-aggregate
  headless console path.
- Validated manual headless boots, Windows/display recovery, two consecutive
  automatic cold boots and a later automatic cold boot with the final installed
  package on the owner's machine. The exact Z590 package is marked
  `HardwareTested=true`; other profiles do not inherit that claim.
- Removed the Esc/timeout windows in favor of the short no-timeout status block
  and promoted `GPU Headless UNLOCK` ahead of Windows Boot Manager with Fast
  Startup disabled after successful validation.
- Measured DSpark decode at 56 Tok/s stock and a 68.84 Tok/s mean across four
  warm runs (+22.9 %). Prefill remained too variable for a gain claim;
  long-term stability, sleep/hibernate and game/ComfyUI gains remain unverified.
- Refreshed the public source inventory as `SOURCE-MANIFEST.json` for v0.4.1.

### Release assets

- [621.47-desktop-win10-win11-64bit-international-dch-whql.exe](https://international.download.nvidia.com/Windows/621.47/621.47-desktop-win10-win11-64bit-international-dch-whql.exe):
  official NVIDIA GeForce driver installer 621.47 for Windows 10/11 x64.
  SHA-256: `8B85D8D1B3012B98B153FA7709E807656C44FDCCF7EA470F68B02399CD8D7CD5`.
- `GPU-UNLOCK-WIN-v0.4.1-machine-bundle.zip`: the five validated NVIDIA GA102
  firmware files, the RTX 3080 10 GB LHR GPU PROM image, the local wrapper/child
  EFI pair, their manifests, partition identifiers, machine configuration and
  license notices. Backups are not included.
- `SHA256SUMS.txt`: SHA-256 hashes for the release assets.
- [release/v0.4.1-artifacts.json](release/v0.4.1-artifacts.json): machine-readable
  asset list with sizes, hashes and provenance.

The machine-specific EFI, configuration and identifiers are published for this
exact validated system by explicit owner decision. They are not transferable to
another card or motherboard. This is a normal full release, but the software
remains exact-machine work and is not universal RTX 3080 support.

## v0.1.0 — RTX 3090 Windows case study (historical)

This section records the **v0.1.0 manual USB release history**. For the current
internal-boot source and automatic variant, see [README](README.md) and the
[headless guide](docs/HEADLESS.md).

Historically successful port: RTX 3090 24 GiB / AMD iGPU / ASUS B650M-PLUS WIFI.

- Enter Windows through **Boot Override → Windows Boot Manager** without a
  reboot after the unlock.
- Windows driver 617.14 remained unchanged. The same CUDA 12.6 / cuBLAS
  measurement gave FP16 70.55 → 125.91 TFLOPS (+78.5 %) and BF16
  70.53 → 128.70 TFLOPS (+82.5 %), each the median of three runs per state.
- The EFI rebuilt from the corresponding public source was byte-for-byte
  identical to the successful USB EFI.
- Ten host mock groups, negative PE checks and five packaging tests passed.

**This is experimental code pinned to a specific PC. It does not run unchanged
on all RTX 3090 / RTX 30-series cards.** Do not bypass support-check refusals.
Long-term stability and real ComfyUI performance require separate validation.

The ZIP contains code, documentation, licenses and the successful EFI. It does
**not** include the five runtime firmware files. See
[docs/ASSETS.md](docs/ASSETS.md) for the generation procedure and
[unlock/assets.json](unlock/assets.json) for the hashes. USB preparation,
output conditions and error handling are documented in
[docs/GUIDE.md](docs/GUIDE.md).

EFI SHA-256:

```text
f5cbf7ae2884d2707ee888589f725b18bbc8b0f9672a511e3467ada02af6b0f5
```

No changes to the existing Windows EFI/recovery partitions and no driver
replacement are required. Internal-disk automatic boot and direct Windows
chainloading were not implemented in this release.
