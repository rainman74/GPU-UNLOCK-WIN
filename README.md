# Windows GPU UNLOCK

UEFI-based tensor unlock for NVIDIA RTX 30 systems on Windows. The project is
family-oriented: shared GPU policies, separate card and platform records, and
closed-world matching describe what is known. Write admission remains tied to
reviewed evidence for exact hardware.

[Start here](#start-here-choose-fixed-or-local) ·
[Compatibility and fixed profiles](docs/COMPATIBILITY.md) ·
[New-machine pipeline](docs/NEW-MACHINE.md) ·
[USB stick assistant](tools/usb-stick/README.md) ·
[GPU families](docs/GPU-FAMILIES.md) ·
[Headless guide](docs/HEADLESS.md) ·
[Current release](RELEASE-NOTES.md)

> [!WARNING]
> A marketing name is not a write permission. Every writable build is tied to
> one exact GPU, subsystem ID, VBIOS/PROM, motherboard, BIOS, PCI topology,
> display path and firmware tuple. Unknown, ambiguous or unreviewed hardware
> stays read-only. Use only the five reviewed firmware inputs in `assets/`.
> Never copy another machine's local EFI, profile, captures or partition data
> to your PC.

> [!IMPORTANT]
> The procedure does not boot Linux, does not flash the VBIOS/PROM and does not
> replace the Windows NVIDIA driver. A small UEFI program runs before Windows,
> changes the GPU firmware state in memory for that boot and starts Windows Boot
> Manager. The unlock is gone after the next boot that does not run the loader.

## Start here: choose Fixed or LOCAL

The exact board, BIOS, GPU and subsystem identity determines the route. You do
not choose it freely. The complete local readiness check is read-only and runs
the route classifier. Run it from the repository root in an elevated Windows
PowerShell:

```powershell
.\tools\check-setup.ps1
```

It also checks platform/security settings, the toolchain, firmware assets and
the route-specific ESP/USB/install setup. See
[Local setup check](docs/SETUP-CHECK.md). If you only want the route result,
run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\route-check.ps1
```

| Result | Meaning | Next step |
|---|---|---|
| `ROUTE=FIXED` (exit 2) | The exact identity matches a fixed profile, including a promoted profile. | Note `PROFILE=...`. Use the fixed route in [Fixed machine profiles](#fixed-machine-profiles). No new LOCAL capture or host-test round is needed; configuration, build, install and the normal supervised verification still follow. The LOCAL USB assistant stops here by design. |
| `ROUTE=LOCAL` (exit 0) | No fixed match, but the GPU ID is admitted to LOCAL by [proven.json](research/profile/proven.json). | Follow [Own PC: LOCAL USB profile](#own-pc-local-usb-profile-experimental). |
| `ROUTE=READ_ONLY` (exit 3) | There is no fixed profile and no LOCAL write admission. | Use [read-only capture](#read-only-family-capture) only. Never stage an unlock. |
| `ROUTE=INCOMPLETE` (exit 1) | Board/BIOS/GPU identity is missing, ambiguous or unreadable. | Read `REASON=...`, fix the identity problem and rerun. Do not choose a write route. |

For a FIXED result, the profile table marks each profile as internal, internal
and USB, or USB-only. Promoted `promoted-...` profiles use the internal route.

## Current status

Current release: **[v0.4.2](RELEASE-NOTES.md)** — Universal GA10x-Family-Unlock.

The source tree contains:

- **Exact fixed profiles** for eight recorded machine configurations. They are
  the automatic/published tier and are not interchangeable.
- **LOCAL USB profiles**: generated from two read-only captures of your own PC,
  followed by the required host checks and a supervised physical run. They are
  experimental and USB-only until a validated profile is promoted to a named
  fixed profile; they stay local to that machine.
- **A generic read-only family probe** for all known desktop RTX 30 device IDs.
  It captures evidence but never enables a write.
- **Five reviewed firmware inputs** under `assets/`, with sizes and SHA-256
  hashes in [`unlock/assets.json`](unlock/assets.json).

### Family layer in v0.4.2

v0.4.2 provides this family layer:

- shared GPU policies, card records and platform records are separated from
  explicit bindings under `internal-boot/unlock/ga10x-family*`;
- the closed-world selector requires exactly one complete match, supports an
  explicit display-child range where the source only publishes a range, and
  returns no binding on malformed, ambiguous or duplicate input;
- the generic read-only probe covers **30 desktop RTX 30 device IDs** across
  GA102, GA103, GA104, GA106 and GA107, including RTX 3050 and all RTX 3060
  variants;
- the probe records SMBIOS Baseboard Product and System BIOS Version, links the
  profile-independent GPU-policy catalog and writes a diagnostic `gpu-policy`
  line for known catalog entries;
- the read-only route preflight (`tools/route-check.ps1`) distinguishes an
  exact fixed-profile identity, a LOCAL candidate and refused/incomplete
  hardware before the LOCAL assistant does any work; the complete read-only
  `tools/check-setup.ps1` runs it and validates the local prerequisites and
  route-specific setup;
- the LOCAL envelope also admits the RTX 3080 10 GB LHR `2216` tuple with
  `0x2800` MiB and nvgop `6000a` (new in v0.4.2; it was not part of v0.4.1);
- a validated LOCAL profile can be promoted with
  `research/profile/promote-local.ps1` to a named fixed profile that uses the
  existing fixed build, installer and automatic-boot route. The already
  validated Z590/RTX 3080 profile is the manual reference for this workflow.

The family selector and policy catalog are currently **diagnostic only**. They
are not linked into the write runtime. The eight reviewed static profiles and
`gpu-family.h` remain unchanged; the new promotion path adds generated
fixed-profile entries, and the LOCAL write envelope now includes the separate
`2216` tuple.

## How the family layer works

A write decision is not "RTX 3070" or "Gigabyte board". The family model keeps
four questions separate:

| Layer | Describes |
|---|---|
| GPU policy | GPU family, exact PCI device ID, chip/revision, memory size, class/revision |
| Card | PCI subsystem ID and PROM SHA-256 |
| Platform | board product and BIOS version, BAR range, target location/root port, display path, console topology and driver fingerprints |
| Binding | one explicit policy + card + platform record; exactly one full match is allowed |

The goal is a data-driven family unlocker rather than another motherboard-specific
code path. Current write execution still uses the existing exact fixed profiles
or the evidence-gated LOCAL pipeline. A family policy alone never authorizes a
write. See [GPU families and shared firmware templates](docs/GPU-FAMILIES.md) for
the current model and tests.

## Supported routes at a glance

| Route | Scope | Write status |
|---|---|---|
| Fixed machine profile | one exact recorded board/BIOS/GPU/PROM/display/firmware configuration | Automatic/published tier; use only the matching machine |
| Promoted fixed profile | one validated LOCAL-USB machine, frozen into a named fixed profile | Named internal fixed route; first fixed build stays `HardwareTested=false` until that package is validated |
| LOCAL USB profile | your own PC with a GPU ID admitted by `research/profile/proven.json` | Experimental; USB-only; host tests and supervised hardware validation required |
| Read-only family capture | all 30 known desktop RTX 30 device IDs | Never writes; produces evidence for review |

**Current LOCAL write envelope** (see [proven.json](research/profile/proven.json)):
RTX 3090 / RTX 3090 Ti (`2204` / `2203`), RTX 3080 10 GB LHR (`2216`), RTX 3080
12 GB (`220a`), RTX 3060 12 GB (`2487` GA104 / `2504` GA106), RTX 3060 Ti 8 GB
(`24c9`) and RTX 3070 8 GB (`2484`).

**Read-only capture is wider than write admission.** It includes RTX 3050,
RTX 3060 variants, RTX 3060 Ti, RTX 3070/3070 Ti, RTX 3080/3080 Ti, RTX 3090 and
RTX 3090 Ti, including LHR/GDDR6X and alternate device IDs. A capture is not an
unlock; do not infer write support from it.

## Own PC: LOCAL USB profile (experimental)

Use this route for a PC that does not match one of the fixed machine profiles
but has a GPU ID admitted by [proven.json](research/profile/proven.json).

The route check in [Start here](#start-here-choose-fixed-or-local) must report
`ROUTE=LOCAL`. The USB assistant repeats that read-only check before doing any
work and stops for `FIXED`, `READ_ONLY` or `INCOMPLETE`.

1. **Confirm the GPU identity.** The route check's `GPU=10de:xxxx` and
   `SUBSYSTEM=...` identify the card. The generator later requires the captured
   chip, VRAM, PROM, firmware/driver version and display topology to match the
   proven envelope. Do not infer write support from a marketing name, another
   RTX model or a successful read-only capture.
2. **Prepare the machine and stick.**
   - Windows 11 x64 UEFI installation;
   - Secure Boot disabled for the unsigned experimental EFI;
   - BitLocker protection off, or suspended with the recovery key at hand;
   - a **FAT32 USB data volume**, not the Windows ESP or an installation medium;
   - the five firmware assets in `assets/` with hashes in
     `unlock/assets.json`, Python, MSVC Build Tools and LLVM 20.1.8; see
     [Prepare firmware assets](docs/ASSETS.md);
   - BIOS: CSM/Legacy off, primary display PCIe/PEG, and the integrated GPU not
     driving a screen. Connect all monitors to the RTX.
3. **Run the USB assistant.** In a Windows PowerShell at the repository root,
   with `E:` replaced by your stick:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\usb-stick\make-stick.ps1 -Drive E -StageUnlock
   ```

   The assistant never formats or partitions the stick. Use `-Check` first if
   you want to see what it would do without changing anything.
4. **First run: build the read-only probe.** Fully shut down, power on and boot
   the stick from the firmware menu (Gigabyte: **F12**). Select **GPU dump** and
   let it finish and start Windows. Repeat from a second full shutdown; a warm
   restart is not the required capture path. The probe only reads.
5. **Second run: same command.** With two captures, the assistant generates the
   LOCAL profile, runs the required 22 host checks and builds the USB package.
   Only a complete pass writes the test result and allows staging of the unlock.
6. **Supervised hardware validation.** Boot the stick manually, confirm Windows
   and display recovery, inspect the logs and measure stock versus unlocked in
   the same driver/workload. The stick and the LOCAL profile persist and can be
   booted again without repeating the two captures. Only the unlocked GPU state
   is per-boot. LOCAL is intentionally **USB-only** in the supported tooling:
   internal ESP staging and automatic firmware boot are reserved for reviewed
   fixed profiles; the LOCAL generator does not install there.
7. **Optional: promote the validated LOCAL profile to a fixed profile.** After
   the supervised LOCAL USB validation, the same validated profile can be
   registered as a named fixed profile:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\research\profile\promote-local.ps1 `
     -ConfirmLocalUsbValidated -Operator "Your Name" `
     -ValidationStatement "Supervised LOCAL USB unlock passed; Windows/display returned; logs inspected."
   ```

   The command requires the current 22-job host evidence and refuses on a
   `FIXED`-routed machine. It writes a generated `promoted-...` header/evidence
   and a registry entry. The already validated Z590/RTX 3080 profile is the
   manual reference for this path and needs no promotion. See
   [Promotion](docs/NEW-MACHINE.md#promote-a-validated-local-profile-to-a-fixed-profile).
   The first fixed build remains `HardwareTested=false`. Continue with the
   [fixed internal route](#fixed-route-internal-fixed-profile) using the new
   `promoted-...` id; the normal supervised run is still required before enabling
   automatic boot. The LOCAL USB stick remains as evidence and rollback.

Refusals such as `outside_scope`, `driver_scope`, `topology_scope` or a failed
host test are final for that workflow. Do not force or bypass them. The
underlying explicit sequence is documented in
[New-machine pipeline](docs/NEW-MACHINE.md); the assistant is a wrapper around
that same pipeline.

## Fixed machine profiles

The source contains eight exact-machine profiles. The fixed-route column tells
you which installation path to use after a fixed match:

| Profile | Machine | Fixed route |
|---|---|---|
| `b650m-3090fe` | ASUS TUF B650M-PLUS WIFI / RTX 3090 FE | [Internal](#fixed-route-internal-fixed-profile) or [USB](docs/HEADLESS-USB.md) |
| `b660m-3070ti` | ASUS TUF B660M-E D4 / RTX 3070 Ti | [Internal](#fixed-route-internal-fixed-profile) or [USB](docs/HEADLESS-USB.md) |
| `b660m-3090ti` | ASUS TUF B660M-E D4 / RTX 3090 Ti | [Internal](#fixed-route-internal-fixed-profile) |
| `b760m-3080lhr` | Maxsun MS-Terminator B760M D4 / RTX 3080 10 GB LHR | [Internal](#fixed-route-internal-fixed-profile) |
| `z590-ud-ac-3080lhr` | Gigabyte Z590 UD AC / RTX 3080 10 GB LHR | [Internal](#fixed-route-internal-fixed-profile) |
| `x870-3090ti` | Gigabyte X870 AORUS ELITE WIFI7 / RTX 3090 Ti | [USB only](docs/HEADLESS-USB.md) |
| `b660plus-3060` | ASUS PRIME B660-PLUS D4 / RTX 3060 12 GB (GA104) | [USB only](docs/HEADLESS-USB.md) |
| `h610m-3060` | Gigabyte H610M H / RTX 3060 12 GB (GA106) | [USB only](docs/HEADLESS-USB.md) |

Validated LOCAL profiles promoted with the command above appear as generated
entries in `internal-boot/unlock/promoted-profiles.json`. The build, installer
and route-check consume that registry. These profiles use the same fixed
build/install route, but they are not additional published hardware-verified
profiles. The Z590 row was added manually before the promotion command existed
and remains the reference process.

### Fixed route: internal fixed profile

This is the route for the B650M, B660M 3070 Ti, B660M 3090 Ti, B760M and Z590
profiles, and for every promoted `promoted-...` profile. Use an elevated
PowerShell at the repository root. You need a separate existing GPT FAT32 ESP
of at least 1 GiB (never C: or the Windows ESP), the Windows ESP GUID, the five
reviewed firmware assets in `assets/`, Python, MSVC Build Tools and LLVM
20.1.8. Secure Boot must be
off, BitLocker protection off or suspended with the recovery key at hand, and
the monitors must be connected to the RTX. The complete storage, BIOS, log and
recovery rules are in [Internal headless](docs/HEADLESS.md).

LLVM 20.1.8 is discovered in the repository-relative pinned cache
(`.cache\llvm\toolchain-20.1.8\clang+llvm-20.1.8-x86_64-pc-windows-msvc\bin`)
or on `PATH`. Fetch it with
`.\tools\pinned-probe\pinned-probe.ps1 -Action GetLlvm`.

1. Copy the exact `PROFILE=` value from the route check and set your own ESP
   letter and Windows ESP GUID:

   ```powershell
   $profileId = 'z590-ud-ac-3080lhr'   # replace with PROFILE=...
   $dedicatedEspLetter = 'Z'           # separate prepared ESP; never C:
   $windowsEspGuid = 'YOUR-WINDOWS-ESP-GUID'
   ```

2. Configure the dedicated ESP:

   ```powershell
   .\internal-boot\Configure.ps1 `
     -UnlockDriveLetter $dedicatedEspLetter `
     -WindowsEspGuid $windowsEspGuid `
     -HardwareProfile $profileId
   ```

3. Build the fixed package:

   ```powershell
   .\research\headless\build-unlock.ps1 `
     -HardwareProfile $profileId `
     -Clang '.\.cache\llvm\toolchain-20.1.8\clang+llvm-20.1.8-x86_64-pc-windows-msvc\bin\clang.exe' `
     -LldLink '.\.cache\llvm\toolchain-20.1.8\clang+llvm-20.1.8-x86_64-pc-windows-msvc\bin\lld-link.exe' `
     -Python python
   ```

   Configure and build write local configuration and build files only; they do
   not change boot settings.

4. Stage the package on the dedicated ESP and register the test entry:

   ```powershell
   .\internal-boot\Headless.ps1 -Assets '.\assets' -Register
   ```

5. Save work, fully shut down and power on. Open the firmware boot menu and
   select **GPU Headless UNLOCK**. The menu key depends on the board (for example
   F8 on ASUS and F12 on Gigabyte). Do not reset between unlock and Windows;
   there is no Esc or timeout window.

6. Verify that Windows and the display return, inspect the logs and measure
   stock versus unlocked in the same driver/workload. A black screen alone is
   not success. If Windows does not return, fully power off and choose
   **Windows Boot Manager** on the next power-on; do not retry the unlock in the
   same boot.

7. Only after a successful supervised run, enable the automatic order:

   ```powershell
   .\internal-boot\Headless.ps1 -EnableAutomatic -ConfirmedSuccess
   ```

8. Recovery from Windows:

   ```powershell
   .\internal-boot\Headless.ps1 -RestoreWindowsFirst
   ```

Promoted profiles follow the same steps. Their first fixed build remains
`HardwareTested=false` until the supervised internal run above is confirmed.
For the exact Z590 logs, benchmarks and limits, see the
[Z590 / RTX 3080 machine record](docs/Z590-UD-AC-3080LHR.md).

### Fixed route: headless USB package

The X870 AORUS ELITE WIFI7, PRIME B660-PLUS D4 and H610M H profiles have no
internal-install path; their table entries say USB only. B650M and B660M
3070 Ti can alternatively use this route, but internal is the default above.
Use a dedicated FAT32 USB data stick and follow the complete
[Headless USB guide](docs/HEADLESS-USB.md) for BitLocker, staging refusals,
boot and recovery.

1. Build the fixed USB package:

   ```powershell
   .\research\headless\build-usb.ps1 `
     -WindowsEspGuid 'YOUR-WINDOWS-ESP-GUID' `
     -HardwareProfile 'x870-3090ti' `
     -Clang '.\.cache\llvm\toolchain-20.1.8\clang+llvm-20.1.8-x86_64-pc-windows-msvc\bin\clang.exe' `
     -LldLink '.\.cache\llvm\toolchain-20.1.8\clang+llvm-20.1.8-x86_64-pc-windows-msvc\bin\lld-link.exe'
   ```

   Replace the profile id with `x870-3090ti`, `b660plus-3060`, `h610m-3060`,
   `b650m-3090fe` or `b660m-3070ti` as appropriate.

2. Stage the package on the USB stick:

   ```powershell
   .\research\headless\stage-usb.ps1 -Drive E -Assets '.\assets'
   ```

3. Fully shut down, power on and boot from the stick. Let the wrapper run
   automatically; do not press keys. Verify that Windows and the display return
   and inspect the logs.

4. If it stops after the display went black, fully power off and boot
   **Windows Boot Manager**; never retry in the same boot.

5. Only after one supervised success, set the USB stick first in the firmware
   boot order if you want it used by default. Otherwise keep Windows Boot
   Manager first and select the stick manually.

Exact board, BIOS, GPU, PROM, display and firmware evidence is in
[Compatibility](docs/COMPATIBILITY.md). The
[Z590 / RTX 3080 machine record](docs/Z590-UD-AC-3080LHR.md) is one example of a
fixed-profile installation; it is not a generic image.

`tools/route-check.ps1` matches the exact board product, BIOS version, GPU device
and subsystem against this table and the promoted registry. A match stops the
LOCAL assistant and points to the matching fixed-profile route; it does not
require a new LOCAL capture or measurement.

## Read-only family capture

The generic probe under `tools/pinned-probe/` and the resumable pipeline in
[New-machine pipeline](docs/NEW-MACHINE.md) record read-only evidence for a new
machine:

- PCI configuration, BAR/resource shape, loaded driver images and the 1 MiB
  PROM window;
- an optional bounded parent-bridge snapshot;
- SMBIOS Baseboard Product and System BIOS Version;
- a `gpu-policy` diagnostic line when the device ID is present in the policy
  catalog.

All current desktop RTX 30 capture IDs are defined in
`internal-boot/boot/probe-readonly-identities.h`. Mobile and engineering-sample
IDs are excluded. The RTX 3080 10 GB LHR identity `2216` is discoverable without
an exact pin and is also admitted to LOCAL generation in v0.4.2 with
`0x2800` MiB and nvgop `6000a`. The fixed B760M/Z590 profiles remain separate
exact-machine routes.

If your card is not in the write envelope, the correct action is to produce
read-only captures and keep the report private until it is reviewed. Do not
promote a card to write support because a read-only capture succeeded.

## Safety and recovery

- No VBIOS/PROM flashing, no Windows driver replacement and no GPU clock or
  power-limit modification.
- The unlock is per-boot. Sleep/resume and automatic Windows driver updates are
  not a way to preserve it.
- Secure Boot must be off for the unsigned EFI. Have the BitLocker recovery key
  ready before changing firmware settings.
- A black screen alone is not success. If Windows or the display does not
  return, fully power off, power on and choose **Windows Boot Manager** in the
  firmware boot menu. Do not retry the unlock in the same boot.
- Unknown, malformed, ambiguous or unreviewed hardware must be refused. Do not
  edit `proven.json`, copy a local header or reuse another machine's state.
- Never publish raw PROM dumps, captures, partition IDs, private machine
  configuration or locally generated firmware. Use only the five reviewed
  inputs in `assets/`. The v0.4.1 machine bundle is a specific owner-approved
  release decision, not a general template.

## Measurement

Measure the locked and unlocked state in the same session, before rebooting,
with the same driver, model, runtime, clock/power settings and workload. Keep
the boot logs and display-recovery evidence alongside the numbers. See
[Benchmark and result limits](docs/BENCHMARK.md) and
[Selected results](docs/RESULTS.md). A benchmark run does not replace the
exact-profile or LOCAL hardware evidence.

## Tools and entry points

| Entry point | Purpose |
|---|---|
| `tools/check-setup.ps1` | Complete read-only local setup check: route, platform/security, toolchain, firmware assets and route-specific ESP/BCD/install or USB/LOCAL state |
| `tools/check-unlock.cmd` | Read-only current-boot check of the active Windows unlock via the volatile UEFI state |
| `tools/route-check.ps1` | Read-only route classifier: fixed-profile candidate, LOCAL candidate or read-only/incomplete |
| `tools/usb-stick/make-stick.ps1` | Recommended LOCAL USB assistant: read-only probe, captures, profile + host checks, USB package |
| `research/profile/promote-local.ps1` | Promote the current validated LOCAL profile to a named fixed profile using its 22 host results and confirmed physical evidence |
| `research/profile/new-machine.ps1` | Explicit resumable LOCAL pipeline underneath the assistant |
| `tools/pinned-probe/` | Manual read-only probe, pinned LLVM fetch, capture listing |
| `internal-boot/Configure.ps1` and `research/headless/build-unlock.ps1` | Exact fixed-profile internal/headless build |
| `internal-boot/Headless.ps1` | Stage, register, enable automatic boot or restore Windows-first recovery |
| `research/headless/build-usb.ps1` | Fixed-profile headless USB package |
| `internal-boot/unlock/test-all.ps1` | Host mock and PE validation; see [Build and validation](docs/BUILD.md) |
| `benchmark/` | CUDA/cuBLAS and end-to-end measurement tools |
| `tools/collect_compatibility.py` | Read-only Windows hardware/driver inventory |

Local configuration, captures, generated local headers and build outputs are
git-ignored. Do not copy another PC's local state or partition-specific EFI.

### Check the active unlock from Windows

After Windows has returned from a headless unlock, run the check from an
elevated command prompt at the repository root:

```cmd
tools\check-unlock.cmd
```

The script reads the volatile UEFI variable `GpuUnlockState` written by the
headless wrapper. It reports `UNLOCK ACTIVE` only when the state contains
`SS0=0x88888888`, `SS1=0x00000008`, `Status=0`, `Clean=1` and the successful
`bootmgfw.efi` chainload handoff. Otherwise it prints an error identifying
the absent or invalid state.

The variable exists only in the boot that performed the handoff; a normal
reboot clears it, so a later stock Windows boot cannot report a stale unlock.
The check requires an elevated prompt because reading UEFI variables uses the
system environment privilege. It is a status check, not cryptographic
attestation. Older pre-boot images that do not export the variable cannot be
verified with this check.

Exit codes: `0` active, `1` not active (including missing or invalid state),
`2` state could not be read, for example without elevation.

## Releases and machine assets

[v0.4.2](https://github.com/rainman74/GPU-UNLOCK-WIN/releases/tag/v0.4.2) is the
current family source release. It adds the GA10x family layer, the read-only
family probe, route preflight, `2216` LOCAL admission and LOCAL-to-fixed
promotion. The five reviewed firmware inputs are tracked under `assets/`. The
release has no separately attached binary assets; no new hardware-specific
bundle or compiled universal EFI is attached. Write admission remains limited
to the reviewed fixed profiles and the admitted LOCAL envelope; see
[release notes](RELEASE-NOTES.md).

[v0.4.1](https://github.com/rainman74/GPU-UNLOCK-WIN/releases/tag/v0.4.1) remains
the validated Z590 / RTX 3080 binary release. Its assets include the official
NVIDIA 621.47 Windows driver, the five GA10x firmware files, the RTX 3080 PROM
and a machine-local Z590 EFI/configuration bundle, `SHA256SUMS.txt`,
`v0.4.1-artifacts.json` and the official LLVM 20.1.8 archive.

The Z590 bundle is for that exact machine only. The five reviewed firmware
inputs are tracked under `assets/`; the RTX 3080 PROM and local EFI/configuration
files remain v0.4.1 machine-bundle artifacts and are not tracked. See
[Prepare firmware assets](docs/ASSETS.md) and
[release/v0.4.1-artifacts.json](release/v0.4.1-artifacts.json) for the exact
hashes and provenance.

## Documentation

- [Compatibility and fixed profiles](docs/COMPATIBILITY.md)
- [Local setup check](docs/SETUP-CHECK.md)
- [Bringing up a new machine / LOCAL pipeline](docs/NEW-MACHINE.md)
- [USB stick assistant](tools/usb-stick/README.md)
- [Manual read-only probe](tools/pinned-probe/README.md)
- [GPU families and shared firmware templates](docs/GPU-FAMILIES.md)
- [Prepare firmware assets](docs/ASSETS.md)
- [Build and host validation](docs/BUILD.md)
- [Internal headless route](docs/HEADLESS.md)
- [Headless USB route](docs/HEADLESS-USB.md)
- [Z590 / RTX 3080 machine record](docs/Z590-UD-AC-3080LHR.md)
- [Portability and fixed-profile addition](docs/PORTABILITY.md)
- [Benchmark and result limits](docs/BENCHMARK.md)
- [Selected results](docs/RESULTS.md)
- [Reported setups](docs/CONFIRMED-SETUPS.md)
- [Repository entry-point inventory](docs/ENTRYPOINT-PLAN.md)
- [Release notes](RELEASE-NOTES.md)

## Community and contributing

Keep reproducible reports, reviews and decisions in GitHub issues and pull
requests. Read the [contributing guide](docs/CONTRIBUTING.md).

The Windows-only hardware inventory is read-only and needs no reboot or unlock:

```powershell
python -I .\tools\collect_compatibility.py
```

A normal result can be `not-assessed` / `can_unlock: false`. Remove personal
details, raw PROM dumps, locally generated firmware and private fixtures before
sharing. The five reviewed firmware inputs are tracked under `assets/`; the
v0.4.1 machine bundle is an explicit owner decision for the validated Z590
machine, not a general publication of other users' data.

## License and attribution

The port and reused core are **GPL-2.0-only**; EDK2 and separately attributed
components retain their licenses. Based on
[rough2515-hub/rtx3080-unlock-public](https://github.com/rough2515-hub/rtx3080-unlock-public/tree/a08254d269af30ace9e57237abd3d8e6c261e8f5)
and [Zagitta/gpu-unlock](https://github.com/Zagitta/gpu-unlock/tree/0ebdb1c6308b6a2072be5bf04513472942541956).
Preserve [LICENSE](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).
Detailed history remains in the Git commit log.
