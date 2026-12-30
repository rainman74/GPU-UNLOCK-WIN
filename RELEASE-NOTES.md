# Windows GPU UNLOCK — RTX 3090 Windows case study

This document records the **v0.1.0 manual USB release history**. For the current
internal-boot source and automatic variant, see [README](README.md) and the
[step-by-step guide](docs/INTERNAL-BOOT.en.md).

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
[docs/ASSETS.en.md](docs/ASSETS.en.md) for the generation procedure and
[unlock/assets.json](unlock/assets.json) for the hashes. USB preparation,
output conditions and error handling are documented in
[docs/GUIDE.en.md](docs/GUIDE.en.md).

EFI SHA-256:

```text
f5cbf7ae2884d2707ee888589f725b18bbc8b0f9672a511e3467ada02af6b0f5
```

No changes to the existing Windows EFI/recovery partitions and no driver
replacement are required. Internal-disk automatic boot and direct Windows
chainloading were not implemented in this release.
