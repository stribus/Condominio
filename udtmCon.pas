unit udtmCon;

interface

uses
  System.SysUtils, System.Classes, FireDAC.Stan.Intf, FireDAC.Stan.Option,
  FireDAC.Stan.Error, FireDAC.UI.Intf, FireDAC.Phys.Intf, FireDAC.Stan.Def,
  FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Phys, FireDAC.Phys.PG, FireDAC.Phys.PGDef,
  FireDAC.Comp.Client, Data.DB, UGeral,
  FireDAC.VCLUI.Wait, FireDAC.Comp.UI, FireDAC.Stan.Param, FireDAC.DatS, FireDAC.DApt.Intf,
  FireDAC.DApt, FireDAC.Comp.DataSet, FireDAC.Moni.Base, FireDAC.Moni.RemoteClient;

type
  Tdtmcon = class(TDataModule)
    wcs1: TFDGUIxWaitCursor;
    fdqCons: TFDQuery;
    conexao: TFDConnection;
    fdpdl1: TFDPhysPgDriverLink;
    fdtrans1: TFDTransaction;
    fdmnrmtclntlnk1: TFDMoniRemoteClientLink;
    procedure DataModuleCreate(Sender: TObject);
  private
    function ArquivoConfig(const ABasePath: string): string;
  public
    function getNextCod(ATabela, ACampo: string; AWhere: string = ''): Int64;
    function existsCod(AValId, AValCod: Largeint; ATabela: string; ANomeId: string = 'id'; ANomeCod: string = 'codigo'): Boolean;
    function genNextId(AGenerator: string; Aincremento: Integer = 1): Integer;
  end;

var
  dtmcon: Tdtmcon;

implementation

uses
  UConexao, UMapeamentoPg;

{%CLASSGROUP 'Vcl.Controls.TControl'}

{$R *.dfm}

function Tdtmcon.ArquivoConfig(const ABasePath: string): string;
begin
  // Produção: config.ini ao lado do .exe. Rodando de Win64\Debug sem
  // config.ini local, usa o da raiz do repositório.
  Result := ABasePath + 'config.ini';
  if not FileExists(Result) and FileExists(ABasePath + '..\..\config.ini') then
    Result := ExpandFileName(ABasePath + '..\..\config.ini');
end;

procedure Tdtmcon.DataModuleCreate(Sender: TObject);
var
  lBasePath: string;
  lCfg: TConexao;
begin
  lBasePath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));

  // libpq.dll e dependências ficam ao lado do .exe (PostBuild.bat); sem ela,
  // vale a que estiver no PATH
  if FileExists(lBasePath + 'libpq.dll') then
    fdpdl1.VendorLib := lBasePath + 'libpq.dll';

  lCfg := TConexao.Create(ArquivoConfig(lBasePath));
  try
    lCfg.LeINI;
    lCfg.Configurar(conexao);
    AplicarMapeamentoPg(conexao.FormatOptions);
    // Sem cursor no servidor: com o padrão (ckAutomatic) cada dataset não
    // buscado até o fim deixa a conexão "idle in transaction" segurando locks
    conexao.FetchOptions.CursorKind := ckDefault;
    try
      conexao.Connected := True;
    except
      on E: Exception do
        raise Exception.CreateFmt('Erro ao conectar no PostgreSQL (%s, config: %s): %s',
          [lCfg.Descricao, lCfg.Path, E.Message]);
    end;
  finally
    lCfg.Free;
  end;
end;

function Tdtmcon.existsCod(AValId, AValCod: Largeint; ATabela, ANomeId, ANomeCod: string): Boolean;
const
  SELECT =
    '  select' + sLineBreak +
    '      1' + sLineBreak +
    '  from' + sLineBreak +
    '    %s  x' + sLineBreak +
    '  where' + sLineBreak +
    '      x.%s = %d' + sLineBreak +
    '      and x.%s <> %d' + sLineBreak +
    '  limit 1';
var
  lSql: TStringBuilder;
begin
  lSql := TStringBuilder.Create;
  try
    fdqCons.Close;
    lSql.AppendFormat(SELECT, [Atabela, ANomeCod, AValCod, ANomeId, AValId]);
    fdqCons.Open(lSql.ToString);
    Result := not fdqCons.IsEmpty;
    fdqCons.Close;
  finally
    tryFreeAndNil(lsql);
  end;
end;

function Tdtmcon.genNextId(AGenerator: string; Aincremento: Integer): Integer;
var
  I: Integer;
begin
  // FB: gen_id(gen, n). No PG cada nextval avança 1 (sequences com increment 1)
  Result := 0;
  for I := 1 to Aincremento do
    Result := conexao.ExecSQLScalar('select nextval(' + QuotedStr(LowerCase(AGenerator)) + ')');
end;

function Tdtmcon.getNextCod(ATabela, ACampo: string; AWhere: string = ''): Int64;
const
   SELECT =
          ' select' +
          '   COALESCE(MAX(%s),0) %s' +
          ' from' +
          '   %s';
var
  lSql: TStringBuilder;
begin
  lSql := TStringBuilder.Create;
  try
    //fdqCons.Close;
    lSql.AppendFormat(SELECT, [Acampo,Acampo, Atabela]);
    if AWhere <> '' then
      lSql.AppendLine.Append(' where ').AppendLine.Append(AWhere);
    //fdqCons.Open(lSql.ToString);
    //result:=fdqCons.FieldByName('max').AsInteger+1;
    //fdqCons.Close;
    Result := conexao.ExecSQLScalar(lSql.ToString) + 1;
  finally
    tryFreeAndNil(lsql);
  end;
end;


initialization
finalization

end.




