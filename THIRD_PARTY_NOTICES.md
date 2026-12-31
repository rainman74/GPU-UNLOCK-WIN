# Third-party code notices

## Internal-boot extension — 2026-10-23

`internal-boot/` is a separate experimental extension of the existing
GPL-2.0-only port. It adds new console/driver handoff, limited PCI
restore/comparison, automatic Arming, installation and recovery code, and
corresponding tests. The corresponding source for the original root `unlock/`
and release is preserved. The same EDK2 headers use the root `deps/` directory
and retain their license notices. The v0.4.1 release assets include the NVIDIA
621.47 Windows driver installer, the five NVIDIA GA102 firmware assets, the RTX
3080 GPU PROM image and the validated machine-local EFI/configuration pair. The
five firmware assets are also tracked in the Git source tree under `assets/`.
The driver installer, GPU PROM and machine-local EFI/configuration are not
tracked. Partition-specific EFI files can still be built locally by users from
the public source.

## Windows GPU UNLOCK — RTX 3090 port

Modified 2026-10-19/20. Directly based on
[rough2515-hub/rtx3080-unlock-public](https://github.com/rough2515-hub/rtx3080-unlock-public/tree/a08254d269af30ace9e57237abd3d8e6c261e8f5).
Added target checks, memory placement, the `entryLatchedSs1Full` profile and
corresponding tests for the RTX 3090 24 GiB / AMD iGPU target. Detailed change
history is available in the Git commit log; the current support scope is
described in [README](README.md) and
[docs/COMPATIBILITY.md](docs/COMPATIBILITY.md). The notices below are
preserved from the upstream code. MSI 3080-related dates and descriptions in
that upstream history are historical and do not define current support.

The repository owner has confirmed the redistribution rights for the NVIDIA
firmware, GPU PROM and driver files attached to the v0.4.1 release; those files
remain subject to their applicable NVIDIA license terms. The five firmware
files are now included under `assets/` in the Git source tree.

## GPU unlock core and UEFI port — GPL-2.0-only

- Original: [Zagitta/gpu-unlock](https://github.com/Zagitta/gpu-unlock/tree/0ebdb1c6308b6a2072be5bf04513472942541956)
- Pinned commit: `0ebdb1c6308b6a2072be5bf04513472942541956`
- Scope: `unlock/vendor/` files `unlock_610`, `prep_610`, `layout_610`,
  `vbios_610`, `gfw_eval` and `diagnostic.h`.
- License text: [LICENSE](LICENSE).

Local changes on 2026-10-18: target selection for MSI RTX 3080, checked UEFI
I/O and execution/quiescence state wiring, and FWSEC diagnostics.
`tests/reference/unlock_610_v06.c` is a local v0.6 snapshot used by the
comparative tests. The UEFI port and host/mock tests are also provided under
GPL-2.0-only. In v0.10, Bus Master is managed through PCI I/O Attributes, and
both protocol state and the actual PCI Command are checked together.

Public tooling/documentation cleanup on 2026-10-19: local USB package
generation, the public test runner, and relative-path build metadata. GPU
execution conditions and transaction ordering were preserved.

## EDK2 headers — BSD-2-Clause-Patent

- Original: [TianoCore EDK2](https://github.com/tianocore/edk2/tree/c1415771ac592ad8509351c46cd3cda4f38d7d52)
- Pinned commit: `c1415771ac592ad8509351c46cd3cda4f38d7d52`
- Scope: `deps/edk2/MdePkg/Include/`.
- License text and copyright notices: the [EDK2 license](LICENSES/EDK2-BSD-2-Clause-Patent.txt)
  and the headers of the individual files.

The app uses header declarations and does not link EDK2 library binaries.

## Related upstream notices

Preserved notices for NVIDIA source and EFI references from the upstream
project:

- [NVIDIA MIT notice](LICENSES/NVIDIA-MIT.txt)
- [CMP40HX MIT notice](LICENSES/CMP40HX-MIT.txt)
- [NVIDIA Driver License Agreement](LICENSES/NVIDIA-Driver.txt)

Keep the applicable license and copyright notices with copies of the source and
USB packages.
