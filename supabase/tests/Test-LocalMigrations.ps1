param(
    [Parameter(Mandatory)]
    [string]$PostgresBin,
    [ValidateRange(1024,65535)]
    [int]$Port,
    [switch]$VerifyRestore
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
    if ($VerifyRestore) {
        # This cluster is created above for one test run. Never accept a
        # connection string, archive or restore target from the environment.
        $archive = Join-Path $scratch 'synthetic.backup'
        $restored = "postgresql://fixture_admin@127.0.0.1:${Port}/rehearsal"
        $seed = @'
begin;
select 'ajerni_disposable_fixture'::regnamespace;
insert into auth.users(id,email,email_confirmed_at)
values ('ae790000-0000-4000-8000-000000000001','restore-owner@example.test',now()),
       ('ae790000-0000-4000-8000-000000000002','restore-other@example.test',now());
insert into public.profiles(id,full_name,role)
values ('ae790000-0000-4000-8000-000000000001','Synthetic restore owner','tenant'),
       ('ae790000-0000-4000-8000-000000000002','Other account','tenant');
commit;
'@
        & $psql -Xq -d $fixture -v ON_ERROR_STOP=1 -c $seed
        if ($LASTEXITCODE) { throw 'Could not seed the restore marker' }
        & (Join-Path $bin "pg_dump$suffix") -Fc -d $fixture -f $archive
        if ($LASTEXITCODE) { throw 'Fixture archive failed' }
        & $psql -Xq -d $fixture -v ON_ERROR_STOP=1 -c 'create database rehearsal template template0'
        if ($LASTEXITCODE) { throw 'Could not create the empty restore target' }
        & (Join-Path $bin "pg_restore$suffix") --exit-on-error --single-transaction -d $restored $archive
        if ($LASTEXITCODE) { throw 'Fixture restore failed' }

        $check = @'
begin;
set local role authenticated;
do $$
begin
  if current_database() <> 'rehearsal' then raise exception 'Wrong target'; end if;
  perform set_config('request.jwt.claim.sub','ae790000-0000-4000-8000-000000000001',true);
  if not exists (select from public.profiles where id=auth.uid()
                 and full_name='Synthetic restore owner') then
    raise exception 'Restored owner cannot see the marker';
  end if;
  perform set_config('request.jwt.claim.sub','ae790000-0000-4000-8000-000000000002',true);
  if exists (select from public.profiles where id='ae790000-0000-4000-8000-000000000001') then
    raise exception 'Restored profile exposed to another account';
  end if;
end $$;
rollback;
'@
        & $psql -Xq -d $restored -v ON_ERROR_STOP=1 -c $check
        if ($LASTEXITCODE) { throw 'Restored profile isolation failed' }
        foreach ($test in @('g2b-inspection-evidence.sql','g3-listing-report-appeals.sql',
                'g5-simulated-tenancy.sql','g5-lease-renewal-requests.sql','g6-saved-search-alerts.sql',
                'gp1-reviewer-and-history-boundaries.sql','gp1-signal-evaluation.sql')) {
            Write-Output "Restored database test $test"
            & $psql -Xq -d $restored -v ON_ERROR_STOP=1 -f (Join-Path $PSScriptRoot $test)
            if ($LASTEXITCODE) { throw "Restored fixture failed at $test" }
        }
        Write-Output 'Disposable restore, actor isolation and seven restored fixture suites passed.'
    }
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
