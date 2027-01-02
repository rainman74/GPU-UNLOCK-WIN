@echo off
rem GPL-2.0-only. Read-only check of the current-boot GPU unlock state.
rem The unlocker writes a volatile UEFI variable named GpuUnlockState. It is
rem available only in the boot that performed the successful handoff.
rem This is a status check, not cryptographic attestation.
rem Run from an elevated command prompt. Exit codes: 0 active, 1 not active,
rem 2 the state could not be read.
setlocal
set "GPU_UNLOCK_CHECK_SELF=%~f0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& ([ScriptBlock]::Create((((Get-Content -LiteralPath $env:GPU_UNLOCK_CHECK_SELF -Raw) -split '(?m)^#PS_BEGIN\r?$',2)[1])))"
exit /b %ERRORLEVEL%

#PS_BEGIN
$ErrorActionPreference = 'Stop'

$readerSource = @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class GpuUnlockStateReader
{
    private const uint TOKEN_ADJUST_PRIVILEGES = 0x20;
    private const uint TOKEN_QUERY = 0x8;
    private const uint SE_PRIVILEGE_ENABLED = 0x2;
    private const int ERROR_NOT_ALL_ASSIGNED = 1300;

    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    private struct LUID
    {
        public uint LowPart;
        public int HighPart;
    }

    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    private struct TOKEN_PRIVILEGES
    {
        public uint PrivilegeCount;
        public LUID Luid;
        public uint Attributes;
    }

    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern bool OpenProcessToken(IntPtr processHandle, uint desiredAccess, out IntPtr tokenHandle);

    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool LookupPrivilegeValue(string systemName, string name, out LUID luid);

    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern bool AdjustTokenPrivileges(IntPtr tokenHandle, bool disableAllPrivileges,
        ref TOKEN_PRIVILEGES newState, uint bufferLength, IntPtr previousState, IntPtr returnLength);

    [DllImport("kernel32.dll")]
    private static extern IntPtr GetCurrentProcess();

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr handle);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern uint GetFirmwareEnvironmentVariableW(string name, string guid,
        byte[] buffer, uint size);

    private static bool EnablePrivilege(out int error)
    {
        error = 0;
        IntPtr token;
        if (!OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, out token))
        {
            error = Marshal.GetLastWin32Error();
            return false;
        }
        try
        {
            LUID luid;
            if (!LookupPrivilegeValue(null, "SeSystemEnvironmentPrivilege", out luid))
            {
                error = Marshal.GetLastWin32Error();
                return false;
            }
            TOKEN_PRIVILEGES privileges = new TOKEN_PRIVILEGES();
            privileges.PrivilegeCount = 1;
            privileges.Luid = luid;
            privileges.Attributes = SE_PRIVILEGE_ENABLED;
            if (!AdjustTokenPrivileges(token, false, ref privileges, 0, IntPtr.Zero, IntPtr.Zero))
            {
                error = Marshal.GetLastWin32Error();
                return false;
            }
            error = Marshal.GetLastWin32Error();
            if (error == ERROR_NOT_ALL_ASSIGNED)
            {
                return false;
            }
            error = 0;
            return true;
        }
        finally
        {
            CloseHandle(token);
        }
    }

    public static string Read(out int error)
    {
        if (!EnablePrivilege(out error))
        {
            return null;
        }
        byte[] buffer = new byte[1024];
        uint size = GetFirmwareEnvironmentVariableW(
            "GpuUnlockState",
            "{10DE0000-3090-4100-8888-888888888888}",
            buffer,
            (uint)buffer.Length);
        if (size == 0)
        {
            error = Marshal.GetLastWin32Error();
            return null;
        }
        error = 0;
        return Encoding.UTF8.GetString(buffer, 0, (int)size).TrimEnd('\0');
    }
}
'@

if (-not ([System.Management.Automation.PSTypeName]'GpuUnlockStateReader').Type)
{
    Add-Type -TypeDefinition $readerSource -Language CSharp
}

$errorCode = 0
$raw = [GpuUnlockStateReader]::Read([ref]$errorCode)
if ($null -eq $raw)
{
    if ($errorCode -in 5, 1300, 1314)
    {
        Write-Output 'ERROR: Cannot verify the unlock. Run this script in an elevated Administrator command prompt.'
        Write-Output ("Win32 error: {0}" -f $errorCode)
        exit 2
    }
    if ($errorCode -eq 203)
    {
        Write-Output 'ERROR: UNLOCK NOT ACTIVE'
        Write-Output 'The current-boot UEFI state GpuUnlockState was not found.'
        Write-Output 'Boot Windows through GPU Headless UNLOCK, then rerun this check.'
        exit 1
    }
    Write-Output ('ERROR: Cannot read the current-boot UEFI state (Win32 error {0}).' -f $errorCode)
    exit 2
}

$fields = @{}
foreach ($part in ($raw -split ';'))
{
    if ($part -match '^([^=]+)=(.*)$')
    {
        $fields[$Matches[1].Trim()] = $Matches[2].Trim()
    }
}

$ss0 = if ($fields.ContainsKey('SS0')) { $fields['SS0'] } else { '' }
$ss1 = if ($fields.ContainsKey('SS1')) { $fields['SS1'] } else { '' }
$status = if ($fields.ContainsKey('Status')) { $fields['Status'] } else { '' }
$clean = if ($fields.ContainsKey('Clean')) { $fields['Clean'] } else { '' }
$handoff = if ($fields.ContainsKey('Handoff')) { $fields['Handoff'] } else { '' }
$profile = if ($fields.ContainsKey('Profile')) { $fields['Profile'] } else { 'unknown' }

$ss0Hex = ($ss0 -replace '^0x', '').ToLowerInvariant()
$ss1Hex = ($ss1 -replace '^0x', '').ToLowerInvariant()
$stateOk = ($ss0Hex -eq '88888888') -and ($ss1Hex -match '^0*8$') -and
    ($status -match '^0+$') -and ($clean -eq '1') -and
    ($handoff -match '^bootmgfw\.efi\s+Chainloaded Successfully$')

if ($stateOk)
{
    Write-Output 'UNLOCK ACTIVE'
    Write-Output ("Profile:  {0}" -f $profile)
    Write-Output ("SS0:      {0}" -f $ss0)
    Write-Output ("SS1:      {0}" -f $ss1)
    Write-Output ("Status:   {0}" -f $status)
    Write-Output ("Clean:    {0}" -f $clean)
    Write-Output ("Handoff:  {0}" -f $handoff)
    exit 0
}

Write-Output 'ERROR: UNLOCK NOT ACTIVE'
Write-Output 'The current-boot UEFI state exists but does not describe a successful unlock:'
Write-Output ("Profile:  {0}" -f $profile)
Write-Output ("SS0:      {0}" -f $ss0)
Write-Output ("SS1:      {0}" -f $ss1)
Write-Output ("Status:   {0}" -f $status)
Write-Output ("Clean:    {0}" -f $clean)
Write-Output ("Handoff:  {0}" -f $handoff)
exit 1
