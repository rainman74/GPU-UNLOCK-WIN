# Windows GPU UNLOCK

**Current release: [v0.4.1](RELEASE-NOTES.md) — normal full release with attached NVIDIA driver, firmware, GPU PROM and machine artifacts.**

UEFI-based GPU unlock with a direct Windows handoff for exact, validated RTX
systems. This fork's active target is the **Gigabyte Z590 UD AC / RTX 3080
10 GB LHR** configuration documented below.

[Compatibility and existing profiles](docs/COMPATIBILITY.md) ·
[Z590 / RTX 3080 machine record](docs/Z590-UD-AC-3080LHR.md) ·
[Internal headless guide](docs/HEADLESS.md) ·
[Build and validation](docs/BUILD.md) ·
[Measurement](docs/BENCHMARK.md) ·
[New-machine pipeline](docs/NEW-MACHINE.md) ·
[Discord community](https://discord.gg/WjKsjEqxF)

> [!WARNING]
> **This is not a universal RTX unlock.** Each writable build is tied to one
> exact GPU, subsystem ID, VBIOS/PROM, motherboard, BIOS, PCI topology and
> partition configuration. A different card with the same marketing name is a
> different target and must not use these EFI files. Do not disable security
> features or change partitions on a production machine just to test this.

> [!IMPORTANT]
> The procedure does **not** boot Linux, **does not flash the VBIOS/PROM**, and
> **does not replace the Windows NVIDIA driver**. A small UEFI program on a
> dedicated EFI System Partition (ESP) runs before Windows, changes the GPU
> firmware state in memory for that boot, and starts Windows Boot Manager
> directly without a reset. The unlock is gone after the next boot that does
> not run the loader.

## Current validation status — 2026-12-30

| Item | Current state |
|---|---|
| Target | Gigabyte Z590 UD AC, BIOS F11b, Intel i9-11900K, Gigabyte RTX 3080 10 GB LHR (`10de:2216`, subsystem `1458:403f`), VBIOS `94.02.71.40.c4` |
| Windows / driver | Windows 11 Pro build 28000 / NVIDIA 621.47 (driver unchanged) |
| Profile | `z590-ud-ac-3080lhr` (internal headless, non-aggregate console) |
| Dedicated ESP | GPT FAT32, 2 GiB, currently `Z:`, label `UNLOCK`; separate from the Windows ESP |
| Boot entry | `GPU Headless UNLOCK`; Windows Boot Manager remains available as the fallback entry |
| Manual hardware validation | Successful internal headless boots and Windows/display return on 2026-12-30; the no-timeout build passed with wrapper log `HLS000001.TXT` and child report `AUTO000001\REPORT.TXT` |
| Unlock result | `FINAL status=0 ... clean=1`, `transaction result=0 ... FLR=1`, selectors SS0 `0x88888888` and SS1 `0x8` |
| End-to-end benchmark | Owner-reported DSpark decode **56 -> 68.84 Tok/s** (mean of four warm runs; **+22.9 %**), prefill highly variable, drafter hits unchanged at 88/261 |
| Build metadata | `HardwareTested=true` in the Z590 child/wrapper manifests and state; only this exact profile carries that flag |
| Automatic boot | Order configured as `GPU Headless UNLOCK` first, Windows Boot Manager second; Fast Startup off. Three automatic cold boots passed: `HLS000002`/`AUTO000002` and `HLS000003`/`AUTO000003` consecutively, then `HLS000004`/`AUTO000004` with the final installed package |
| Release artifacts | v0.4.1 attaches the official NVIDIA 621.47 Windows driver installer and a machine bundle containing the five firmware assets, RTX 3080 PROM, local EFI pair, manifests, partition identifiers and machine configuration; backups are not included |

The visible headless text is intentionally short. It has **no Esc window, no
keyboard timeout and no confirmation prompt**. A successful run looks like this:

```text
========================================================================
 SINGLE RTX HEADLESS UNLOCK (1 protected attempt, then Windows)
========================================================================

 Please wait: The screen will freeze at 'pre-release-cold-ss0' while
 the GPU resets and unlocks. This is normal.
 Windows should start in about 15-30 seconds.

 If an error occurs, the process stops without auto-reset or retry.
 To recover: power off, turn back on, press F8 for Windows Boot Manager.

[!] Starting unlock now. Pause is normal - waiting for Windows...
```

F8 is the firmware-menu key used by the original ASUS test machine. On the
Gigabyte Z590 test machine the boot menu is normally **F12**; the on-screen
string was intentionally left unchanged.

## 1. What you need

- Exact matching hardware. Start with the
  [compatibility table](docs/COMPATIBILITY.md) and the exact profile pins in
  `internal-boot/unlock/machine-profile.h`.
- A Windows 11 x64 UEFI installation on a fully decrypted `C:` with BitLocker
  protection off. The tools do not change encryption or security settings.
- **Secure Boot disabled** while using the unsigned experimental EFI.
- A **separate GPT FAT32 EFI System Partition (ESP), at least 1 GiB**, with its
  own drive letter and label (this machine: `Z:`, label `UNLOCK`). Never use the
  Windows ESP or the recovery partition as the unlock ESP.
- A connected monitor on the RTX and a keyboard for firmware recovery. Check
  that the firmware boot menu and Windows Boot Manager are reachable before
  starting.
- Python 3.10+, Microsoft Visual Studio Build Tools / Windows SDK for the host
  tests, and the pinned LLVM 20.1.8 toolchain. The toolchain is not stored in
  Git; `tools\pinned-probe\00-get-llvm.cmd` downloads and verifies it into the
  git-ignored `.cache\llvm\toolchain-20.1.8`. The local `.cache` is only a build
  cache, not a repository artifact.
- Five NVIDIA GA102 firmware assets. The v0.4.1 release includes the validated
  copies in its machine bundle; the Git source tree does not track them. Their
  exact names, sizes and SHA-256 values are in `unlock/assets.json`; see
  [Prepare the firmware assets](docs/ASSETS.md).
  - `booter_load_ga102.bin`
  - `v67-ga102-610.43.03.bin`
  - `gsp_ga10x.bin`
  - `gsp_boot_ga102.bin`
  - `gsp_boot_desc_ga102.bin`
- The tools never shrink, create, delete or format partitions. Prepare the
  dedicated ESP manually, after a backup, exactly as described below.

## 2. RTX 3080 / Gigabyte Z590 — complete installation

This is the full workflow used for the validated machine. Run an elevated
PowerShell from the repository root. Replace `Z` if your dedicated ESP uses a
different letter. Do not publish your own Windows ESP GUID or disk identifiers
unless you deliberately release a machine bundle; v0.4.1 publishes this
validated machine's identifiers in its machine bundle by owner decision.
The exact hardware evidence, build hashes and run records are in the
[Z590 / RTX 3080 validated machine record](docs/Z590-UD-AC-3080LHR.md).

### 2.1 Check the machine and prepare the dedicated ESP

```powershell
# Must be False; the unsigned experimental EFI is not a Secure Boot image.
Confirm-SecureBootUEFI

# C: must be FullyDecrypted with ProtectionStatus Off.
Get-BitLockerVolume -MountPoint C: |
  Select-Object MountPoint, VolumeStatus, ProtectionStatus

# Show all partitions, GUIDs and the system flag before changing anything.
Get-Partition |
  Format-Table DiskNumber, PartitionNumber, DriveLetter, Size, GptType, Guid, IsSystem
```

If a dedicated ESP does not exist, back up first and use Windows Disk
Management to shrink an existing volume, create a new **FAT32** volume of at
least 1024 MiB only in the new unallocated space, assign an unused letter
(this machine: `Z:`) and optionally set the label to `UNLOCK`. Then change the
GPT type **of that new volume only**:

```powershell
# ONLY for the new dedicated volume. NEVER for C:, the Windows ESP or recovery.
Set-Partition -DriveLetter Z -GptType '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}'
```

Verify the result:

```powershell
Get-Partition -DriveLetter Z | Format-List DiskNumber,PartitionNumber,DriveLetter,Size,GptType,Guid,IsSystem
Get-Volume -DriveLetter Z | Format-List DriveLetter,FileSystem,FileSystemLabel,Size,SizeRemaining
```

Expected: GPT type `c12a7328-f81f-11d2-ba4b-00a0c93ec93b`, FAT32, at least
1 GiB, `IsSystem=False`. Record the **Windows** ESP GUID separately:

```powershell
$windowsEspGuid = (Get-Partition | Where-Object IsSystem | Select-Object -First 1).Guid
$windowsEspGuid
```

The Windows ESP is the existing small system partition containing
`EFI\Microsoft\Boot\bootmgfw.efi`; it is not the new unlock volume.

Turn Fast Startup off when the automatic route will be used:

```powershell
(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power').HiberbootEnabled
# 0 or absent means Fast Startup is off. If it is 1, disable Fast Startup in
# Control Panel -> Power Options -> Choose what the power buttons do.
```

### 2.2 Prepare assets and the pinned toolchain

Put the five firmware files in `.\assets\` and confirm their hashes against
`unlock/assets.json`. The wrapper and child verify every asset before release.
Firmware assets and raw PROM dumps must not be committed to Git or attached to
issue trackers. The v0.4.1 release publishes this machine's validated copies as
release assets.

The toolchain used for this port is LLVM 20.1.8. It is deliberately **not**
versioned with the repository. Obtain it with the pinned helper (or provide
your own matching installation and pass its paths explicitly):

```bat
tools\pinned-probe\00-get-llvm.cmd
```

For the verified local cache, set the compiler paths used below:

```powershell
$llvmBin = (Resolve-Path '.cache\llvm\toolchain-20.1.8\clang+llvm-20.1.8-x86_64-pc-windows-msvc\bin').Path
$clang   = Join-Path $llvmBin 'clang.exe'
$lld     = Join-Path $llvmBin 'lld-link.exe'
```

### 2.3 Configure the local profile

```powershell
.\internal-boot\Configure.ps1 `
  -UnlockDriveLetter Z `
  -WindowsEspGuid $windowsEspGuid `
  -HardwareProfile z590-ud-ac-3080lhr
```

This writes only ignored local configuration (`internal-boot\local-config.json`
and the generated partition header). It does not create partitions, write EFI
files or change boot settings. The profile checks the exact motherboard and
BIOS (`Gigabyte Z590 UD AC`, `F11b`).

### 2.4 Build the headless package

```powershell
.\research\headless\build-unlock.ps1 `
  -HardwareProfile z590-ud-ac-3080lhr `
  -Clang $clang `
  -LldLink $lld `
  -Python python
```

The build creates the wrapper (`HEADLESS.EFI`), the child
(`UNLOCK-HEADLESS.EFI`) and a hash-bound package manifest. It validates the PE
images and writes `HardwareTested=true` for this exact hardware-tested profile.
The build output for a validated Z590 package ends with `hardware tested`.

The tools are locale-independent: German Windows is supported, including its
`Bezeichner` output from `bcdedit`. The tooling still uses English console text.

### 2.5 Validate the build before touching the ESP

At minimum, run the host profile test:

```powershell
python -I .\internal-boot\unlock\tests\test_hardware_profiles.py $clang
```

The full fixture-based host suite, including the internal headless tests with
your own PROM, cold capture and five assets, is described in
[Build and validation](docs/BUILD.md). Host mocks are necessary but are not
physical hardware evidence.

### 2.6 Stage and register the test entry

```powershell
# Stage files only. No boot entry, boot-order or Fast Startup change.
.\internal-boot\Headless.ps1 -Assets '.\assets'

# Stage and append a separate test entry at the end of the firmware menu.
.\internal-boot\Headless.ps1 -Assets '.\assets' -Register
```

Registration keeps Windows Boot Manager first, appends `GPU Headless UNLOCK`,
and writes a BCD/state backup under
`C:\ProgramData\WindowsGPUUnlock\HeadlessBackups\`. Without `-Register` only
the dedicated ESP is populated. Do not use the legacy
`release/EFI/BOOT/BOOTX64.EFI` as an automatic boot image.

### 2.7 First supervised cold boot

1. Close work and **fully shut down** (`Shift` + Shutdown is recommended). A
   warm restart is not the required cold start.
2. Power on and open the firmware boot menu. On this Gigabyte Z590 board use
   **F12**; the original ASUS tested board used F8.
3. Select `GPU Headless UNLOCK`. **Press no key**, including Esc.
4. The new status text appears, then the screen freezes or becomes black while
   the RTX GOP is removed and the GPU is reset. Windows should return in about
   15–30 seconds.
5. Do not reset between the unlock and Windows. If an error occurs, the process
   stops without retry; power off and choose `Windows Boot Manager` from the
   firmware boot menu.

### 2.8 Check the run

For this machine the logs are on the dedicated ESP, currently `Z:`:

- `Z:\RTX3090-UNLOCK\HLSnnnnnn.TXT` — wrapper log
- `Z:\RTX3090-UNLOCK\AUTOnnnnnn\REPORT.TXT` — child report

Known-good markers from the tested no-timeout build:

```text
full-preparation-result status=0x0000000000000000
automatic-unlock-start-no-cancel status=0x0000000000000000
original-unlock-return status=0x0000000000000000
full-windows-start status=0x0000000000000000
verify-complete status=0x0000000000000000
windows-close-files-next-then-final-verify-and-StartImage status=0x0000000000000000
```

and in the child report:

```text
No cancel window; exact hardware gates and one transaction only.
...
entry selectors: ... SS0target=0x88888888 ... SS1target=0x8
pre-FLR selectors: ss0=0x88888888 expected=0x88888888 ss1=0x8 expected=0x8
transaction result=0 containment=0 started=1 quiesced=1 fault=0 retained=0 maps=0 FLR=1
FINAL status=0 stage=transaction attempted=1 driver_release=0 clean=1
```

A black screen alone is not proof of success. Confirm Windows and display
recovery, check the latest logs, and measure before enabling the automatic
route.

### 2.9 Measure performance in the unlocked session

Each unlock lasts only for the current boot. Measure **before rebooting**.
Keep the same GPU driver, model, runtime, power limit, clock settings and
background workload for stock and unlocked measurements; use the same prompt
and configuration. The owner's DSpark protocol was: one warm-up discarded,
then four identical requests, temperature 0, seed 42, `n-max 7`. Results for
the tested Z590 / RTX 3080:

| Metric | Stock (no unlock) | Unlocked 16:55 | Unlocked 17:53 (four warm runs) |
|---|---:|---:|---:|
| Decode | 56 Tok/s | 70 Tok/s | 68.84 Tok/s mean; 67.37, 69.26, 70.42, 68.32 |
| Prefill | 106 Tok/s | 79–308 Tok/s | reported 267 Tok/s, range 122–329 |
| Drafter hits | 34 % | 34 % | 34 %, 88/261 in every run |

The decode gain is about **+23 %** and is stable across runs. Prefill is too
variable in this data set for a reliable gain claim. The unchanged drafter hit
count shows the workload's acceptance path stayed consistent. Full details and
the reproducible protocol are in [Measurement guide](#5-measurement-guide).

The repository also has CUDA/cuBLAS benchmark code. See
[Measurement](docs/BENCHMARK.md) and
[the ordinary RTX 3080 baseline](benchmark/rtx3080/README.md). The RTX 3080
baseline there is pinned to a different inventoried machine (PCI
`0000:07:00.0`); do not present it as this Z590 card's measurement.

### 2.10 Enable automatic boot and perform the final cold-boot check

Only after the manual cold boot, Windows/display recovery and benchmark are
confirmed:

```powershell
.\internal-boot\Headless.ps1 -EnableAutomatic -ConfirmedSuccess
```

The script:

- places `GPU Headless UNLOCK` first and `Windows Boot Manager` second,
- preserves the remaining firmware order,
- disables Windows Fast Startup,
- saves a BCD/state/rollback backup,
- does **not** reboot.

Fast Startup must stay off. A shutdown with Fast Startup enabled is a hybrid
resume, not the clean cold-path this route is validated for.

Then do one final full shutdown and power-on. The loader must run automatically
without selecting it manually. Confirm the new log pair, status markers,
Windows return and display recovery. This final automatic cold-boot check is
the release gate for any build. The tested Z590 machine completed it twice
consecutively on 2026-12-30, and a later automatic cold boot with the final
installed package also passed (`HLS000004`/`AUTO000004`).

### 2.11 Recovery

- On failure or if Windows does not return: fully power off, power on, open the
  firmware boot menu and select `Windows Boot Manager`.
- From Windows (administrator PowerShell), restore Windows first:

  ```powershell
  .\internal-boot\Headless.ps1 -RestoreWindowsFirst
  ```

  Windows-first recovery is independent of the experimental EFI/build files
  and works without saved state. Restoring the previous Fast Startup value
  requires the local state/backups; keep them.
- Do not retry the same unlock in the same boot and do not delete partitions.
- No VBIOS flashing is needed or part of the procedure.

## 3. Installed scripts and files

| Script / path | Purpose |
|---|---|
| `internal-boot\Configure.ps1` | Validates the dedicated ESP and writes the ignored local partition/profile configuration. No disk or boot changes. |
| `research\headless\build-unlock.ps1` | Builds the internal headless wrapper, child and hash-bound manifest for the selected `-HardwareProfile`. |
| `internal-boot\Headless.ps1 -Assets .\assets` | Stages the package and assets on the configured ESP; no boot settings change. |
| `internal-boot\Headless.ps1 -Assets .\assets -Register` | Stages and appends a test entry, preserving Windows-first priority. |
| `internal-boot\Headless.ps1 -EnableAutomatic -ConfirmedSuccess` | Promotes the tested route to headless-first, Windows-second and disables Fast Startup. Requires explicit success confirmation. |
| `internal-boot\Headless.ps1 -RestoreWindowsFirst` | Recovery back to Windows-first priority. |
| `internal-boot\unlock\tests\test_hardware_profiles.py` | Profile/macro wiring and mutual-exclusion checks. |
| `internal-boot\unlock\test-all.ps1` | Main host mock and PE validation entry point; see [Build and validation](docs/BUILD.md). |
| `tools\pinned-probe\` | Optional manual read-only capture front-end for Section 4: LLVM fetch, status, probe build, USB staging and capture listing. |
| `tools\pinned-probe\00-get-llvm.cmd` | Downloads/verifies LLVM 20.1.8 into `.cache\llvm\toolchain-20.1.8`; the cache is not committed. |
| `research\profile\new-machine.ps1` | Resumable profile workflow for a new machine: read-only probe, local profile + host tests + USB package, then explicit staging with `-StageUnlock`. |
| `research\headless\build-usb.ps1` | Builds the headless USB package, including the `local` profile path after tests pass. |
| `benchmark\` and `benchmark\rtx3080\` | CUDA/cuBLAS measurement tools; each has explicit supported-card and protocol limits. |

The local state lives at `internal-boot\install\headless-state.json`; it and
the local config, captures and build outputs are intentionally git-ignored.
Do not copy another machine's state, local config or partition-specific EFI
files.

## 4. Different mainboard or graphics card: own local profile

The Z590 / RTX 3080 build is pinned to that exact machine and must not be used
on another board or card. For different hardware, the locally executable route
is a **generated LOCAL profile** on a USB stick. It is USB-only: `Configure.ps1`,
the internal-ESP installer and automatic firmware boot do not accept it. A
local profile is not a published hardware-support claim until a supervised
physical run succeeds.

> [!IMPORTANT]
> **Check GPU admission first.** The generator accepts only the reviewed
> envelope in [proven.json](research/profile/proven.json); there is no override.
> Currently admitted GPU families are RTX 3090 / RTX 3090 Ti (`2204` / `2203`),
> RTX 3080 12 GB (`220a`), RTX 3060 12 GB (`2487` GA104 / `2504` GA106),
> RTX 3060 Ti 8 GB (`24c9`) and RTX 3070 8 GB (`2484`).
>
> **RTX 3080 10 GB LHR (`2216`) is not admitted for local-profile generation.**
> The read-only probe can capture it, but `new-machine.ps1` refuses to create a
> write profile. A machine with `2216`, an RTX 3070 Ti, or any other non-admitted
> device ID needs its own reviewed fixed profile instead. Chip, VRAM,
> nvgop, BIOS/console, iGPU and capture conditions still apply; the exact
> coupled tuples are in [what the generator accepts](docs/NEW-MACHINE.md#what-it-accepts).

### 4.1 Prepare

Use an elevated PowerShell in the repository root and these requirements:

- a FAT32 USB **data** volume (for example `D:`), not the Windows ESP or an
  installation medium;
- the five local firmware assets and the Windows ESP GUID;
- Python 3.10+, MSVC Build Tools and LLVM 20.1.8. Put `clang.exe` and
  `lld-link.exe` on `PATH`, or set `$clang` and `$lld` as in Section 2.2 and add
  `-Clang $clang -LldLink $lld` to the commands below. The helper
  `.\tools\pinned-probe\00-get-llvm.cmd` fetches the pinned LLVM into the
  git-ignored cache;
- read [NEW-MACHINE](docs/NEW-MACHINE.md) for the full capture and evidence
  requirements and the [headless USB guide](docs/HEADLESS-USB.md#use) for the
  boot procedure. Secure Boot must be off. For the USB route, BitLocker must be
  off, or suspended with the recovery key at hand as described in its
  [BitLocker section](docs/HEADLESS-USB.md#bitlocker).

```powershell
$usbDrive = 'D'
$windowsEspGuid = 'YOUR-WINDOWS-ESP-GUID'   # Get-Partition | Where-Object IsSystem | Select-Object Guid
$assetsPath = 'C:\LOCAL-FIRMWARE\assets'
```

### 4.2 Invocation 1 — stage the read-only probe

```powershell
.\research\profile\new-machine.ps1 `
  -Drive $usbDrive `
  -WindowsEspGuid $windowsEspGuid `
  -Assets $assetsPath
```

With fewer than two complete captures on the stick, this run builds the generic
read-only probe and copies it to `EFI\BOOT\BOOTX64.EFI`. It then stops. It does
not create a profile, stage an unlock, or change boot settings.

Fully shut down, power on, choose the USB stick in the firmware boot menu and
let the probe finish and start Windows. Repeat this from a second full shutdown;
`Restart` is not the required capture path. The stick receives two complete
`DIAGnn.TXT` / `IMGnn.BIN` captures with the matching `PROM.BIN`. The probe
only reads.

The numbered commands in [tools/pinned-probe](tools/pinned-probe/README.md) are
an optional manual front-end for this same read-only phase. If you used them,
skip Invocation 1 and continue with Invocation 2 once two complete captures are
on the stick.

### 4.3 Invocation 2 — generate profile, run host tests, build

After the two captures, run the **same command again**:

```powershell
.\research\profile\new-machine.ps1 `
  -Drive $usbDrive `
  -WindowsEspGuid $windowsEspGuid `
  -Assets $assetsPath
```

With two complete captures, this run copies them to
`research/profile/local/capture`, builds `fwsec-locate`, generates
`internal-boot/unlock/profile-local.h` and `research/profile/local/profile.json`,
runs the required `test-profile.ps1` host suite and builds the headless USB
package. Only a complete host-test pass writes
`research/profile/local/test-results.json` and allows that build. A refusal
outside the reviewed envelope or a failed test stops the workflow; there is no
override. The generated local captures, profile and evidence are git-ignored and
must not be committed.

This is host validation only. It has not written the GPU and is not hardware
evidence. The run stops with the package built but **not staged**.

### 4.4 Invocation 3 — stage the tested package

Read the [USB guide's use section](docs/HEADLESS-USB.md#use), then run the same
command with the explicit stage switch:

```powershell
.\research\profile\new-machine.ps1 `
  -Drive $usbDrive `
  -WindowsEspGuid $windowsEspGuid `
  -Assets $assetsPath `
  -StageUnlock
```

This copies the tested wrapper, child and five assets to the stick. Staging
itself does not boot or write the GPU; the next supervised USB boot is the first
hardware write. No internal ESP or firmware boot entry is created. Use
`-StageUnlock` only after the host tests have passed and you are ready to
supervise the test.

### 4.5 Supervised hardware validation

1. Fully shut down. Power on, open the firmware boot menu and select the USB
   stick. On the headless route there is no Esc or timeout window; do not press
   keys. If the process stops or Windows does not return, fully power off and
   select **Windows Boot Manager** in the firmware boot menu. Never retry the
   unlock in the same boot.
2. Confirm that Windows and the display return. The unlock applies only to the
   current boot. Before rebooting, inspect the new `HLSnnnnnn.TXT` and
   `AUTOnnnnnn\REPORT.TXT` logs in `RTX3090-UNLOCK\` on the USB stick against
   the markers in [Check the run](#28-check-the-run). A black screen alone is
   not proof of success.
3. In the same unlocked session, measure stock versus unlocked performance with
   the same model, driver, clocks, power limit and workload, following the
   [measurement guide](#5-measurement-guide). Record all runs; do not claim a
   gain from host tests alone.
4. The successful supervised boot, display recovery, logs and before/after
   measurements are the hardware evidence for your local profile. Report them
   through the [contributing guide](docs/CONTRIBUTING.md) with
   `profile.json`, the boot log and measurements. For your own machine, never
   upload the PROM, firmware assets, raw captures or private
   partition/configuration data to issue trackers; the v0.4.1 machine bundle is
   an explicit owner release decision.

A local profile remains local. It is not added to `machine-profile.h`,
`proven.json` or the compatibility table without a separate review. The
internal-ESP/automatic route for a new board is a **reviewed fixed profile**, not
something `new-machine.ps1` creates. See [portability](docs/PORTABILITY.md) and
the [Z590 record](docs/Z590-UD-AC-3080LHR.md) as an example. Never copy the Z590
EFI, local state, captures, firmware assets or partition IDs to another PC.

## 5. Measurement guide

### 5.1 End-to-end inference (DSpark) — the evidence for this Z590 port

Use the same installed model/runtime and the same GPU driver for both states.
Measure the stock state after a boot through Windows Boot Manager, and the
unlocked state after a clean headless boot in which the status/log markers
above show success.

Protocol used here:

- same prompt and generation settings for every request;
- temperature `0`, seed `42`, DSpark `n-max 7`;
- discard one warm-up;
- run four identical requests in the unlocked state and keep every result;
- record decode Tok/s, prefill Tok/s and drafter accept/hit count;
- keep other GPU workloads closed and note power/clock conditions.

Reported result for this machine: decode 56 Tok/s stock, 70 Tok/s at 16:55 and
a four-run mean of 68.84 Tok/s at 17:53 (range 67.37–70.42), i.e. about
**+23 %**. Prefill was not stable enough to claim a gain; drafter acceptance
was exactly 88/261 in all runs. Unlock logs and Windows/display recovery must
accompany any performance claim.

For other cards, use the same discipline with a benchmark suitable for the
card. Do not compare different protocols, clocks, power limits or drivers.

### 5.2 CUDA/cuBLAS Tensor measurement

The repository's CUDA benchmark measures four modes: FP32 control, FP16
Tensor with FP32 accumulation, BF16 Tensor with FP32 accumulation and TF32
Tensor. The setup, build and run commands are in
[Measurement](docs/BENCHMARK.md). The main runner currently supports the
documented RTX 3090, RTX 3090 Ti and RTX 3070 Ti profiles; the separate
[RTX 3080 baseline](benchmark/rtx3080/README.md) is pinned to a different
inventoried RTX 3080 machine (PCI `0000:07:00.0`) and must not be applied
unchanged to this Z590 card. A benchmark run is a separate measurement
protocol; it does not replace the exact-profile unlock evidence.

## 6. Existing hardware, routes and limits

The following is a summary; exact motherboard/BIOS/card requirements and the
evidence limits are in [Compatibility](docs/COMPATIBILITY.md) and
[Reported setups](docs/CONFIRMED-SETUPS.md).

| GPU | Route / status |
|---|---|
| RTX 3060 12 GB (GA104 / GA106) | Headless USB; contributor-reported success |
| RTX 3060 Ti 8 GB (`24c9`) | LOCAL USB; contributor report; experimental |
| RTX 3070 8 GB (`2484`) | LOCAL USB; contributor report; experimental |
| RTX 3070 Ti 8 GB | Internal headless; hardware success reported |
| RTX 3080 12 GB (`220a`) | Contributor USB success; narrow experimental LOCAL admission |
| RTX 3080 10 GB LHR (`2216`) | Internal headless; exact profiles for Maxsun B760M (five runs) and Gigabyte Z590 (owner-confirmed manual and automatic validation) |
| RTX 3090 FE 24 GB | Internal headless; original ASUS B650M route; hardware success recorded |
| RTX 3090 Ti 24 GB | Headless USB or internal, depending on the exact system |

Other boot paths and the upstream legacy implementation remain available for
reference:

- [Headless USB guide](docs/HEADLESS-USB.md)
- [Internal manual / AMD-retained guide](docs/INTERNAL-BOOT.md)
- [Legacy USB guide](docs/GUIDE.md)
- [AMD-retained experiment](research/amd-retained/README.md)

X870, B660-PLUS and H610M are USB routes and are not wired into the internal
`Configure.ps1`/`Headless.ps1` workflow in this fork. Legacy
`release/EFI/BOOT/BOOTX64.EFI` must not be used as an automatic boot image.

Known boundaries:

- No VBIOS flashing, no Windows driver replacement, no GPU clock/power-limit
  modification.
- The unlock is per-boot and does not survive a normal restart. Sleep/resume is
  not a supported way to preserve it.
- No universal support for "all RTX 3080" or other marketing names. Exact
  hardware evidence and profile pinning apply.
- The automatic metadata text means the exact Z590 profile has owner-confirmed
  validation; it does not widen the hardware support envelope.
- The Git source tree does not track NVIDIA firmware, the GPU PROM/BIOS image,
  or the machine-local EFI and configuration files. v0.4.1 publishes them as
  release assets for this exact machine; do not use them on another computer.
- Long-term stability, games/ComfyUI gains, more than the two recorded
  automatic cold boots, and sleep/hibernate are not established by the
  measurements above.

## 7. Further documentation

- [Prepare firmware assets](docs/ASSETS.md)
- [Build and host validation](docs/BUILD.md)
- [Internal headless route](docs/HEADLESS.md)
- [Z590 / RTX 3080 validated machine record](docs/Z590-UD-AC-3080LHR.md)
- [Headless USB route](docs/HEADLESS-USB.md)
- [Bringing up a new machine](docs/NEW-MACHINE.md)
- [Portability and fixed-profile addition](docs/PORTABILITY.md)
- [Benchmark and result limits](docs/BENCHMARK.md)
- [Selected run results and limits](docs/RESULTS.md)
- [GPU families and shared firmware templates](docs/GPU-FAMILIES.md)
- [Repository entry-point inventory](docs/ENTRYPOINT-PLAN.md)
- [Release notes](RELEASE-NOTES.md)

The Windows management utility in `tools\` is optional tooling for hardware
audit, preflight checks, asset download, USB preparation and emergency boot
recovery. See its [guide](tools/gpu_unlock_utility/README.md).

## 8. Community and contributing

Join the [Discord community](https://discord.gg/WjKsjEqxF) for work-in-progress
findings. Keep reproducible reports, tests, code reviews and decisions in
GitHub issues and pull requests. Read the
[community rules](docs/DISCORD-RULES.md) and
[contributing guide](docs/CONTRIBUTING.md).

With Python 3.10+, the Windows-only hardware inventory is available without a
reboot or an unlock:

```powershell
python -I .\tools\collect_compatibility.py
```

It prints hardware/driver information and does not change settings or upload
anything. A normal result can be `not-assessed` / `can_unlock: false`. Remove
personal details, raw firmware, PROM dumps and private fixtures before
sharing in issues. The v0.4.1 release machine bundle is an explicit owner
decision to publish the validated machine's files.

## 9. License and attribution

The port and reused core are **GPL-2.0-only**; EDK2 and separately attributed
components retain their licenses. Based on
[rough2515-hub/rtx3080-unlock-public](https://github.com/rough2515-hub/rtx3080-unlock-public/tree/a08254d269af30ace9e57237abd3d8e6c261e8f5)
and [Zagitta/gpu-unlock](https://github.com/Zagitta/gpu-unlock/tree/0ebdb1c6308b6a2072be5bf04513472942541956).
Preserve [LICENSE](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).
Detailed history remains in the Git commit log. The v0.4.1 GitHub release
attaches NVIDIA firmware, the GPU PROM/BIOS image, the NVIDIA 621.47 Windows
driver installer and the machine-local EFI/configuration files under their
applicable license notices.
