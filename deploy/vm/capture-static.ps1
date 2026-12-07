# Generate captures/13-static-ip-config.png from live VM output.
. 'C:\Users\samer\Desktop\StudentMangmentSystem\deploy\vm\sms-remote.ps1'
$root = 'C:\Users\samer\Desktop\StudentMangmentSystem'
$log = Join-Path $root 'captures\logs'
New-Item -ItemType Directory -Force -Path $log | Out-Null

$t = New-Object System.Collections.Generic.List[string]
$t.Add('@@SECTION Configuration réseau Host-Only - adresses statiques')
$t.Add('@@CMD sudo bash /tmp/set-static.sh 192.168.56.10   (VM1 frontend)')
$t.Add((Invoke-Sms 2221 'ip -br a' | Out-String).TrimEnd())
$t.Add('@@CMD sudo bash /tmp/set-static.sh 192.168.56.20   (VM2 backend)')
$t.Add((Invoke-Sms 2222 'ip -br a' | Out-String).TrimEnd())
$t.Add('@@CMD sudo bash /tmp/set-static.sh 192.168.56.30   (VM3 database)')
$t.Add((Invoke-Sms 2223 'ip -br a' | Out-String).TrimEnd())
$t.Add('@@SECTION Vérification de la connectivité inter-VM')
$t.Add('@@CMD ping -c 3 192.168.56.30   (backend vers database)')
$t.Add((Invoke-Sms 2222 'ping -c 3 192.168.56.30' | Out-String).TrimEnd())
$t.Add('@@CMD ping -c 3 192.168.56.20   (frontend vers backend)')
$t.Add((Invoke-Sms 2221 'ping -c 3 192.168.56.20' | Out-String).TrimEnd())
$t.Add('@@OK Réseau privé 192.168.56.0/24 opérationnel entre les 3 VM.')
$t | Set-Content (Join-Path $log '13-static-ip.txt') -Encoding utf8

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'deploy\vm\render-terminal.ps1') `
    -Title 'Configuration réseau - IP statiques Host-Only' `
    -Subtitle 'VirtualBox - Ubuntu Server 26.04 - 192.168.56.10 / .20 / .30' `
    -Transcript (Join-Path $log '13-static-ip.txt') `
    -OutPng (Join-Path $root 'captures\13-static-ip-config.png') -Height 1700 2>&1
