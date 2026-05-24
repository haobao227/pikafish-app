$ErrorActionPreference = "Stop"

$ServerDir = Resolve-Path (Join-Path $PSScriptRoot "..\..")
Set-Location $ServerDir

npm run deploy:preflight
node dist/index.js
