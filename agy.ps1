param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$Prompt,
    [int]$TimeoutSeconds = 300,
    [switch]$SkipHealthcheck
)

$ErrorActionPreference = 'Stop'
$skillDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$healthcheckFile = Join-Path $skillDir '.healthcheck'
$healthcheckMaxAgeSec = 24 * 60 * 60

function Find-AgyBinary {
    $candidates = @(
        "$env:LOCALAPPDATA\agy\bin\agy.exe",
        "$env:USERPROFILE\.agy\bin\agy.exe"
    )
    foreach ($c in $candidates) { if (Test-Path $c) { return $c } }
    $cmd = Get-Command agy.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Invoke-Agy {
    param([string]$ThePrompt, [int]$Timeout)

    $transcript = Join-Path $env:TEMP "agy_$(Get-Random).txt"
    $promptB64  = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($ThePrompt))
    $inner = @"
`$env:PATH = [Environment]::GetEnvironmentVariable('PATH','User') + ';' + [Environment]::GetEnvironmentVariable('PATH','Machine')
`$p = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('$promptB64'))
Start-Transcript -Path '$transcript' | Out-Null
& agy --dangerously-skip-permissions -p `$p
Stop-Transcript | Out-Null
"@

    $proc = Start-Process powershell.exe `
        -ArgumentList '-NoProfile','-Command',$inner `
        -WindowStyle Hidden -PassThru

    if (-not $proc.WaitForExit($Timeout * 1000)) {
        $proc.Kill()
        return $null
    }
    if (-not (Test-Path $transcript)) { return $null }

    $content = Get-Content $transcript -Raw -Encoding UTF8
    Remove-Item $transcript -ErrorAction SilentlyContinue

    $blocks = $content -split '(?m)^\*{20,}\s*$'
    if ($blocks.Count -lt 3) { return $null }
    return $blocks[2].Trim()
}

# --- 1. Binary check ---
$agy = Find-AgyBinary
if (-not $agy) {
    Write-Error @"
agy CLI nicht gefunden.

Install (Windows):
  irm https://antigravity.google/cli/install.ps1 | iex

Danach einmal in einem normalen PowerShell-Fenster 'agy' starten und einloggen.
"@
    exit 2
}

# --- 2. Healthcheck (nur ab und zu) ---
$needProbe = $true
if ((Test-Path $healthcheckFile) -and -not $SkipHealthcheck) {
    try {
        $last = [int64](Get-Content $healthcheckFile -ErrorAction Stop)
        $now  = [int64](Get-Date -UFormat %s)
        if (($now - $last) -lt $healthcheckMaxAgeSec) { $needProbe = $false }
    } catch { $needProbe = $true }
}

if ($needProbe -and -not $SkipHealthcheck) {
    $probe = Invoke-Agy -ThePrompt "Antworte nur mit: OK" -Timeout 30
    if ([string]::IsNullOrWhiteSpace($probe)) {
        Write-Error @"
agy ist installiert, antwortet aber nicht (Auth fehlt?).

Bitte einmal in einem ganz normalen PowerShell-Fenster 'agy' starten,
mit deinem Google-Konto einloggen, dann nochmal probieren.
"@
        exit 3
    }
    [int64](Get-Date -UFormat %s) | Out-File -FilePath $healthcheckFile -Encoding ascii
}

# --- 3. Eigentlicher Prompt ---
$answer = Invoke-Agy -ThePrompt $Prompt -Timeout $TimeoutSeconds
if ([string]::IsNullOrWhiteSpace($answer)) {
    Write-Error "agy hat geantwortet, aber das Transcript war leer (Timeout nach $TimeoutSeconds s?)."
    exit 4
}
$answer
