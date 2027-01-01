[CmdletBinding()]
param([string] $OutputDirectory = (Join-Path $PSScriptRoot '..\dist'))

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$projectRoot = Split-Path $PSScriptRoot -Parent
$desktopRoot = Join-Path $projectRoot 'desktop'
$siteRoot = Join-Path $projectRoot 'site'
$outputRoot = [IO.Path]::GetFullPath($OutputDirectory)
$zipPath = Join-Path $outputRoot 'Vanta-Windows.zip'
$temporaryZip = Join-Path $outputRoot ('Vanta-' + [Guid]::NewGuid().ToString('N') + '.zip')
$backupZip = $temporaryZip + '.bak'

if (-not (Test-Path -LiteralPath (Join-Path $desktopRoot 'Start Vanta.cmd') -PathType Leaf)) {
    throw 'The Windows launcher is missing from the desktop directory.'
}

[void][IO.Directory]::CreateDirectory($outputRoot)
try {
    $archive = [IO.Compression.ZipFile]::Open($temporaryZip, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $packageFiles = @('Start Vanta.cmd', 'server.ps1', 'README.txt')
        $packageFiles += Get-ChildItem -LiteralPath (Join-Path $desktopRoot 'app') -File |
            ForEach-Object { 'app/' + $_.Name }
        foreach ($relativePath in $packageFiles) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $archive, (Join-Path $desktopRoot $relativePath), $relativePath
            )
        }
    } finally {
        $archive.Dispose()
    }
    if ([IO.File]::Exists($zipPath)) {
        [IO.File]::Replace($temporaryZip, $zipPath, $backupZip)
    } else {
        [IO.File]::Move($temporaryZip, $zipPath)
    }
} finally {
    if ([IO.File]::Exists($temporaryZip)) { [IO.File]::Delete($temporaryZip) }
    if ([IO.File]::Exists($backupZip)) { [IO.File]::Delete($backupZip) }
}

$template = [IO.File]::ReadAllText((Join-Path $siteRoot 'index.html'))
$orbPath = Join-Path $siteRoot 'orb.webp'
$orbData = [Convert]::ToBase64String([IO.File]::ReadAllBytes($orbPath))
$zipData = [Convert]::ToBase64String([IO.File]::ReadAllBytes($zipPath))
$standalone = $template.Replace('src="orb.webp"', ('src="data:image/webp;base64,' + $orbData + '"'))
$standalone = $standalone.Replace('href="Vanta-Windows.zip"', ('href="data:application/zip;base64,' + $zipData + '"'))
$sitePath = Join-Path $outputRoot 'Vanta.html'
[IO.File]::WriteAllText($sitePath, $standalone, [Text.UTF8Encoding]::new($false))

Get-Item -LiteralPath $sitePath, $zipPath
