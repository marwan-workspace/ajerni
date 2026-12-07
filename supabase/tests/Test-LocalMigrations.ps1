param(
    [Parameter(Mandatory)]
    [string]$PostgresBin,
    [ValidateRange(1024,65535)]
    [int]$Port = 55494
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
$fixture = "postgresql://fixture_admin@127.0.0.1:${Port}/postgres"
$started = $false

New-Item -ItemType Directory -Path $scratch | Out-Null
try {
    & $initDb -D $dataPath --username=fixture_admin --auth=trust --encoding=UTF8 --no-locale
    if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL fixture initialization failed' }
    & $controller -D $dataPath -l $serverLog -o "-p $Port -h 127.0.0.1" -w -t 10 start
    if ($LASTEXITCODE -ne 0) {
        if (Test-Path -LiteralPath $serverLog) { Get-Content -LiteralPath $serverLog -Tail 20 }
        throw 'PostgreSQL fixture startup failed'
    }
    $started = $true

    $files = @((Join-Path $PSScriptRoot 'fixture-auth.sql'), (Join-Path $PSScriptRoot 'fixture-storage.sql'))
    $files += Join-Path $PSScriptRoot '../schema.sql'
    $files += Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot '../migrations') -File -Filter '*.sql' |
        Sort-Object Name | Select-Object -ExpandProperty FullName
    $files += Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter 'g*-*.sql' |
        Sort-Object Name | Select-Object -ExpandProperty FullName
    foreach ($file in $files) {
        Write-Output (Split-Path -Leaf $file)
        $output = & $psql -X -q -v ON_ERROR_STOP=1 -d $fixture -f $file
        if ($LASTEXITCODE -ne 0) { $output | Write-Output; throw 'Fixture SQL failed' }
    }
    & node (Join-Path $PSScriptRoot 'verify-state-races.cjs') --psql $psql $fixture
    if ($LASTEXITCODE -ne 0) { throw 'Concurrent fixture audit failed' }
    Write-Output 'Migration replay and PostgreSQL fixture suites passed.'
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
