#requires -Version 5.1
<#
Phase 1 helper for the Windows GPU unlock research path.

Only these four read-only-oriented actions exist:
  Status        inspect the one NVIDIA GPU, toolchain and prerequisites; writes nothing
  BuildProbe    build the exact-pinned generic read-only probe; writes repo build outputs only
  StageUsb      copy that verified probe to a FAT32 USB data volume; writes the USB volume only
  ListCaptures  count complete probe captures on the USB volume; writes nothing

This file never calls bcdedit, never changes firmware boot order, Windows Boot Manager,
the ESP or any partition, and never builds an unlock/write image.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('GetLlvm', 'Status', 'BuildProbe', 'StageUsb', 'ListCaptures')]
    [string]$Action,
    [string]$DriveLetter = '',
    [string]$Clang = '',
    [string]$LldLink = '',
    [string]$Python = ''
)

$ErrorActionPreference = 'Stop'
$RepoRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))

function Write-Section([string]$Title) {
    Write-Host ''
    Write-Host ('== ' + $Title + ' ==') -ForegroundColor Cyan
}

function Test-IsAdmin {
    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-GpuIdentity {
    $smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if (-not $smi) { throw 'nvidia-smi was not found in PATH.' }
    $raw = @(& $smi.Source '--query-gpu=name,pci.device_id,pci.sub_device_id,pci.bus_id' '--format=csv,noheader' 2>$null)
    if ($LASTEXITCODE -ne 0) { throw 'nvidia-smi query failed.' }
    $lines = @($raw | Where-Object { $_ -and $_.ToString().Trim().Length -gt 0 })
    if ($lines.Count -ne 1) {
        throw ('Expected exactly one NVIDIA GPU; found {0}. This exact-pinned helper needs one target.' -f $lines.Count)
    }
    $parts = @($lines[0].ToString().Split(',') | ForEach-Object { $_.Trim() })
    if ($parts.Count -lt 4) { throw 'Unexpected nvidia-smi output.' }
    $device = ($parts[1].ToLowerInvariant() -replace '^0x', '')
    $subsystem = ($parts[2].ToLowerInvariant() -replace '^0x', '')
    if ($device -notmatch '^[0-9a-f]{8}$' -or $subsystem -notmatch '^[0-9a-f]{8}$') {
        throw 'Unexpected PCI identity format.'
    }
    $m = [regex]::Match($parts[3], '^([0-9a-fA-F]{4,8}):([0-9a-fA-F]{2}):([0-9a-fA-F]{2})\.([0-7])$')
    if (-not $m.Success) { throw ('Unexpected PCI bus id: ' + $parts[3]) }
    if ($m.Groups[1].Value -notmatch '^0+$') {
        throw 'This helper supports PCI segment 0 only.'
    }
    $bus = [Convert]::ToInt32($m.Groups[2].Value, 16)
    $pciDevice = [Convert]::ToInt32($m.Groups[3].Value, 16)
    $fn = [Convert]::ToInt32($m.Groups[4].Value, 16)
    if ($bus -lt 1 -or $bus -gt 255 -or $pciDevice -ne 0 -or $fn -ne 0) {
        throw 'The target NVIDIA function must be on bus 1..255 at device 0, function 0.'
    }
    return [ordered]@{
        name = $parts[0]
        deviceId = $device
        subsystemId = $subsystem
        bus = $bus
        busId = $parts[3]
    }
}

function Get-SystemEspGuid {
    $esps = @(Get-Partition | Where-Object { $_.IsSystem })
    if ($esps.Count -ne 1) {
        throw ('Expected exactly one system ESP; found {0}. Run from an elevated command prompt.' -f $esps.Count)
    }
    return [guid]$esps[0].Guid
}

function Resolve-ToolPath([string]$Value, [string]$EnvA, [string]$EnvB, [string]$DefaultPath, [string]$CommandName) {
    if (-not [string]::IsNullOrWhiteSpace($Value)) {
        if (-not [IO.Path]::IsPathRooted($Value)) {
            $repoValue = Join-Path $RepoRoot $Value
            if (Test-Path -LiteralPath $repoValue -PathType Leaf) { return [IO.Path]::GetFullPath($repoValue) }
        }
        if (Test-Path -LiteralPath $Value -PathType Leaf) { return [IO.Path]::GetFullPath($Value) }
        throw ('Specified tool not found: ' + $Value)
    }
    foreach ($name in @($EnvA, $EnvB)) {
        $envValue = [Environment]::GetEnvironmentVariable($name)
        if (-not [string]::IsNullOrWhiteSpace($envValue)) {
            if (Test-Path -LiteralPath $envValue -PathType Leaf) { return [IO.Path]::GetFullPath($envValue) }
            throw ('{0} points to a missing tool: {1}' -f $name, $envValue)
        }
    }
    $cmd = Get-Command $CommandName -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    if (Test-Path -LiteralPath $DefaultPath -PathType Leaf) { return $DefaultPath }
    return $null
}

function Get-ToolVersionText([string]$Path) {
    try { return ((@(& $Path --version 2>&1)) -join ' ').Trim() } catch { return '' }
}

function Get-LlvmManifest {
    $path = Join-Path $PSScriptRoot 'llvm-20.1.8.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw 'Pinned LLVM manifest llvm-20.1.8.json is missing.' }
    return (Get-Content -LiteralPath $path -Raw | ConvertFrom-Json)
}

function Get-CachedLlvmRoot {
    $m = Get-LlvmManifest
    $path = Join-Path $RepoRoot '.cache'
    $path = Join-Path $path ([string]$m.cacheSubdir)
    $path = Join-Path $path ([string]$m.toolchainSubdir)
    return (Join-Path $path ([string]$m.archiveRoot))
}

function Get-CachedLlvmTool([string]$Name) {
    $candidate = Join-Path (Join-Path (Get-CachedLlvmRoot) 'bin') $Name
    if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    return $null
}

function Get-DefaultClangPath {
    return Get-CachedLlvmTool 'clang.exe'
}

function Get-DefaultLldLinkPath {
    return Get-CachedLlvmTool 'lld-link.exe'
}

function Resolve-Python {
    if (-not [string]::IsNullOrWhiteSpace($Python)) {
        if (Test-Path -LiteralPath $Python -PathType Leaf) { return [IO.Path]::GetFullPath($Python) }
        throw ('Specified Python not found: ' + $Python)
    }
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Get-ProbePaths {
    $dir = Join-Path $RepoRoot 'internal-boot\boot\build\probe-generic'
    return [ordered]@{
        dir = $dir
        efi = (Join-Path $dir 'BOOTX64.EFI')
        manifest = (Join-Path $dir 'manifest.json')
    }
}

function Get-UsbVolume([string]$Letter) {
    $normalized = $Letter.Trim().TrimEnd(':').ToUpperInvariant()
    if ($normalized -notmatch '^[A-Z]$') { throw 'DriveLetter must be a single letter A-Z.' }
    $part = Get-Partition -DriveLetter $normalized -ErrorAction Stop
    $disk = Get-Disk -Number $part.DiskNumber -ErrorAction Stop
    $vol = Get-Volume -DriveLetter $normalized -ErrorAction Stop
    if ($disk.BusType -ne 'USB' -or $vol.FileSystem -ne 'FAT32' -or $part.IsSystem -or $disk.IsBoot) {
        throw ('{0}: is not a FAT32 USB data volume (bus={1}, filesystem={2}, system={3}, boot={4}).' -f $normalized, $disk.BusType, $vol.FileSystem, $part.IsSystem, $disk.IsBoot)
    }
    return [ordered]@{ letter = $normalized; root = ($normalized + ':\'); part = $part; disk = $disk; volume = $vol }
}

function Invoke-GetLlvm {
    Write-Section 'Fetch and verify pinned LLVM 20.1.8 into the git-ignored cache'
    $m = Get-LlvmManifest
    $cache = Join-Path $RepoRoot '.cache'
    $cache = Join-Path $cache ([string]$m.cacheSubdir)
    $toolchain = Join-Path $cache ([string]$m.toolchainSubdir)
    $archive = Join-Path $cache ([string]$m.archive.fileName)
    $rootDir = Join-Path $toolchain ([string]$m.archiveRoot)
    [void][IO.Directory]::CreateDirectory($cache)
    $clangPath = Join-Path $rootDir 'bin\clang.exe'
    $lldPath = Join-Path $rootDir 'bin\lld-link.exe'
    $headerPath = Join-Path $rootDir 'lib\clang\20\include\stdint.h'
    if (-not (Test-Path -LiteralPath $clangPath -PathType Leaf) -or -not (Test-Path -LiteralPath $lldPath -PathType Leaf) -or -not (Test-Path -LiteralPath $headerPath -PathType Leaf)) {
        if (-not (Test-Path -LiteralPath $archive -PathType Leaf) -or (Get-Item -LiteralPath $archive).Length -ne [int64]$m.archive.size) {
            Write-Host ('Downloading ' + $m.archive.url)
            & curl.exe -L --fail --show-error --output $archive $m.archive.url
            if ($LASTEXITCODE -ne 0) { throw 'LLVM archive download failed.' }
        } else {
            Write-Host ('Using cached archive: ' + $archive)
        }
        if ((Get-Item -LiteralPath $archive).Length -ne [int64]$m.archive.size) { throw 'LLVM archive size does not match the pinned manifest.' }
        $actualHash = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actualHash -cne ([string]$m.archive.sha256).ToLowerInvariant()) { throw ('LLVM archive SHA-256 mismatch: ' + $actualHash) }
        $tar = Get-Command tar.exe -ErrorAction SilentlyContinue
        if (-not $tar) { throw 'tar.exe was not found. Windows 11 bsdtar with xz support is required.' }
        [void][IO.Directory]::CreateDirectory($toolchain)
        Write-Host 'Verified LLVM archive. Extracting the required toolchain members only...'
        $members = @(
            ([string]$m.archiveRoot + '/bin'),
            ([string]$m.archiveRoot + '/lib/clang/20/include'),
            ([string]$m.archiveRoot + '/' + [string]$m.licenseMember)
        )
        & $tar.Source -xf $archive -C $toolchain @members
        if ($LASTEXITCODE -ne 0) { throw 'LLVM extraction failed.' }
    } else {
        Write-Host ('Using cached toolchain: ' + $rootDir)
    }
    foreach ($member in @($m.requiredMembers)) {
        $memberPath = Join-Path $rootDir ([string]$member -replace '/', '\')
        if (-not (Test-Path -LiteralPath $memberPath -PathType Leaf)) { throw ('Missing LLVM toolchain member: ' + $member) }
    }
    $clangVersion = Get-ToolVersionText $clangPath
    if ($clangVersion -notmatch '\b20\.1\.8\b') { throw ('clang 20.1.8 is required; found: ' + $clangVersion) }
    $lldVersion = Get-ToolVersionText $lldPath
    if ($lldVersion -notmatch '\b20\.1\.8\b') { throw ('lld-link 20.1.8 is required; found: ' + $lldVersion) }
    Write-Host ('[OK] LLVM 20.1.8 is ready at ' + $rootDir) -ForegroundColor Green
    Write-Host ('clang:    ' + $clangVersion)
    Write-Host ('lld-link: ' + $lldVersion)
    Write-Host 'Only the git-ignored .cache directory was written. No system install, PATH or boot configuration change was made.'
    Write-Host 'The archive URL, byte size and SHA-256 are pinned in tools\pinned-probe\llvm-20.1.8.json.'
}

function Invoke-Status {
    Write-Section 'Pinned read-only probe status (writes nothing)'
    if (-not (Test-IsAdmin)) {
        Write-Host '[WARN] Not elevated. GPU identity works, but the system ESP cannot be inspected reliably.' -ForegroundColor Yellow
    }
    $gpu = Get-GpuIdentity
    Write-Host ('GPU:       {0}' -f $gpu.name)
    Write-Host ('Device:    {0}' -f $gpu.deviceId)
    Write-Host ('Subsystem: {0}' -f $gpu.subsystemId)
    Write-Host ('PCI BDF:   {0} (bus {1})' -f $gpu.busId, $gpu.bus)
    Write-Host 'This identity is used for the exact-pinned read-only probe only.'
    Write-Host 'It does not grant profile, write, unlock or local-profile admission.'
    if (Test-IsAdmin) {
        try {
            $guid = Get-SystemEspGuid
            Write-Host ('Windows system ESP GUID: ' + $guid.ToString())
        } catch {
            Write-Host ('[WARN] System ESP: ' + $_.Exception.Message) -ForegroundColor Yellow
        }
    }
    Write-Section 'Toolchain'
    $clangPath = $null; $lldPath = $null
    try { $clangPath = Resolve-ToolPath $Clang 'GPU_UNLOCK_CLANG' 'CLANG' (Get-DefaultClangPath) 'clang' } catch { Write-Host ('[WARN] clang: ' + $_.Exception.Message) -ForegroundColor Yellow }
    try { $lldPath = Resolve-ToolPath $LldLink 'GPU_UNLOCK_LLD_LINK' 'LLD_LINK' (Get-DefaultLldLinkPath) 'lld-link' } catch { Write-Host ('[WARN] lld-link: ' + $_.Exception.Message) -ForegroundColor Yellow }
    if ($clangPath) {
        $cv = Get-ToolVersionText $clangPath
        Write-Host ('clang:      {0}' -f $clangPath)
        Write-Host ('            {0}' -f $cv)
        if ($cv -notmatch '\b20\.1\.8\b') { Write-Host '[WARN] Build requires the pinned clang 20.1.8.' -ForegroundColor Yellow }
    } else { Write-Host 'clang:      not found (set GPU_UNLOCK_CLANG or pass -Clang)' -ForegroundColor Yellow }
    if ($lldPath) {
        $lv = Get-ToolVersionText $lldPath
        Write-Host ('lld-link:   {0}' -f $lldPath)
        Write-Host ('            {0}' -f $lv)
        if ($lv -notmatch '\b20\.1\.8\b') { Write-Host '[WARN] Build requires the pinned lld-link 20.1.8.' -ForegroundColor Yellow }
    } else { Write-Host 'lld-link:   not found (set GPU_UNLOCK_LLD_LINK or pass -LldLink)' -ForegroundColor Yellow }
    $py = Resolve-Python
    if ($py) { Write-Host ('python:     {0}' -f $py) } else { Write-Host 'python:     not found in PATH (pass -Python)' -ForegroundColor Yellow }
    Write-Section 'Phase 1 actions'
    Write-Host '00-get-llvm.cmd     fetches/verifies pinned LLVM 20.1.8 into the git-ignored cache'
    Write-Host '02-build-probe.cmd   builds BOOTX64.EFI under internal-boot/boot/build/probe-generic only'
    Write-Host '03-stage-usb.cmd     copies that verified EFI to a FAT32 USB data volume only'
    Write-Host '04-list-captures.cmd counts complete captures on the USB volume'
    Write-Host 'No command here changes Windows boot settings, the ESP or the firmware boot order.'
}

function Invoke-BuildProbe {
    Write-Section 'Build exact-pinned read-only probe'
    if (-not (Test-IsAdmin)) { throw 'Run this from an Administrator command prompt.' }
    $gpu = Get-GpuIdentity
    $espGuid = Get-SystemEspGuid
    $clangPath = Resolve-ToolPath $Clang 'GPU_UNLOCK_CLANG' 'CLANG' (Get-DefaultClangPath) 'clang'
    if (-not $clangPath) { throw 'clang not found. Install LLVM 20.1.8 or set GPU_UNLOCK_CLANG.' }
    $lldPath = Resolve-ToolPath $LldLink 'GPU_UNLOCK_LLD_LINK' 'LLD_LINK' (Get-DefaultLldLinkPath) 'lld-link'
    if (-not $lldPath) { throw 'lld-link not found. Install LLVM 20.1.8 or set GPU_UNLOCK_LLD_LINK.' }
    $cv = Get-ToolVersionText $clangPath
    if ($cv -notmatch '\b20\.1\.8\b') { throw ('clang 20.1.8 is required; found: ' + $cv) }
    $lv = Get-ToolVersionText $lldPath
    if ($lv -notmatch '\b20\.1\.8\b') { throw ('lld-link 20.1.8 is required; found: ' + $lv) }
    $py = Resolve-Python
    if (-not $py) { throw 'python not found in PATH. Install Python 3.10+ or pass -Python.' }
    Write-Host ('Target: {0} / device {1} / subsystem {2} / bus {3}' -f $gpu.name, $gpu.deviceId, $gpu.subsystemId, $gpu.bus)
    Write-Host ('Windows ESP GUID: ' + $espGuid.ToString())
    Write-Host 'Building the read-only probe. No boot entry, ESP or firmware setting is changed.'
    & (Join-Path $RepoRoot 'research\profile\build-probe.ps1') `
        -WindowsEspGuid $espGuid `
        -TargetBus $gpu.bus `
        -ExpectedDevice $gpu.deviceId `
        -ExpectedSubsystem $gpu.subsystemId `
        -Clang $clangPath -LldLink $lldPath -Python $py
    if ($LASTEXITCODE -ne 0) { throw 'Probe build failed.' }
    . (Join-Path $RepoRoot 'research\profile\probe-manifest.ps1')
    $paths = Get-ProbePaths
    if (-not (Test-Path -LiteralPath $paths.efi -PathType Leaf) -or -not (Test-Path -LiteralPath $paths.manifest -PathType Leaf)) {
        throw 'Probe build finished without the expected EFI/manifest.'
    }
    $manifest = Get-Content -LiteralPath $paths.manifest -Raw | ConvertFrom-Json
    Assert-GuGenericProbeManifest $RepoRoot $manifest $paths.efi
    Write-Host ('[OK] Read-only probe built: ' + $paths.efi) -ForegroundColor Green
    Write-Host ('     Manifest: ' + $paths.manifest)
    Write-Host 'Next: 03-stage-usb.cmd -DriveLetter X   (FAT32 USB data volume; Windows boot stays untouched)'
}

function Invoke-StageUsb {
    Write-Section 'Stage read-only probe on a FAT32 USB data volume'
    if (-not (Test-IsAdmin)) { throw 'Run this from an Administrator command prompt.' }
    $gpu = Get-GpuIdentity
    . (Join-Path $RepoRoot 'research\profile\probe-manifest.ps1')
    $paths = Get-ProbePaths
    if (-not (Test-Path -LiteralPath $paths.efi -PathType Leaf) -or -not (Test-Path -LiteralPath $paths.manifest -PathType Leaf)) {
        throw 'No built probe found. Run 02-build-probe.cmd first.'
    }
    $manifest = Get-Content -LiteralPath $paths.manifest -Raw | ConvertFrom-Json
    Assert-GuGenericProbeManifest $RepoRoot $manifest $paths.efi
    if ($null -eq $manifest.ExpectedDevice -or $null -eq $manifest.ExpectedSubsystem -or $null -eq $manifest.TargetBus) {
        throw 'The built probe is not identity-pinned. Build it with 02-build-probe.cmd.'
    }
    if ([string]$manifest.ExpectedDevice -cne $gpu.deviceId -or [string]$manifest.ExpectedSubsystem -cne $gpu.subsystemId -or [int]$manifest.TargetBus -ne [int]$gpu.bus) {
        throw 'The built probe was pinned for a different GPU identity or bus. Rebuild it on this machine.'
    }
    $letter = $DriveLetter
    if ([string]::IsNullOrWhiteSpace($letter)) { $letter = Read-Host 'FAT32 USB data volume drive letter (A-Z)' }
    $usb = Get-UsbVolume $letter
    $usbRoot = $usb.root
    $dir = Join-Path $usbRoot 'RTX3090-UNLOCK'
    $bootFile = Join-Path $usbRoot 'EFI\BOOT\BOOTX64.EFI'
    [void][IO.Directory]::CreateDirectory($dir)
    $current = ''
    if (Test-Path -LiteralPath $bootFile) { $current = (Get-FileHash -LiteralPath $bootFile -Algorithm SHA256).Hash.ToLowerInvariant() }
    if ($current -ne ([string]$manifest.EfiSha256).ToLowerInvariant()) {
        if ($current) {
            $bak = Join-Path $dir ('backup\BOOTX64-' + $current.Substring(0, 12) + '.EFI')
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $bak))
            if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $bootFile -Destination $bak }
            Write-Host ('Previous USB loader backed up to ' + $bak)
        }
        $old = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(DIAG\d\d\.TXT|IMG\d\d\.BIN|PROM\.BIN)$' })
        if ($old.Count) {
            $keep = Join-Path $dir ('old-' + [DateTime]::Now.ToString('yyyyMMdd-HHmmss'))
            [void][IO.Directory]::CreateDirectory($keep)
            $old | Move-Item -Destination $keep
            Write-Host ('Earlier capture files moved to ' + $keep)
        }
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $bootFile))
        Copy-Item -LiteralPath $paths.efi -Destination $bootFile -Force
        if ((Get-FileHash -LiteralPath $bootFile -Algorithm SHA256).Hash.ToLowerInvariant() -ne ([string]$manifest.EfiSha256).ToLowerInvariant()) {
            throw 'Probe copy verification failed.'
        }
        'READ-ONLY PINNED PROBE. Writes DIAGnn.TXT, PROM.BIN and IMGnn.BIN into RTX3090-UNLOCK on this stick, then starts Windows. It does not change boot settings.' | Set-Content -LiteralPath (Join-Path $dir 'README.TXT') -Encoding ascii
        Write-Host ('[OK] Staged read-only probe on ' + $usbRoot) -ForegroundColor Green
    } else {
        Write-Host ('[OK] The verified probe is already staged on ' + $usbRoot) -ForegroundColor Green
    }
    Write-Host 'This only wrote to the USB data volume. Windows boot entries, ESP and firmware boot order are untouched.'
    Write-Host 'Test procedure: full shutdown (not Restart), power on, choose the USB stick in the firmware boot menu, let it return to Windows.'
    Write-Host ('Repeat from another full shutdown so two complete captures exist. Then run 04-list-captures.cmd -DriveLetter ' + $usb.letter)
    Write-Host 'If the probe hangs: power off, remove the stick, choose Windows Boot Manager normally. No boot change was made.'
}

function Invoke-ListCaptures {
    Write-Section 'List read-only probe captures on USB'
    if (-not (Test-IsAdmin)) { throw 'Run this from an Administrator command prompt.' }
    $letter = $DriveLetter
    if ([string]::IsNullOrWhiteSpace($letter)) { $letter = Read-Host 'FAT32 USB data volume drive letter (A-Z)' }
    $usb = Get-UsbVolume $letter
    $dir = Join-Path $usb.root 'RTX3090-UNLOCK'
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
        Write-Host '[INFO] No RTX3090-UNLOCK folder on the USB volume.' -ForegroundColor Yellow
        exit 2
    }
    $complete = @(Get-ChildItem -LiteralPath $dir -File -Filter 'DIAG??.TXT' | Where-Object {
        $t = [IO.File]::ReadAllText($_.FullName)
        $t.Contains('probe-pci-handles=') -and $t.Contains("capture-complete=1`r`n")
    })
    $prom = Test-Path -LiteralPath (Join-Path $dir 'PROM.BIN')
    $images = @(Get-ChildItem -LiteralPath $dir -File -Filter 'IMG??.BIN')
    Write-Host ('Complete probe captures: {0} / 2 required' -f $complete.Count)
    foreach ($f in $complete) { Write-Host ('  ' + $f.Name + '  ' + $f.Length + ' bytes  ' + $f.LastWriteTime.ToString('o')) }
    Write-Host ('PROM.BIN present: {0}; IMG dumps: {1}' -f $prom, $images.Count)
    if ($complete.Count -ge 2 -and $prom -and $images.Count -ge 1) {
        Write-Host '[OK] At least two complete captures are on the stick. Do not upload raw captures; next phase is capture analysis.' -ForegroundColor Green
        exit 0
    }
    Write-Host '[INFO] Two complete captures are not present yet. Use another full shutdown and the USB probe.' -ForegroundColor Yellow
    exit 2
}

try {
    switch ($Action) {
        'GetLlvm' { Invoke-GetLlvm }
        'Status' { Invoke-Status }
        'BuildProbe' { Invoke-BuildProbe }
        'StageUsb' { Invoke-StageUsb }
        'ListCaptures' { Invoke-ListCaptures }
    }
} catch {
    Write-Host ('[ERROR] ' + $_.Exception.Message) -ForegroundColor Red
    exit 3
}
