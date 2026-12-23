$ErrorActionPreference = 'Stop'
$info = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'info.json') -Raw | ConvertFrom-Json
$packageName = $info.name + '_' + $info.version
$zipPath = Join-Path $PSScriptRoot ($packageName + '.zip')
$modsDirectory = Join-Path $env:APPDATA 'Factorio\mods'
foreach ($folder in @($info.name, $packageName)) {
    if (Test-Path -LiteralPath (Join-Path $modsDirectory $folder) -PathType Container) {
        throw "An unpacked copy of this mod exists in $modsDirectory. Move it out before installing the ZIP."
    }
}

Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$temporaryZip = Join-Path ([IO.Path]::GetTempPath()) ($packageName + '-' + [Guid]::NewGuid().ToString('N') + '.zip')
try {
    $archive = [IO.Compression.ZipFile]::Open($temporaryZip, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in @('info.json', 'control.lua', 'README.md', 'changelog.txt', 'LICENSE', 'ARTWORK_NOTICE.txt', 'thumbnail.png', 'locale\en\cargo-pad-allow.cfg')) {
            [IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $archive,
                (Join-Path $PSScriptRoot $file),
                ($packageName + '/' + $file.Replace('\', '/')),
                [IO.Compression.CompressionLevel]::Optimal
            ) | Out-Null
        }
    } finally {
        $archive.Dispose()
    }
    Copy-Item -LiteralPath $temporaryZip -Destination $zipPath -Force
    New-Item -ItemType Directory -Path $modsDirectory -Force | Out-Null
    $installedZip = Join-Path $modsDirectory ($packageName + '.zip')
    Copy-Item -LiteralPath $temporaryZip -Destination $installedZip -Force
    Write-Output "Project ZIP: $zipPath"
    Write-Output "Factorio mods ZIP: $installedZip"
} finally {
    if (Test-Path -LiteralPath $temporaryZip) {
        Remove-Item -LiteralPath $temporaryZip
    }
}
