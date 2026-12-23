param(
    [Parameter(Mandatory = $true)]
    [string]$FactorioPath
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $FactorioPath -PathType Leaf)) {
    throw "Factorio executable not found: $FactorioPath"
}

$repository = Split-Path -Parent $PSScriptRoot
$dataPath = [IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $FactorioPath) '..\..\data'))
if (-not (Test-Path -LiteralPath (Join-Path $dataPath 'space-age') -PathType Container)) {
    throw "Space Age is required but is not installed at: $dataPath"
}

$testRoot = Join-Path $PSScriptRoot ('run-' + [Guid]::NewGuid().ToString('N'))
$modDirectory = Join-Path $testRoot 'mods'
$testMod = Join-Path $modDirectory 'cargo-pad-allow'
$userData = Join-Path $testRoot 'user-data'
$scenario = Join-Path $userData 'scenarios\cargo-pad-allow-tests'
New-Item -ItemType Directory -Path $testMod, $scenario, (Join-Path $userData 'saves') | Out-Null

foreach ($file in @('info.json', 'thumbnail.png')) {
    Copy-Item -LiteralPath (Join-Path $repository $file) -Destination $testMod
}
Copy-Item -LiteralPath (Join-Path $repository 'locale') -Destination $testMod -Recurse
Copy-Item -LiteralPath (Join-Path $repository 'control.lua') -Destination (Join-Path $testMod 'pickups.lua')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'scenario\mod-control.lua') -Destination (Join-Path $testMod 'control.lua')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'scenario\unit-tests.lua') -Destination $testMod
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'scenario\control.lua') -Destination $scenario

@('[path]', ('read-data=' + $dataPath), ('write-data=' + $userData)) |
    Set-Content -LiteralPath (Join-Path $testRoot 'config.ini') -Encoding ASCII
$mods = @(@{ name = 'base'; enabled = $true }, @{ name = 'cargo-pad-allow'; enabled = $true })
foreach ($name in @('elevated-rails', 'quality', 'recycler', 'space-age')) {
    if (Test-Path -LiteralPath (Join-Path $dataPath $name) -PathType Container) {
        $mods += @{ name = $name; enabled = $true }
    }
}
@{ mods = $mods } | ConvertTo-Json -Depth 4 |
    Set-Content -LiteralPath (Join-Path $modDirectory 'mod-list.json') -Encoding ASCII

function Invoke-FactorioCheck([string]$Argument, [string]$Value, [string]$Marker) {
    $arguments = @(
        '--config', ('"' + (Join-Path $testRoot 'config.ini') + '"'),
        '--mod-directory', ('"' + $modDirectory + '"'),
        $Argument, ('"' + $Value + '"'),
        '--test-arg', 'pickup-controls',
        '--test-ticks', '5000',
        '--disable-audio'
    )
    $process = Start-Process -FilePath $FactorioPath -ArgumentList $arguments -Wait -PassThru `
        -RedirectStandardOutput (Join-Path $testRoot 'stdout.txt') `
        -RedirectStandardError (Join-Path $testRoot 'stderr.txt')
    $logPath = Join-Path $userData 'factorio-current.log'
    if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $logPath) -or
        -not (Select-String -LiteralPath $logPath -SimpleMatch $Marker -Quiet)) {
        foreach ($path in @($logPath, (Join-Path $testRoot 'stderr.txt'))) {
            if (Test-Path -LiteralPath $path) { Get-Content -LiteralPath $path -Tail 35 }
        }
        throw "Factorio tests failed. Test files retained at: $testRoot"
    }
    Select-String -LiteralPath $logPath -SimpleMatch 'CARGO_PAD_LOGISTICS_TEST:', $Marker |
        ForEach-Object { $_.Line }
}

Invoke-FactorioCheck '--test-scenario' 'cargo-pad-allow-tests' 'CARGO_PAD_LOGISTICS_TESTS_PASSED'
$save = Join-Path $userData 'saves\cargo-pad-allow-tests.zip'
$serverSettings = Join-Path $testRoot 'server-settings.json'
$serverSettingsValues = Get-Content -LiteralPath (Join-Path $dataPath 'server-settings.example.json') -Raw |
    ConvertFrom-Json
$serverSettingsValues.name = 'Cargo pickup persistence test'
$serverSettingsValues.description = 'Isolated automated save/reload test.'
$serverSettingsValues.visibility.public = $false
$serverSettingsValues.visibility.lan = $false
$serverSettingsValues.auto_pause = $false
$serverSettingsValues.require_user_verification = $false
$serverSettingsValues.username = ''
$serverSettingsValues.password = ''
$serverSettingsValues.token = ''
$serverSettingsValues | ConvertTo-Json -Depth 8 |
    Set-Content -LiteralPath $serverSettings -Encoding ASCII
$socket = [Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Loopback, 0))
$port = $socket.Client.LocalEndPoint.Port
$socket.Dispose()
$arguments = @(
    '--config', ('"' + (Join-Path $testRoot 'config.ini') + '"'),
    '--mod-directory', ('"' + $modDirectory + '"'),
    '--start-server-load-scenario', 'cargo-pad-allow-tests',
    '--server-settings', ('"' + $serverSettings + '"'),
    '--bind', '127.0.0.1',
    '--port', [string]$port,
    '--disable-audio'
)
$server = Start-Process -FilePath $FactorioPath -ArgumentList $arguments -PassThru `
    -RedirectStandardOutput (Join-Path $testRoot 'server-stdout.txt') `
    -RedirectStandardError (Join-Path $testRoot 'server-stderr.txt')
try {
    $deadline = [DateTime]::UtcNow.AddSeconds(45)
    while (-not (Test-Path -LiteralPath $save -PathType Leaf)) {
        $server.Refresh()
        if ($server.HasExited -or [DateTime]::UtcNow -ge $deadline) {
            foreach ($path in @((Join-Path $userData 'factorio-current.log'), (Join-Path $testRoot 'server-stderr.txt'))) {
                if (Test-Path -LiteralPath $path) { Get-Content -LiteralPath $path -Tail 35 }
            }
            throw "The localhost server did not create the persistence save. Test files retained at: $testRoot"
        }
        Start-Sleep -Milliseconds 200
    }
} finally {
    $server.Refresh()
    if (-not $server.HasExited) {
        Stop-Process -Id $server.Id -Force
        $server.WaitForExit()
    }
}
Invoke-FactorioCheck '--test-save' $save 'CARGO_PAD_LOGISTICS_RELOAD_PASSED'
Write-Output 'Cargo pad allow tests passed.'
Remove-Item -LiteralPath $testRoot -Recurse -Force
