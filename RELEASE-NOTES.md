# Windows GPU UNLOCK — release notes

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

The release is published at
[GitHub release v0.4.1](https://github.com/rainman74/GPU-UNLOCK-WIN/releases/tag/v0.4.1).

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
