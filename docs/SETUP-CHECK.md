# Local setup check (read-only)

**English** | [README](../README.md) | [Headless route](HEADLESS.md)

`tools\check-setup.ps1` is the single local read-only readiness check. It runs
the existing route check and verifies the local prerequisites for the route it
finds. It never builds, stages, registers, changes firmware or security
settings, writes BCD/ESP/partitions, or runs GPU code.

Run it from the repository root in an elevated Windows PowerShell:

```powershell
.\tools\check-setup.ps1
```

It prints one line per check and ends with a summary:

```text
[PASS] LLVM: clang .\.cache\llvm\toolchain-20.1.8\clang+llvm-20.1.8-x86_64-pc-windows-msvc\bin\clang.exe; ...
[PASS] FirmwareAssets: .\assets: 5/5 verified
[PASS] DedicatedESP: Configured GPT FAT32 ESP is separate from the Windows ESP and matches its saved identity
SUMMARY=PASS:17 WARN:0 FAIL:0 INFO:0
OVERALL=READY
```

## What it checks

- **Route:** calls `tools\route-check.ps1` and reports `ROUTE`, `PROFILE` and,
  for a fixed profile, `INSTALL=internal|usb|both`.
- **Platform/security:** Windows version and architecture, UEFI boot, Secure
  Boot, BitLocker on `C:`, Fast Startup, the Windows ESP and whether the shell
  is elevated.
- **Build environment:** pinned LLVM 20.1.8, Python, MSVC Build Tools and the
  five firmware files tracked under `assets/` and listed in
  `unlock\assets.json`.
- **Fixed internal profiles:** `local-config.json` / `platform-config.h`
  consistency, the dedicated GPT/FAT32 ESP identity and size, installed
  wrapper/child hashes, the firmware boot entry, recorded automatic mode and
  recorded `HardwareTested` state, plus assets installed on that ESP.
- **Fixed USB profiles:** a suitable removable FAT32 USB data volume and the
  wrapper, child and firmware assets staged on it.
- **LOCAL:** whether a LOCAL profile and its 22-job host evidence exist, the
  number of complete probe captures on the USB stick, and whether the LOCAL
  USB package is staged.
- **Other routes:** `READ_ONLY` is reported as `OVERALL=READ_ONLY`; no write
  setup is claimed.

The check itself hard-codes no board, profile, drive letter or toolchain path.
It consumes the route classifier's output and the existing configuration and
state files for the route it finds.

Internal ESP/install checks run only when the detected route uses the internal
path. USB-only, LOCAL and READ_ONLY routes are not failed by unrelated internal
configuration.

## Toolchain paths

The pinned LLVM is resolved from the repository-relative cache
`.cache\llvm\toolchain-20.1.8\clang+llvm-20.1.8-x86_64-pc-windows-msvc\bin`,
then from `PATH`. No host-specific tool directory is required or searched.

If the cache is missing, fetch and verify it with:

```powershell
.\tools\pinned-probe\pinned-probe.ps1 -Action GetLlvm
```

You can also pass explicit `-Clang` and `-LldLink` paths. Relative paths are
resolved from the repository root.

## Options

| Option | Meaning |
|---|---|
| `-HardwareProfile <id>` | Require this exact fixed profile ID; fails if the route selects another profile or is not FIXED. |
| `-Assets <dir>` | Firmware asset directory, repo-relative by default (`.\assets`). |
| `-UsbDriveLetter <letter>` | Select one USB data stick when auto-detection finds none or several. |
| `-Clang <path>`, `-LldLink <path>` | Override the auto-detected LLVM toolchain. |
| `-Python <command-or-path>` | Python to check (default `python`). |
| `-VcVars <path>` | Explicit Visual Studio `vcvars64.bat`; by default `vswhere.exe` is used. |

## Result meanings

| Status | Meaning |
|---|---|
| `PASS` | The specific check succeeded. |
| `WARN` | A required setup step is not done yet, a non-fatal prerequisite is missing, or a read-only check cannot verify the item. |
| `FAIL` | A blocking inconsistency or unsafe prerequisite was found. |
| `INFO` | Informational state that does not affect the verdict by itself. |

| Overall | Exit code | Meaning |
|---|---:|---|
| `READY` | 0 | No blocking failure and no warning; the checked local state is complete for the detected route. |
| `ATTENTION` | 2 | No blocker, but one or more setup steps or prerequisites still need attention. |
| `BLOCKED` | 1 | At least one check failed. Do not proceed until it is resolved. |
| `READ_ONLY` | 3 | This machine has no admitted write route; read-only capture is the only route. |

`OVERALL=READY` means the local setup is consistent for the detected route. It
does **not** prove that an unlock succeeds. That requires the documented
supervised boot and Windows/display recovery. Host tests are not run by this
script.

## Read-only boundary

The check only reads configuration, partitions, BCD entries, file hashes,
tool versions and existing state files. It does not call `Configure.ps1`,
`Headless.ps1`, a build script or a staging script. It installs nothing.

The optional `GpuUnlockUtility.ps1 -Action Preflight` is a smaller general
preflight and is not a substitute for this complete local setup check.
