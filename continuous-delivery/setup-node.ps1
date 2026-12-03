# Makes the Node.js major version from builder.json (variables.node_version) available and prints the folder holding node.exe.
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$want = [string](Get-Content -Raw (Join-Path $root 'builder.json') | ConvertFrom-Json).variables.node_version

function Get-NodeMajor {
    $node = Get-Command node -ErrorAction SilentlyContinue
    if (-not $node) { return $null }
    return (& node -p 'process.versions.node.split(".")[0]').Trim()
}

if ((Get-NodeMajor) -eq $want) {
    [Console]::Error.WriteLine("Node.js $(node -v) is already installed, using it.")
    Write-Output (Split-Path -Parent (Get-Command node).Source)
    exit 0
}

[Console]::Error.WriteLine("Installing Node.js $want from nodejs.org.")
$baseUrl = "https://nodejs.org/dist/latest-v$want.x"
$work = Join-Path $env:TEMP "node-setup-$want"
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
New-Item -ItemType Directory -Path $work | Out-Null

$shasums = (Invoke-WebRequest -UseBasicParsing "$baseUrl/SHASUMS256.txt").Content
$line = ($shasums -split "`n") | Where-Object { $_ -match "node-v$want\.[0-9.]+-win-x64\.zip$" } | Select-Object -First 1
$hash, $zip = ($line.Trim() -split '\s+')
Invoke-WebRequest -UseBasicParsing "$baseUrl/$zip" -OutFile (Join-Path $work $zip)
if ((Get-FileHash -Algorithm SHA256 (Join-Path $work $zip)).Hash -ne $hash.ToUpper()) {
    throw "Checksum mismatch for $zip."
}

$installRoot = Join-Path $env:SystemDrive 'nodejs'
Expand-Archive -Path (Join-Path $work $zip) -DestinationPath $installRoot -Force
$nodeDir = Join-Path $installRoot ($zip -replace '\.zip$', '')
Remove-Item -Recurse -Force $work

$env:PATH = "$nodeDir;$env:PATH"
if ((Get-NodeMajor) -ne $want) {
    throw "Node.js $want setup failed."
}
[Console]::Error.WriteLine("Using Node.js $(node -v) from $nodeDir.")
Write-Output $nodeDir
