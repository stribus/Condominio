# Compila o VerificaSQL em Win64 (Release) com dcc64.
# Uso: pwsh -File VerificaSQL\build.ps1
$ErrorActionPreference = 'Stop'
$bds  = 'C:\Program Files (x86)\Embarcadero\Studio\23.0'
$here = $PSScriptRoot
$out  = Join-Path $here 'Win64'
Set-Location $here   # dcc64 resolve os caminhos 'in' do .dpr a partir da pasta atual
New-Item -ItemType Directory -Force (Join-Path $out 'dcu') | Out-Null
& "$bds\bin\dcc64.exe" -B -Q `
  '-NSWinapi;System.Win;Data.Win;System;Xml;Data' `
  "-U$bds\lib\win64\release" "-R$bds\lib\win64\release" `
  "-E$out" "-NU$out\dcu" `
  (Join-Path $here 'VerificaSQL.dpr')
if ($LASTEXITCODE -ne 0) { throw "dcc64 falhou ($LASTEXITCODE)" }
Write-Host "OK: $out\VerificaSQL.exe"
