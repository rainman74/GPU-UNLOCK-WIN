# GPL-2.0-only. Read-only machine-route classifier; makes no system changes.
#
# Exit codes:
#   0 = LOCAL candidate (GPU ID is in proven.json; exact tuple is checked later)
#   2 = fixed-profile candidate (use the matching fixed-profile route)
#   3 = read-only only (no fixed profile and GPU ID not admitted to LOCAL)
#   1 = incomplete/ambiguous identity (no route decision)
#
# The reviewed board/BIOS/GPU/subsystem table below mirrors
# internal-boot/unlock/build.ps1 and docs/COMPATIBILITY.md. Promoted fixed
# profiles are loaded from internal-boot/unlock/promoted-profiles.json. A
# fixed match is an identity match; the fixed-profile package and runtime
# still perform their exact PROM/firmware/topology gates.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$provenPath=Join-Path $repo 'research\profile\proven.json'
. (Join-Path $repo 'internal-boot\unlock\promoted-profiles.ps1')

$fixedProfiles=@(
 @{Profile='b650m-3090fe';Board='TUF GAMING B650M-PLUS WIFI';Bios='3057';Device='220410de';Subsystem='145410de';Install='both'}
 @{Profile='b660m-3070ti';Board='TUF GAMING B660M-E D4';Bios='4003';Device='248210de';Subsystem='50521462';Install='both'}
 @{Profile='b660m-3090ti';Board='TUF GAMING B660M-E D4';Bios='4003';Device='220310de';Subsystem='13017377';Install='internal'}
 @{Profile='b760m-3080lhr';Board='MS-Terminator B760M D4';Bios='H7.8G';Device='221610de';Subsystem='20007377';Install='internal'}
 @{Profile='z590-ud-ac-3080lhr';Board='Z590 UD AC';Bios='F11b';Device='221610de';Subsystem='403f1458';Install='internal'}
 @{Profile='x870-3090ti';Board='X870 AORUS ELITE WIFI7';Bios='F13d';Device='220310de';Subsystem='88701043';Install='usb'}
 @{Profile='b660plus-3060';Board='PRIME B660-PLUS D4';Bios='3010';Device='248710de';Subsystem='153010de';Install='usb'}
 @{Profile='h610m-3060';Board='H610M H';Bios='FC';Device='250410de';Subsystem='40961458';Install='usb'}
)

function Stop-Incomplete([string]$Reason) {
 Write-Output 'ROUTE=INCOMPLETE'
 Write-Output ('REASON='+$Reason)
 exit 1
}

try { $promotedProfiles=Get-GuPromotedProfileIndex -Repo $repo }
catch { Stop-Incomplete ('promoted profile store invalid: '+$_.Exception.Message) }
foreach($entry in $promotedProfiles.Values){
 $fixedProfiles+=@{Profile=$entry.Id;Board=$entry.Board;Bios=$entry.Bios;Device=$entry.TargetPci;Subsystem=$entry.Subsystem;Install='internal'}
}

try {
 $boards=@(Get-CimInstance Win32_BaseBoard -ErrorAction Stop)
 $bioses=@(Get-CimInstance Win32_BIOS -ErrorAction Stop)
 $gpus=@(Get-CimInstance Win32_VideoController -ErrorAction Stop | Where-Object { $_.PNPDeviceID -match '^PCI\\VEN_10DE&DEV_' })
} catch { Stop-Incomplete ('required hardware identity could not be read: '+$_.Exception.Message) }
if($boards.Count -ne 1 -or !$boards[0].Product){Stop-Incomplete 'expected exactly one readable baseboard identity'}
if($bioses.Count -ne 1 -or !$bioses[0].SMBIOSBIOSVersion){Stop-Incomplete 'expected exactly one readable BIOS identity'}
if($gpus.Count -ne 1){Stop-Incomplete ('expected exactly one NVIDIA display controller, found '+$gpus.Count)}

$boardName=([string]$boards[0].Product).Trim()
$biosName=([string]$bioses[0].SMBIOSBIOSVersion).Trim()
$pnp=[string]$gpus[0].PNPDeviceID
if($pnp -notmatch '^PCI\\VEN_10DE&DEV_([0-9A-Fa-f]{4})&SUBSYS_([0-9A-Fa-f]{8})(?:&|$)'){
 Stop-Incomplete 'GPU device/subsystem identity is not parseable'
}
$device=($matches[1].ToLowerInvariant()+'10de')
$subsystem=$matches[2].ToLowerInvariant()

$hits=@($fixedProfiles | Where-Object {
 $_.Board -ieq $boardName -and $_.Bios -ieq $biosName -and $_.Device -ieq $device -and $_.Subsystem -ieq $subsystem
})
if($hits.Count -gt 1){Stop-Incomplete 'multiple fixed profiles match this identity'}
if($hits.Count -eq 1) {
 Write-Output 'ROUTE=FIXED'
 Write-Output ('PROFILE='+$hits[0].Profile)
 Write-Output ('BOARD='+$boardName)
 Write-Output ('BIOS='+$biosName)
 Write-Output ('GPU=10de:'+$device.Substring(0,4))
 Write-Output ('SUBSYSTEM='+$subsystem)
 Write-Output ('INSTALL='+$hits[0].Install)
 Write-Output 'NEXT=Use the matching fixed-profile build/install route. No new LOCAL capture/measurement is required; fixed-profile runtime gates still apply.'
 exit 2
}

if(!(Test-Path -LiteralPath $provenPath)){Stop-Incomplete 'research/profile/proven.json is missing'}
try { $admitted=@((Get-Content -LiteralPath $provenPath -Raw | ConvertFrom-Json).probe_device_ids | ForEach-Object { ([string]$_).ToLowerInvariant() }) }
catch { Stop-Incomplete 'research/profile/proven.json is invalid' }

if($admitted -contains $device) {
 Write-Output 'ROUTE=LOCAL'
 Write-Output ('BOARD='+$boardName)
 Write-Output ('BIOS='+$biosName)
 Write-Output ('GPU=10de:'+$device.Substring(0,4))
 Write-Output ('SUBSYSTEM='+$subsystem)
 Write-Output 'NEXT=Continue with the LOCAL USB workflow: two full-shutdown read-only captures, profile generation, 22 host checks, then supervised unlock/measurement.'
 exit 0
}

Write-Output 'ROUTE=READ_ONLY'
Write-Output ('BOARD='+$boardName)
Write-Output ('BIOS='+$biosName)
Write-Output ('GPU=10de:'+$device.Substring(0,4))
Write-Output ('SUBSYSTEM='+$subsystem)
Write-Output 'NEXT=No fixed profile and no LOCAL admission for this GPU ID. Use read-only capture only; do not stage an unlock.'
exit 3
