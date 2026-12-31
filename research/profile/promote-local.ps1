# GPL-2.0-only. Promote a validated LOCAL USB profile to a named fixed profile.
#
# This writes source artifacts only. It does not build an EFI, touch a disk,
# change firmware settings, run host tests, or access the GPU. It requires:
#   - a current LOCAL profile and passing evidence from all 22 host jobs,
#   - the read-only route-check to classify this machine as LOCAL,
#   - the LOCAL capture SMBIOS identity to match this Windows machine,
#   - an explicit operator confirmation of the supervised LOCAL USB validation.
#
# The new fixed profile retains the exact tested LOCAL runtime/compile path and
# the validated LOCAL macro set. It is registered for the existing internal
# fixed-profile build/install/automatic route. Its first fixed build remains
# HardwareTested=false until that separately built package is validated.
[CmdletBinding()]
param(
 [switch]$ConfirmLocalUsbValidated,
 [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Operator,
 [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$ValidationStatement
)
$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
. (Join-Path $repo 'internal-boot/unlock/local-profile.ps1')
. (Join-Path $repo 'internal-boot/unlock/promoted-profiles.ps1')

function Get-PromotedRouteMap([string[]]$Lines) {
 $map=@{}
 foreach($line in $Lines){
  if($line -cmatch '^([A-Z_]+)=(.*)$'){
   $key=$Matches[1]
   $map[$key]=$Matches[2]
  }
 }
 return $map
}

function ConvertFrom-PromotedProbeString([string]$Value) {
 return [regex]::Replace($Value,'\\(["\\])','$1')
}

function Get-PromotedCapturedSmbios([string]$Path) {
 if(!(Test-Path -LiteralPath $Path -PathType Leaf)){throw 'The validated LOCAL capture console/DIAG.TXT is missing'}
 $text=[IO.File]::ReadAllText($Path)
 if($text -cmatch '(?m)^smbios status=malformed$'){throw 'The LOCAL capture reports malformed SMBIOS'}
 $biosMatches=[regex]::Matches($text,'(?m)^smbios-bios version="((?:[^"\\]|\\.)*)"$')
 $boardMatches=[regex]::Matches($text,'(?m)^smbios-board product="((?:[^"\\]|\\.)*)"$')
 if($biosMatches.Count -eq 0 -or $boardMatches.Count -eq 0){
  throw 'The validated LOCAL capture has no SMBIOS board/BIOS identity; recapture with the current read-only probe and rerun its tests'
 }
 $bioss=[Collections.Generic.List[string]]::new()
 foreach($match in $biosMatches){
  $value=(ConvertFrom-PromotedProbeString $match.Groups[1].Value).Trim()
  if($value -and !$bioss.Contains($value)){$bioss.Add($value)}
 }
 $products=[Collections.Generic.List[string]]::new()
 foreach($match in $boardMatches){
  $value=(ConvertFrom-PromotedProbeString $match.Groups[1].Value).Trim()
  if($value -and !$products.Contains($value)){$products.Add($value)}
 }
 if($bioss.Count -ne 1){throw 'The LOCAL capture must contain exactly one SMBIOS BIOS version'}
 if($products.Count -eq 0){throw 'The LOCAL capture contains no SMBIOS board product'}
 $sortedProducts=@($products | Sort-Object)
 return [pscustomobject]@{Bios=$bioss[0];BoardProducts=$sortedProducts}
}

function Write-PromotedUtf8File([string]$Path,[string]$Text) {
 $parent=[IO.Path]::GetDirectoryName($Path)
 if($parent){[void][IO.Directory]::CreateDirectory($parent)}
 [IO.File]::WriteAllText($Path,$Text,[Text.UTF8Encoding]::new($false))
}

function ConvertTo-PromotedJsonText($Value,[int]$Depth) {
 $json=$Value | ConvertTo-Json -Depth $Depth
 return (($json -replace "`r`n","`n").TrimEnd()+"`n")
}

if(!$ConfirmLocalUsbValidated){
 throw 'Refusing to promote without -ConfirmLocalUsbValidated. Confirm the supervised LOCAL USB unlock, Windows/display return and inspected logs.'
}
[void](Assert-GuPromotedText $Operator 128 'Promotion operator')
[void](Assert-GuPromotedText $ValidationStatement 2048 'Promotion validation statement' -Multiline)

# The route check must happen before any write. It also gives a clear answer on
# an already-fixed machine such as the validated Z590 profile.
$routeScript=Join-Path $repo 'tools/route-check.ps1'
if(!(Test-Path -LiteralPath $routeScript -PathType Leaf)){throw 'The read-only route-check is missing'}
$routeLines=@(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $routeScript 2>&1 | ForEach-Object {[string]$_})
$routeCode=$LASTEXITCODE
$route=Get-PromotedRouteMap $routeLines
if($routeCode -eq 2){
 $existing=if($route.ContainsKey('PROFILE')){$route['PROFILE']}else{'unknown'}
 throw ('This machine is already routed as FIXED ('+$existing+'); it needs no LOCAL promotion. Use its fixed-profile build/install route.')
}
if($routeCode -ne 0){
 $reason=if($route.ContainsKey('REASON')){$route['REASON']}else{($routeLines -join '; ')}
 throw ('Promotion requires a LOCAL route; route-check returned '+$routeCode+' ('+$reason+')')
}
if(!$route.ContainsKey('ROUTE') -or $route['ROUTE'] -cne 'LOCAL'){throw 'Promotion requires ROUTE=LOCAL'}
foreach($name in @('BOARD','BIOS','GPU','SUBSYSTEM')){
 if(!$route.ContainsKey($name) -or !$route[$name].Trim()){throw ('Route-check did not provide '+$name)}
}

$local=Get-LocalProfile $repo
$hostEvidence=Assert-LocalProfileEvidence $repo
$report=Get-LocalProfileReport $repo $local
$localDir=Join-Path $repo 'research/profile/local'
$sourceHeaderPath=Join-Path $repo 'internal-boot/unlock/profile-local.h'
$reportPath=Join-Path $localDir 'profile.json'
$hostPath=Join-Path $localDir 'test-results.json'
$reportSha=Get-GuSha256 $reportPath
$hostSha=Get-GuSha256 $hostPath
if($report.HeaderSha256 -ne $local.HeaderSha256){throw 'The LOCAL profile report is for another header'}
if($reportSha -cne $hostEvidence.ProfileReportSha256){throw 'The LOCAL profile report changed after its host tests'}
$sourceHeaderText=[IO.File]::ReadAllText($sourceHeaderPath)
$sourceDefines=Get-GuPromotedDefines $sourceHeaderText

$board=$route['BOARD'].Trim()
$bios=$route['BIOS'].Trim()
$expectedGpu='10de:'+$local.TargetPci.Substring(0,4)
if($route['GPU'] -ine $expectedGpu -or $route['SUBSYSTEM'] -ine $local.Subsystem){
 throw 'The current machine GPU identity does not match the validated LOCAL profile'
}
$capturedSmbios=Get-PromotedCapturedSmbios (Join-Path $localDir 'fixtures/console/DIAG.TXT')
$boardMatched=$false
foreach($product in $capturedSmbios.BoardProducts){
 if($product -ieq $board){$boardMatched=$true;break}
}
if(!$boardMatched){throw 'The current Windows baseboard is not in the validated LOCAL capture SMBIOS'}
if($capturedSmbios.Bios -ine $bios){throw 'The current Windows BIOS version disagrees with the validated LOCAL capture SMBIOS'}

$devicePart=$local.TargetPci.Substring(0,4)
$canonical=@('promote-local-v1',$local.Name,$board.ToLowerInvariant(),$bios.ToLowerInvariant(),
 $local.TargetPci,$local.Subsystem,$local.Chip,$local.Prom,$local.Memory) -join "`n"
$shortHash=(Get-GuPromotedBytesSha256 ([Text.Encoding]::UTF8.GetBytes($canonical+"`n"))).Substring(0,8)
$id='promoted-'+$devicePart+'-'+$local.Subsystem+'-'+$shortHash
$name=$id.ToUpperInvariant()
$selector='GU_PROMOTED_PROFILE_'+$shortHash.ToUpperInvariant()
$headerRel='promoted-profiles/'+$id+'.h'
$evidenceRel='promoted-profiles/'+$id+'.json'
$unlock=Join-Path $repo 'internal-boot/unlock'
$registryPath=Join-Path $unlock 'promoted-profiles.json'
$selectorPath=Join-Path $unlock 'promoted-profile.h'
$headerPath=Join-Path $unlock $headerRel
$evidencePath=Join-Path $unlock $evidenceRel
if(!(Test-Path -LiteralPath $registryPath -PathType Leaf) -or !(Test-Path -LiteralPath $selectorPath -PathType Leaf)){
 throw 'The promoted-profile registry or selector header is missing'
}
if((Test-Path -LiteralPath $headerPath) -or (Test-Path -LiteralPath $evidencePath)){
 throw 'A promoted profile with this id or identity already exists'
}
$index=Get-GuPromotedProfileIndex -Repo $repo
foreach($existingEntry in $index.Values){
 if($existingEntry.Id -ieq $id -or $existingEntry.Name -ieq $name -or $existingEntry.Selector -ieq $selector){
  throw 'Promoted profile id, name or selector collides with an existing entry'
 }
 if($existingEntry.Board -ieq $board -and $existingEntry.Bios -ieq $bios -and
    $existingEntry.TargetPci -ieq $local.TargetPci -and $existingEntry.Subsystem -ieq $local.Subsystem){
  throw 'This machine identity is already registered as a promoted fixed profile'
 }
}

$now=[DateTime]::UtcNow.ToString('o')
$jobCount=@($hostEvidence.Results.PSObject.Properties).Count
if($jobCount -ne 22){throw 'The LOCAL host evidence does not contain exactly 22 host jobs'}
$hostSnapshot=[ordered]@{
 Format=$hostEvidence.Format;AllPassed=$hostEvidence.AllPassed;HardwareAccess=$hostEvidence.HardwareAccess;
 ProfileName=$hostEvidence.ProfileName;HeaderSha256=$hostEvidence.HeaderSha256;PromSha256=$hostEvidence.PromSha256;
 ProfileReportSha256=$hostEvidence.ProfileReportSha256;Fixtures=$hostEvidence.Fixtures;
 TreeSha256=$hostEvidence.TreeSha256;TestedUtc=$hostEvidence.TestedUtc;Results=$hostEvidence.Results
}
$physical=[ordered]@{
 Format=1;Confirmed=$true;ConfirmedUtc=$now;Operator=$Operator;Statement=$ValidationStatement;
 LocalUsbBootValidated=$true;WindowsReturned=$true;DisplayRecovered=$true;
 SourceProfile=$local.Name;SourceHeaderSha256=$local.HeaderSha256;
 SourceTreeSha256=$hostEvidence.TreeSha256;SourceHostEvidenceSha256=$hostSha
}
$headerLines=@(
 ('/* GPL-2.0-only. Promoted fixed profile '+$name+' ('+$id+').')
 (' * Derived without macro changes from validated LOCAL profile '+$local.Name+'.')
 (' * Source LOCAL header SHA-256: '+$local.HeaderSha256)
 (' * Source tree SHA-256: '+$hostEvidence.TreeSha256)
 (' * Source host evidence SHA-256: '+$hostSha)
 ' * The 22 host results and the confirmed physical LOCAL USB validation are'
 (' * recorded in internal-boot/unlock/'+$evidenceRel+'.')
 ' * This profile compiles through the tested LOCAL runtime path; the fixed'
 ' * identity and route come from internal-boot/unlock/promoted-profiles.json.'
 ' * Do not edit by hand; regenerate through research/profile/promote-local.ps1.'
 ' */'
 '#pragma once'
 ''
) + $sourceDefines.Lines
$headerText=($headerLines -join "`n")+"`n"
$headerSha=Get-GuPromotedBytesSha256 ([Text.Encoding]::UTF8.GetBytes($headerText))
$promotion=[ordered]@{
 Format=1;Id=$id;Name=$name;Selector=$selector;Header=$headerRel;HeaderSha256=$headerSha;
 MacroDigest=$sourceDefines.Digest;SourceProfile=$local.Name;SourceHeaderSha256=$local.HeaderSha256;
 SourceMacroDigest=$sourceDefines.Digest;SourceTreeSha256=$hostEvidence.TreeSha256;
 SourceProfileReportSha256=$reportSha;SourceHostEvidenceSha256=$hostSha;
 ProfileReport=$report;HostTestResults=$hostSnapshot;PhysicalValidation=$physical;
 Board=$board;Bios=$bios;SmbiosBoardProducts=@($capturedSmbios.BoardProducts);
 SmbiosBiosVersion=$capturedSmbios.Bios;TargetPci=$local.TargetPci;Subsystem=$local.Subsystem;
 Chip=$local.Chip;Prom=$local.Prom;Memory=$local.Memory;HostJobCount=22;PromotedUtc=$now
}
$evidenceText=ConvertTo-PromotedJsonText $promotion 12
$evidenceSha=Get-GuPromotedBytesSha256 ([Text.Encoding]::UTF8.GetBytes($evidenceText))
$newEntry=[pscustomobject][ordered]@{
 Id=$id;Name=$name;Selector=$selector;Header=$headerRel;HeaderSha256=$headerSha;
 Evidence=$evidenceRel;EvidenceSha256=$evidenceSha;Board=$board;Bios=$bios;
 TargetPci=$local.TargetPci;Subsystem=$local.Subsystem;Chip=$local.Chip;Prom=$local.Prom;
 Memory=$local.Memory;SourceProfile=$local.Name;SourceHeaderSha256=$local.HeaderSha256;
 SourceTreeSha256=$hostEvidence.TreeSha256;HostTestsPassed=$true;LocalPhysicalValidation=$true;
 HardwareTested=$false;HeadlessOnly=$true;UsbOnly=$false;PromotedUtc=$now
}

$tempRoot=Join-Path ([IO.Path]::GetTempPath()) ('gpu-unlock-promote-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($tempRoot)
try {
 $tempHeader=Join-Path $tempRoot 'profile.h'
 $tempEvidence=Join-Path $tempRoot 'evidence.json'
 Write-PromotedUtf8File $tempHeader $headerText
 Write-PromotedUtf8File $tempEvidence $evidenceText
 $headerIdentity=Get-GuPromotedHeaderIdentity $tempHeader
 if($headerIdentity.MacroDigest -cne $sourceDefines.Digest){throw 'Generated header macros differ from the validated LOCAL header'}
 if($headerIdentity.Name -cne $newEntry.SourceProfile -or $headerIdentity.TargetPci -cne $newEntry.TargetPci -or
    $headerIdentity.Subsystem -cne $newEntry.Subsystem -or $headerIdentity.Chip -cne $newEntry.Chip -or
    $headerIdentity.Prom -cne $newEntry.Prom -or $headerIdentity.Memory -cne $newEntry.Memory){
  throw 'Generated promoted header disagrees with the LOCAL identity'
 }
 [void](Assert-GuPromotedEvidenceFile $newEntry $headerIdentity $tempEvidence)
} finally {
 Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}

$registryOriginal=[IO.File]::ReadAllBytes($registryPath)
$selectorOriginal=[IO.File]::ReadAllBytes($selectorPath)
$registryRaw=Get-Content -LiteralPath $registryPath -Raw -Encoding UTF8 | ConvertFrom-Json
$allEntries=@($registryRaw.Profiles)
$allEntries+=$newEntry
$allEntries=@($allEntries | Sort-Object Id)
$registryText=ConvertTo-PromotedJsonText ([ordered]@{Format=1;Profiles=@($allEntries)}) 6
$selectorText=Get-GuPromotedSelectorHeaderText $allEntries

$headerCreated=$false
$evidenceCreated=$false
try {
 [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($headerPath))
 Write-PromotedUtf8File $headerPath $headerText
 $headerCreated=$true
 Write-PromotedUtf8File $evidencePath $evidenceText
 $evidenceCreated=$true
 Write-PromotedUtf8File $selectorPath $selectorText
 Write-PromotedUtf8File $registryPath $registryText
 $finalIndex=Get-GuPromotedProfileIndex -Repo $repo
 $finalEntry=$null
 foreach($candidate in $finalIndex.Values){
  if($candidate.Id -ieq $id){$finalEntry=$candidate;break}
 }
 if(!$finalEntry -or $finalEntry.HeaderSha256 -cne $headerSha -or $finalEntry.EvidenceSha256 -cne $evidenceSha){
  throw 'Promoted profile failed post-write validation'
 }
 $finalRouteLines=@(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $routeScript 2>&1 | ForEach-Object {[string]$_})
 $finalRouteCode=$LASTEXITCODE
 $finalRoute=Get-PromotedRouteMap $finalRouteLines
 if($finalRouteCode -ne 2 -or !$finalRoute.ContainsKey('PROFILE') -or $finalRoute['PROFILE'] -cne $id){
  throw ('Post-write route check did not select the new fixed profile (exit '+$finalRouteCode+')')
 }
} catch {
 $failure=$_
 try {
  if($headerCreated -and (Test-Path -LiteralPath $headerPath -PathType Leaf)){Remove-Item -LiteralPath $headerPath -Force}
  if($evidenceCreated -and (Test-Path -LiteralPath $evidencePath -PathType Leaf)){Remove-Item -LiteralPath $evidencePath -Force}
  [IO.File]::WriteAllBytes($selectorPath,$selectorOriginal)
  [IO.File]::WriteAllBytes($registryPath,$registryOriginal)
 } catch {
  throw ('Promotion failed and rollback also failed: '+$_.Exception.Message+' (original: '+$failure.Exception.Message+')')
 }
 throw $failure
}

Write-Output ('PROMOTED_PROFILE='+$id)
Write-Output ('PROFILE_NAME='+$name)
Write-Output ('BOARD='+$board)
Write-Output ('BIOS='+$bios)
Write-Output ('GPU=10de:'+$devicePart)
Write-Output ('SUBSYSTEM='+$local.Subsystem)
Write-Output ('HEADER=internal-boot/unlock/'+$headerRel)
Write-Output ('EVIDENCE=internal-boot/unlock/'+$evidenceRel)
Write-Output ('ROUTE=FIXED')
Write-Output ('NEXT=Build and install the internal fixed profile with research/headless/build-unlock.ps1 -HardwareProfile '+$id+'. The first fixed build is HardwareTested=false until that package is validated.')
Write-Output 'The LOCAL host evidence is now source-stale by design; the promotion evidence snapshot preserves its exact result.'
