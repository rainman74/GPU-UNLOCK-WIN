# Gigabyte Z590 UD AC / RTX 3080 10 GB LHR — validated machine record

This page records the exact hardware, profile, installed package, validation runs
and known limits for the active Z590 target of this fork. It is not a general
installation guide: follow the
[Z590 installation steps in the README](../README.md#2-rtx-3080--gigabyte-z590--complete-installation)
for preparation, build, staging and recovery. The profile applies only to the
machine described below.

| Item | Value |
|---|---|
| Status | Owner-confirmed manual and automatic hardware validation, 2026-12-30 |
| Release | v0.4.1 full release |
| Profile | `z590-ud-ac-3080lhr` (internal headless, non-aggregate console) |
| Build metadata | `HardwareTested=true` in the Z590 wrapper/child manifests and local state; only this exact profile carries that flag |
| Boot mode | `automatic` — `GPU Headless UNLOCK` first, `Windows Boot Manager` second |
| Automatic result | Three automatic cold boots passed: two consecutive (`HLS000002`/`AUTO000002`, `HLS000003`/`AUTO000003`) and a later boot with the final installed package (`HLS000004`/`AUTO000004`) |
| Hardware scope | One physical Gigabyte RTX 3080 10 GB LHR in this one Z590 system; not added to `research/profile/proven.json` |

## 1. Hardware and system configuration

| Component / setting | Validated value |
|---|---|
| Motherboard / firmware | Gigabyte Z590 UD AC, BIOS F11b |
| CPU / display path | Intel Core i9-11900K; no iGPU GOP in the captured console graph |
| Graphics card | Gigabyte RTX 3080 10 GB LHR (GA102), PCI `10de:2216`, subsystem `1458:403f` |
| GPU BDF | `0000:01:00.0` |
| VBIOS | `94.02.71.40.c4` |
| Chip / VRAM register | `0xb72000a1` / `0x2800` MiB |
| BAR0 | `0x40000000`, 16 MiB |
| PROM SHA-256 | `6e28441e80b3ab2560b4f7cacffb228194a0af44b2a8ed3f2450ed0302c13cc8` |
| Console topology | Non-aggregate RTX console, EDID runtime present, two NVIDIA display children, no iGPU GOP |
| Captured cold selectors | SS0 `0x64435031` / `0x64435030` across the two captures; SS1 `0x6` at normal power-on |
| Windows / driver | Windows 11 Pro build 28000 / NVIDIA 621.47, driver unchanged |
| Secure Boot | Off for the unsigned experimental EFI |
| BitLocker on `C:` | Fully decrypted, protection off |
| Dedicated ESP | GPT FAT32, 2 GiB, drive letter `Z:` at validation time, label `UNLOCK`; separate from the Windows ESP |
| Fast Startup | Off after enabling automatic boot |
| Boot entry | `GPU Headless UNLOCK`; Windows Boot Manager remains the fallback |

The profile was derived from two complete, agreeing read-only captures taken
from separate full shutdowns on 2026-12-30. It selects the non-aggregate
headless path (`GU_CONSOLE_AGGREGATE=0`) and does not use the Maxsun B760M
aggregate-console allowances. Console text/GFX and EDID fingerprints are the
Z590 F11b values; the NVIDIA GOP code is the already-reviewed `0x6000a`
(`8924ba48…`).

## 2. Profile selection and build

The profile is headless-only and fixed. A read-only probe allowlist entry for
`10de:2216` does not grant write admission on another machine. Do not copy the
Z590 EFI files, local state, partition IDs, captures or firmware assets to
another system.

From an elevated PowerShell in the repository root, with the compiler and
Windows ESP variables described in the README:

```powershell
.\internal-boot\Configure.ps1 `
  -UnlockDriveLetter Z `
  -WindowsEspGuid $windowsEspGuid `
  -HardwareProfile z590-ud-ac-3080lhr

.\research\headless\build-unlock.ps1 `
  -HardwareProfile z590-ud-ac-3080lhr `
  -Clang $clang `
  -LldLink $lld `
  -Python python

python -I .\internal-boot\unlock\tests\test_hardware_profiles.py $clang
```

The package build validates the PE images and ends with `hardware tested` for
this exact profile. The complete preparation, staging and first-boot procedure
is in [README section 2](../README.md#2-rtx-3080--gigabyte-z590--complete-installation).

Stage a separate test entry and perform the first supervised cold boot:

```powershell
.\internal-boot\Headless.ps1 -Assets '.\assets' -Register
```

After the manual cold boot, Windows/display recovery and measurement have
passed, enable the automatic order (the script does not reboot):

```powershell
.\internal-boot\Headless.ps1 -EnableAutomatic -ConfirmedSuccess
```

## 3. Current package on the validated machine

These are the files produced by the final Z590 source state. The installed
copies on the dedicated ESP match the build manifest and local state. Run 4
booted these installed files.

| Payload | Size | SHA-256 |
|---|---:|---|
| Parent wrapper, `HEADLESS.EFI` | 40960 bytes | `8D7E996F79E4ED181ED140DFB52AA73DAA68E871EF72AF3CFC9220F2546018FA` |
| Child unlock, `RTX3090-EXPERIMENTAL-entryLatchedSs1Full-INTERNAL-AUTO-HEADLESS-RESEARCH.EFI` (installed as `UNLOCK-HEADLESS.EFI`) | 68096 bytes | `C78E3EF5B539F64D02B9C9F4964B74EFE077C3F7CC29F42FBDA05131590FB100` |

The hash-bound manifest is
`internal-boot\boot\build\headless\manifest.json`. The local state is
`internal-boot\install\headless-state.json`; it records `Mode=automatic`,
`HardwareTested=true` and the same wrapper/child hashes. Both files are local
and git-ignored. The parent wrapper implements the console and handoff around
the child; always verify the pair against the manifest rather than copying
binaries from another machine.

The v0.4.1 release machine bundle includes this installed EFI pair and its
manifests, the machine-local configuration and state, the partition identifiers,
the five firmware assets and the RTX 3080 GPU PROM. The NVIDIA 621.47 driver
installer is a separate release asset. Backups are not included.

## 4. Recorded hardware validation

Logs are under `Z:\RTX3090-UNLOCK\` on the dedicated ESP. `HLSnnnnnn.TXT` is
the wrapper log and `AUTOnnnnnn\REPORT.TXT` is the child report.

| Run | Date/time (local) | Type | Logs | Result |
|---|---|---|---|---|
| 1 | 2026-12-30 17:47 | Manual no-timeout cold boot | `HLS000001.TXT`, `AUTO000001\REPORT.TXT` | Windows and display returned; status 0 |
| 2 | 2026-12-30 18:18 | Automatic cold boot, no key pressed | `HLS000002.TXT`, `AUTO000002\REPORT.TXT` | Windows and display returned; status 0 |
| 3 | 2026-12-30 18:19 | Automatic cold boot, no key pressed | `HLS000003.TXT`, `AUTO000003\REPORT.TXT` | Windows and display returned; status 0 |
| 4 | 2026-12-30 22:37 | Automatic cold boot with the final installed package, no key pressed | `HLS000004.TXT`, `AUTO000004\REPORT.TXT` | Windows and display returned; status 0 |

All four runs contain these wrapper markers:

```text
full-preparation-result status=0x0000000000000000
automatic-unlock-start-no-cancel status=0x0000000000000000
original-unlock-return status=0x0000000000000000
full-windows-start status=0x0000000000000000
verify-complete status=0x0000000000000000
windows-close-files-next-then-final-verify-and-StartImage status=0x0000000000000000
```

Each child report ends with the successful transaction:

```text
pre-FLR selectors: ss0=0x88888888 expected=0x88888888 ss1=0x8 expected=0x8
transaction result=0 containment=0 started=1 quiesced=1 fault=0 retained=0 maps=0 FLR=1
FINAL status=0 stage=transaction attempted=1 driver_release=0 clean=1
```

To inspect the latest run from Windows:

```powershell
Get-ChildItem 'Z:\RTX3090-UNLOCK\HLS*.TXT' | Sort-Object Name | Select-Object -Last 3
Get-Content 'Z:\RTX3090-UNLOCK\AUTO000003\REPORT.TXT' |
  Select-String 'pre-FLR|transaction result|FINAL status'
```

A black screen alone is not proof of success. Confirm that Windows and the
display return, then check the newest log pair before enabling the automatic
route.

## 5. DSpark measurement in the unlocked session

The unlock lasts only for the current boot. Measure before rebooting. The
owner used one discarded warm-up, then four identical requests at temperature
0, seed 42 and `n-max 7`, with the same model, runtime, driver, power limit and
clock settings for stock and unlocked runs.

| Metric | Stock, no unlock | Unlocked, mean of four warm runs |
|---|---:|---:|
| Decode | 56 Tok/s | 68.84 Tok/s (`67.37`, `69.26`, `70.42`, `68.32`); +22.9 % |
| Prefill | 106 Tok/s | 267 Tok/s reported, range 122–329; too variable for a reliable gain claim |
| Drafter hits | 34 % | 34 %, 88/261 in every run |

The workload's acceptance path stayed consistent, and the driver was not
replaced. The full measurement protocol and limits are in the
[README measurement guide](../README.md#5-measurement-guide) and
[Benchmark and result limits](BENCHMARK.md). The ordinary RTX 3080 benchmark
under `benchmark/rtx3080/` is pinned to a different machine and is not a
measurement of this Z590 card.

## 6. Recovery and operating notes

- On this Gigabyte Z590 board the firmware boot menu is normally **F12**.
  The on-screen headless banner still says F8; that text is retained from the
  original ASUS test board.
- If Windows does not return, fully power off, power on, press F12 and select
  **Windows Boot Manager**. Do not retry the unlock in the same boot.
- From Windows, restore Windows-first priority with:

  ```powershell
  .\internal-boot\Headless.ps1 -RestoreWindowsFirst
  ```

- Fast Startup must stay off. A shutdown with Fast Startup enabled is a hybrid
  resume, not the clean cold path this profile is validated for.
- Keep machine-specific backups out of source releases and do not use them on
  another computer. The procedures do not flash the VBIOS, replace the Windows
  driver or boot Linux.

## 7. Scope and limits

- This is one validated Z590 / RTX 3080 10 GB LHR machine, not universal RTX
  3080 support. A different card, subsystem ID, VBIOS, board or BIOS needs its
  own reviewed profile, tests and physical validation; use the
  [new-machine workflow](NEW-MACHINE.md).
- The profile remains a fixed headless profile and is not added to
  `research/profile/proven.json`. The automatic metadata confirms only this
  exact Z590 build.
- Two consecutive automatic cold boots passed. Longer repeatability, sleep and
  hibernate resume, long-term stability, and game/ComfyUI performance gains
  remain unverified.
- Secure Boot must be off for this unsigned EFI. Do not disable security
  features or change partitions on a production machine just to test it.

## 8. References

- [Project README and complete installation guide](../README.md)
- [Compatibility and existing profiles](COMPATIBILITY.md)
- [Internal headless route](HEADLESS.md)
- [Build and validation](BUILD.md)
- [Benchmark and result limits](BENCHMARK.md)
- [Bringing up a new machine](NEW-MACHINE.md)
