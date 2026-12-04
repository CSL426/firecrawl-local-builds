# Install or update firecrawl-local from this repo's latest release.
#   powershell -ExecutionPolicy Bypass -File install.ps1            install or update now
#   powershell -ExecutionPolicy Bypass -File install.ps1 -Schedule  also add a daily scheduled task
param([switch]$Schedule)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Repo = 'CSL426/firecrawl-local-builds'
$Dir = Join-Path $env:LOCALAPPDATA 'firecrawl-local'
$Exe = Join-Path $Dir 'firecrawl-local.exe'

# releases/latest 轉址到 .../tag/vX.Y.Z,不用 API 也不吃 rate limit
$req = [System.Net.HttpWebRequest]::Create("https://github.com/$Repo/releases/latest")
$req.AllowAutoRedirect = $false
$resp = $req.GetResponse()
$location = $resp.Headers['Location']
$resp.Close()
if ($location -notmatch '/tag/v(\d+\.\d+\.\d+)$') { throw "could not read the latest release" }
$latest = $Matches[1]

$current = ''
if (Test-Path $Exe) { $current = ((& $Exe --version) -split ' ')[1] }

if ($current -ne $latest) {
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("firecrawl-local-" + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $name = "firecrawl-local-$latest-windows-x64.zip"
        $base = "https://github.com/$Repo/releases/download/v$latest"
        Invoke-WebRequest -UseBasicParsing -Uri "$base/$name" -OutFile (Join-Path $tmp $name)
        Invoke-WebRequest -UseBasicParsing -Uri "$base/SHA256SUMS" -OutFile (Join-Path $tmp 'SHA256SUMS')
        $line = Get-Content (Join-Path $tmp 'SHA256SUMS') | Where-Object { $_ -match " $([regex]::Escape($name))$" }
        $want = ($line -split ' ')[0]
        $got = (Get-FileHash -Algorithm SHA256 (Join-Path $tmp $name)).Hash.ToLower()
        if (-not $want -or $want -ne $got) { throw "checksum mismatch for $name" }
        Expand-Archive -Path (Join-Path $tmp $name) -DestinationPath $tmp -Force
        New-Item -ItemType Directory -Force -Path $Dir | Out-Null
        Copy-Item -Force (Join-Path $tmp 'firecrawl-local.exe') $Exe
        Write-Output "firecrawl-local $(if ($current) { $current } else { '(none)' }) -> $latest"
    } finally {
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }
} else {
    Write-Output "firecrawl-local $current is the latest"
}

# 使用者層級:PATH 加上安裝目錄;預設不把東西送到 Firecrawl 雲端(上游預設 auto)
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (-not (($userPath -split ';') -contains $Dir)) {
    [Environment]::SetEnvironmentVariable('Path', (($userPath.TrimEnd(';'), $Dir) -join ';').TrimStart(';'), 'User')
    Write-Output "added $Dir to the user PATH (new terminals)"
}
if (-not [Environment]::GetEnvironmentVariable('FIRECRAWL_CLOUD', 'User')) {
    [Environment]::SetEnvironmentVariable('FIRECRAWL_CLOUD', 'off', 'User')
    Write-Output "set FIRECRAWL_CLOUD=off for this user (new terminals)"
}

if ($Schedule) {
    $script = Join-Path $Dir 'install.ps1'
    Copy-Item -Force $PSCommandPath $script
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`""
    $trigger = New-ScheduledTaskTrigger -Daily -At '04:23'
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable
    Register-ScheduledTask -TaskName 'firecrawl-local update' -Action $action -Trigger $trigger `
        -Settings $settings -Force | Out-Null
    Write-Output "daily update scheduled (task: firecrawl-local update)"
}
