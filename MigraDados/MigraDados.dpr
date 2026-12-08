program MigraDados;

{ Migra os dados do DADOS.FDB (Firebird 3) para o PostgreSQL e valida.
  Win64: usa o Firebird 3 embarcado x64 e a libpq x64.

  Uso:
    MigraDados --fdb=C:\caminho\DADOS.FDB --pg-banco=condominio
               [--fb-dir=C:\Program Files\Firebird\Firebird_3_0]
               [--pq-dir=C:\Program Files\PostgreSQL\17\bin]
               [--pg-servidor=127.0.0.1] [--pg-porta=5433]
               [--pg-usuario=postgres] [--pg-senha=...]
               [--log=MigraDados.log] [--so-validar]

  O banco PostgreSQL de destino precisa existir, com o Database.pg.sql
  aplicado e as tabelas vazias.

  Retorno: 0 = migrado e idêntico; 1 = diferenças na validação; 2 = erro. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  FireDAC.ConsoleUI.Wait,
  UMigraDados in 'UMigraDados.pas';

function Arg(const ANome, APadrao: string): string;
var
  I: Integer;
  Prefixo: string;
begin
  Prefixo := '--' + ANome + '=';
  for I := 1 to ParamCount do
    if ParamStr(I).StartsWith(Prefixo, True) then
      Exit(ParamStr(I).Substring(Length(Prefixo)));
  Result := APadrao;
end;

function Flag(const ANome: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), '--' + ANome) then
      Exit(True);
  Result := False;
end;

var
  Cfg: TConfigMigracao;
  M: TMigrador;
begin
  SetConsoleOutputCP(CP_UTF8);
  SetTextCodePage(Output, CP_UTF8);
  try
    Cfg.ArquivoFDB := Arg('fdb', '');
    Cfg.PastaFirebird := Arg('fb-dir', 'C:\Program Files\Firebird\Firebird_3_0');
    Cfg.PastaLibPq := Arg('pq-dir', 'C:\Program Files\PostgreSQL\17\bin');
    Cfg.PgServidor := Arg('pg-servidor', '127.0.0.1');
    Cfg.PgPorta := StrToInt(Arg('pg-porta', '5433'));
    Cfg.PgBanco := Arg('pg-banco', '');
    Cfg.PgUsuario := Arg('pg-usuario', 'postgres');
    Cfg.PgSenha := Arg('pg-senha', '');
    Cfg.ArquivoLog := Arg('log', ChangeFileExt(ParamStr(0), '.log'));
    Cfg.SoValidar := Flag('so-validar');

    if (Cfg.ArquivoFDB = '') or (Cfg.PgBanco = '') then
    begin
      Writeln('Uso: MigraDados --fdb=<DADOS.FDB> --pg-banco=<banco> [opções]');
      Writeln('Veja o cabeçalho de MigraDados.dpr para as opções.');
      ExitCode := 2;
      Exit;
    end;
    if not FileExists(Cfg.ArquivoFDB) then
      raise Exception.CreateFmt('Arquivo não encontrado: %s', [Cfg.ArquivoFDB]);

    M := TMigrador.Create(Cfg);
    try
      ExitCode := M.Executar;
    finally
      M.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('ERRO: ', E.ClassName, ': ', E.Message);
      ExitCode := 2;
    end;
  end;
end.
