param(
  [string]$TitleLike = '',
  [string]$ProcessName = '',
  [Parameter(Mandatory=$true)][string]$OutPath,
  [string]$Method = 'screen'
)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class WinCap {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int X, int Y, int cx, int cy, uint flags);
  public struct RECT { public int Left, Top, Right, Bottom; }
}
"@
[void][WinCap]::SetProcessDPIAware()

$all = Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -ne '' }
if ($ProcessName -ne '') { $all = $all | Where-Object { $_.ProcessName -like "*$ProcessName*" } }
if ($TitleLike -ne '')  { $all = $all | Where-Object { $_.MainWindowTitle -like "*$TitleLike*" } }
$proc = $all | Select-Object -First 1
if (-not $proc) { Write-Output "NO_WINDOW:$TitleLike/$ProcessName"; exit 1 }
$hwnd = $proc.MainWindowHandle
Write-Output ("FOUND:" + $proc.ProcessName + ":" + $proc.MainWindowTitle)

[void][WinCap]::ShowWindow($hwnd, 3)   # SW_MAXIMIZE
Start-Sleep -Milliseconds 900
[void][WinCap]::BringWindowToTop($hwnd)
[void][WinCap]::SetForegroundWindow($hwnd)
# HWND_TOP=0, SWP_NOSIZE|SWP_NOMOVE|SWP_SHOWWINDOW = 0x0001|0x0002|0x0040
[void][WinCap]::SetWindowPos($hwnd, [IntPtr]::Zero, 0,0,0,0, 0x0043)
Start-Sleep -Milliseconds 1400

$r = New-Object WinCap+RECT
[void][WinCap]::GetWindowRect($hwnd, [ref]$r)
$w = $r.Right - $r.Left
$h = $r.Bottom - $r.Top
$fg = [WinCap]::GetForegroundWindow()
Write-Output ("RECT: ${w}x${h}  fgMatch=" + ($fg -eq $hwnd))

$bmp = New-Object System.Drawing.Bitmap($w, $h)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($r.Left, $r.Top, 0, 0, (New-Object System.Drawing.Size($w, $h)))
$g.Dispose()
$bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output ("SAVED:" + $OutPath + ":" + (Get-Item $OutPath).Length)
