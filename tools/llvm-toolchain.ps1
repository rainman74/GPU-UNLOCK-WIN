# GPL-2.0-only. Repository-relative LLVM toolchain discovery.
# No host writes and no hard-coded machine/user tool paths.
$script:GuLlvmRepoRoot=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))

function Get-GuLlvmToolchain {
 param([string]$Repo=$script:GuLlvmRepoRoot,[string]$Clang,[string]$LldLink)
 if(!$Repo){throw 'LLVM toolchain discovery requires a repository path'}
 $repo=[IO.Path]::GetFullPath($Repo).TrimEnd([IO.Path]::DirectorySeparatorChar,[IO.Path]::AltDirectorySeparatorChar)
 function Resolve-Tool([string]$Value){
  if([string]::IsNullOrWhiteSpace($Value)){return $null}
  if([IO.Path]::IsPathRooted($Value)){
   if(Test-Path -LiteralPath $Value -PathType Leaf){return [IO.Path]::GetFullPath($Value)}
   return $null
  }
  $repoRelative=Join-Path $repo $Value
  if(Test-Path -LiteralPath $repoRelative -PathType Leaf){return [IO.Path]::GetFullPath($repoRelative)}
  if(Test-Path -LiteralPath $Value -PathType Leaf){return [IO.Path]::GetFullPath($Value)}
  $cmd=Get-Command $Value -ErrorAction SilentlyContinue
  if($cmd){return $cmd.Source}
  return $null
 }
 if(![string]::IsNullOrWhiteSpace($Clang) -or ![string]::IsNullOrWhiteSpace($LldLink)){
  $c=Resolve-Tool $Clang
  $l=Resolve-Tool $LldLink
  if($c -and !$l){$l=Join-Path (Split-Path -Parent $c) 'lld-link.exe'}
  if($l -and !$c){$c=Join-Path (Split-Path -Parent $l) 'clang.exe'}
  if($c -and $l -and (Test-Path -LiteralPath $l -PathType Leaf)){
   return [pscustomobject]@{Available=$true;Clang=$c;LldLink=$l;Source='explicit';Detail='Explicit toolchain supplied'}
  }
  return [pscustomobject]@{Available=$false;Clang=$c;LldLink=$l;Source='explicit';Detail='Explicit clang/lld-link path is incomplete or missing'}
 }
 $manifest=Join-Path $repo 'tools\pinned-probe\llvm-20.1.8.json'
 if(Test-Path -LiteralPath $manifest -PathType Leaf){
  try {
   $m=Get-Content -LiteralPath $manifest -Raw -Encoding UTF8 | ConvertFrom-Json
   $root=Join-Path $repo ('.cache\'+[string]$m.cacheSubdir+'\'+[string]$m.toolchainSubdir+'\'+[string]$m.archiveRoot)
   $c=Join-Path $root 'bin\clang.exe'
   $l=Join-Path $root 'bin\lld-link.exe'
   if((Test-Path -LiteralPath $c -PathType Leaf) -and (Test-Path -LiteralPath $l -PathType Leaf)){
    return [pscustomobject]@{Available=$true;Clang=$c;LldLink=$l;Source='repo-cache';Detail=('Pinned LLVM '+[string]$m.version+' under .cache\llvm')}
   }
  } catch {}
 }
 $cmdClang=Get-Command clang.exe -ErrorAction SilentlyContinue
 if($cmdClang){
  $c=$cmdClang.Source
  $l=Join-Path (Split-Path -Parent $c) 'lld-link.exe'
  if(Test-Path -LiteralPath $l -PathType Leaf){
   return [pscustomobject]@{Available=$true;Clang=$c;LldLink=$l;Source='PATH';Detail='clang.exe and sibling lld-link.exe found on PATH'}
  }
 }
 $cmdLld=Get-Command lld-link.exe -ErrorAction SilentlyContinue
 if($cmdLld){
  $l=$cmdLld.Source
  $c=Join-Path (Split-Path -Parent $l) 'clang.exe'
  if(Test-Path -LiteralPath $c -PathType Leaf){
   return [pscustomobject]@{Available=$true;Clang=$c;LldLink=$l;Source='PATH';Detail='lld-link.exe and sibling clang.exe found on PATH'}
  }
 }
 return [pscustomobject]@{Available=$false;Clang=$null;LldLink=$null;Source='missing';Detail='No pinned repo-cache LLVM or PATH toolchain found; run tools\pinned-probe\pinned-probe.ps1 -Action GetLlvm or pass -Clang/-LldLink'}
}
