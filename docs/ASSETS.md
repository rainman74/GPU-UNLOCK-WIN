# Prepare the firmware assets

**English**

The Git source tree does not track NVIDIA firmware, VBIOS/PROM dumps or driver
binaries. The v0.4.1 release attaches the five validated firmware files, the
RTX 3080 GPU PROM image and the NVIDIA 621.47 Windows driver installer. The
firmware, PROM and local machine files are in its machine bundle; the driver
installer is a separate release asset. Exact sizes and SHA-256 hashes of the
required firmware files are in [`unlock/assets.json`](../unlock/assets.json).
The v0.4.2 family source release does not attach new firmware, PROM or driver
binaries; the v0.4.1 release remains the published source for those validated
files.

Use legally available original inputs and follow the upstream [firmware instructions at the pinned commit](https://github.com/Zagitta/gpu-unlock/tree/0ebdb1c6308b6a2072be5bf04513472942541956/firmware). This case uses the **GA102 / 610.43.03** firmware family. This is **not** an instruction to install Windows driver 610.43.03; the original v0.1.0 Windows case used 617.14, and the v0.4.1 validation uses 621.47.

## Generate with the upstream tools

In WSL/Linux, prepare Git, make, tar and **Python 3.14 or newer**. The pinned upstream tool requires Python 3.14 for `.tar.zst` input handling. This differs from the Windows EFI build/packaging Python requirement.

Run in a new working directory. These commands download inputs and generate assets; they do not install or load the Linux GPU module. `sudo`, `make install-*` and DKMS installation are unnecessary for this Windows procedure.

```sh
git clone https://github.com/Zagitta/gpu-unlock.git gpu-unlock-firmware-source
cd gpu-unlock-firmware-source
git checkout --detach 0ebdb1c6308b6a2072be5bf04513472942541956
make inputs firmware PYTHON=python3.14 INPUTS="$PWD/inputs" ASSETS="$PWD/assets"
```

The upstream `fetch_artifacts.py` checks pinned NVIDIA source and nvidia-utils inputs by SHA-256; generation also verifies output hashes. Copy these five `.bin` files from the generated `assets/` directory into this repository's local `assets/`:

```text
booter_load_ga102.bin
v67-ga102-610.43.03.bin
gsp_ga10x.bin
gsp_boot_ga102.bin
gsp_boot_desc_ga102.bin
```

Review and retain the upstream-generated `NVIDIA-LICENSE` and [firmware/NOTICE.md](https://github.com/Zagitta/gpu-unlock/blob/0ebdb1c6308b6a2072be5bf04513472942541956/firmware/NOTICE.md). During the original public preparation, asset generation was not rerun; existing verified assets were checked against all five expected sizes and hashes using the packaging tool. This documentation update also does not claim a new asset-generation run.

Do not substitute similar versions. Both packaging and the UEFI app reject mismatched hashes. Preparation is incomplete if you cannot establish the input source, generation method and license terms.
