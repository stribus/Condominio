program SpikePg;

{ Spike F0 da migracao para PostgreSQL (Win64).
  Valida: conexao via libpq x64, mapeamento de tipos x campos persistentes,
  TFDStoredProc com function, GeneratorName com sequence, coluna gerada,
  parametros/casts, bytea e nomes de campo no FastReport.
  Uso: SpikePg.exe [porta] [pasta_da_libpq] }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Variants, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.Stan.Def,
  FireDAC.Stan.Async, FireDAC.Stan.Param, FireDAC.Phys, FireDAC.Phys.Intf,
  FireDAC.Phys.PG, FireDAC.Phys.PGDef, FireDAC.DApt, FireDAC.DApt.Intf,
  FireDAC.Comp.Client, FireDAC.Comp.DataSet, FireDAC.ConsoleUI.Wait,
  frxClass, frxDBSet;

var
  Conn: TFDConnection;
  Link: TFDPhysPgDriverLink;
  Falhas: Integer = 0;

procedure Ok(const ATeste, ADetalhe: string);
begin
  Writeln('[OK]    ', ATeste, ' - ', ADetalhe);
end;

procedure Falha(const ATeste, ADetalhe: string);
begin
  Inc(Falhas);
  Writeln('[FALHA] ', ATeste, ' - ', ADetalhe);
end;

