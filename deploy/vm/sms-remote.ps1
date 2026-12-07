# Reusable SSH helpers for the SMS VMs (dot-source this file).
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
try { $OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$script:Plink = 'C:\Program Files\PuTTY\plink.exe'
$script:Pscp  = 'C:\Program Files\PuTTY\pscp.exe'
$script:SmsPw = 'Sms_2026!'
$script:Fingerprints = @{}

function Get-SmsFingerprint([int]$Port) {
    if ($script:Fingerprints.ContainsKey($Port)) { return $script:Fingerprints[$Port] }
    $o = & $script:Plink -ssh -P $Port -l sms -pw $script:SmsPw -batch 127.0.0.1 'true' 2>&1 | Out-String
    if ($o -match '(ssh-ed25519 \d+ SHA256:[A-Za-z0-9+/=]+)') {
        $script:Fingerprints[$Port] = $Matches[1]
        return $Matches[1]
    }
    throw "Impossible de récupérer l'empreinte SSH sur le port $Port : $o"
}

function Invoke-Sms([int]$Port, [string]$Command) {
    $fp = Get-SmsFingerprint $Port
    & $script:Plink -ssh -P $Port -l sms -pw $script:SmsPw -hostkey $fp -batch 127.0.0.1 $Command 2>&1
}

function Send-SmsFile([int]$Port, [string]$Local, [string]$Remote) {
    $fp = Get-SmsFingerprint $Port
    & $script:Pscp -P $Port -pw $script:SmsPw -hostkey $fp $Local "sms@127.0.0.1:$Remote" 2>&1
}

function Send-SmsTree([int]$Port, [string]$LocalDir, [string]$RemoteDir) {
    $fp = Get-SmsFingerprint $Port
    & $script:Pscp -P $Port -pw $script:SmsPw -hostkey $fp -r $LocalDir "sms@127.0.0.1:$RemoteDir" 2>&1
}
