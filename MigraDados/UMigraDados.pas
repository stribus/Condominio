unit UMigraDados;

{ Migração de dados Firebird (DADOS.FDB) -> PostgreSQL (F2 do plano).

  - Origem: Firebird 3 embarcado x64, transação snapshot somente leitura.
  - Destino: banco PG já criado com o Database.pg.sql e vazio. Tudo numa
    transação só (tudo ou nada), com os triggers de usuário desligados
    durante a carga; FKs e CHECKs continuam valendo.
  - Sequences: setval(greatest(max(pk), valor do generator no FB)).
  - Validação: compara todas as tabelas linha a linha e campo a campo, e
    confere saldos por cliente (SQL das telas) e vendas_acomulado. }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.Stan.Def,
  FireDAC.Stan.Async, FireDAC.Stan.Param, FireDAC.Phys, FireDAC.Phys.Intf,
  FireDAC.Phys.FB, FireDAC.Phys.FBDef, FireDAC.Phys.PG, FireDAC.Phys.PGDef,
  FireDAC.DApt, FireDAC.Comp.Client, FireDAC.Comp.DataSet,
  FireDAC.Comp.BatchMove, FireDAC.Comp.BatchMove.DataSet,
  FireDAC.Comp.BatchMove.SQL;

type
  TConfigMigracao = record
    ArquivoFDB: string;     // caminho do DADOS.FDB
    PastaFirebird: string;  // runtime FB 3 x64 (fbclient.dll + plugins)
    PastaLibPq: string;     // pasta da libpq.dll x64 e dependências
    PgServidor: string;
    PgPorta: Integer;
    PgBanco: string;
    PgUsuario: string;
    PgSenha: string;
    ArquivoLog: string;
    SoValidar: Boolean;     // não copia, só compara origem x destino
  end;

  TTabela = record
    Nome: string;           // nome no PG (minúsculo); no FB é o mesmo em maiúsculas
    Pk: string;
    Sequence: string;       // sequence no PG
    GeneratorFB: string;    // generator equivalente no FB ('' se não existia)
  end;

  TMigrador = class
  private
    FCfg: TConfigMigracao;
    FLinkFB: TFDPhysFBDriverLink;
    FLinkPG: TFDPhysPgDriverLink;
    FFB: TFDConnection;
    FPG: TFDConnection;
    FLog: TStreamWriter;
    FDiferencas: Integer;
    FAvisos: Integer;
    procedure Log(const AMsg: string); overload;
    procedure Log(const AFmt: string; const AArgs: array of const); overload;
    procedure Conectar;
    function ColunasFB(const ATabela: TTabela): TArray<string>;
    function SelectFB(const ATabela: TTabela): string;
    function SelectPG(const ATabela: TTabela): string;
    procedure ConferirDestinoVazio;
    procedure HabilitarTriggers(AHabilitar: Boolean);
    procedure CopiarTabela(const ATabela: TTabela);
    procedure AjustarSequences;
    procedure CompararTabela(const ATabela: TTabela);
    procedure CompararConsulta(const ANome, ASQL: string);
    procedure VerificarCharset;
  public
    constructor Create(const ACfg: TConfigMigracao);
    destructor Destroy; override;
    function Executar: Integer; // 0 = ok, 1 = diferenças na validação
  end;

