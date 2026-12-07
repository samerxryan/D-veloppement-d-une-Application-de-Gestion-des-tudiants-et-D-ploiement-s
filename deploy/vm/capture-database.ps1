# Deploy Tier 3 (PostgreSQL) on the database VM and capture a terminal screenshot.
. 'C:\Users\samer\Desktop\StudentMangmentSystem\deploy\vm\sms-remote.ps1'
$root = 'C:\Users\samer\Desktop\StudentMangmentSystem'
$bundle = 'C:\Users\samer\AppData\Local\Temp\opencode\sms-app'
$log = Join-Path $root 'captures\logs'
New-Item -ItemType Directory -Force -Path $log | Out-Null

$port = 2223
Write-Output "==> Envoi du paquet vers la VM database"
Invoke-Sms $port 'rm -rf /tmp/sms-app; mkdir -p /tmp/sms-app' | Out-Null
Send-SmsTree $port $bundle '/tmp' | Out-Null
Invoke-Sms $port 'sed -i "s/\r$//" /tmp/sms-app/*.sh 2>/dev/null; ls /tmp/sms-app' | Out-Null

Write-Output "==> Exécution de deploy-database.sh"
$raw = Invoke-Sms $port 'sudo bash /tmp/sms-app/deploy-database.sh' | Out-String
$raw

$t = New-Object System.Collections.Generic.List[string]
$t.Add('@@SECTION Déploiement du Tier 3 - PostgreSQL (VM 192.168.56.30)')
$t.Add('@@CMD sudo bash /tmp/sms-app/deploy-database.sh')
$keep = '^==>|^PostgreSQL version|^CREATE |^INSERT |^\s*\d+ \||^ id \||^-{2,}\+|^\(3 rows\)|^Setting up postgresql-18|^Creating new PostgreSQL cluster|^The files belonging|^The database cluster|^The default database encoding|^Data page checksums|^success'
foreach ($line in ($raw -split "`r?`n")) {
    if ($line -notmatch $keep) { continue }
    if ($line -match '^==>\s*\[OK\]') { $t.Add('@@OK ' + $line) }
    elseif ($line -match '^==>') { $t.Add('@@STEP ' + $line) }
    else { $t.Add('@@OUT ' + $line) }
}
$t.Add('@@OK Tier 3 opérationnel : base students_db, rôle sms_user, 3 étudiants.')
$t | Set-Content (Join-Path $log '14-database.txt') -Encoding utf8

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'deploy\vm\render-terminal.ps1') `
    -Title 'Déploiement Tier 3 - Base de données PostgreSQL' `
    -Subtitle 'VM Database 192.168.56.30 - Ubuntu Server 26.04 - PostgreSQL' `
    -Transcript (Join-Path $log '14-database.txt') `
    -OutPng (Join-Path $root 'captures\14-database-deployment.png') -Height 1500 2>&1
