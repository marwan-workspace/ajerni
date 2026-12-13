param(
    [Parameter(Mandatory)]
    [string]$PostgresBin,
    [ValidateRange(1024,65535)]
    [int]$Port
)

$ErrorActionPreference = 'Stop'
$repository = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$bin = (Resolve-Path -LiteralPath $PostgresBin).Path
$suffix = if ($env:OS -eq 'Windows_NT') { '.exe' } else { '' }
$initDb = Join-Path $bin "initdb$suffix"
$controller = Join-Path $bin "pg_ctl$suffix"
$psql = Join-Path $bin "psql$suffix"
$scratch = Join-Path $repository ('.ajerni-local-postgres-' + [guid]::NewGuid())
$dataPath = Join-Path $scratch 'data'
$serverLog = Join-Path $scratch 'server.log'
$started = $false

New-Item -ItemType Directory -Path $scratch | Out-Null
try {
    & $initDb -D $dataPath --username=fixture_admin --auth=trust --encoding=UTF8 --no-locale
    if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL fixture initialization failed' }
    # Windows and Docker can reserve whole port ranges. Ask the OS for a
    # free loopback port just before startup unless a caller supplied one.
    if (-not $PSBoundParameters.ContainsKey('Port')) {
        $probe = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
        try {
            $probe.Start()
            $Port = $probe.LocalEndpoint.Port
        } finally {
            $probe.Stop()
        }
    }
    $fixture = "postgresql://fixture_admin@127.0.0.1:${Port}/postgres"
    & $controller -D $dataPath -l $serverLog -o "-p $Port -h 127.0.0.1" -w -t 10 start
    if ($LASTEXITCODE -ne 0) {
        if (Test-Path -LiteralPath $serverLog) { Get-Content -LiteralPath $serverLog -Tail 20 }
        throw 'PostgreSQL fixture startup failed'
    }
    $started = $true

    & node (Join-Path $PSScriptRoot 'verify-fixtures.mjs') --psql $psql $fixture
    if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL fixture audit failed' }
} finally {
    if ($started -or (Test-Path -LiteralPath (Join-Path $dataPath 'postmaster.pid'))) {
        & $controller -D $dataPath status
        if ($LASTEXITCODE -eq 0) {
            & $controller -D $dataPath -m fast -w stop
            if ($LASTEXITCODE -ne 0) { throw "Fixture server did not stop. Inspect $scratch before removal." }
        } elseif ($LASTEXITCODE -ne 3) {
            throw "Fixture server state is unclear. Inspect $scratch before removal."
        }
    }
    $actual = (Resolve-Path -LiteralPath $scratch).Path
    if ((Split-Path -Parent $actual) -eq $repository -and
        (Split-Path -Leaf $actual) -like '.ajerni-local-postgres-*') {
        Remove-Item -LiteralPath $actual -Recurse -Force
    }
}