const
  // Ordem de carga respeita as FKs
  TABELAS: array[0..11] of TTabela = (
    (Nome: 'temporadas';        Pk: 'id_temporadas';  Sequence: 'gen_temporadas';        GeneratorFB: 'GEN_TEMPORADAS'),
    (Nome: 'tipo_pagamento';    Pk: 'id';             Sequence: 'gen_tipo_pagamento';    GeneratorFB: ''),
    (Nome: 'cliente';           Pk: 'id_cliente';     Sequence: 'gen_cliente';           GeneratorFB: 'GEN_CLIENTE'),
    (Nome: 'dependentes';       Pk: 'id_dependentes'; Sequence: 'gen_dependentes';       GeneratorFB: ''),
    (Nome: 'mesa';              Pk: 'id_mesa';        Sequence: 'gen_mesa';              GeneratorFB: ''),
    (Nome: 'produtos';          Pk: 'id_rodutos';     Sequence: 'gen_produto';           GeneratorFB: 'GEN_PRODUTO'),
    (Nome: 'pedido';            Pk: 'id_pedido';      Sequence: 'gen_pedido';            GeneratorFB: 'GEN_PEDIDO'),
    (Nome: 'caderneta_cliente'; Pk: 'id_caderneta';   Sequence: 'gen_caderneta_cliente'; GeneratorFB: ''),
    (Nome: 'mov_produto';       Pk: 'id_mov_produto'; Sequence: 'gen_mov_produto';       GeneratorFB: 'GEN_MOV_PRODUTO'),
    (Nome: 'entrada_saida';     Pk: 'id';             Sequence: 'gen_entrada_saida_id';  GeneratorFB: 'GEN_ENTRADA_SAIDA_ID'),
    (Nome: 'usuarios';          Pk: 'id';             Sequence: 'gen_usuarios_id';       GeneratorFB: 'GEN_USUARIOS_ID'),
    (Nome: 'configuracoes';     Pk: 'id';             Sequence: 'gen_configuracoes';     GeneratorFB: ''));

  // Colunas renomeadas no PG (D3a)
  RENOMEADAS: array[0..1, 0..1] of string = (('LEFT', 'pos_left'), ('TOP', 'pos_top'));

  // Colunas texto que no FB estavam em WIN1250 (podem ter perdido acentos)
  // (tabela, pk, coluna)
  COLUNAS_WIN1250: array[0..3, 0..2] of string = (
    ('cliente', 'id_cliente', 'obs'), ('dependentes', 'id_dependentes', 'obs'),
    ('configuracoes', 'id', 't_varchar'), ('usuarios', 'id', 'pwd'));

implementation

uses
  Winapi.Windows, System.Math, System.StrUtils, System.Variants, Data.FmtBcd;

const
  MAX_DIFERENCAS_POR_TABELA = 20;

function NomePG(const AColunaFB: string): string;
var
  I: Integer;
begin
  for I := Low(RENOMEADAS) to High(RENOMEADAS) do
    if SameText(AColunaFB, RENOMEADAS[I, 0]) then
      Exit(RENOMEADAS[I, 1]);
  Result := LowerCase(AColunaFB);
end;

{ Valor do campo em texto canônico, igual para FB e PG }
function Normalizar(AField: TField): string;
var
  B: TBytes;
  I: Integer;
begin
  if AField.IsNull then
    Exit('<NULL>');
  case AField.DataType of
    ftBoolean:
      Result := IfThen(AField.AsBoolean, '1', '0');
    ftDate:
      Result := FormatDateTime('yyyy-mm-dd', AField.AsDateTime);
    ftDateTime, ftTimeStamp:
      Result := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', AField.AsDateTime);
    ftBCD, ftFMTBcd, ftCurrency, ftFloat, ftExtended, ftSingle:
      Result := BcdToStr(AField.AsBCD); // sem zeros à direita, sem float
    ftBlob, ftGraphic, ftBytes, ftVarBytes:
      begin
        B := AField.AsBytes;
        Result := Format('<%d bytes:', [Length(B)]);
        for I := 0 to Length(B) - 1 do
          Result := Result + IntToHex(B[I], 2);
        Result := Result + '>';
      end;
  else
    Result := AField.AsString;
  end;
end;

{ TMigrador }

constructor TMigrador.Create(const ACfg: TConfigMigracao);
begin
  inherited Create;
  FCfg := ACfg;
  FLog := TStreamWriter.Create(FCfg.ArquivoLog, False, TEncoding.UTF8);
  FLog.AutoFlush := True;
  FLinkFB := TFDPhysFBDriverLink.Create(nil);
  FLinkPG := TFDPhysPgDriverLink.Create(nil);
  FFB := TFDConnection.Create(nil);
  FPG := TFDConnection.Create(nil);
end;

destructor TMigrador.Destroy;
begin
  FFB.Free;
  FPG.Free;
  FLinkFB.Free;
  FLinkPG.Free;
  FLog.Free;
  inherited;
end;

procedure TMigrador.Log(const AMsg: string);
var
  S: string;