function NovaQuery(const ASQL: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := Conn;
  Result.SQL.Text := ASQL;
end;

function TipoNome(AField: TField): string;
begin
  Result := AField.ClassName;
end;

procedure T01_Conexao(const APorta, ALibDir: string);
begin
  SetDllDirectory(PChar(ALibDir)); // dependencias da libpq (ssl, intl, iconv...)
  Link.VendorLib := IncludeTrailingPathDelimiter(ALibDir) + 'libpq.dll';
  Conn.Params.Clear;
  Conn.Params.Add('DriverID=PG');
  Conn.Params.Add('Server=127.0.0.1');
  Conn.Params.Add('Port=' + APorta);
  Conn.Params.Add('Database=condominio_spike');
  Conn.Params.Add('User_Name=postgres');
  Conn.Params.Add('CharacterSet=UTF8');
  Conn.LoginPrompt := False;
  Conn.Connected := True;
  Ok('T01 conexao', Format('server %s, client %s, %d bits',
    [Conn.ExecSQLScalar('show server_version'),
     (Conn.ConnectionMetaDataIntf.ClientVersion).ToString, SizeOf(Pointer) * 8]));
end;

procedure T02_TiposDeCampo;
var
  Q: TFDQuery;
  I: Integer;
  S: string;
begin
  Q := NovaQuery(
    'select p.id_rodutos, p.codigo, p.nome, p.valor_uni, p.ativo, p.obs, p.imagem,' +
    '  cast(1 as integer) as inteiro, cast(1 as smallint) as pequeno,' +
    '  cast(10.5 as numeric(15,2)) as num152, current_timestamp::timestamp as ts,' +
    '  current_date as dt, cast(''T'' || 7 as varchar(20)) as fks,' +
    '  (select sum(valor_total) from mov_produto) as soma_num152,' +
    '  (select sum(codigo) from produtos) as soma_bigint,' +
    '  (select count(*) from produtos) as contagem' +
    ' from produtos p limit 1');
  try
    Q.Open;
    S := '';
    for I := 0 to Q.FieldCount - 1 do
      S := S + sLineBreak + Format('          %-12s %-20s size=%d',
        [Q.Fields[I].FieldName, TipoNome(Q.Fields[I]), Q.Fields[I].Size]);
    Ok('T02 tipos', 'campos devolvidos (nome como vem do servidor):' + S);
  finally
    Q.Free;
  end;
end;

procedure T03_CampoPersistenteMaiusculo;
var
  Q: TFDQuery;
  F: TField;
begin
  // Simula o .dfm: campo persistente com FieldName em maiusculas e classe de hoje
  Q := NovaQuery('select id_rodutos, nome, valor_uni from produtos order by codigo');
  try
    F := TLargeintField.Create(Q); F.FieldName := 'ID_RODUTOS'; F.DataSet := Q;
    F := TStringField.Create(Q);   F.FieldName := 'NOME'; F.Size := 150; F.DataSet := Q;
    F := TFMTBCDField.Create(Q);   F.FieldName := 'VALOR_UNI'; TFMTBCDField(F).Precision := 15; TFMTBCDField(F).Size := 4; F.DataSet := Q;
    try
      Q.Open;
      Ok('T03 persistente (classes atuais)', Format('NOME=%s VALOR_UNI=%s',
        [Q.FieldByName('NOME').AsString, Q.FieldByName('VALOR_UNI').AsString]));
    except
      on E: Exception do Falha('T03 persistente (classes atuais)', E.Message);
    end;
  finally
    Q.Free;
  end;
end;

procedure T04_MapRulesAnsi;
var
  Q: TFDQuery;
  F: TField;
begin
  // Alternativa: mapear WideString/WideMemo para Ansi e manter as classes dos .dfm
  Q := NovaQuery('select nome, obs from produtos order by codigo');
  try
    with Q.FormatOptions.MapRules.Add do
    begin
      SourceDataType := dtWideString;
      TargetDataType := dtAnsiString;
    end;
    with Q.FormatOptions.MapRules.Add do
    begin
      SourceDataType := dtWideMemo;
      TargetDataType := dtMemo;
    end;
    Q.FormatOptions.OwnMapRules := True;
    F := TStringField.Create(Q); F.FieldName := 'NOME'; F.Size := 150; F.DataSet := Q;
    F := TMemoField.Create(Q);   F.FieldName := 'OBS'; F.DataSet := Q;
    try
      Q.Open;
      Ok('T04 MapRules Wide->Ansi', 'NOME=' + Q.FieldByName('NOME').AsString +
        ' (classe ' + TipoNome(Q.FieldByName('NOME')) + ')');
    except
      on E: Exception do Falha('T04 MapRules Wide->Ansi', E.Message);
    end;
  finally
    Q.Free;
  end;
end;

procedure ConfereUltimoPagamento(const ATeste: string; AProduto, ATp: Integer; AValor: Currency);
var
  Q: TFDQuery;
begin
  Q := NovaQuery('select fk_produto, tipo_pagamento, valor_total from mov_produto order by id_mov_produto desc limit 1');
  try
    Q.Open;
    if (Q.Fields[0].AsInteger = AProduto) and (Q.Fields[1].AsInteger = ATp) and
       (Q.Fields[2].AsCurrency = -AValor) then
      Ok(ATeste, Format('gravou produto=%d tp=%d valor=%s', [AProduto, ATp, Q.Fields[2].AsString]))
    else
      Falha(ATeste, Format('valores trocados: produto=%s tp=%s valor=%s',
        [Q.Fields[0].AsString, Q.Fields[1].AsString, Q.Fields[2].AsString]));
  finally
    Q.Free;
  end;
end;

procedure T05_StoredProcVoid;
var
  SP: TFDStoredProc;
  P: TFDParam;
begin
  // a) Sem ParamData persistido: FireDAC busca os metadados, e o app atribui com .Value
  SP := TFDStoredProc.Create(nil);
  try
    SP.Connection := Conn;
    SP.StoredProcName := 'PR_FECHAR_PAGAR'; // nome maiusculo, como nos .dfm
    try
      SP.Prepare;
      SP.ParamByName('IN_PRODUTO').Value := 1;
      SP.ParamByName('IN_TP_PAGAMENTO').Value := 4;
      SP.ParamByName('IN_VALOR').Value := 12.34;
      SP.ExecProc;
      ConfereUltimoPagamento('T05a SP metadados + .Value', 1, 4, 12.34);
    except
      on E: Exception do Falha('T05a SP metadados + .Value', E.Message);
    end;
  finally
    SP.Free;
  end;

  // b) AsCurrency num param numeric (o que falhou na 1a rodada)
  SP := TFDStoredProc.Create(nil);
  try
    SP.Connection := Conn;
    SP.StoredProcName := 'PR_FECHAR_PAGAR';
    try
      SP.Prepare;
      SP.ParamByName('IN_PRODUTO').AsInteger := 2;
      SP.ParamByName('IN_TP_PAGAMENTO').AsInteger := 3;
      SP.ParamByName('IN_VALOR').AsCurrency := 5.5;
      SP.ExecProc;
      ConfereUltimoPagamento('T05b SP metadados + AsInteger/AsCurrency', 2, 3, 5.5);
    except
      on E: Exception do Falha('T05b SP metadados + AsInteger/AsCurrency', E.Message);
    end;
  finally
    SP.Free;
  end;

  // c) ParamData persistido como no ufrmPagamento.dfm (tipos FB e Position fora de ordem)
  SP := TFDStoredProc.Create(nil);
  try
    SP.Connection := Conn;
    SP.StoredProcName := 'PR_FECHAR_PAGAR';
    P := SP.Params.Add; P.Name := 'IN_PRODUTO';      P.DataType := ftInteger; P.ParamType := ptInput; P.Position := 3;
    P := SP.Params.Add; P.Name := 'IN_TP_PAGAMENTO'; P.DataType := ftInteger; P.ParamType := ptInput; P.Position := 2;
    P := SP.Params.Add; P.Name := 'IN_VALOR';        P.DataType := ftFMTBcd; P.FDDataType := dtCurrency;
    P.Precision := 15; P.NumericScale := 2; P.ParamType := ptInput; P.Position := 1;
    try
      SP.ParamByName('IN_PRODUTO').AsInteger := 3;
      SP.ParamByName('IN_VALOR').Value := 7.25;
      SP.ParamByName('IN_TP_PAGAMENTO').AsInteger := 6;
      SP.ExecProc;
      ConfereUltimoPagamento('T05c SP com ParamData do .dfm', 3, 6, 7.25);
    except
      on E: Exception do Falha('T05c SP com ParamData do .dfm', E.Message);
    end;
  finally
    SP.Free;
  end;
end;

procedure T06_StoredProcTabela;
var
  SP: TFDStoredProc;
  Q: TFDQuery;
begin
  SP := TFDStoredProc.Create(nil);
  Q := NovaQuery('select * from vendas_dia');
  try
    SP.Connection := Conn;
    SP.StoredProcName := 'pr_vendas_dia';
    try
      SP.Open;
      Ok('T06 TFDStoredProc (returns table)', Format('%d linha(s), campos: %s %s %s',
        [SP.RecordCount, SP.Fields[0].FieldName, SP.Fields[1].FieldName, TipoNome(SP.Fields[1])]));
    except
      on E: Exception do Falha('T06 TFDStoredProc (returns table)', E.Message);
    end;
    try
      Q.Open;
      Ok('T06 view sobre function', Format('%d linha(s)', [Q.RecordCount]));
    except
      on E: Exception do Falha('T06 view sobre function', E.Message);
    end;
  finally
    SP.Free;
    Q.Free;
  end;
end;

procedure T07_GeneratorName(const AGen: string);
var
  Q: TFDQuery;
  Id: Int64;
begin
  Q := NovaQuery('select * from produtos');
  try
    Q.UpdateOptions.GeneratorName := AGen;
    Q.UpdateOptions.FetchGeneratorsPoint := gpImmediate;
    Q.UpdateOptions.AutoIncFields := 'ID_RODUTOS';
    try
      Q.Open;
      Q.Append;
      Id := Q.FieldByName('ID_RODUTOS').AsLargeInt;
      Q.FieldByName('CODIGO').AsLargeInt := 100 + Random(100000);
      Q.FieldByName('NOME').AsString := 'Produto ' + IntToStr(Random(1000000));
      Q.FieldByName('VALOR_UNI').AsCurrency := 1.5;
      Q.Post;
      if Id > 0 then
        Ok('T07 GeneratorName=' + AGen, Format('ID obtido no Append: %d', [Id]))
      else
        Falha('T07 GeneratorName=' + AGen, 'ID nao preenchido no Append');
    except
      on E: Exception do Falha('T07 GeneratorName=' + AGen, E.Message);
    end;
  finally
    Q.Free;
  end;
end;

procedure T08_ColunaGerada;
var
  Q: TFDQuery;
begin
  // dia_mov e GENERATED ALWAYS: o INSERT gerado pelo FireDAC nao pode incluir a coluna
  Q := NovaQuery('select * from mov_produto');
  try
    try
      Q.Open;
      Q.Append;
      Q.FieldByName('FK_PRODUTO').AsLargeInt := 2;
      Q.FieldByName('VALOR_TOTAL').AsCurrency := 6;
      Q.Post;
      Q.Refresh;
      Q.Last;
      Ok('T08 coluna gerada (dataset)', 'DIA_MOV=' + Q.FieldByName('DIA_MOV').AsString +
        ' ReadOnly=' + BoolToStr(Q.FieldByName('DIA_MOV').ReadOnly, True));
    except
      on E: Exception do Falha('T08 coluna gerada (dataset)', E.Message);
    end;
  finally
    Q.Free;
  end;
end;

procedure T09_ParamsECasts;
var
  Q: TFDQuery;
begin
  Q := NovaQuery(
    'select count(*) as n, :p_data::date as d, cast(:p_int as integer) + 1 as x' +
    ' from produtos where ativo = :p_ativo');
  try
    try
      Q.ParamByName('P_ATIVO').AsBoolean := True;
      Q.ParamByName('P_DATA').AsDate := EncodeDate(2026, 1, 31);
      Q.ParamByName('P_INT').AsInteger := 41;
      Q.Open;
      Ok('T09 params + cast ::', Format('n=%d d=%s x=%d',
        [Q.FieldByName('N').AsInteger, Q.FieldByName('D').AsString, Q.FieldByName('X').AsInteger]));
    except
      on E: Exception do Falha('T09 params + cast ::', E.Message);
    end;
    // ufrmAnotar.pas:143 passa data/hora como string em .Value para um param timestamp
    try
      Q.Close;
      Q.SQL.Text := 'select cast(:ts as timestamp) as ts';
      Q.ParamByName('TS').DataType := ftDateTime;
      Q.ParamByName('TS').Value := DateToStr(EncodeDate(2026, 1, 31)) + ' ' + TimeToStr(EncodeTime(10, 20, 30, 0));
      Q.Open;
      Ok('T09b timestamp via string', Q.Fields[0].AsString);
    except
      on E: Exception do Falha('T09b timestamp via string', E.Message);
    end;
  finally
    Q.Free;
  end;
end;

procedure T10_ReturningEBytea;
var
  Q: TFDQuery;
  MS: TMemoryStream;
  B: TBytes;
  Id: Int64;
begin
  Q := NovaQuery('insert into produtos (codigo, nome, valor_uni, imagem) values (:c, :n, 1, :img) returning id_rodutos');
  MS := TMemoryStream.Create;
  try
    try
      B := TBytes.Create($89, $50, $4E, $47, 0, 255, 13, 10);
      Q.ParamByName('C').AsLargeInt := 200000 + Random(100000);
      Q.ParamByName('N').AsString := 'Bytea ' + IntToStr(Random(1000000));
      MS.WriteBuffer(B[0], Length(B));
      MS.Position := 0;
      Q.ParamByName('IMG').LoadFromStream(MS, ftBlob);
      MS.Clear;
      Q.Open;
      Id := Q.Fields[0].AsLargeInt;
      Q.Close;
      Q.SQL.Text := 'select imagem from produtos where id_rodutos = :id';
      Q.ParamByName('ID').AsLargeInt := Id;
      Q.Open;
      TBlobField(Q.Fields[0]).SaveToStream(MS);
      if (MS.Size = Length(B)) and CompareMem(MS.Memory, @B[0], Length(B)) then
        Ok('T10 RETURNING + bytea', Format('id=%d, %d bytes iguais (%s)', [Id, MS.Size, TipoNome(Q.Fields[0])]))
      else
        Falha('T10 RETURNING + bytea', Format('bytes diferentes (%d)', [MS.Size]));
    except
      on E: Exception do Falha('T10 RETURNING + bytea', E.Message);
    end;
  finally
    MS.Free;
    Q.Free;
  end;
end;

procedure T11_FastReport;
var
  Q: TFDQuery;
  DS: TfrxDBDataset;
  R: TfrxReport;
  Page: TfrxReportPage;
  Band: TfrxMasterData;
  Memo: TfrxMemoView;
  Prev: TfrxReportPage;
  I: Integer;
  Textos: string;
begin
  Q := NovaQuery('select codigo, nome, valor_uni from produtos where codigo between 1 and 4 order by codigo');
  DS := TfrxDBDataset.Create(nil);
  R := TfrxReport.Create(nil);
  try
    try
      Q.Open;
      DS.UserName := 'fdsProd';
      DS.DataSet := Q;
      R.EngineOptions.SilentMode := True;
      R.ShowProgress := False;
      R.DataSets.Add(DS);
      Page := TfrxReportPage.Create(R);
      Page.CreateUniqueName;
      Page.SetDefaults;
      Band := TfrxMasterData.Create(Page);
      Band.CreateUniqueName;
      Band.DataSet := DS;
      Band.Top := 0;
      Band.Height := 20;
      Memo := TfrxMemoView.Create(Band);
      Memo.CreateUniqueName;
      Memo.SetBounds(0, 0, 600, 18);
      // referencia em MAIUSCULAS, como nos .dfm atuais, e em minusculas
      Memo.Text := '[fdsProd."NOME"]|[fdsProd."VALOR_UNI"]|[fdsProd."codigo"]';
      if not R.PrepareReport(True) then
        raise Exception.Create('PrepareReport retornou False: ' + R.Errors.Text);
      Prev := R.PreviewPages.Page[0];
      Textos := '';
      for I := 0 to Prev.AllObjects.Count - 1 do
        if TObject(Prev.AllObjects[I]) is TfrxCustomMemoView then
          Textos := Textos + ' {' + Trim(TfrxCustomMemoView(Prev.AllObjects[I]).Text) + '}';
      if Pos('Coca', Textos) > 0 then
        Ok('T11 FastReport campo MAIUSCULO', Trim(Textos))
      else
        Falha('T11 FastReport campo MAIUSCULO', 'texto inesperado:' + Textos + ' ' + R.Errors.Text);
    except
      on E: Exception do Falha('T11 FastReport', E.ClassName + ': ' + E.Message);
    end;
  finally
    R.Free;
    DS.Free;
    Q.Free;
  end;
end;

var
  Porta, LibDir: string;
begin
  Randomize;
  Porta := '5433';
  LibDir := 'C:\Program Files\PostgreSQL\17\bin';
  if ParamCount >= 1 then Porta := ParamStr(1);
  if ParamCount >= 2 then LibDir := ParamStr(2);
  Link := TFDPhysPgDriverLink.Create(nil);
  Conn := TFDConnection.Create(nil);
  try
    try
      T01_Conexao(Porta, LibDir);
      T02_TiposDeCampo;
      T03_CampoPersistenteMaiusculo;
      T04_MapRulesAnsi;
      T05_StoredProcVoid;
      T06_StoredProcTabela;
      T07_GeneratorName('gen_produto');
      T07_GeneratorName('GEN_PRODUTO');
      T08_ColunaGerada;
      T09_ParamsECasts;
      T10_ReturningEBytea;
      T11_FastReport;
    except
      on E: Exception do Falha('geral', E.ClassName + ': ' + E.Message);
    end;
    Writeln;
    Writeln('Falhas: ', Falhas);
  finally
    Conn.Free;
    Link.Free;
  end;
  ExitCode := Falhas;
end.
