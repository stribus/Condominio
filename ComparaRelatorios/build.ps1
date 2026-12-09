# Compila o ComparaRelatorios em Win64 com dcc64, usando o Library Path Win64
# do IDE (EnvOptions.proj): FastReport, JVCL etc.
# Uso: pwsh -File ComparaRelatorios\build.ps1
$ErrorActionPreference = 'Stop'
$bds  = 'C:\Program Files (x86)\Embarcadero\Studio\23.0'
$here = $PSScriptRoot
$out  = Join-Path $here 'Win64'
Set-Location $here   # dcc64 resolve os caminhos 'in' do .dpr a partir da pasta atual
$env_ = Join-Path $env:APPDATA 'Embarcadero\BDS\23.0\EnvOptions.proj'
[xml]$x = Get-Content $env_
$grupo = $x.Project.PropertyGroup | Where-Object { $_.Condition -match "'Win64'" } | Select-Object -First 1
$vars = @{
  'BDSLIB' = "$bds\lib"; 'Platform' = 'win64'; 'BDS' = $bds
  'BDSUSERDIR' = [Environment]::GetFolderPath('MyDocuments') + '\Embarcadero\Studio\23.0'
  'BDSCOMMONDIR' = "$env:PUBLIC\Documents\Embarcadero\Studio\23.0"
}
$caminhos = foreach ($p in ($grupo.DelphiLibraryPath -split ';')) {
  foreach ($k in $vars.Keys) { $p = $p.Replace("`$($k)", $vars[$k]) }
  if ($p -and $p -notmatch '\$\(' -and (Test-Path $p)) { $p }
}
$lib = ($caminhos -join ';')
New-Item -ItemType Directory -Force (Join-Path $out 'dcu') | Out-Null
& "$bds\bin\dcc64.exe" -Q `
  '-NSWinapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win;System;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell' `
  "-U$lib" "-I$lib" "-R$lib" `
  "-E$out" "-NU$out\dcu" `
  (Join-Path $here 'ComparaRelatorios.dpr')
if ($LASTEXITCODE -ne 0) { throw "dcc64 falhou ($LASTEXITCODE)" }
Write-Host "OK: $out\ComparaRelatorios.exe"