begin
  S := FormatDateTime('hh:nn:ss', Now) + '  ' + AMsg;
  Writeln(S);
  FLog.WriteLine(S);
end;

procedure TMigrador.Log(const AFmt: string; const AArgs: array of const);
begin
  Log(Format(AFmt, AArgs));
end;

procedure TMigrador.Conectar;
begin
  // Firebird embarcado x64: FIREBIRD aponta a raiz do runtime (plugins, firebird.msg)
  SetEnvironmentVariable('FIREBIRD', PChar(ExcludeTrailingPathDelimiter(FCfg.PastaFirebird)));
  FLinkFB.VendorLib := IncludeTrailingPathDelimiter(FCfg.PastaFirebird) + 'fbclient.dll';
  FLinkFB.Embedded := True;
  FFB.LoginPrompt := False;
  FFB.Params.Clear;
  FFB.Params.Add('DriverID=FB');
  FFB.Params.Add('Database=' + FCfg.ArquivoFDB);
  FFB.Params.Add('User_Name=SYSDBA');
  FFB.Params.Add('CharacterSet=WIN1252');
  FFB.Params.Add('Protocol=Local');
  FFB.TxOptions.ReadOnly := True;
  FFB.TxOptions.Isolation := xiSnapshot;
  FFB.Connected := True;
  Log('Firebird conectado: %s (client %s)', [FCfg.ArquivoFDB, FLinkFB.VendorLib]);

  // libpq e dependências (ssl, intl, iconv, zlib) da mesma pasta
  SetDllDirectory(PChar(FCfg.PastaLibPq));
  FLinkPG.VendorLib := IncludeTrailingPathDelimiter(FCfg.PastaLibPq) + 'libpq.dll';
  FPG.LoginPrompt := False;
  FPG.Params.Clear;
  FPG.Params.Add('DriverID=PG');
  FPG.Params.Add('Server=' + FCfg.PgServidor);
  FPG.Params.Add('Port=' + IntToStr(FCfg.PgPorta));
  FPG.Params.Add('Database=' + FCfg.PgBanco);
  FPG.Params.Add('User_Name=' + FCfg.PgUsuario);
  if FCfg.PgSenha <> '' then
    FPG.Params.Add('Password=' + FCfg.PgSenha);
  FPG.Params.Add('CharacterSet=UTF8');
  FPG.Connected := True;
  Log('PostgreSQL conectado: %s:%d/%s (server %s)',
    [FCfg.PgServidor, FCfg.PgPorta, FCfg.PgBanco, VarToStr(FPG.ExecSQLScalar('show server_version'))]);
end;

function TMigrador.ColunasFB(const ATabela: TTabela): TArray<string>;
var
  Q: TFDQuery;
  L: TList<string>;
begin
  // Colunas reais (sem COMPUTED BY, como o DIA_MOV), na ordem da tabela
  Q := TFDQuery.Create(nil);
  L := TList<string>.Create;
  try
    Q.Connection := FFB;
    Q.SQL.Text :=
      'select trim(rf.rdb$field_name) from rdb$relation_fields rf' +
      ' join rdb$fields f on f.rdb$field_name = rf.rdb$field_source' +
      ' where rf.rdb$relation_name = :t and f.rdb$computed_blr is null' +
      ' order by rf.rdb$field_position';
    Q.ParamByName('t').AsString := UpperCase(ATabela.Nome);
    Q.Open;
    while not Q.Eof do
    begin
      L.Add(Q.Fields[0].AsString);
      Q.Next;
    end;
    if L.Count = 0 then
      raise Exception.CreateFmt('Tabela %s não encontrada no Firebird', [UpperCase(ATabela.Nome)]);
    Result := L.ToArray;
  finally
    L.Free;
    Q.Free;
  end;
end;

function TMigrador.SelectFB(const ATabela: TTabela): string;
var
  Col: string;
begin
  Result := '';
  for Col in ColunasFB(ATabela) do
  begin
    if Result <> '' then Result := Result + ', ';
    Result := Result + Format('"%s" as "%s"', [Col, UpperCase(NomePG(Col))]);
  end;
  Result := Format('select %s from "%s" order by "%s"',
    [Result, UpperCase(ATabela.Nome), UpperCase(ATabela.Pk)]);
end;

