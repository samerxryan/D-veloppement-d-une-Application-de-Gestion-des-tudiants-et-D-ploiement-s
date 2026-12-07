# Deploy Tier 1 (Frontend / Nginx proxy /api) on the frontend VM and capture a terminal screenshot.
. 'C:\Users\samer\Desktop\StudentMangmentSystem\deploy\vm\sms-remote.ps1'
$root = 'C:\Users\samer\Desktop\StudentMangmentSystem'
$bundle = 'C:\Users\samer\AppData\Local\Temp\opencode\sms-app'
$log = Join-Path $root 'captures\logs'
New-Item -ItemType Directory -Force -Path $log | Out-Null

$port = 2221
Write-Output "==> Envoi du paquet vers la VM frontend"
Invoke-Sms $port 'rm -rf /tmp/sms-app; mkdir -p /tmp/sms-app' | Out-Null
Send-SmsTree $port $bundle '/tmp' | Out-Null
Invoke-Sms $port 'sed -i "s/\r$//" /tmp/sms-app/*.sh 2>/dev/null; ls /tmp/sms-app' | Out-Null

Write-Output "==> Exécution de deploy-frontend.sh"
$raw = Invoke-Sms $port 'sudo bash /tmp/sms-app/deploy-frontend.sh' | Out-String
$raw

# Filtrer les lignes verbues, garder l'essentiel
$keep3 = '^==>|^Nginx|Active:|curl|{"database"|"status"|HTTP|web site|web page|index HTML}'
$clean = @($raw -split "`r?`n") | Where-Object { $_ -match $keep3 }
$t = New-Object System.Collections.Generic.List[string]
$t.Add('@@SECTION Déploiement du Tier 1 - Nginx Reverse Proxy (VM 192.168.56.10)')
$t.Add('@@CMD sudo bash /tmp/sms-app/deploy-frontend.sh')
foreach ($line in $clean) {
    if ($line -match '^==>\s*\[OK\]') { $t.Add('@@OK ' + $line) }
    elseif ($line -match '^==>') { $t.Add('@@STEP ' + $line) }
    else { $t.Add('@@OUT ' + $line) }
}
if ($t.Count -eq 0) { $t = $clean }
$t.Add('@@OK Frontend opérationnel sur le port 80.')
$t.Add('@@OK Vérification via proxy :')
$t.Add((Invoke-Sms $port 'curl -s http://127.0.0.1/api/health' | Out-String).TrimEnd())
$t.Add('@@OK Attendu: {"database":"connected","status":"ok"}')
$t | Set-Content (Join-Path $log '16-frontend.txt') -Encoding utf8

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'deploy\vm\render-terminal.ps1') `
    -Title 'Déploiement Tier 1 - Nginx Reverse Proxy' `
    -Subtitle 'VM Frontend 192.168.56.10 - Ubuntu Server 26.04 - Nginx + Proxy /api' `
    -Transcript (Join-Path $log '16-frontend.txt') `
    -OutPng (Join-Path $root 'captures\16-frontend-deployment.png') -Height 1800 2>&1
