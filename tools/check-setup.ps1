# GPL-2.0-only. Read-only local setup check for Windows GPU UNLOCK.
#
# It verifies the current machine's route and the local prerequisites without
# building, staging, registering, writing firmware, changing BCD/ESP/partitions
# or running GPU code. It does not prove that an unlock succeeds; that still
# requires the documented supervised boot.
#
# Exit codes: 0 = READY, 2 = ATTENTION/INCOMPLETE, 1 = BLOCKED, 3 = READ_ONLY.
[CmdletBinding()]
param(
 [string]$HardwareProfile,
 [string]$Assets,
 [string]$UsbDriveLetter,
 [string]$Clang,
 [string]$LldLink,
 [string]$Python='python',
 [string]$VcVars
)
$ErrorActionPreference='Stop'
$script:Repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..')).TrimEnd([IO.Path]::DirectorySeparatorChar,[IO.Path]::AltDirectorySeparatorChar)
. (Join-Path $script:Repo 'tools\llvm-toolchain.ps1')
. (Join-Path $script:Repo 'internal-boot\install\headless-package.ps1')
. (Join-Path $script:Repo 'internal-boot\unlock\local-profile.ps1')

$script:Checks=[Collections.Generic.List[object]]::new()
function Add-GuSetupResult([string]$Name,[string]$Status,[string]$Detail) {
 $script:Checks.Add([pscustomobject]@{Name=$Name;Status=$Status;Detail=$Detail})
}
function Get-GuSetupRelative([string]$Path) {
 if([string]::IsNullOrWhiteSpace($Path)){return ''}
 $full=[IO.Path]::GetFullPath($Path)
 if($full.StartsWith($script:Repo+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){
  return '.\'+$full.Substring($script:Repo.Length+1)
 }
 return $full
}
function Resolve-GuSetupRepoPath([string]$Value) {
 if([string]::IsNullOrWhiteSpace($Value)){return $null}
 if([IO.Path]::IsPathRooted($Value)){return [IO.Path]::GetFullPath($Value)}
 return [IO.Path]::GetFullPath((Join-Path $script:Repo $Value))
}
function Invoke-GuSetupTool([string]$File,[string[]]$Arguments) {
 $old=$ErrorActionPreference
 $ErrorActionPreference='Continue'
 try {
  $text=@(& $File @Arguments 2>&1 | ForEach-Object {[string]$_}) -join "`n"
  return [pscustomobject]@{Code=$LASTEXITCODE;Text=$text}
 } catch {
  return [pscustomobject]@{Code=127;Text=$_.Exception.Message}
 } finally {
  $ErrorActionPreference=$old
 }
}
function Test-GuSetupAdmin {
 try {
  $principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
 } catch { return $false }
}

# ---------------------------------------------------------------- platform and security
$isAdmin=Test-GuSetupAdmin
Add-GuSetupResult 'Administrator' $(if($isAdmin){'PASS'}else{'WARN'}) $(if($isAdmin){'Elevated PowerShell'}else{'Not elevated; run in an elevated PowerShell so installation and boot-state checks are complete'})

$osCaption='unknown'
$osBuild=$null
$osArch='unknown'
$uefi=$null
try {
 $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
 $osCaption=[string]$os.Caption
 $osBuild=[int]$os.BuildNumber
 $osArch=[string]$os.OSArchitecture
 $is64=[Environment]::Is64BitOperatingSystem
 $bcd=Invoke-GuSetupTool 'bcdedit.exe' @('/enum','{current}')
 if($bcd.Code -eq 0 -and $bcd.Text){$uefi=$bcd.Text -match '(?i)winload\.efi'}
 $status='PASS'
 $issues=@()
 if(!$is64){$status='FAIL';$issues+='Windows is not 64-bit'}
 if($osBuild -lt 22000){$status='FAIL';$issues+='Windows build is older than Windows 11 (22000)'}
 if($uefi -eq $false){$status='FAIL';$issues+='Boot entry does not use UEFI winload.efi'}
 elseif($null -eq $uefi){$status='WARN';$issues+='UEFI boot could not be verified'}
 $detail="$osCaption build $osBuild ($osArch)"
 if($issues.Count){$detail+='; '+($issues -join '; ')}
 Add-GuSetupResult 'Windows' $status $detail
} catch {
 Add-GuSetupResult 'Windows' 'FAIL' ('Could not read Windows/UEFI identity: '+$_.Exception.Message)
}

$sb=$null
try { $sb=Confirm-SecureBootUEFI } catch {}
if($null -eq $sb){
 try { $sb=((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -Name UEFISecureBootEnabled -ErrorAction Stop).UEFISecureBootEnabled -eq 1) } catch {}
}
if($sb -eq $false){Add-GuSetupResult 'SecureBoot' 'PASS' 'Secure Boot is off'}
elseif($sb -eq $true){Add-GuSetupResult 'SecureBoot' 'FAIL' 'Secure Boot is on; the unsigned EFI requires it off'}
else{Add-GuSetupResult 'SecureBoot' 'WARN' 'Secure Boot state could not be determined'}

$bitLockerOk=$null
$bitLockerDetail='BitLocker state could not be determined'
try {
 $bl=Get-BitLockerVolume -MountPoint C: -ErrorAction Stop
 $volumeStatus=[int]$bl.VolumeStatus
 $protectionStatus=[int]$bl.ProtectionStatus
 if($volumeStatus -eq 0 -and $protectionStatus -eq 0){$bitLockerOk=$true;$bitLockerDetail='C: is fully decrypted and BitLocker protection is off'}
 else{$bitLockerOk=$false;$bitLockerDetail="C: VolumeStatus=$($bl.VolumeStatus), ProtectionStatus=$($bl.ProtectionStatus); fully decrypted C: with protection off is required"}
} catch {}
if($null -eq $bitLockerOk){
 try {
  $prop=(New-Object -ComObject Shell.Application).NameSpace("$env:SystemDrive\").Self.ExtendedProperty('System.Volume.BitLockerProtection')
  if($prop -in 1,3,5,6){$bitLockerOk=$false;$bitLockerDetail="BitLocker protection is present (shell state $prop)"}
  elseif($prop -eq 2){$bitLockerOk=$true;$bitLockerDetail='BitLocker protection is off'}
 } catch {}
}
if($bitLockerOk -eq $true){Add-GuSetupResult 'BitLocker' 'PASS' $bitLockerDetail}
elseif($bitLockerOk -eq $false){Add-GuSetupResult 'BitLocker' 'FAIL' $bitLockerDetail}
else{Add-GuSetupResult 'BitLocker' 'WARN' $bitLockerDetail}

$fastStartup=$null
try { $fastStartup=(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name HiberbootEnabled -ErrorAction SilentlyContinue).HiberbootEnabled } catch {}
if($fastStartup -eq 1){Add-GuSetupResult 'FastStartup' 'WARN' 'Fast Startup is on; disable it for cold-boot captures and headless boot'}
elseif($fastStartup -eq 0 -or $null -eq $fastStartup){Add-GuSetupResult 'FastStartup' 'PASS' 'Fast Startup is off/unset'}
else{Add-GuSetupResult 'FastStartup' 'WARN' 'Fast Startup state could not be determined'}

$script:WindowsEspPartition=$null
$script:WindowsEspVolume=$null
try {
 $systemParts=@(Get-Partition -ErrorAction Stop | Where-Object IsSystem)
 if($systemParts.Count -ne 1){throw "Expected exactly one Windows EFI system partition, found $($systemParts.Count)"}
  $winPart=$systemParts[0]
  $winVol=$winPart | Get-Volume -ErrorAction Stop
  if(!$winVol.Path){throw 'Windows EFI system partition has no mounted volume path'}
  if($winVol.FileSystem -ne 'FAT32'){throw ('Windows EFI system partition is not FAT32: '+[string]$winVol.FileSystem)}
  $bootLoader=Join-Path $winVol.Path 'EFI\Microsoft\Boot\bootmgfw.efi'
 if(!(Test-Path -LiteralPath $bootLoader -PathType Leaf)){throw 'Windows Boot Manager bootmgfw.efi is missing from the system ESP'}
 $script:WindowsEspPartition=$winPart
 $script:WindowsEspVolume=$winVol
 Add-GuSetupResult 'WindowsESP' 'PASS' "One FAT32 system ESP with Windows Boot Manager ($($winVol.FileSystem))"
} catch {
 Add-GuSetupResult 'WindowsESP' 'FAIL' ('Windows EFI system partition invalid: '+$_.Exception.Message)
}

# ---------------------------------------------------------------- route
$script:RouteCode=$null
$script:RouteState='UNKNOWN'
$script:RouteProfile=$null
$script:RouteInstall=$null
$script:RouteBoard=$null
$script:RouteBios=$null
$routeScript=Join-Path $script:Repo 'tools\route-check.ps1'
if(!(Test-Path -LiteralPath $routeScript -PathType Leaf)){
 Add-GuSetupResult 'Route' 'FAIL' 'tools\route-check.ps1 is missing'
} else {
 $routeResult=Invoke-GuSetupTool 'powershell.exe' @('-NoProfile','-ExecutionPolicy','Bypass','-File',$routeScript)
 $script:RouteCode=$routeResult.Code
 $routeMap=@{}
 foreach($line in ($routeResult.Text -split "\r?\n")){
  if($line -cmatch '^([A-Z_]+)=(.*)$'){$routeMap[$Matches[1]]=$Matches[2]}
 }
 if($routeMap.ContainsKey('ROUTE')){$script:RouteState=$routeMap['ROUTE']}
 if($routeMap.ContainsKey('PROFILE')){$script:RouteProfile=$routeMap['PROFILE']}
 if($routeMap.ContainsKey('INSTALL')){$script:RouteInstall=$routeMap['INSTALL']}
 if($routeMap.ContainsKey('BOARD')){$script:RouteBoard=$routeMap['BOARD']}
 if($routeMap.ContainsKey('BIOS')){$script:RouteBios=$routeMap['BIOS']}
 if($script:RouteCode -eq 2 -and $script:RouteState -eq 'FIXED'){
  $detail="Fixed route: $($script:RouteProfile)"
  if($script:RouteInstall){$detail+="; install path: $($script:RouteInstall)"}
  Add-GuSetupResult 'Route' 'PASS' $detail
 } elseif($script:RouteCode -eq 0 -and $script:RouteState -eq 'LOCAL'){
  Add-GuSetupResult 'Route' 'PASS' 'LOCAL candidate; fixed-profile lookup did not match'
 } elseif($script:RouteCode -eq 3 -and $script:RouteState -eq 'READ_ONLY'){
  Add-GuSetupResult 'Route' 'INFO' 'Read-only route; this machine has no admitted write path'
 } elseif($script:RouteCode -eq 1){
  $reason=if($routeMap.ContainsKey('REASON')){$routeMap['REASON']}else{'machine identity is incomplete'}
  Add-GuSetupResult 'Route' 'FAIL' ('Route identity incomplete: '+$reason)
 } else {
  Add-GuSetupResult 'Route' 'FAIL' ('route-check failed with exit '+$script:RouteCode)
 }
 if(!$script:RouteInstall -and $script:RouteState -eq 'FIXED'){
  Add-GuSetupResult 'RouteSupport' 'WARN' 'route-check did not report INSTALL=internal|usb|both'
 }
 if($HardwareProfile){
  if($script:RouteState -ne 'FIXED'){Add-GuSetupResult 'ExpectedProfile' 'FAIL' ("Expected fixed profile '$HardwareProfile' but the current route is $($script:RouteState)")}
  elseif($script:RouteProfile -ine $HardwareProfile){Add-GuSetupResult 'ExpectedProfile' 'FAIL' ("Expected '$HardwareProfile' but route-check selected '$($script:RouteProfile)'")}
  else{Add-GuSetupResult 'ExpectedProfile' 'PASS' "Current route matches $HardwareProfile"}
 }
}

# ---------------------------------------------------------------- build tools
$toolchain=Get-GuLlvmToolchain -Repo $script:Repo -Clang $Clang -LldLink $LldLink
$script:ClangPath=$toolchain.Clang
$script:LldLinkPath=$toolchain.LldLink
if(!$toolchain.Available){
 Add-GuSetupResult 'LLVM' 'FAIL' $toolchain.Detail
} else {
 $c=Invoke-GuSetupTool $toolchain.Clang @('--version')
 $l=Invoke-GuSetupTool $toolchain.LldLink @('--version')
 $cVersion=$c.Text -match '20\.1\.8'
 $lVersion=$l.Text -match '20\.1\.8'
 $detail="clang $((Get-GuSetupRelative $toolchain.Clang)); lld-link $((Get-GuSetupRelative $toolchain.LldLink)); source=$($toolchain.Source)"
 if($c.Code -ne 0 -or $l.Code -ne 0 -or !$cVersion -or !$lVersion){
  Add-GuSetupResult 'LLVM' 'WARN' ($detail+'; found toolchain is not verified LLVM 20.1.8')
 } else {
  Add-GuSetupResult 'LLVM' 'PASS' ($detail+'; version 20.1.8 verified')
 }
}

$pythonRequest=$Python
if($Python -match '[\\/]' -or $Python.StartsWith('.')){$pythonRequest=Resolve-GuSetupRepoPath $Python}
$pythonCmd=Get-Command $pythonRequest -ErrorAction SilentlyContinue
$pythonExe=if($pythonCmd){$pythonCmd.Source}else{$null}
if(!$pythonExe -and $pythonCmd){$pythonExe=$pythonCmd.Path}
if(!$pythonExe -and (Test-Path -LiteralPath $pythonRequest -PathType Leaf)){$pythonExe=[IO.Path]::GetFullPath($pythonRequest)}
if(!$pythonCmd -and !$pythonExe){
 Add-GuSetupResult 'Python' 'FAIL' ("Python command not found: $Python")
} else {
 $py=Invoke-GuSetupTool $pythonRequest @('--version')
 $pyMatch=[regex]::Match($py.Text,'(?i)Python\s+(\d+)\.(\d+)')
 if($py.Code -ne 0 -or !$pyMatch.Success){
  Add-GuSetupResult 'Python' 'FAIL' ('Could not determine Python version: '+$py.Text.Trim())
 } else {
  $major=[int]$pyMatch.Groups[1].Value;$minor=[int]$pyMatch.Groups[2].Value
  if($major -lt 3 -or ($major -eq 3 -and $minor -lt 9)){
   Add-GuSetupResult 'Python' 'FAIL' ("Python $major.$minor is too old; 3.9+ is required")
  } else {
   Add-GuSetupResult 'Python' 'PASS' ("Python $major.$minor at $pythonExe")
  }
 }
}

$script:VcVarsResolved=$null
if($VcVars){
 $vcVarsPath=Resolve-GuSetupRepoPath $VcVars
 if(Test-Path -LiteralPath $vcVarsPath -PathType Leaf){$script:VcVarsResolved=$vcVarsPath;Add-GuSetupResult 'MSVC' 'PASS' ('vcvars64.bat: '+(Get-GuSetupRelative $vcVarsPath))}
 else{Add-GuSetupResult 'MSVC' 'FAIL' ('Specified VcVars not found: '+$VcVars)}
} else {
 $vswhere=Get-Command vswhere.exe -ErrorAction SilentlyContinue
 $vswherePath=if($vswhere){$vswhere.Source}else{$null}
 if(!$vswherePath){
  $fallback=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
  if(Test-Path -LiteralPath $fallback -PathType Leaf){$vswherePath=$fallback}
 }
 if($vswherePath){
  $vs=Invoke-GuSetupTool $vswherePath @('-latest','-products','*','-requires','Microsoft.VisualStudio.Component.VC.Tools.x86.x64','-property','installationPath')
  $install=if($vs.Code -eq 0){($vs.Text -split "\r?\n" | Where-Object {$_.Trim()} | Select-Object -First 1)}else{$null}
  if($install){
   $candidate=Join-Path $install 'VC\Auxiliary\Build\vcvars64.bat'
   if(Test-Path -LiteralPath $candidate -PathType Leaf){$script:VcVarsResolved=$candidate;Add-GuSetupResult 'MSVC' 'PASS' ("Visual Studio Build Tools found at $install")}
   else{Add-GuSetupResult 'MSVC' 'WARN' ('Visual Studio found but vcvars64.bat is missing at '+$candidate)}
  } else {Add-GuSetupResult 'MSVC' 'WARN' 'No Visual Studio C++ build tools installation was reported by vswhere'}
 } else {Add-GuSetupResult 'MSVC' 'WARN' 'vswhere.exe not found; MSVC Build Tools may be missing (needed for host tests)'}
}

# ---------------------------------------------------------------- internal fixed profile state
$script:InternalConfigValid=$false
$script:InternalEspValid=$false
$script:InternalInstalledValid=$false
$script:InternalConfig=$null
$script:InternalRoot=$null
$script:InternalMode=$null
$script:InternalHardwareTested=$null
$script:InternalRelevant=($script:RouteState -eq 'FIXED' -and $script:RouteInstall -match 'internal|both')

function Get-GuSetupSha256([string]$Path){
 if(!(Test-Path -LiteralPath $Path -PathType Leaf)){return $null}
 return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Test-GuSetupDedicatedEsp($Config){
 $unlockParts=@(Get-Partition -ErrorAction Stop | Where-Object {$_.Guid -and [guid]$_.Guid -eq [guid]$Config.UnlockPartitionGuid})
 if($unlockParts.Count -ne 1){throw 'The configured dedicated ESP GUID was not found exactly once'}
 $unlockPart=$unlockParts[0]
 if($unlockPart.IsSystem){throw 'The configured dedicated ESP is marked as a system partition'}
 if(([string]$unlockPart.DriveLetter) -ine [string]$Config.UnlockDriveLetter){throw 'The configured dedicated ESP drive letter does not match the current partition'}
 if($unlockPart.GptType -ne '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}'){throw 'The configured dedicated partition is not GPT EFI System Partition type'}
 if($unlockPart.Size -lt 1GB){throw 'The configured dedicated ESP is smaller than 1 GiB'}
 if([int64]$unlockPart.Size -ne [int64]$Config.UnlockSize -or [int64]$unlockPart.Offset -ne [int64]$Config.UnlockOffset){throw 'Configured ESP size/offset no longer matches the partition'}
 if(([guid]$unlockPart.Guid) -eq ([guid]$Config.WindowsPartitionGuid)){throw 'The configured dedicated ESP is the Windows ESP'}
 $disk=Get-Disk -Number $unlockPart.DiskNumber -ErrorAction Stop
 if($disk.UniqueId -ine $Config.UnlockDiskUniqueId){throw 'Configured disk identity no longer matches'}
 if($disk.PartitionStyle -ne 'GPT'){throw 'The configured dedicated disk is not GPT'}
 $unlockVolume=$unlockPart | Get-Volume -ErrorAction Stop
 if($unlockVolume.FileSystem -ne 'FAT32'){throw 'The configured dedicated ESP is not FAT32'}
 if(!$unlockVolume.Path){throw 'The configured dedicated ESP is not mounted'}
 $windowsParts=@(Get-Partition -ErrorAction Stop | Where-Object {$_.Guid -and [guid]$_.Guid -eq [guid]$Config.WindowsPartitionGuid})
 if($windowsParts.Count -ne 1){throw 'The configured Windows ESP was not found exactly once'}
 $windowsPart=$windowsParts[0]
 if(!$windowsPart.IsSystem){throw 'The configured Windows ESP is not the system ESP'}
 $windowsVolume=$windowsPart | Get-Volume -ErrorAction Stop
 if(!$windowsVolume.Path){throw 'The configured Windows ESP has no mounted path'}
 if(!(Test-Path -LiteralPath (Join-Path $windowsVolume.Path 'EFI\Microsoft\Boot\bootmgfw.efi') -PathType Leaf)){throw 'Windows Boot Manager is missing from the Windows ESP'}
 return (([string]$unlockPart.DriveLetter).TrimEnd(':').ToUpperInvariant()+':\')
}

$localConfigPath=Join-Path $script:Repo 'internal-boot\local-config.json'
$statePath=Join-Path $script:Repo 'internal-boot\install\headless-state.json'
if($script:InternalRelevant){
if(Test-Path -LiteralPath $localConfigPath -PathType Leaf){
 try {
  $script:InternalConfig=Assert-HeadlessLocalConfig $script:Repo
  $script:InternalConfigValid=$true
  Add-GuSetupResult 'InternalConfig' 'PASS' 'local-config.json and platform-config.h are consistent'
 } catch {
  Add-GuSetupResult 'InternalConfig' 'FAIL' ('Internal ESP configuration is invalid: '+$_.Exception.Message)
 }
}
if($script:InternalConfigValid){
 try {
  $script:InternalRoot=Test-GuSetupDedicatedEsp $script:InternalConfig
  $script:InternalEspValid=$true
  Add-GuSetupResult 'DedicatedESP' 'PASS' 'Configured GPT FAT32 ESP is separate from the Windows ESP and matches its saved identity'
 } catch {
  Add-GuSetupResult 'DedicatedESP' 'FAIL' ('Dedicated ESP cannot be used: '+$_.Exception.Message)
 }
}
if(Test-Path -LiteralPath $statePath -PathType Leaf){
 if(!$script:InternalConfigValid -or !$script:InternalEspValid){
  Add-GuSetupResult 'HeadlessInstall' 'WARN' 'Headless installation state exists but the internal ESP configuration cannot be verified'
 } else {
  try {
   $state=Get-Content -LiteralPath $statePath -Raw -Encoding UTF8 | ConvertFrom-Json
   $script:InternalMode=[string]$state.Mode
   $script:InternalHardwareTested=$state.HardwareTested
   if($state.EfiSha256 -isnot [string] -or $state.ChildSha256 -isnot [string] -or $state.EntryId -isnot [string]){
    throw 'Headless state is missing EFI/child hashes or the boot entry id'
   }
   $wrapper=Join-Path $script:InternalRoot 'EFI\WindowsGPUUnlock\HEADLESS.EFI'
   $child=Join-Path $script:InternalRoot 'EFI\WindowsGPUUnlock\UNLOCK-HEADLESS.EFI'
   $wrapperHash=Get-GuSetupSha256 $wrapper
   $childHash=Get-GuSetupSha256 $child
   if(!$wrapperHash -or $wrapperHash -ne $state.EfiSha256.ToLowerInvariant()){throw 'Installed HEADLESS.EFI is missing or does not match the saved state'}
   if(!$childHash -or $childHash -ne $state.ChildSha256.ToLowerInvariant()){throw 'Installed UNLOCK-HEADLESS.EFI is missing or does not match the saved state'}
   $bcd=Invoke-GuSetupTool 'bcdedit.exe' @('/enum','{fwbootmgr}')
   if($bcd.Code -ne 0 -or !$bcd.Text){throw 'Firmware boot entries could not be read'}
   if($bcd.Text -notmatch [regex]::Escape($state.EntryId)){throw 'Saved GPU Headless UNLOCK entry is not present in the firmware boot order'}
   $script:InternalInstalledValid=$true
   Add-GuSetupResult 'HeadlessInstall' 'PASS' 'Installed wrapper/child hashes match the saved state and the boot entry exists'
   if($state.HardwareTested -isnot [bool]){Add-GuSetupResult 'SupervisedValidation' 'WARN' 'HardwareTested is not recorded as a boolean'}
   elseif($state.HardwareTested){Add-GuSetupResult 'SupervisedValidation' 'PASS' 'HardwareTested=true is recorded'}
   else{Add-GuSetupResult 'SupervisedValidation' 'WARN' 'HardwareTested=false; the supervised internal run has not been recorded as successful'}
   if($script:InternalMode -eq 'automatic'){Add-GuSetupResult 'AutomaticBoot' 'PASS' 'Automatic boot mode is recorded'}
   else{Add-GuSetupResult 'AutomaticBoot' 'WARN' ("Boot mode is '$($script:InternalMode)', not automatic")}
  } catch {
   Add-GuSetupResult 'HeadlessInstall' 'FAIL' ('Internal installation is inconsistent: '+$_.Exception.Message)
  }
 }
} elseif($script:InternalConfigValid -and $script:InternalEspValid){
 Add-GuSetupResult 'HeadlessInstall' 'INFO' 'Internal configuration exists, but no headless package has been staged/registered yet'
}
}

# ---------------------------------------------------------------- firmware assets
function Test-GuSetupAssetSet([string]$Path){
 $specs=@(Get-HeadlessAssetSpecs $script:Repo)
 $result=[ordered]@{Present=$false;Valid=$false;Count=0;Total=$specs.Count;Missing=@();Mismatch=@()}
 if(!(Test-Path -LiteralPath $Path -PathType Container)){return [pscustomobject]$result}
 $result.Present=$true
 foreach($spec in $specs){
  $file=Join-Path $Path ([string]$spec.Name)
  if(!(Test-Path -LiteralPath $file -PathType Leaf)){$result.Missing+=([string]$spec.Name);continue}
  if((Get-Item -LiteralPath $file).Length -ne [int64]$spec.Bytes){$result.Mismatch+=([string]$spec.Name+' (size)');continue}
  if((Get-GuSetupSha256 $file) -ne ([string]$spec.Sha256).ToLowerInvariant()){$result.Mismatch+=([string]$spec.Name+' (hash)');continue}
  $result.Count++
 }
 $result.Valid=($result.Count -eq $result.Total)
 return [pscustomobject]$result
}
function Get-GuSetupAssetDetail($Result,[string]$Label){
 $text=$Label+': '+$Result.Count+'/'+$Result.Total+' verified'
 if($Result.Missing.Count){$text+='; missing: '+($Result.Missing -join ', ')}
 if($Result.Mismatch.Count){$text+='; mismatch: '+($Result.Mismatch -join ', ')}
 return $text
}

$assetRoot=$Assets
if(!$assetRoot){$assetRoot=Join-Path $script:Repo 'assets'}
elseif(![IO.Path]::IsPathRooted($assetRoot)){$assetRoot=Join-Path $script:Repo $assetRoot}
$assetRoot=[IO.Path]::GetFullPath($assetRoot)
$assetResult=if(Test-Path -LiteralPath $assetRoot -PathType Container){Test-GuSetupAssetSet $assetRoot}else{$null}

$installedAssetsResult=$null
if($script:InternalRoot){
 $installedAssetsPath=Join-Path $script:InternalRoot 'RTX3090-UNLOCK\ASSETS'
 $installedAssetsResult=Test-GuSetupAssetSet $installedAssetsPath
 if($installedAssetsResult.Valid){Add-GuSetupResult 'InstalledAssets' 'PASS' (Get-GuSetupAssetDetail $installedAssetsResult 'ESP assets')}
 elseif($script:InternalInstalledValid){Add-GuSetupResult 'InstalledAssets' 'FAIL' (Get-GuSetupAssetDetail $installedAssetsResult 'ESP assets')}
}

if(Test-Path -LiteralPath $assetRoot -PathType Container){
 if($assetResult.Valid){Add-GuSetupResult 'FirmwareAssets' 'PASS' (Get-GuSetupAssetDetail $assetResult (Get-GuSetupRelative $assetRoot))}
 else{Add-GuSetupResult 'FirmwareAssets' 'FAIL' (Get-GuSetupAssetDetail $assetResult (Get-GuSetupRelative $assetRoot))}
} elseif($installedAssetsResult -and $installedAssetsResult.Valid){
 Add-GuSetupResult 'FirmwareAssets' 'WARN' 'Local staging assets are missing; the installed ESP assets are verified. Pass -Assets for a local build/stage.'
} else {
 Add-GuSetupResult 'FirmwareAssets' 'FAIL' 'No firmware asset directory found. Place the five files in .\assets or pass -Assets.'
}

# ---------------------------------------------------------------- USB and LOCAL state
$script:InternalReady=($script:InternalConfigValid -and $script:InternalEspValid -and $script:InternalInstalledValid)
$script:UsbSelected=$null
$script:UsbFixedReady=$false
$script:UsbCaptureCount=0
$script:LocalProfileValid=$false
$script:LocalEvidenceValid=$false
$script:LocalPackageStaged=$false

function Get-GuSetupUsbByLetter([string]$Letter){
 $normalized=$Letter.Trim().TrimEnd(':').ToUpperInvariant()
 if($normalized -notmatch '^[A-Z]$'){throw 'USB drive letter must be one letter A-Z'}
 $part=Get-Partition -DriveLetter $normalized -ErrorAction Stop
 $disk=Get-Disk -Number $part.DiskNumber -ErrorAction Stop
 $vol=Get-Volume -DriveLetter $normalized -ErrorAction Stop
 if($disk.BusType -ne 'USB' -or $vol.FileSystem -ne 'FAT32' -or $part.IsSystem -or $disk.IsBoot){
  throw "$normalized`: is not a removable FAT32 USB data volume"
 }
 return [pscustomobject]@{Letter=$normalized;Root=($normalized+':\');Partition=$part;Disk=$disk;Volume=$vol}
}
function Get-GuSetupUsbCandidates {
 $out=[Collections.Generic.List[object]]::new()
 foreach($disk in @(Get-Disk -ErrorAction Stop | Where-Object {$_.BusType -eq 'USB' -and -not $_.IsBoot})){
  foreach($part in @(Get-Partition -DiskNumber $disk.Number -ErrorAction SilentlyContinue | Where-Object {$_.DriveLetter -and -not $_.IsSystem})){
   try {
    $vol=$part | Get-Volume -ErrorAction Stop
    if($vol.FileSystem -eq 'FAT32'){
     $letter=([string]$part.DriveLetter).TrimEnd(':').ToUpperInvariant()
     $out.Add([pscustomobject]@{Letter=$letter;Root=($letter+':\');Partition=$part;Disk=$disk;Volume=$vol})
    }
   } catch {}
  }
 }
 return $out.ToArray()
}
function Get-GuSetupCaptureCount([string]$UsbRoot){
 $dir=Join-Path $UsbRoot 'RTX3090-UNLOCK'
 if(!(Test-Path -LiteralPath $dir -PathType Container)){return 0}
 $count=0
 foreach($file in @(Get-ChildItem -LiteralPath $dir -File -Filter 'DIAG??.TXT' -ErrorAction SilentlyContinue)){
  if($file.Length -gt 8MB){continue}
  try {
   $text=[IO.File]::ReadAllText($file.FullName)
   if($text.Contains('probe-pci-handles=') -and $text -match 'capture-complete=1'){$count++}
  } catch {}
 }
 return $count
}

$usbRelevant=($script:RouteState -eq 'LOCAL') -or ($script:RouteState -eq 'FIXED' -and $script:RouteInstall -match 'usb|both') -or $UsbDriveLetter
if($usbRelevant){
 if($UsbDriveLetter){
  try {
   $script:UsbSelected=Get-GuSetupUsbByLetter $UsbDriveLetter
   Add-GuSetupResult 'USB' 'PASS' ("Removable FAT32 USB data volume selected: $($script:UsbSelected.Letter):")
  } catch {
   Add-GuSetupResult 'USB' 'FAIL' ('USB data volume is not usable: '+$_.Exception.Message)
  }
 } else {
  try {
   $candidates=@(Get-GuSetupUsbCandidates)
   if($candidates.Count -eq 1){
    $script:UsbSelected=$candidates[0]
    Add-GuSetupResult 'USB' 'PASS' ("Detected removable FAT32 USB data volume: $($script:UsbSelected.Letter):")
   } elseif($candidates.Count -gt 1){
    Add-GuSetupResult 'USB' 'WARN' 'Multiple FAT32 USB data volumes detected; pass -UsbDriveLetter to select one'
   } else {
    Add-GuSetupResult 'USB' 'INFO' 'No suitable removable FAT32 USB data volume is connected'
   }
  } catch {
   Add-GuSetupResult 'USB' 'WARN' ('Could not enumerate USB data volumes: '+$_.Exception.Message)
  }
 }
}

if($script:RouteState -eq 'FIXED' -and $script:RouteInstall -match 'usb|both'){
 if($script:UsbSelected){
  $usbRoot=$script:UsbSelected.Root
  $wrapper=Join-Path $usbRoot 'EFI\BOOT\BOOTX64.EFI'
  $child=Join-Path $usbRoot 'EFI\WindowsGPUUnlock\UNLOCK-HEADLESS.EFI'
  $assets=Test-GuSetupAssetSet (Join-Path $usbRoot 'RTX3090-UNLOCK\ASSETS')
  if((Test-Path -LiteralPath $wrapper -PathType Leaf) -and (Test-Path -LiteralPath $child -PathType Leaf) -and $assets.Valid){
   $script:UsbFixedReady=$true
   Add-GuSetupResult 'UsbPackage' 'PASS' 'Fixed USB wrapper, child and firmware assets are present on the stick'
 } elseif($script:RouteInstall -match 'internal|both' -and $script:InternalReady){
   Add-GuSetupResult 'UsbPackage' 'INFO' 'A USB data stick is connected but not staged; the internal fixed route is already installed'
  } else {
   Add-GuSetupResult 'UsbPackage' 'WARN' 'A USB data stick is connected, but the fixed USB package is not fully staged'
  }
 }
}

if($script:RouteState -eq 'LOCAL'){
 $localHeader=Join-Path $script:Repo 'internal-boot\unlock\profile-local.h'
 if(Test-Path -LiteralPath $localHeader -PathType Leaf){
  try {
   $localProfile=Get-LocalProfile $script:Repo
   $script:LocalProfileValid=$true
   Add-GuSetupResult 'LocalProfile' 'PASS' ("LOCAL profile generated: $($localProfile.Name)")
  } catch {
   Add-GuSetupResult 'LocalProfile' 'FAIL' ('LOCAL profile is invalid: '+$_.Exception.Message)
  }
  if($script:LocalProfileValid){
   $testEvidence=Join-Path $script:Repo 'research\profile\local\test-results.json'
   if(Test-Path -LiteralPath $testEvidence -PathType Leaf){
    try {
     [void](Assert-LocalProfileEvidence $script:Repo)
     $script:LocalEvidenceValid=$true
     Add-GuSetupResult 'LocalHostEvidence' 'PASS' 'All host-test evidence matches the current LOCAL profile and source tree'
    } catch {
     Add-GuSetupResult 'LocalHostEvidence' 'WARN' ('LOCAL host evidence is missing/stale: '+$_.Exception.Message)
    }
   } else {
    Add-GuSetupResult 'LocalHostEvidence' 'WARN' 'No LOCAL host-test evidence found; run test-profile.ps1'
   }
  }
 } else {
  Add-GuSetupResult 'LocalProfile' 'WARN' 'No LOCAL profile yet; two full-shutdown captures, profile generation and host tests remain'
 }
 if($script:UsbSelected){
  $script:UsbCaptureCount=Get-GuSetupCaptureCount $script:UsbSelected.Root
  if($script:UsbCaptureCount -ge 2){Add-GuSetupResult 'UsbCaptures' 'PASS' ("$($script:UsbCaptureCount) complete probe captures found on the USB stick")}
  else{Add-GuSetupResult 'UsbCaptures' 'WARN' ("$($script:UsbCaptureCount) complete probe captures found on the USB stick; two are required")}
  $localWrapper=Join-Path $script:UsbSelected.Root 'EFI\BOOT\BOOTX64.EFI'
  $localChild=Join-Path $script:UsbSelected.Root 'EFI\WindowsGPUUnlock\UNLOCK-HEADLESS.EFI'
  if((Test-Path -LiteralPath $localWrapper -PathType Leaf) -and (Test-Path -LiteralPath $localChild -PathType Leaf)){
   $script:LocalPackageStaged=$true
   Add-GuSetupResult 'LocalPackage' 'PASS' 'LOCAL USB wrapper and child are staged on the stick'
  } else {
   Add-GuSetupResult 'LocalPackage' 'WARN' 'LOCAL USB package is not staged yet'
  }
 }
 Add-GuSetupResult 'LocalHardwareValidation' 'INFO' 'Physical LOCAL USB validation is operator-confirmed and cannot be proven by a read-only script'
}

# ---------------------------------------------------------------- route readiness and summary
if($script:InternalRelevant -and !(Test-Path -LiteralPath $localConfigPath -PathType Leaf)){
 Add-GuSetupResult 'InternalConfig' 'INFO' 'No internal ESP configuration exists yet'
}

if($script:RouteState -eq 'FIXED'){
 if(!$script:RouteInstall){
  Add-GuSetupResult 'RouteSetup' 'WARN' 'The fixed profile install path is unknown; the route-check metadata is incomplete'
 } else {
  $needInternal=($script:RouteInstall -match 'internal|both')
  $needUsb=($script:RouteInstall -match 'usb|both')
  if($needInternal -and $needUsb){
   if(!$script:InternalReady -and !$script:UsbFixedReady){
    Add-GuSetupResult 'RouteSetup' 'WARN' 'No internal or USB fixed-package setup is complete for this profile'
   }
  } elseif($needInternal -and !$script:InternalReady){
   if(!$script:InternalConfigValid){Add-GuSetupResult 'RouteSetup' 'WARN' 'The internal fixed route is not configured yet; run internal-boot\Configure.ps1 with this profile'}
   elseif(!$script:InternalInstalledValid){Add-GuSetupResult 'RouteSetup' 'WARN' 'The internal fixed route is configured but no complete staged/registered package is present'}
   else{Add-GuSetupResult 'RouteSetup' 'WARN' 'The internal fixed route is not ready; see the internal checks above'}
  } elseif($needUsb -and !$script:UsbFixedReady){
   if(!$script:UsbSelected){Add-GuSetupResult 'RouteSetup' 'WARN' 'The fixed USB route requires a removable FAT32 USB data volume'}
   else{Add-GuSetupResult 'RouteSetup' 'WARN' 'The fixed USB route package is not fully staged on the selected stick'}
  }
 }
} elseif($script:RouteState -eq 'LOCAL'){
 $localReady=($script:LocalProfileValid -and $script:LocalEvidenceValid -and $script:UsbCaptureCount -ge 2 -and $script:LocalPackageStaged)
 if(!$localReady){
  Add-GuSetupResult 'RouteSetup' 'WARN' 'The LOCAL workflow is not complete yet: two captures, profile generation, 22 host tests and a staged USB package are required'
 }
}

$passCount=@($script:Checks | Where-Object {$_.Status -eq 'PASS'}).Count
$warnCount=@($script:Checks | Where-Object {$_.Status -eq 'WARN'}).Count
$failCount=@($script:Checks | Where-Object {$_.Status -eq 'FAIL'}).Count
$infoCount=@($script:Checks | Where-Object {$_.Status -eq 'INFO'}).Count
if($failCount -gt 0){$overall='BLOCKED';$exitCode=1}
elseif($script:RouteState -eq 'READ_ONLY'){$overall='READ_ONLY';$exitCode=3}
elseif($warnCount -gt 0){$overall='ATTENTION';$exitCode=2}
else{$overall='READY';$exitCode=0}

Write-Output 'Windows GPU UNLOCK setup check (read-only)'
Write-Output ('ROUTE='+$script:RouteState)
if($script:RouteProfile){Write-Output ('PROFILE='+$script:RouteProfile)}
if($script:RouteInstall){Write-Output ('INSTALL='+$script:RouteInstall)}
Write-Output ''
foreach($check in $script:Checks){Write-Output ('['+$check.Status+'] '+$check.Name+': '+$check.Detail)}
Write-Output ''
Write-Output ("SUMMARY=PASS:$passCount WARN:$warnCount FAIL:$failCount INFO:$infoCount")
Write-Output ('OVERALL='+$overall)
Write-Output 'No files, boot settings, firmware or GPU state were changed.'
Write-Output 'A successful setup check does not prove hardware unlock success; use the documented supervised boot.'
exit $exitCode