function TMigrador.SelectPG(const ATabela: TTabela): string;
var
  Col: string;
begin
  Result := '';
  for Col in ColunasFB(ATabela) do
  begin
    if Result <> '' then Result := Result + ', ';
    Result := Result + NomePG(Col);
  end;
  Result := Format('select %s from %s order by %s', [Result, ATabela.Nome, ATabela.Pk]);
end;

procedure TMigrador.ConferirDestinoVazio;
var
  T: TTabela;
  N: Int64;
begin
  for T in TABELAS do
  begin
    N := FPG.ExecSQLScalar('select count(*) from ' + T.Nome);
    if N > 0 then
      raise Exception.CreateFmt(
        'O destino não está vazio (%s tem %d linhas). Recrie o banco com o Database.pg.sql.',
        [T.Nome, N]);
  end;
end;

procedure TMigrador.HabilitarTriggers(AHabilitar: Boolean);
var
  T: TTabela;
begin
  // Só os triggers de usuário: as FKs (triggers internos) continuam valendo
  for T in TABELAS do
    FPG.ExecSQL(Format('alter table %s %s trigger user',
      [T.Nome, IfThen(AHabilitar, 'enable', 'disable')]));
end;

procedure TMigrador.CopiarTabela(const ATabela: TTabela);
var
  QFB: TFDQuery;
  BM: TFDBatchMove;
  Leitor: TFDBatchMoveDataSetReader;
  Escritor: TFDBatchMoveSQLWriter;
begin
  QFB := TFDQuery.Create(nil);
  BM := TFDBatchMove.Create(nil);
  try
    QFB.Connection := FFB;
    QFB.FetchOptions.Unidirectional := True;
    QFB.FetchOptions.Items := QFB.FetchOptions.Items - [fiMeta];
    QFB.SQL.Text := SelectFB(ATabela);

    Leitor := TFDBatchMoveDataSetReader.Create(BM);
    Leitor.DataSet := QFB;
    Leitor.Optimise := True;

    Escritor := TFDBatchMoveSQLWriter.Create(BM);
    Escritor.Connection := FPG;
    Escritor.TableName := ATabela.Nome;
    // ReadSQL define as colunas de destino: só as que vêm do FB. Sem isso o
    // INSERT incluiria a coluna gerada dia_mov e o PG recusaria.
    Escritor.ReadSQL := SelectPG(ATabela);

    BM.Reader := Leitor;
    BM.Writer := Escritor;
    BM.Mode := dmAlwaysInsert;
    // sem poUseTransactions: a transação é a nossa, única para toda a carga.
    // poSkipUnmatchedDestFields: colunas só do destino (dia_mov, gerada) ficam fora do INSERT
    BM.Options := [poSkipUnmatchedDestFields];
    BM.CommitCount := 500;
    BM.MaxErrors := 0;
    BM.Execute;

    if BM.ErrorCount > 0 then
      raise Exception.CreateFmt('%s: %d erro(s) na cópia', [ATabela.Nome, BM.ErrorCount]);
    Log('  %-18s %8d linha(s) lidas, %8d inseridas', [ATabela.Nome, BM.ReadCount, BM.InsertCount]);
    if BM.ReadCount <> BM.InsertCount then
      raise Exception.CreateFmt('%s: lidas %d, inseridas %d', [ATabela.Nome, BM.ReadCount, BM.InsertCount]);
  finally
    BM.Free;
    QFB.Free;
  end;
end;

procedure TMigrador.AjustarSequences;
var
  T: TTabela;
  MaxPk, ValorGen, Valor: Int64;
begin
  for T in TABELAS do
  begin
    MaxPk := FPG.ExecSQLScalar(Format('select coalesce(max(%s), 0) from %s', [T.Pk, T.Nome]));
    ValorGen := 0;
    if T.GeneratorFB <> '' then
      ValorGen := FFB.ExecSQLScalar(Format('select gen_id(%s, 0) from rdb$database', [T.GeneratorFB]));
    Valor := Max(MaxPk, ValorGen);
    if Valor > 0 then
      FPG.ExecSQLScalar(Format('select setval(''%s'', %d, true)', [T.Sequence, Valor]))
    else
      FPG.ExecSQLScalar(Format('select setval(''%s'', 1, false)', [T.Sequence]));
    Log('  %-22s -> %d (max pk %d, generator FB %d)', [T.Sequence, Valor, MaxPk, ValorGen]);
  end;
