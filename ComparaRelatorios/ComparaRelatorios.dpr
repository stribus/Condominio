program ComparaRelatorios;

{ F4 do plano de migração: confere os relatórios e as consultas do app no
  PostgreSQL.
  1) Compara o resultado de cada TFDQuery dos .dfm: SQL antigo no Firebird
     (--fdb) x SQL atual no PostgreSQL (--pg-banco), sobre a mesma base.
  2) Gera em PDF os relatórios do udtmRelatorios a partir do PostgreSQL.

  Uso (o compara.ps1 prepara os .dfm antigos e chama com estes argumentos):
    ComparaRelatorios --fdb=<cópia do DADOS.FDB migrada> --dfm-fb=<pasta>
        [--fb-dir=C:\Program Files\Firebird\Firebird_3_0]
        [--pq-dir=C:\Program Files\PostgreSQL\17\bin]
        [--pg-servidor=127.0.0.1] [--pg-porta=5432] [--pg-banco=condominio_f4]
        [--pg-usuario=postgres] [--pg-senha=...]
        [--fontes=<pasta dos .dfm atuais>] [--saida=<pasta de saída>]
        [--amostra=10] [--max-cenarios=40] [--filtro=...] [--so-relatorios]

  Sem --pg-senha a libpq usa o pgpass.conf. Grava ComparaRelatorios.txt e os
  PDFs em --saida. Código de saída: 0 = tudo igual, 1 = diferenças ou erros,
  2 = falha geral. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.Phys.PG,
  FireDAC.Phys.PGDef,
  FireDAC.DApt,
  FireDAC.Comp.Client,
  FireDAC.ConsoleUI.Wait,
  UGeral in '..\UGeral.pas',
  UConexao in '..\UConexao.pas',
  UMapeamentoPg in '..\UMapeamentoPg.pas',
  udtmCon in '..\udtmCon.pas' {dtmcon: TDataModule},
  udtmRelatorios in '..\udtmRelatorios.pas' {dtmRelatorios: TDataModule},
  UVerificaSQL in '..\VerificaSQL\UVerificaSQL.pas',
  UComparaDados in 'UComparaDados.pas',
  URenderRelatorios in 'URenderRelatorios.pas';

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
  Rel: TStreamWriter;
  Log: TProc<string>;
  LinkFB: TFDPhysFBDriverLink;
  LinkPG: TFDPhysPgDriverLink;
  FB, PG: TFDConnection;
  Comp: TComparador;
  Saida, FbDir, PqDir, Ini: string;
  Codigo: Integer;
begin
  SetConsoleOutputCP(CP_UTF8);
  SetTextCodePage(Output, CP_UTF8);
  Rel := nil;
  try
    Saida := ExpandFileName(Arg('saida', ExtractFilePath(ParamStr(0)) + 'saida'));
    ForceDirectories(Saida);
    Rel := TStreamWriter.Create(TPath.Combine(Saida, 'ComparaRelatorios.txt'), False, TEncoding.UTF8);
    Log :=
      procedure(AMsg: string)
      begin
        Writeln(AMsg);
        Rel.WriteLine(AMsg);
        Rel.Flush;
      end;

    PqDir := Arg('pq-dir', 'C:\Program Files\PostgreSQL\17\bin');
    SetDllDirectory(PChar(PqDir));

    // config.ini ao lado do .exe para o udtmCon do app (parte 2)
    Ini := '[Condominio]' + sLineBreak +
      'Server=' + Arg('pg-servidor', '127.0.0.1') + sLineBreak +
      'Port=' + Arg('pg-porta', '5432') + sLineBreak +
      'Database=' + Arg('pg-banco', 'condominio_f4') + sLineBreak +
      'User_Name=' + Arg('pg-usuario', 'postgres') + sLineBreak +
      'Password=' + Arg('pg-senha', '') + sLineBreak;
    TFile.WriteAllText(ExtractFilePath(ParamStr(0)) + 'config.ini', Ini, TEncoding.ANSI);

    Codigo := 0;
    if not Flag('so-relatorios') then
    begin
      if (Arg('fdb', '') = '') or (Arg('dfm-fb', '') = '') then
        raise Exception.Create('Informe --fdb e --dfm-fb (ou use --so-relatorios)');
      FbDir := Arg('fb-dir', 'C:\Program Files\Firebird\Firebird_3_0');
      SetEnvironmentVariable('FIREBIRD', PChar(ExcludeTrailingPathDelimiter(FbDir)));
      LinkFB := TFDPhysFBDriverLink.Create(nil);
      LinkPG := TFDPhysPgDriverLink.Create(nil);
      FB := TFDConnection.Create(nil);
      PG := TFDConnection.Create(nil);
      try
        LinkFB.VendorLib := IncludeTrailingPathDelimiter(FbDir) + 'fbclient.dll';
        LinkFB.Embedded := True;
        LinkPG.VendorLib := IncludeTrailingPathDelimiter(PqDir) + 'libpq.dll';
        FB.LoginPrompt := False;
        FB.Params.Add('DriverID=FB');
        FB.Params.Add('Database=' + Arg('fdb', ''));
        FB.Params.Add('User_Name=SYSDBA');
        FB.Params.Add('CharacterSet=WIN1252');
        FB.Params.Add('Protocol=Local');
        FB.TxOptions.ReadOnly := True;
        FB.Connected := True;
        PG.LoginPrompt := False;
        PG.Params.Add('DriverID=PG');
        PG.Params.Add('Server=' + Arg('pg-servidor', '127.0.0.1'));
        PG.Params.Add('Port=' + Arg('pg-porta', '5432'));
        PG.Params.Add('Database=' + Arg('pg-banco', 'condominio_f4'));
        PG.Params.Add('User_Name=' + Arg('pg-usuario', 'postgres'));
        if Arg('pg-senha', '') <> '' then
          PG.Params.Add('Password=' + Arg('pg-senha', ''));
        PG.Params.Add('CharacterSet=UTF8');
        AplicarMapeamentoPg(PG.FormatOptions);
        PG.FetchOptions.CursorKind := ckDefault;
        PG.Connected := True;
        Log(Format('ComparaRelatorios %s', [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)]));
        Log(Format('Firebird: %s (.dfm de %s)', [Arg('fdb', ''), Arg('dfm-fb', '')]));
        Log(Format('PostgreSQL: %s', [Arg('pg-banco', 'condominio_f4')]));
        Comp := TComparador.Create(FB, PG, Log);
        try
          Codigo := Comp.Executar(Arg('dfm-fb', ''),
            ExpandFileName(Arg('fontes', ExtractFilePath(ParamStr(0)) + '..\..')),
            StrToInt(Arg('amostra', '10')), StrToInt(Arg('max-cenarios', '40')),
            Arg('filtro', ''));
        finally
          Comp.Free;
        end;
      finally
        PG.Free;
        FB.Free;
        LinkPG.Free;
        LinkFB.Free;
      end;
      Log('');
    end;

    if RenderizarRelatorios(Saida, Log) <> 0 then
      Codigo := 1;
    ExitCode := Codigo;
  except
    on E: Exception do
    begin
      Writeln('ERRO: ', E.ClassName, ': ', E.Message);
      if Assigned(Rel) then
        Rel.WriteLine('ERRO: ' + E.ClassName + ': ' + E.Message);
      ExitCode := 2;
    end;
  end;
  Rel.Free;
end.
