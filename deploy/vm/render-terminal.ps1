# Render a terminal-style transcript to a PNG screenshot.
# Transcript markers (one per line):
#   @@SECTION <text>   -> section heading
#   @@CMD <text>       -> command typed at the prompt
#   @@STEP <text>      -> progress step (==> ...)
#   @@OK <text>        -> success line
#   @@WARN <text>      -> warning line
#   @@OUT <text>       -> plain output
param(
    [Parameter(Mandatory = $true)][string]$Title,
    [Parameter(Mandatory = $true)][string]$Subtitle,
    [Parameter(Mandatory = $true)][string]$Transcript,
    [Parameter(Mandatory = $true)][string]$OutPng,
    [int]$Width = 1280,
    [int]$Height = 1800
)

$ErrorActionPreference = 'Stop'

function ConvertTo-HtmlText([string]$s) {
    return $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
}

$body = New-Object System.Text.StringBuilder
$lines = Get-Content -Path $Transcript -Encoding UTF8
foreach ($raw in $lines) {
    $line = $raw
    if ($line -match '^@@SECTION\s?(.*)$') {
        [void]$body.AppendLine('<h2>' + (ConvertTo-HtmlText $Matches[1]) + '</h2>')
    }
    elseif ($line -match '^@@CMD\s?(.*)$') {
        $cmd = ConvertTo-HtmlText $Matches[1]
        [void]$body.AppendLine('<div class="line"><span class="prompt">sms@vm:~$</span> <span class="cmd">' + $cmd + '</span></div>')
    }
    elseif ($line -match '^@@STEP\s?(.*)$') {
        [void]$body.AppendLine('<div class="line step">' + (ConvertTo-HtmlText $Matches[1]) + '</div>')
    }
    elseif ($line -match '^@@OK\s?(.*)$') {
        [void]$body.AppendLine('<div class="line ok">' + (ConvertTo-HtmlText $Matches[1]) + '</div>')
    }
    elseif ($line -match '^@@WARN\s?(.*)$') {
        [void]$body.AppendLine('<div class="line warn">' + (ConvertTo-HtmlText $Matches[1]) + '</div>')
    }
    elseif ($line -match '^@@OUT\s?(.*)$') {
        [void]$body.AppendLine('<div class="line out">' + (ConvertTo-HtmlText $Matches[1]) + '</div>')
    }
    elseif ($line.Trim() -eq '') {
        [void]$body.AppendLine('<div class="line">&nbsp;</div>')
    }
    else {
        [void]$body.AppendLine('<div class="line out">' + (ConvertTo-HtmlText $line) + '</div>')
    }
}

$html = @"
<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><title>$Title</title>
<style>
  :root { color-scheme: dark; }
  * { box-sizing: border-box; }
  body { margin:0; padding:28px; background:#0b1020; color:#d7e0f5;
    font-family: Consolas, "Cascadia Mono", "Courier New", monospace; font-size:13.5px; line-height:1.5; }
  .window { max-width:1180px; margin:0 auto; background:#0f1730; border:1px solid #22305a;
    border-radius:12px; overflow:hidden; box-shadow:0 20px 60px rgba(0,0,0,.45); }
  .titlebar { display:flex; align-items:center; gap:8px; padding:12px 16px; background:#131d3a;
    border-bottom:1px solid #22305a; }
  .dot { width:12px; height:12px; border-radius:50%; }
  .red{background:#ff5f57}.yellow{background:#febc2e}.green{background:#28c840}
  .title { margin-left:10px; color:#8ea2c8; font-size:12px; }
  .content { padding:20px 24px 26px; }
  h1 { font-size:17px; margin:0 0 4px; color:#fff; }
  .sub { color:#8ea2c8; font-size:12px; margin-bottom:18px; }
  h2 { font-size:12px; text-transform:uppercase; letter-spacing:.08em; color:#6ea8ff;
    margin:22px 0 8px; border-left:3px solid #2f6fed; padding-left:10px; }
  .line { white-space:pre-wrap; word-break:break-word; }
  .prompt { color:#28c840; }
  .cmd { color:#e6edf7; }
  .out { color:#9fb0d0; }
  .step { color:#6ea8ff; }
  .ok { color:#4ade80; }
  .warn { color:#febc2e; }
</style></head>
<body><div class="window">
  <div class="titlebar"><span class="dot red"></span><span class="dot yellow"></span><span class="dot green"></span>
    <span class="title">$Title</span></div>
  <div class="content">
    <h1>$Title</h1>
    <div class="sub">$Subtitle</div>
$($body.ToString())
  </div>
</div></body></html>
"@

$tmpDir = Join-Path $env:TEMP 'sms-render'
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
$htmlPath = Join-Path $tmpDir ([Guid]::NewGuid().ToString() + '.html')
Set-Content -Path $htmlPath -Value $html -Encoding utf8

$outDir = Split-Path -Parent $OutPng
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Force -Path $outDir | Out-Null }

$chrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
$profile = Join-Path $tmpDir ('profile-' + [Guid]::NewGuid().ToString())
$url = ([System.Uri]$htmlPath).AbsoluteUri
$chromeLog = Join-Path $tmpDir ('chrome-' + [Guid]::NewGuid().ToString() + '.log')
& $chrome --headless=new --disable-gpu --no-sandbox --hide-scrollbars --no-first-run `
    "--user-data-dir=$profile" "--window-size=$Width,$Height" "--screenshot=$OutPng" $url *> $chromeLog
# Chrome may flush the screenshot slightly after returning.
for ($i = 0; $i -lt 20 -and -not (Test-Path $OutPng); $i++) { Start-Sleep -Milliseconds 500 }
if (-not (Test-Path $OutPng)) {
    Write-Output (Get-Content $chromeLog -Tail 20)
    throw "Screenshot failed: $OutPng"
}
Start-Sleep -Milliseconds 500
Write-Output "Capture: $OutPng ($((Get-Item $OutPng).Length) bytes)"
