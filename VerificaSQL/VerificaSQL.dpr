program VerificaSQL;

{ Abre no PostgreSQL o SQL de todos os .dfm do pcondominios e confere os
  campos persistentes (F3 do plano de migração, item E1). Não grava nada.

  Uso:
    VerificaSQL [--fontes=<pasta dos .dfm>] [--pg-banco=condominio_mig]
                [--pq-dir=C:\Program Files\PostgreSQL\17\bin]
                [--pg-servidor=127.0.0.1] [--pg-porta=5432]
                [--pg-usuario=postgres] [--pg-senha=...]
                [--relatorio=VerificaSQL.txt] [--filtro=<trecho de arquivo.componente>]

  Sem --pg-senha a libpq usa o pgpass.conf (%APPDATA%\postgresql\pgpass.conf).
  --fontes padrão: dois níveis acima do .exe (VerificaSQL\Win64 -> raiz do repo).
  Código de saída: 0 = sem erros, 1 = há erros de SQL ou de abertura,
  2 = falha geral (conexão, argumentos). }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  FireDAC.ConsoleUI.Wait,
  UMapeamentoPg in '..\UMapeamentoPg.pas',
  UVerificaSQL in 'UVerificaSQL.pas';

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

var
  Cfg: TConfigVerifica;
begin
  SetConsoleOutputCP(CP_UTF8);
  SetTextCodePage(Output, CP_UTF8);
  try
    Cfg.PastaFontes := ExpandFileName(Arg('fontes',
      ExtractFilePath(ParamStr(0)) + '..\..'));
    Cfg.PastaLibPq := Arg('pq-dir', 'C:\Program Files\PostgreSQL\17\bin');
    Cfg.PgServidor := Arg('pg-servidor', '127.0.0.1');
    Cfg.PgPorta := StrToInt(Arg('pg-porta', '5432'));
    Cfg.PgBanco := Arg('pg-banco', 'condominio_mig');
    Cfg.PgUsuario := Arg('pg-usuario', 'postgres');
    Cfg.PgSenha := Arg('pg-senha', '');
    Cfg.ArquivoRelatorio := Arg('relatorio', ChangeFileExt(ParamStr(0), '.txt'));
    Cfg.Filtro := Arg('filtro', '');
    ExitCode := Verificar(Cfg);
  except
    on E: Exception do
    begin
      Writeln('ERRO: ', E.ClassName, ': ', E.Message);
      ExitCode := 2;
    end;
  end;
end.
