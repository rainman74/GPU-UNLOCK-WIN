# Windows GPU UNLOCK — release notes

## v0.4.0 source-only pre-release — validated Z590 / RTX 3080 state (2026-12-30)

This is the next source-only pre-release after upstream v0.3.1 and the first
tagged release in this fork. The exact installation procedure is in the
[README](README.md); hardware, package hashes, validation logs and recovery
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
- Refreshed the public source inventory as `SOURCE-MANIFEST.json` for v0.4.0.

This is a source-only pre-release. It does not include NVIDIA firmware,
PROM/BIOS images, drivers, CUDA DLLs, machine-local EFI builds, raw boot logs,
partition identifiers, machine configuration or machine-specific backups. The
profile is tied to the exact validated machine and is not universal RTX 3080
support.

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