end;

procedure TMigrador.CompararTabela(const ATabela: TTabela);
var
  QFB, QPG: TFDQuery;
  I, Linhas, Dif: Integer;
  VFB, VPG: string;
begin
  QFB := TFDQuery.Create(nil);
  QPG := TFDQuery.Create(nil);
  try
    QFB.Connection := FFB;
    QFB.FetchOptions.Unidirectional := True;
    QFB.SQL.Text := SelectFB(ATabela);
    QPG.Connection := FPG;
    QPG.FetchOptions.Unidirectional := True;
    QPG.SQL.Text := SelectPG(ATabela);
    QFB.Open;
    QPG.Open;
    if QFB.FieldCount <> QPG.FieldCount then
      raise Exception.CreateFmt('%s: %d colunas no FB e %d no PG',
        [ATabela.Nome, QFB.FieldCount, QPG.FieldCount]);

    Linhas := 0;
    Dif := 0;
    while not (QFB.Eof and QPG.Eof) do
    begin
      if QFB.Eof or QPG.Eof then
      begin
        Inc(Dif);
        Log('  [DIF] %s: quantidade de linhas diferente (FB terminou=%s, PG terminou=%s, após %d linhas)',
          [ATabela.Nome, BoolToStr(QFB.Eof, True), BoolToStr(QPG.Eof, True), Linhas]);
        Break;
      end;
      for I := 0 to QFB.FieldCount - 1 do
      begin
        VFB := Normalizar(QFB.Fields[I]);
        VPG := Normalizar(QPG.Fields[I]);
        if VFB <> VPG then
        begin
          Inc(Dif);
          if Dif <= MAX_DIFERENCAS_POR_TABELA then
            Log('  [DIF] %s %s=%s campo %s: FB=[%s] PG=[%s]',
              [ATabela.Nome, ATabela.Pk, QFB.Fields[0].AsString, QPG.Fields[I].FieldName, VFB, VPG]);
        end;
      end;
      Inc(Linhas);
      QFB.Next;
      QPG.Next;
    end;
    Inc(FDiferencas, Dif);
    if Dif = 0 then
      Log('  %-18s OK (%d linhas idênticas)', [ATabela.Nome, Linhas])
    else
      Log('  %-18s %d diferença(s)', [ATabela.Nome, Dif]);
  finally
    QFB.Free;
    QPG.Free;
  end;
end;

procedure TMigrador.CompararConsulta(const ANome, ASQL: string);
var
  QFB, QPG: TFDQuery;
  Linhas, Dif: Integer;
  LinhaFB, LinhaPG: string;

  function Linha(Q: TFDQuery): string;
  var
    J: Integer;
  begin
    Result := '';
    for J := 0 to Q.FieldCount - 1 do
      Result := Result + IfThen(J > 0, ' | ', '') + Normalizar(Q.Fields[J]);
  end;

begin
  QFB := TFDQuery.Create(nil);
  QPG := TFDQuery.Create(nil);
  try
    QFB.Connection := FFB;
    QFB.SQL.Text := ASQL;
    QPG.Connection := FPG;
    QPG.SQL.Text := ASQL;
    QFB.Open;
    QPG.Open;
    Linhas := 0;
    Dif := 0;
    while not (QFB.Eof and QPG.Eof) do
    begin
      LinhaFB := IfThen(QFB.Eof, '<fim>', Linha(QFB));
      LinhaPG := IfThen(QPG.Eof, '<fim>', Linha(QPG));
      if LinhaFB <> LinhaPG then
      begin
        Inc(Dif);
        if Dif <= MAX_DIFERENCAS_POR_TABELA then
          Log('  [DIF] %s linha %d: FB=[%s] PG=[%s]', [ANome, Linhas + 1, LinhaFB, LinhaPG]);
      end;
      Inc(Linhas);
      if not QFB.Eof then QFB.Next;
      if not QPG.Eof then QPG.Next;
    end;
    Inc(FDiferencas, Dif);
    if Dif = 0 then
      Log('  %-28s OK (%d linhas)', [ANome, Linhas])
    else
      Log('  %-28s %d diferença(s)', [ANome, Dif]);
  finally
    QFB.Free;
    QPG.Free;
  end;
