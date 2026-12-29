<#
Runs the game or a test where nobody sees it: on a separate, hidden Windows desktop.
Its windows cannot appear on the screen and cannot take the keyboard or mouse.
(Not the same as the virtual desktops of Win+Tab: a game there still takes the focus.)

  tools\run_hidden.ps1 -GodotArgs "--script res://tests/test_game.gd" -Limit 60

Prints the game's log. Exit code: that of the game, or 5 if it ran longer than -Limit seconds.
Settings and saves go to .godot\test_user, so tests never touch the player's own.
#>
param(
    [string]$GodotArgs = "",
    [string]$Exe = "", # a packed game to run instead of the project, with an empty profile
    [string]$Log = "$env:TEMP\sky-shards-run.log",
    [int]$Limit = 60,
    [int]$Width = 1280,
    [int]$Height = 720
)
$project = Split-Path $PSScriptRoot -Parent
if ($GodotArgs -eq "") { Write-Output "NOT RUN: give the options with -GodotArgs."; exit 2 }
$godot = (Get-Command Godot_v4.7.2-stable_win64.exe).Source

Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

public static class HiddenDesktop {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct StartupInfo {
        public int cb; public string reserved, desktop, title;
        public int x, y, width, height, columns, rows, fill, flags;
        public short show, reservedSize; public IntPtr reservedData, stdIn, stdOut, stdErr;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct ProcessInfo { public IntPtr process, thread; public int processId, threadId; }

    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateDesktop(string name, IntPtr device, IntPtr mode, int flags, uint access, IntPtr security);
    [DllImport("user32.dll")] static extern bool CloseDesktop(IntPtr desktop);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcess(string exe, StringBuilder command, IntPtr a, IntPtr b, bool inherit, uint flags,
        IntPtr environment, string folder, ref StartupInfo startup, out ProcessInfo info);
    [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
    [DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr process, out uint code);
    [DllImport("kernel32.dll")] static extern bool TerminateProcess(IntPtr process, uint code);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);

    public static int Run(string exe, string args, string folder, int limit) {
        IntPtr desktop = CreateDesktop("SkyShardsTests", IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero); // GENERIC_ALL
        if (desktop == IntPtr.Zero) throw new Win32Exception();
        try {
            var startup = new StartupInfo();
            startup.cb = Marshal.SizeOf(typeof(StartupInfo));
            startup.desktop = "SkyShardsTests";
            ProcessInfo info;
            if (!CreateProcess(exe, new StringBuilder("\"" + exe + "\" " + args), IntPtr.Zero, IntPtr.Zero, false, 0,
                    IntPtr.Zero, folder, ref startup, out info)) throw new Win32Exception();
            uint code = 5;
            if (WaitForSingleObject(info.process, (uint)limit * 1000) == 0) GetExitCodeProcess(info.process, out code);
            else { TerminateProcess(info.process, 5); WaitForSingleObject(info.process, 5000); Console.WriteLine("TIMEOUT"); }
            CloseHandle(info.thread);
            CloseHandle(info.process);
            return (int)code;
        } finally { CloseDesktop(desktop); }
    }
}
'@
$folder = $project
$start = "--path `"$project`" "
$env:APPDATA = "$project\.godot\test_user"
if ($Exe -ne "") {
    $godot = (Resolve-Path $Exe).Path
    $folder = Split-Path $godot -Parent
    $start = ""
    $env:APPDATA = Join-Path (Split-Path $folder -Parent) "profile"
}
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
if (Test-Path $Log) { Remove-Item $Log }
$all = "$start--log-file `"$Log`" --resolution ${Width}x${Height} --audio-driver Dummy --disable-vsync $GodotArgs"
$code = [HiddenDesktop]::Run($godot, $all, $folder, $Limit)
Get-Content $Log -ErrorAction SilentlyContinue
exit $code
