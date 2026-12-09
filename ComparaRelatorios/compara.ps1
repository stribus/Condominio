# Extrai os .dfm da versão Firebird (antes do F3) e roda o ComparaRelatorios.
# Uso: pwsh -File ComparaRelatorios\compara.ps1 -Fdb <cópia do DADOS.FDB> [-FbDir ...] [-PgBanco condominio_f4] [-- outros args]
# O banco -PgBanco precisa ter sido migrado desse mesmo .FDB (MigraDados).
param(
  [Parameter(Mandatory)][string]$Fdb,
  [string]$Ref = '0fe78a2',            # último commit com o SQL do Firebird (F2)
  [string]$FbDir = 'C:\Program Files\Firebird\Firebird_3_0',
  [string]$PgBanco = 'condominio_f4',
  [Parameter(ValueFromRemainingArguments)][string[]]$Extra
)
$ErrorActionPreference = 'Stop'
$raiz = Split-Path $PSScriptRoot -Parent
$exe = Join-Path $PSScriptRoot 'Win64\ComparaRelatorios.exe'
if (-not (Test-Path $exe)) { throw "Compile antes: pwsh -File ComparaRelatorios\build.ps1" }
$dfmFb = Join-Path ([IO.Path]::GetTempPath()) "dfm_fb_$Ref"
if (-not (Test-Path $dfmFb)) {
  $arqs = git -C $raiz ls-tree --name-only $Ref | Where-Object { $_ -like '*.dfm' }
  $zip = "$dfmFb.zip"
  git -C $raiz archive --format=zip -o $zip $Ref -- @arqs
  Expand-Archive $zip $dfmFb
  Remove-Item $zip
}
& $exe "--fdb=$Fdb" "--dfm-fb=$dfmFb" "--fb-dir=$FbDir" "--pg-banco=$PgBanco" @Extra
exit $LASTEXITCODE
