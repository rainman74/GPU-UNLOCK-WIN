# GPL-2.0-only. Read-only validation for promoted fixed profiles.
#
# A promoted profile is a named fixed profile whose source is a validated
# LOCAL profile. It keeps the exact tested LOCAL runtime/compile path and the
# validated LOCAL macro set. The generated per-profile header is selected
# through internal-boot/unlock/promoted-profile.h, never from a user-supplied
# path at build time.
#
# The registry, selected headers and evidence snapshots are read and
# re-validated on every use. Missing registry means "no promoted profiles";
# a present but malformed registry is always an error.

function Get-GuPromotedSha256([string]$Path) {
 return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-GuPromotedBytesSha256([byte[]]$Bytes) {
 $sha=[Security.Cryptography.SHA256]::Create()
 try { return (($sha.ComputeHash($Bytes) | ForEach-Object {$_.ToString('x2')}) -join '') }
 finally { $sha.Dispose() }
}

function Get-GuPromotedPropertyNames($Value) {
 if($null -eq $Value){throw 'Promoted profile data is null'}
 return @($Value.PSObject.Properties | ForEach-Object {$_.Name})
}

function Assert-GuPromotedKeys($Value,[string[]]$Expected,[string]$Label) {
 if($null -eq $Value){throw ($Label+' is missing')}
 $actual=@(Get-GuPromotedPropertyNames $Value)
 if($actual.Count -ne $Expected.Count){throw ($Label+' has an incomplete or extra key set')}
 foreach($name in $Expected){
  if($actual -cnotcontains $name){throw ($Label+' missing exact key: '+$name)}
 }
}

function Get-GuPromotedRequired($Value,[string]$Name,[string]$Label) {
 if($null -eq $Value){throw ($Label+' is missing')}
 $property=$Value.PSObject.Properties[$Name]
 if(!$property){throw ($Label+' missing '+$Name)}
 return $property.Value
}

function Test-GuPromotedInteger($Value,[int]$Expected) {
 return ($Value -is [int] -or $Value -is [long]) -and $Value -eq $Expected
}

function Test-GuPromotedLowerHex($Value,[int]$Length) {
 return $Value -is [string] -and $Value.Length -eq $Length -and $Value -cmatch '^[0-9a-f]+$'
}

function Assert-GuPromotedText($Value,[int]$Maximum,[string]$Label,[switch]$Multiline) {
 if($Value -isnot [string] -or $Value.Length -eq 0 -or $Value.Length -gt $Maximum -or !$Value.Trim()){
  throw ($Label+' must be a nonempty bounded string')
 }
 $control=if($Multiline){'[\x00-\x08\x0b\x0c\x0e-\x1f]'}else{'[\x00-\x1f]'}
 if($Value -cmatch $control){throw ($Label+' contains a forbidden control character')}
 return $Value
}

function Assert-GuPromotedDate($Value,[string]$Label) {
 if($Value -isnot [string] -or !$Value){throw ($Label+' must be a timestamp string')}
 try { return [DateTimeOffset]::Parse($Value,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::RoundtripKind) }
 catch { throw ($Label+' is not a valid timestamp') }
}

# Extract the ordered #define statements (including multi-line values) and
# reject any other preprocessor construct. A promoted header is generated from
# exactly these statements; comments and #pragma once do not affect the digest.
function Get-GuPromotedDefines([string]$Text) {
 $lines=@($Text -split "\r?\n")
 $out=[Collections.Generic.List[string]]::new()
 $inComment=$false
 for($i=0;$i -lt $lines.Count;$i++){
  $line=$lines[$i]
  if($inComment){
   if($line -cmatch '\*/'){$inComment=$false}
   continue
  }
  $trim=$line.Trim()
  if(!$trim){continue}
  if($trim.StartsWith('/*')){
   if($trim -cnotmatch '^/\*.*\*/$'){$inComment=$true}
   continue
  }
  if($trim -cmatch '^#\s*pragma\s+once$'){continue}
  if($trim -cnotmatch '^#\s*define\s+'){throw 'Promoted profile header contains a non-define preprocessor line'}
  $out.Add($line)
  while($line -cmatch '\\\s*$'){
   $i++
   if($i -ge $lines.Count){throw 'Promoted profile header has an unterminated define'}
   $line=$lines[$i]
   $out.Add($line)
  }
 }
 if($inComment){throw 'Promoted profile header has an unterminated comment'}
 if($out.Count -eq 0){throw 'Promoted profile header defines no profile macros'}
 $digest=Get-GuPromotedBytesSha256 ([Text.Encoding]::UTF8.GetBytes(($out -join "`n")+"`n"))
 return [pscustomobject]@{Lines=$out.ToArray();Digest=$digest}
}

function Get-GuPromotedHeaderIdentity([string]$Path) {
 if(!(Test-Path -LiteralPath $Path -PathType Leaf)){throw 'Promoted profile header is missing'}
 $item=Get-Item -LiteralPath $Path -Force
 if(($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Promoted profile header is an indirect file'}
 $text=[IO.File]::ReadAllText($item.FullName)
 if($text -cnotmatch '(?m)^#define GU_LOCAL_PROFILE_GENERATOR [0-9]+$'){
  throw 'Promoted profile header does not retain the generated LOCAL marker'
 }
 function Value([string]$Name,[string]$Pattern) {
  $match=[regex]::Match($text,"(?m)^#define $Name $Pattern$")
  if(!$match.Success){throw ('Promoted profile header has no valid '+$Name)}
  return $match.Groups[1].Value
 }
 $edidRows=@([regex]::Matches($text,'(?m)^[ \t]*#[ \t]*define[ \t]+GU_NO_EDID_DRIVER\b[^\r\n]*'))
 if($edidRows.Count -ne 1 -or $edidRows[0].Value -cnotmatch '^#define GU_NO_EDID_DRIVER [01]$' -or
    $text -cmatch '(?m)^[ \t]*#[ \t]*undef[ \t]+GU_NO_EDID_DRIVER\b'){
  throw 'Promoted profile requires one exact GU_NO_EDID_DRIVER 0/1'
 }
 $noEdidDriver=$edidRows[0].Value.EndsWith(' 1')
 $segmentRows=@([regex]::Matches($text,'(?m)^[ \t]*#[ \t]*define[ \t]+GU_TARGET_SEGMENT\b[^\r\n]*'))
 $legacySegment=($segmentRows.Count -eq 0)
 $segment=0
 if($text -cmatch '(?m)^[ \t]*#[ \t]*undef[ \t]+GU_TARGET_SEGMENT\b' -or
    (!$legacySegment -and ($segmentRows.Count -ne 1 -or $segmentRows[0].Value -cnotmatch '^#define GU_TARGET_SEGMENT 0x[0-9a-f]{1,4}U$'))){
  throw 'Promoted target segment must be one generated 16-bit hexadecimal value without overrides'
 }
 if(!$legacySegment){
  $segment=[Convert]::ToInt32(($segmentRows[0].Value -replace '^#define GU_TARGET_SEGMENT 0x','' -replace 'U$',''),16)
 }
 $aggregateRows=@([regex]::Matches($text,'(?m)^[ \t]*#[ \t]*define[ \t]+GU_LOCAL_CONSOLE_AGGREGATE\b[^\r\n]*'))
 $childRows=@([regex]::Matches($text,'(?m)^[ \t]*#[ \t]*define[ \t]+GU_LOCAL_CHILD_COUNT\b[^\r\n]*'))
 if($text -cmatch '(?m)^[ \t]*#[ \t]*undef[ \t]+GU_LOCAL_(CONSOLE_AGGREGATE|CHILD_COUNT)\b' -or
    $text -cmatch '(?m)^[ \t]*#[ \t]*(define|undef)[ \t]+GU_CONSOLE_(AGGREGATE|MULTI_CHILD|CHILD_COUNT)\b'){
  throw 'Promoted console topology must use generated LOCAL metadata without overrides'
 }
 $legacyTopology=($aggregateRows.Count -eq 0 -and $childRows.Count -eq 0)
 $consoleAggregate=$false
 $childCount=0
 if(!$legacyTopology){
  if($aggregateRows.Count -ne 1 -or $aggregateRows[0].Value -cnotmatch '^#define GU_LOCAL_CONSOLE_AGGREGATE [01]$' -or
     $childRows.Count -ne 1 -or $childRows[0].Value -cnotmatch '^#define GU_LOCAL_CHILD_COUNT [1-4]$'){
   throw 'Promoted topology requires one exact aggregate 0/1 and child count 1..4'
  }
  $consoleAggregate=$aggregateRows[0].Value.EndsWith(' 1')
  $childCount=[int]$childRows[0].Value.Substring($childRows[0].Value.Length-1)
 }
 if($consoleAggregate -and $noEdidDriver){throw 'Aggregate promoted profiles require an EDID driver'}
 if($childCount -gt 2 -and ($consoleAggregate -or !$noEdidDriver)){
  throw 'Three/four promoted children require non-aggregate firmware without an EDID driver'
 }
 $defines=Get-GuPromotedDefines $text
 return [pscustomobject]@{
  Name=(Value 'GU_PROFILE_NAME' '"(LOCAL-[0-9a-f]{8}-[0-9a-f]{8}-[0-9a-f]{8})"')
  TargetPci=(Value 'GU_BOARD_ID' '0x([0-9a-f]{8})U')
  Subsystem=(Value 'GU_BOARD_SUBSYSTEM' '0x([0-9a-f]{8})U')
  Chip=('0x'+(Value 'GU_CHIP_ID' '0x([0-9a-f]{8})U'))
  Prom=(Value 'GU_PROM_SHA256' '"([0-9a-f]{64})"')
  Memory=('0x'+(Value 'GU_DEVICE_MEMORY_SIZE' '0x([0-9a-f]+)U'))
  NoEdidDriver=$noEdidDriver
  Segment=$segment
  LegacySegment=$legacySegment
  ConsoleAggregate=$consoleAggregate
  ChildCount=$childCount
  LegacyTopology=$legacyTopology
  MacroDigest=$defines.Digest
 }
}

function Assert-GuPromotedFixtureSet($Value,[string]$Prom,[string]$Label) {
 if($null -eq $Value){throw ($Label+' is missing')}
 Assert-GuPromotedKeys $Value @('PROM.BIN','probe/REPORT.TXT','cold/REPORT.TXT','console/DIAG.TXT') $Label
 foreach($name in @('PROM.BIN','probe/REPORT.TXT','cold/REPORT.TXT','console/DIAG.TXT')){
  $hash=$Value.PSObject.Properties[$name].Value
  if(!(Test-GuPromotedLowerHex $hash 64)){throw ($Label+' has an invalid fixture hash: '+$name)}
 }
 if($Value.PSObject.Properties['PROM.BIN'].Value -cne $Prom){throw ($Label+' PROM does not match the profile PROM')}
}

function Get-GuPromotedSelectorHeaderText($Entries) {
 $sorted=@($Entries | Sort-Object Id)
 $lines=@(
  '/* GPL-2.0-only. Generated selector for promoted fixed profiles.'
  ' * Regenerate through research/profile/promote-local.ps1; do not edit by hand.'
  ' * Every promoted profile is included through the tested GU_PROFILE_LOCAL'
  ' * runtime path and preserves the validated LOCAL macro set exactly.'
  ' */'
  '#pragma once'
  '#if !defined(GU_PROFILE_LOCAL) || !defined(GU_PROMOTED_LOCAL_HEADER)'
  '#error Promoted profile selector requires the captured LOCAL runtime path'
  '#endif'
  ''
 )
 if($sorted.Count -eq 0){
  $lines+='#if (0) != 1'
  $lines+='#error No promoted fixed profile is registered'
  $lines+='#endif'
 } else {
  $terms=@($sorted | ForEach-Object {'defined('+$_.Selector+')'})
  $lines+=('#if ('+($terms -join ' + ')+') != 1')
  $lines+='#error Select exactly one promoted fixed profile'
  $lines+='#endif'
  foreach($entry in $sorted){
   $lines+=''
   $lines+=('#if defined('+$entry.Selector+')')
   $lines+=('#include "'+$entry.Header+'"')
   $lines+='#endif'
  }
 }
 return (($lines -join "`n")+"`n")
}

function Assert-GuPromotedProfileReport($Report,$Evidence,$Header) {
 if($Report -isnot [pscustomobject]){throw 'Promoted local profile report is missing'}
 if(!(Test-GuPromotedInteger (Get-GuPromotedRequired $Report 'Format' 'Local profile report') 1)){
  throw 'Promoted local profile report format is invalid'
 }
 if((Get-GuPromotedRequired $Report 'ProfileName' 'Local profile report') -cne $Evidence.SourceProfile){
  throw 'Promoted local profile report names another profile'
 }
 if((Get-GuPromotedRequired $Report 'HeaderSha256' 'Local profile report') -cne $Evidence.SourceHeaderSha256){
  throw 'Promoted local profile report names another source header'
 }
 if((Get-GuPromotedRequired $Report 'PromSha256' 'Local profile report') -cne $Evidence.Prom){
  throw 'Promoted local profile report names another PROM'
 }
 $tested=Get-GuPromotedRequired $Report 'HardwareTested' 'Local profile report'
 if($tested -isnot [bool] -or $tested){throw 'Promoted local profile report must remain hardware-untested'}
 Assert-GuPromotedFixtureSet (Get-GuPromotedRequired $Report 'Fixtures' 'Local profile report') $Evidence.Prom 'Local profile fixtures'
 $replay=Get-GuPromotedRequired $Report 'Replay' 'Local profile report'
 if($replay -isnot [pscustomobject]){throw 'Promoted local replay metadata is missing'}
 if((Get-GuPromotedRequired $replay 'RtxId' 'Local replay') -cne $Evidence.TargetPci){
  throw 'Promoted local replay names another GPU'
 }
 $noEdid=Get-GuPromotedRequired $replay 'NoEdidDriver' 'Local replay'
 if($noEdid -isnot [bool] -or $noEdid -ne $Header.NoEdidDriver){
  throw 'Promoted local replay EDID state disagrees with the header'
 }
 if(!$Header.LegacyTopology){
  $aggregate=Get-GuPromotedRequired $replay 'Aggregate' 'Local replay'
  $children=Get-GuPromotedRequired $replay 'ChildCount' 'Local replay'
  if($aggregate -isnot [bool] -or $aggregate -ne $Header.ConsoleAggregate -or
     !($children -is [int] -or $children -is [long]) -or [int]$children -ne $Header.ChildCount){
   throw 'Promoted local replay topology disagrees with the header'
  }
 }
 if(!$Header.LegacySegment){
  $segment=Get-GuPromotedRequired $replay 'Segment' 'Local replay'
  if(!($segment -is [int] -or $segment -is [long]) -or [int]$segment -ne $Header.Segment){
   throw 'Promoted local replay segment disagrees with the header'
  }
 }
 $captures=Get-GuPromotedRequired $Report 'Captures' 'Local profile report'
 if($captures -isnot [System.Array] -or @($captures).Count -lt 2){
  throw 'Promoted local profile report requires at least two complete captures'
 }
 foreach($capture in @($captures)){
  if($capture -isnot [pscustomobject]){throw 'Promoted capture record is invalid'}
  $captureName=Get-GuPromotedRequired $capture 'name' 'Capture record'
  $captureHash=Get-GuPromotedRequired $capture 'sha256' 'Capture record'
  if($captureName -isnot [string] -or $captureName -cnotmatch '^DIAG[0-9]{2}\.TXT$' -or
     !(Test-GuPromotedLowerHex $captureHash 64)){
   throw 'Promoted capture record is invalid'
  }
 }
}

function Assert-GuPromotedHostTestResults($HostTest,$Evidence) {
 if($HostTest -isnot [pscustomobject]){throw 'Promoted host-test snapshot is missing'}
 Assert-GuPromotedKeys $HostTest @('Format','AllPassed','HardwareAccess','ProfileName','HeaderSha256','PromSha256','ProfileReportSha256','Fixtures','TreeSha256','TestedUtc','Results') 'Promoted host-test snapshot'
 if(!(Test-GuPromotedInteger $HostTest.Format 2)){throw 'Promoted host-test format is invalid'}
 if($HostTest.AllPassed -isnot [bool] -or !$HostTest.AllPassed){throw 'Promoted host tests did not all pass'}
 if($HostTest.HardwareAccess -isnot [bool] -or $HostTest.HardwareAccess){throw 'Promoted host tests touched hardware'}
 if($HostTest.ProfileName -cne $Evidence.SourceProfile){throw 'Promoted host tests name another profile'}
 if($HostTest.HeaderSha256 -cne $Evidence.SourceHeaderSha256){throw 'Promoted host tests name another header'}
 if($HostTest.PromSha256 -cne $Evidence.Prom){throw 'Promoted host tests name another PROM'}
 if($HostTest.ProfileReportSha256 -cne $Evidence.SourceProfileReportSha256){throw 'Promoted host tests name another report'}
 if($HostTest.TreeSha256 -cne $Evidence.SourceTreeSha256){throw 'Promoted host tests name another source tree'}
 Assert-GuPromotedFixtureSet $HostTest.Fixtures $Evidence.Prom 'Promoted host-test fixtures'
 foreach($name in @('PROM.BIN','probe/REPORT.TXT','cold/REPORT.TXT','console/DIAG.TXT')){
  if($HostTest.Fixtures.PSObject.Properties[$name].Value -cne $Evidence.ProfileReport.Fixtures.PSObject.Properties[$name].Value){
   throw 'Promoted host-test fixture hashes disagree with the local profile report'
  }
 }
 [void](Assert-GuPromotedDate $HostTest.TestedUtc 'Promoted host-test timestamp')
 $results=$HostTest.Results
 if($results -isnot [pscustomobject]){throw 'Promoted host-test results are missing'}
 $jobs=@($results.PSObject.Properties)
 if($jobs.Count -ne 22){throw 'Promoted host tests require exactly the 22 captured host jobs'}
 foreach($job in $jobs){
  $value=$job.Value
  if($value -isnot [pscustomobject]){throw 'Promoted host-test result entry is invalid'}
  $exit=$value.PSObject.Properties['Exit']
  $expected=$value.PSObject.Properties['Expected']
  if(!$exit -or !$expected){throw 'Promoted host-test result entry is incomplete'}
  if(!($exit.Value -is [int] -or $exit.Value -is [long]) -or
     !($expected.Value -is [int] -or $expected.Value -is [long])){
   throw 'Promoted host-test result values must be integers'
  }
  if($exit.Value -ne $expected.Value){throw 'Promoted host-test result did not match its expected exit'}
 }
}

function Assert-GuPromotedPhysicalValidation($Physical,$Evidence) {
 if($Physical -isnot [pscustomobject]){throw 'Promoted physical validation statement is missing'}
 Assert-GuPromotedKeys $Physical @('Format','Confirmed','ConfirmedUtc','Operator','Statement','LocalUsbBootValidated','WindowsReturned','DisplayRecovered','SourceProfile','SourceHeaderSha256','SourceTreeSha256','SourceHostEvidenceSha256') 'Promoted physical validation'
 if(!(Test-GuPromotedInteger $Physical.Format 1)){throw 'Promoted physical validation format is invalid'}
 foreach($name in @('Confirmed','LocalUsbBootValidated','WindowsReturned','DisplayRecovered')){
  if($Physical.PSObject.Properties[$name].Value -isnot [bool] -or !$Physical.PSObject.Properties[$name].Value){
   throw ('Promoted physical validation is not confirmed: '+$name)
  }
 }
 [void](Assert-GuPromotedDate $Physical.ConfirmedUtc 'Promoted physical validation timestamp')
 [void](Assert-GuPromotedText $Physical.Operator 128 'Promoted physical validation operator')
 [void](Assert-GuPromotedText $Physical.Statement 2048 'Promoted physical validation statement' -Multiline)
 if($Physical.SourceProfile -cne $Evidence.SourceProfile){throw 'Promoted physical validation names another profile'}
 if($Physical.SourceHeaderSha256 -cne $Evidence.SourceHeaderSha256){throw 'Promoted physical validation names another header'}
 if($Physical.SourceTreeSha256 -cne $Evidence.SourceTreeSha256){throw 'Promoted physical validation names another source tree'}
 if($Physical.SourceHostEvidenceSha256 -cne $Evidence.SourceHostEvidenceSha256){throw 'Promoted physical validation names another host-test run'}
}

function Assert-GuPromotedEvidenceFile($Entry,$Header,$EvidencePath) {
 if(!(Test-Path -LiteralPath $EvidencePath -PathType Leaf)){throw 'Promoted evidence file is missing'}
 $item=Get-Item -LiteralPath $EvidencePath -Force
 if(($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Promoted evidence file is an indirect file'}
 try { $evidence=Get-Content -LiteralPath $EvidencePath -Raw -Encoding UTF8 | ConvertFrom-Json }
 catch { throw 'Promoted evidence JSON is invalid' }
 if($evidence -isnot [pscustomobject]){throw 'Promoted evidence JSON is invalid'}
 Assert-GuPromotedKeys $evidence @('Format','Id','Name','Selector','Header','HeaderSha256','MacroDigest','SourceProfile','SourceHeaderSha256','SourceMacroDigest','SourceTreeSha256','SourceProfileReportSha256','SourceHostEvidenceSha256','ProfileReport','HostTestResults','PhysicalValidation','Board','Bios','SmbiosBoardProducts','SmbiosBiosVersion','TargetPci','Subsystem','Chip','Prom','Memory','HostJobCount','PromotedUtc') 'Promoted evidence'
 if(!(Test-GuPromotedInteger $evidence.Format 1)){throw 'Promoted evidence format is invalid'}
 foreach($pair in @(
  @('Id',$Entry.Id),@('Name',$Entry.Name),@('Selector',$Entry.Selector),@('Header',$Entry.Header),
  @('HeaderSha256',$Entry.HeaderSha256),@('Board',$Entry.Board),@('Bios',$Entry.Bios),
  @('TargetPci',$Entry.TargetPci),@('Subsystem',$Entry.Subsystem),@('Chip',$Entry.Chip),
  @('Prom',$Entry.Prom),@('Memory',$Entry.Memory),@('SourceProfile',$Entry.SourceProfile),
  @('SourceHeaderSha256',$Entry.SourceHeaderSha256),@('SourceTreeSha256',$Entry.SourceTreeSha256)
 )){
  if($evidence.PSObject.Properties[$pair[0]].Value -cne $pair[1]){
   throw ('Promoted evidence disagrees with the registry: '+$pair[0])
  }
 }
 if(!(Test-GuPromotedLowerHex $evidence.MacroDigest 64) -or
    !(Test-GuPromotedLowerHex $evidence.SourceProfileReportSha256 64) -or
    !(Test-GuPromotedLowerHex $evidence.SourceHostEvidenceSha256 64) -or
    !(Test-GuPromotedLowerHex $evidence.SourceMacroDigest 64)){
  throw 'Promoted evidence contains an invalid digest'
 }
 if($evidence.MacroDigest -cne $Header.MacroDigest -or $evidence.SourceMacroDigest -cne $Header.MacroDigest){
  throw 'Promoted evidence macro digest disagrees with the generated header'
 }
 if($evidence.SourceProfile -cne $Header.Name -or $evidence.TargetPci -cne $Header.TargetPci -or
    $evidence.Subsystem -cne $Header.Subsystem -or $evidence.Chip -cne $Header.Chip -or
    $evidence.Prom -cne $Header.Prom -or $evidence.Memory -cne $Header.Memory){
  throw 'Promoted evidence disagrees with the generated header'
 }
 if(!(Test-GuPromotedInteger $evidence.HostJobCount 22)){throw 'Promoted evidence requires exactly 22 host jobs'}
 $products=$evidence.SmbiosBoardProducts
 if($products -isnot [System.Array] -or @($products).Count -eq 0){throw 'Promoted evidence has no captured SMBIOS board products'}
 foreach($product in @($products)){
  if($product -isnot [string] -or !$product.Trim()){throw 'Promoted evidence SMBIOS board product is invalid'}
 }
 $boardFound=$false
 foreach($product in @($products)){
  if($product.Trim() -ieq $evidence.Board){$boardFound=$true;break}
 }
 if(!$boardFound){throw 'Promoted evidence board is not in the captured SMBIOS products'}
 if($evidence.SmbiosBiosVersion.Trim() -ine $evidence.Bios){throw 'Promoted evidence BIOS disagrees with the captured SMBIOS version'}
 [void](Assert-GuPromotedDate $evidence.PromotedUtc 'Promoted evidence timestamp')
 Assert-GuPromotedProfileReport $evidence.ProfileReport $evidence $Header
 Assert-GuPromotedHostTestResults $evidence.HostTestResults $evidence
 Assert-GuPromotedPhysicalValidation $evidence.PhysicalValidation $evidence
 return $evidence
}

function Get-GuPromotedProfileIndex([string]$Repo) {
 if(!$Repo){throw 'Promoted profiles require a repository path'}
 $repo=[IO.Path]::GetFullPath($Repo).TrimEnd([IO.Path]::DirectorySeparatorChar,[IO.Path]::AltDirectorySeparatorChar)
 $unlock=Join-Path $repo 'internal-boot\unlock'
 $registryPath=Join-Path $unlock 'promoted-profiles.json'
 if(!(Test-Path -LiteralPath $registryPath -PathType Leaf)){return [ordered]@{}}
 $registryItem=Get-Item -LiteralPath $registryPath -Force
 if(($registryItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Promoted profile registry is an indirect file'}
 try { $registry=Get-Content -LiteralPath $registryPath -Raw -Encoding UTF8 | ConvertFrom-Json }
 catch { throw 'Promoted profile registry JSON is invalid' }
 if($registry -isnot [pscustomobject]){throw 'Promoted profile registry JSON is invalid'}
 Assert-GuPromotedKeys $registry @('Format','Profiles') 'Promoted profile registry'
 if(!(Test-GuPromotedInteger $registry.Format 1)){throw 'Promoted profile registry format is invalid'}
 if($registry.Profiles -isnot [System.Array]){throw 'Promoted profile registry Profiles must be an array'}
 $ids=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 $names=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 $selectors=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 $identities=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 $validated=[Collections.Generic.List[object]]::new()
 foreach($entry in @($registry.Profiles)){
  if($entry -isnot [pscustomobject]){throw 'Promoted profile registry entry is invalid'}
  Assert-GuPromotedKeys $entry @('Id','Name','Selector','Header','HeaderSha256','Evidence','EvidenceSha256','Board','Bios','TargetPci','Subsystem','Chip','Prom','Memory','SourceProfile','SourceHeaderSha256','SourceTreeSha256','HostTestsPassed','LocalPhysicalValidation','HardwareTested','HeadlessOnly','UsbOnly','PromotedUtc') 'Promoted profile registry entry'
  $idMatch=[regex]::Match([string]$entry.Id,'^promoted-([0-9a-f]{4})-([0-9a-f]{8})-([0-9a-f]{8})$')
  if(!$idMatch.Success){throw 'Promoted profile id is invalid'}
  $device=$idMatch.Groups[1].Value
  $subsystem=$idMatch.Groups[2].Value
  $hash=$idMatch.Groups[3].Value
  $expectedName='PROMOTED-'+$device.ToUpperInvariant()+'-'+$subsystem.ToUpperInvariant()+'-'+$hash.ToUpperInvariant()
  if($entry.Name -cne $expectedName){throw 'Promoted profile name does not match its id'}
  if($entry.Selector -cne ('GU_PROMOTED_PROFILE_'+$hash.ToUpperInvariant())){throw 'Promoted profile selector does not match its id'}
  if($entry.TargetPci -cne ($device+'10de') -or $entry.Subsystem -cne $subsystem){throw 'Promoted profile PCI identity does not match its id'}
  if($entry.Header -cne ('promoted-profiles/'+$entry.Id+'.h')){throw 'Promoted profile header path is not canonical'}
  if($entry.Evidence -cne ('promoted-profiles/'+$entry.Id+'.json')){throw 'Promoted evidence path is not canonical'}
  if(!(Test-GuPromotedLowerHex $entry.HeaderSha256 64) -or
     !(Test-GuPromotedLowerHex $entry.EvidenceSha256 64) -or
     !(Test-GuPromotedLowerHex $entry.SourceHeaderSha256 64) -or
     !(Test-GuPromotedLowerHex $entry.SourceTreeSha256 64) -or
     !(Test-GuPromotedLowerHex $entry.Prom 64)){throw 'Promoted profile registry contains an invalid digest'}
  [void](Assert-GuPromotedText $entry.Board 256 'Promoted board')
  [void](Assert-GuPromotedText $entry.Bios 256 'Promoted BIOS')
  if($entry.Board -cne $entry.Board.Trim() -or $entry.Bios -cne $entry.Bios.Trim()){throw 'Promoted board/BIOS identity must not have surrounding whitespace'}
  if($entry.Chip -cnotmatch '^0x[0-9a-f]{8}$' -or $entry.Memory -cnotmatch '^0x[0-9a-f]+$'){throw 'Promoted profile GPU dimensions are invalid'}
  if($entry.SourceProfile -cnotmatch '^LOCAL-[0-9a-f]{8}-[0-9a-f]{8}-[0-9a-f]{8}$'){throw 'Promoted source profile name is invalid'}
  foreach($pair in @(
   @('HostTestsPassed',$true),@('LocalPhysicalValidation',$true),@('HardwareTested',$false),
   @('HeadlessOnly',$true),@('UsbOnly',$false)
  )){
   if($entry.PSObject.Properties[$pair[0]].Value -isnot [bool] -or $entry.PSObject.Properties[$pair[0]].Value -ne $pair[1]){
    throw ('Promoted profile flag is invalid: '+$pair[0])
   }
  }
  [void](Assert-GuPromotedDate $entry.PromotedUtc 'Promoted registry timestamp')
  if(!$ids.Add($entry.Id) -or !$names.Add($entry.Name) -or !$selectors.Add($entry.Selector)){
   throw 'Promoted profile registry has a duplicate id, name or selector'
  }
  $identityKey=($entry.Board.ToLowerInvariant()+"`n"+$entry.Bios.ToLowerInvariant()+"`n"+$entry.TargetPci+"`n"+$entry.Subsystem)
  if(!$identities.Add($identityKey)){throw 'Promoted profile registry has a duplicate machine identity'}
  $headerPath=[IO.Path]::GetFullPath((Join-Path $unlock $entry.Header))
  $evidencePath=[IO.Path]::GetFullPath((Join-Path $unlock $entry.Evidence))
  if((Get-GuPromotedSha256 $headerPath) -cne $entry.HeaderSha256){throw 'Promoted header hash does not match the registry'}
  if((Get-GuPromotedSha256 $evidencePath) -cne $entry.EvidenceSha256){throw 'Promoted evidence hash does not match the registry'}
  $header=Get-GuPromotedHeaderIdentity $headerPath
  if($header.Name -cne $entry.SourceProfile -or $header.TargetPci -cne $entry.TargetPci -or
     $header.Subsystem -cne $entry.Subsystem -or $header.Chip -cne $entry.Chip -or
     $header.Prom -cne $entry.Prom -or $header.Memory -cne $entry.Memory){
   throw 'Promoted header disagrees with the registry identity'
  }
  [void](Assert-GuPromotedEvidenceFile $entry $header $evidencePath)
  $entry | Add-Member -NotePropertyName HeaderPath -NotePropertyValue $headerPath
  $entry | Add-Member -NotePropertyName EvidencePath -NotePropertyValue $evidencePath
  $validated.Add($entry)
 }
 $sorted=@($validated | Sort-Object Id)
 $selectorPath=Join-Path $unlock 'promoted-profile.h'
 if(!(Test-Path -LiteralPath $selectorPath -PathType Leaf)){throw 'Promoted profile selector header is missing'}
 $selectorItem=Get-Item -LiteralPath $selectorPath -Force
 if(($selectorItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Promoted profile selector is an indirect file'}
 $actual=[IO.File]::ReadAllText($selectorPath) -replace "`r`n","`n"
 $expected=Get-GuPromotedSelectorHeaderText $sorted
 if($actual -cne $expected){throw 'Promoted profile selector header is stale; regenerate through research/profile/promote-local.ps1'}
 $index=[ordered]@{}
 foreach($entry in $sorted){$index[$entry.Id]=$entry}
 return $index
}

function Get-GuPromotedProfileById([string]$Repo,[string]$Id) {
 $index=Get-GuPromotedProfileIndex $Repo
 foreach($entry in $index.Values){
  if($entry.Id -ieq $Id){return $entry}
 }
 return $null
}

function Get-GuPromotedProfileByName([string]$Repo,[string]$Name) {
 $index=Get-GuPromotedProfileIndex $Repo
 foreach($entry in $index.Values){
  if($entry.Name -ieq $Name){return $entry}
 }
 return $null
}

function ConvertTo-GuPromotedBuildProfile($Entry) {
 return [ordered]@{
  Define=@('-DGU_PROFILE_LOCAL','-DGU_PROMOTED_LOCAL_HEADER',('-D'+$Entry.Selector))
  Name=$Entry.Name
  TargetPci=$Entry.TargetPci
  Subsystem=$Entry.Subsystem
  Chip=$Entry.Chip
  Prom=$Entry.Prom
  Memory=$Entry.Memory
  HeadlessOnly=$true
  UsbOnly=$false
  HardwareTested=$false
  PromotedProfile=$true
  Header=$Entry.Header
  HeaderSha256=$Entry.HeaderSha256
  Evidence=$Entry.Evidence
  EvidenceSha256=$Entry.EvidenceSha256
 }
}
