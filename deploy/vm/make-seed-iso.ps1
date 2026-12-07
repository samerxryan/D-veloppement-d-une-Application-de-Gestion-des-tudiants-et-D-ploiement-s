# Build a cloud-init NoCloud seed ISO (volume label CIDATA) using Windows IMAPI2.
# Usage: powershell -ExecutionPolicy Bypass -File make-seed-iso.ps1 -SourceDir <dir> -OutIso <file.iso> [-Label CIDATA]
param(
    [Parameter(Mandatory = $true)][string]$SourceDir,
    [Parameter(Mandatory = $true)][string]$OutIso,
    [string]$Label = 'CIDATA'
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $SourceDir)) { throw "Source dir not found: $SourceDir" }
$SourceDir = (Resolve-Path $SourceDir).Path
if (Test-Path $OutIso) { Remove-Item -Force $OutIso }

Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;

public static class IStreamCopier
{
    public static void Copy(object comObject, string path)
    {
        IntPtr pUnk = Marshal.GetIUnknownForObject(comObject);
        try
        {
            object typed = Marshal.GetTypedObjectForIUnknown(pUnk, typeof(IStream));
            IStream stream = (IStream)typed;
            IntPtr pcbRead = Marshal.AllocHGlobal(4);
            try
            {
                using (FileStream fs = File.Create(path))
                {
                    byte[] buffer = new byte[8192];
                    while (true)
                    {
                        stream.Read(buffer, buffer.Length, pcbRead);
                        int read = Marshal.ReadInt32(pcbRead);
                        if (read <= 0) break;
                        fs.Write(buffer, 0, read);
                    }
                }
            }
            finally { Marshal.FreeHGlobal(pcbRead); }
        }
        finally { Marshal.Release(pUnk); }
    }
}
"@

$fsi = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
# 1 = ISO9660, 2 = Joliet, 3 = both
$fsi.FileSystemsToCreate = 3
$fsi.VolumeName = $Label
$fsi.Root.AddTree($SourceDir, $false)

$result = $fsi.CreateResultImage()
[IStreamCopier]::Copy($result.ImageStream, $OutIso)

[System.Runtime.InteropServices.Marshal]::ReleaseComObject($fsi) | Out-Null

Write-Output "ISO written: $OutIso ($((Get-Item $OutIso).Length) bytes, label=$Label)"
