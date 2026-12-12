# Dot-source from the repository root before running local Ajerni checks.
$ajerniRoot = (Resolve-Path -LiteralPath "$PSScriptRoot\..").Path
$ajerniTools = Join-Path $ajerniRoot '.ajerni-tools'
if (Test-Path -LiteralPath $ajerniTools) {
  # flutter.bat expands parentheses in SDK paths as command syntax.
  $shortTools = (New-Object -ComObject Scripting.FileSystemObject).GetFolder($ajerniTools).ShortPath
  $directories = @('node-v24.24.0-win-x64','flutter-3.41.9\bin','supabase-cli-3.5.0') |
    ForEach-Object { Join-Path $shortTools $_ } |
    Where-Object { Test-Path -LiteralPath $_ }
  $env:PATH = ($directories + @("$env:LOCALAPPDATA\Android\Sdk\platform-tools",$env:PATH)) -join ';'
  if (Test-Path -LiteralPath "$shortTools\pub-cache") {
    $env:PUB_CACHE = "$shortTools\pub-cache"
  }
}
if (!$env:AJERNI_POSTGRES_BIN -and (Test-Path -LiteralPath 'C:\Program Files\PostgreSQL\18\bin\psql.exe')) {
  $env:AJERNI_POSTGRES_BIN = 'C:\Program Files\PostgreSQL\18\bin'
}
