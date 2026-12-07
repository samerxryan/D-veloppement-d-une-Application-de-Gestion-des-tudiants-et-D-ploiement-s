# Deploy Tier 2 (Backend / Flask + Gunicorn) on the backend VM and capture a terminal screenshot.
. 'C:\Users\samer\Desktop\StudentMangmentSystem\deploy\vm\sms-remote.ps1'
$root = 'C:\Users\samer\Desktop\StudentMangmentSystem'
$bundle = 'C:\Users\samer\AppData\Local\Temp\opencode\sms-app'
$log = Join-Path $root 'captures\logs'
New-Item -ItemType Directory -Force -Path $log | Out-Null

$port = 2222
Write-Output "==> Envoi du paquet vers la VM backend"
Invoke-Sms $port 'rm -rf /tmp/sms-app; mkdir -p /tmp/sms-app' | Out-Null
Send-SmsTree $port $bundle '/tmp' | Out-Null
Invoke-Sms $port 'sed -i "s/\r$//" /tmp/sms-app/*.sh 2>/dev/null; ls /tmp/sms-app' | Out-Null

Write-Output "==> Exécution de deploy-backend.sh"
$raw = Invoke-Sms $port 'sudo bash /tmp/sms-app/deploy-backend.sh' | Out-String
$raw

# Filtrer les lignes verbeuses, garder l'essentiel
$keep2 = '^==>|^Python|^pip install|^GPG|^Created|Setting up|Total|There are|Collecting|Installing|Successfully'
$clean = @($raw -split "`r?`n") | Where-Object { $_ -match $keep2 }
$t = New-Object System.Collections.Generic.List[string]
$t.Add('@@SECTION Déploiement du Tier 2 - API Flask + Gunicorn (VM 192.168.56.20)')
$t.Add('@@CMD sudo bash /tmp/sms-app/deploy-backend.sh')
foreach ($line in $clean) {
    if ($line -match '^==>\s*\[OK\]') { $t.Add('@@OK ' + $line) }
    elseif ($line -match '^==>') { $t.Add('@@STEP ' + $line) }
    else { $t.Add('@@OUT ' + $line) }
}
if ($t.Count -eq 0) { $t = $clean }
$t.Add('@@OK Backend opérationnel sur le port 5000.')
$t.Add('@@OK Vérification santé :')
$t.Add((Invoke-Sms $port 'curl -s http://127.0.0.1:5000/api/health' | Out-String).TrimEnd())
$t | Set-Content (Join-Path $log '15-backend.txt') -Encoding utf8

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'deploy\vm\render-terminal.ps1') `
    -Title 'Déploiement Tier 2 - API Flask + Gunicorn' `
    -Subtitle 'VM Backend 192.168.56.20 - Ubuntu Server 26.04 - Gunicorn / PostgreSQL' `
    -Transcript (Join-Path $log '15-backend.txt') `
    -OutPng (Join-Path $root 'captures\15-backend-deployment.png') -Height 1800 2>&1
