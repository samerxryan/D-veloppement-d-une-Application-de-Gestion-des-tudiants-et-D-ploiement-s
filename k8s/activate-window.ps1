param([string]$ProcessName = 'OpenCode')
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Act {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
}
"@
$p = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $p) { Write-Output 'NO_WINDOW'; exit 1 }
$h = $p.MainWindowHandle
# Simulate an ALT key press: this satisfies the foreground-lock and allows focus stealing.
[Act]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
[void][Act]::ShowWindow($h, 3)
[void][Act]::BringWindowToTop($h)
$ok = [Act]::SetForegroundWindow($h)
[Act]::keybd_event(0x12, 0, 0x0002, [UIntPtr]::Zero)
Start-Sleep -Milliseconds 900
Write-Output ("ACTIVATED=" + $ok + " pid=" + $p.Id + " fg=" + ([Act]::SetForegroundWindow($h)))