end;

procedure TMigrador.VerificarCharset;
var
  I: Integer;
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FPG;
    for I := Low(COLUNAS_WIN1250) to High(COLUNAS_WIN1250) do
    begin
      // strpos em vez de LIKE: funciona com qualquer collation
      Q.SQL.Text := Format('select %1:s, %2:s from %0:s where strpos(%2:s, ''?'') > 0 order by 1',
        [COLUNAS_WIN1250[I, 0], COLUNAS_WIN1250[I, 1], COLUNAS_WIN1250[I, 2]]);
      Q.Open;
      while not Q.Eof do
      begin
        Inc(FAvisos);
        Log('  [AVISO] %s.%s id=%s contém "?" (possível acento perdido no WIN1250): %s',
          [COLUNAS_WIN1250[I, 0], COLUNAS_WIN1250[I, 2], Q.Fields[0].AsString,
           Copy(Q.Fields[1].AsString, 1, 80)]);
        Q.Next;
      end;
      Q.Close;
    end;
  finally
    Q.Free;
  end;
end;

function TMigrador.Executar: Integer;
var
  T: TTabela;
  Inicio: TDateTime;
begin
  Inicio := Now;
  FDiferencas := 0;
  FAvisos := 0;
  Conectar;

  // Snapshot único da origem para cópia e validação
  FFB.StartTransaction;
  try
    if not FCfg.SoValidar then
    begin
      ConferirDestinoVazio;
      Log('Copiando dados (transação única no PostgreSQL)...');
      FPG.StartTransaction;
      try
        HabilitarTriggers(False);
        for T in TABELAS do
          CopiarTabela(T);
        HabilitarTriggers(True);
        Log('Ajustando sequences...');
        AjustarSequences;
        FPG.Commit;
        Log('Cópia confirmada (commit).');
      except
        FPG.Rollback;
        Log('ERRO na cópia: rollback feito, o destino ficou vazio.');
        raise;
      end;
    end;

    Log('Validando: tabela a tabela, campo a campo...');
    for T in TABELAS do
      CompararTabela(T);

    Log('Validando: consultas de negócio...');
    // Saldo por temporada/cliente com o mesmo critério das telas (uFrmConta)
    CompararConsulta('saldo por cliente',
      'select cc.fk_temporada, cc.fk_cliente, count(*) as n, sum(mv.valor_total) as saldo' +
      ' from caderneta_cliente cc join mov_produto mv on mv.fk_caderneta = cc.id_caderneta' +
      ' where mv.excluido = false' +
      ' group by cc.fk_temporada, cc.fk_cliente order by cc.fk_temporada, cc.fk_cliente');
    CompararConsulta('movimento por dia',
      'select dia_mov, pagamento, excluido, count(*) as n, sum(quantidade) as qtd, sum(valor_total) as total' +
      ' from mov_produto group by dia_mov, pagamento, excluido order by dia_mov, pagamento, excluido');
    CompararConsulta('entradas e saídas',
      'select fk_temporada, tipo, excluido, count(*) as n, sum(valor) as total' +
      ' from entrada_saida group by fk_temporada, tipo, excluido order by fk_temporada, tipo, excluido');
    CompararConsulta('vendas_acomulado',
      'select dia_mov, anterior, vendas, pagamentos, areceber, vendas_acom' +
      ' from vendas_acomulado order by dia_mov');

    Log('Verificando textos das colunas que eram WIN1250...');
    VerificarCharset;
  finally
    FFB.Rollback; // origem só leitura
  end;

  Log('');
  Log('Diferenças: %d   Avisos: %d   Tempo: %s',
    [FDiferencas, FAvisos, FormatDateTime('nn:ss', Now - Inicio)]);
  if FDiferencas = 0 then
    Log('RESULTADO: OK, os dados no PostgreSQL são idênticos aos do Firebird.')
  else
    Log('RESULTADO: há diferenças, veja o log acima.');
  Result := IfThen(FDiferencas = 0, 0, 1);
end;

end.
