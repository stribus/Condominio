unit UComparaDados;

{ F4, parte 1: compara o resultado de cada TFDQuery dos .dfm entre o Firebird
  (SQL antigo, de uma cópia dos .dfm anteriores ao F3) e o PostgreSQL (SQL
  atual), sobre a mesma base migrada.

  Os parâmetros vêm de cenários montados a partir dos dados: para cada
  temporada, uma amostra de clientes, pedidos, mesas e produtos, com as datas
  da temporada. Cada query roda em todos os cenários distintos para os
  parâmetros que ela usa.

  As linhas são comparadas como conjunto (ordenadas); se o conjunto bate mas a
  ordem não, e a query tem ORDER BY, sai um aviso. Números são comparados com
  4 casas, textos sem espaços à direita (CHAR do Firebird). }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.Variants,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param,
  FireDAC.Comp.Client, UVerificaSQL;

type
  TContexto = record
    Temporada: Int64;
    Ini: TDateTime;
    Fim: TDateTime;
    Cliente: Variant;
    Pedido: Variant;
    Mesa: Variant;
    ProdutoId: Variant;
    ProdutoCodigo: Variant;
    Ativas: Boolean;
  end;

  TComparador = class
  private
    FFB: TFDConnection;
    FPG: TFDConnection;
    FLog: TProc<string>;
    FContextos: TList<TContexto>;
    FOk, FDif, FErros, FAvisos, FCenarios: Integer;
    FMaxCenarios: Integer;
    procedure Saida(const AFmt: string; const AArgs: array of const);
    procedure MontarContextos(AAmostra: Integer);
    function NovaQuery(AConn: TFDConnection): TFDQuery;
    function ValorParam(const ANome: string; const ACtx: TContexto): Variant;
    procedure AtribuirParams(AQ: TFDQuery; const ACtx: TContexto);
    function DescCenario(AQ: TFDQuery): string;
    function Linhas(AQ: TFDQuery; ACampos: TStrings): TStringList;
    procedure CompararQuery(ACompPG: TComponenteDfm; const ASqlFB, ASqlPG: string);
  public
    constructor Create(AFB, APG: TFDConnection; ALog: TProc<string>);
    destructor Destroy; override;
    function Executar(const APastaFB, APastaPG: string; AAmostra, AMaxCenarios: Integer;
      const AFiltro: string): Integer;
  end;

implementation

uses
  System.StrUtils, System.RegularExpressions, System.IOUtils, System.Math;

var
  FS: TFormatSettings;

function Normalizar(AF: TField): string;
begin
  if AF.IsNull then
    Exit('<null>');
  case AF.DataType of
    ftSmallint, ftInteger, ftWord, ftLargeint, ftAutoInc, ftLongWord, ftShortint,
    ftByte, ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended, ftSingle:
      Result := FormatFloat('0.0000', AF.AsExtended, FS);
    ftBoolean:
      Result := BoolToStr(AF.AsBoolean, True);
    ftDate:
      Result := FormatDateTime('yyyy-mm-dd', AF.AsDateTime);
    ftTime, ftDateTime, ftTimeStamp:
      Result := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', AF.AsDateTime);
  else
    Result := TrimRight(AF.AsString);
  end;
end;

function Amostra(AValores: TList<Variant>; AQtd, AIndice: Integer): Variant;
begin
  // AIndice-ésimo de AQtd pontos espalhados pela lista
  if AValores.Count = 0 then
    Exit(Null);
  if AValores.Count <= AQtd then
    Exit(AValores[AIndice mod AValores.Count]);
  Result := AValores[(AIndice * (AValores.Count - 1)) div Max(AQtd - 1, 1)];
end;

{ TComparador }

constructor TComparador.Create(AFB, APG: TFDConnection; ALog: TProc<string>);
begin
  inherited Create;
  FFB := AFB;
  FPG := APG;
  FLog := ALog;
  FContextos := TList<TContexto>.Create;
end;

destructor TComparador.Destroy;
begin
  FContextos.Free;
  inherited;
end;

procedure TComparador.Saida(const AFmt: string; const AArgs: array of const);
begin
  FLog(Format(AFmt, AArgs));
end;

function TComparador.NovaQuery(AConn: TFDConnection): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := AConn;
  Result.FetchOptions.Mode := fmAll;
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
end;

procedure TComparador.MontarContextos(AAmostra: Integer);

  procedure Carregar(const ASQL: string; ATemporada: Int64; ALista: TList<Variant>; ACampo: Integer = 0);
  var
    Q: TFDQuery;
  begin
    ALista.Clear;
    Q := NovaQuery(FPG);
    try
      Q.SQL.Text := ASQL;
      if Q.Params.Count > 0 then
        Q.Params[0].AsLargeInt := ATemporada;
      Q.Open;
      while not Q.Eof do
      begin
        ALista.Add(Q.Fields[ACampo].Value);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;

var
  QT: TFDQuery;
  Clientes, Pedidos, Mesas, ProdIds, ProdCods: TList<Variant>;
  Ctx: TContexto;
  I: Integer;
begin
  Clientes := TList<Variant>.Create;
  Pedidos := TList<Variant>.Create;
  Mesas := TList<Variant>.Create;
  ProdIds := TList<Variant>.Create;
  ProdCods := TList<Variant>.Create;
  QT := NovaQuery(FPG);
  try
    Carregar('select id_mesa from mesa order by id_mesa', 0, Mesas);
    QT.Open('select id_temporadas, periodo_inicial, coalesce(periodo_final, current_date) ' +
      'from temporadas order by id_temporadas');
    while not QT.Eof do
    begin
      Ctx := Default(TContexto);
      Ctx.Temporada := QT.Fields[0].AsLargeInt;
      Ctx.Ini := QT.Fields[1].AsDateTime;
      Ctx.Fim := QT.Fields[2].AsDateTime;
      Carregar('select distinct fk_cliente from caderneta_cliente where fk_temporada = :t order by 1',
        Ctx.Temporada, Clientes);
      Carregar('select id_pedido from pedido where fk_temporada = :t order by id_pedido',
        Ctx.Temporada, Pedidos);
      Carregar('select id_rodutos, codigo from produtos where fk_temporada = :t order by codigo',
        Ctx.Temporada, ProdIds);
      Carregar('select id_rodutos, codigo from produtos where fk_temporada = :t order by codigo',
        Ctx.Temporada, ProdCods, 1);
      for I := 0 to AAmostra - 1 do
      begin
        Ctx.Cliente := Amostra(Clientes, AAmostra, I);
        Ctx.Pedido := Amostra(Pedidos, AAmostra, I);
        Ctx.Mesa := Amostra(Mesas, AAmostra, I);
        Ctx.ProdutoId := Amostra(ProdIds, AAmostra, I);
        Ctx.ProdutoCodigo := Amostra(ProdCods, AAmostra, I);
        Ctx.Ativas := Odd(I);
        FContextos.Add(Ctx);
      end;
      QT.Next;
    end;
  finally
    QT.Free;
    ProdCods.Free;
    ProdIds.Free;
    Mesas.Free;
    Pedidos.Free;
    Clientes.Free;
  end;
end;

function TComparador.ValorParam(const ANome: string; const ACtx: TContexto): Variant;
var
  N: string;
begin
  N := UpperCase(ANome);
  if MatchStr(N, ['ID_TEMPORADA', 'ID_TEMPORADAS', 'FK_TEMPORADA']) then
    Result := ACtx.Temporada
  else if MatchStr(N, ['DATAINI', 'DATA_INI', 'DATAI', 'DATAINICIO']) then
    Result := VarFromDateTime(Trunc(ACtx.Ini))
  else if MatchStr(N, ['DATAFIM', 'DATA_FIM', 'DATAF']) then
    Result := VarFromDateTime(Trunc(ACtx.Fim))
  else if MatchStr(N, ['ID_CLIENTE', 'FK_CLIENTE']) then
    Result := ACtx.Cliente
  else if MatchStr(N, ['ID_PEDIDO', 'PEDIDO']) then
    Result := ACtx.Pedido
  else if N = 'ID_MESA' then
    Result := ACtx.Mesa
  else if MatchStr(N, ['ID_RODUTOS', 'ID']) then
    Result := ACtx.ProdutoId
  else if N = 'CODIGO' then
    Result := ACtx.ProdutoCodigo
  else if N = 'SOATIVAS' then
    Result := ACtx.Ativas
  else
    Result := Null;
end;

procedure TComparador.AtribuirParams(AQ: TFDQuery; const ACtx: TContexto);
var
  I: Integer;
  V: Variant;
  P: TFDParam;
begin
  for I := 0 to AQ.Params.Count - 1 do
  begin
    P := AQ.Params[I];
    V := ValorParam(P.Name, ACtx);
    if VarIsNull(V) then
    begin
      if P.DataType = ftUnknown then
        P.DataType := ftLargeint;
      P.Clear;
    end
    else if VarType(V) = varDate then
      P.AsDate := VarToDateTime(V)
    else if VarType(V) = varBoolean then
      P.AsBoolean := V
    else
      P.AsLargeInt := V;
  end;
end;

function TComparador.DescCenario(AQ: TFDQuery): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to AQ.Params.Count - 1 do
  begin
    if Result <> '' then
      Result := Result + ', ';
    if AQ.Params[I].IsNull then
      Result := Result + AQ.Params[I].Name + '=null'
    else if AQ.Params[I].DataType = ftDate then
      Result := Result + AQ.Params[I].Name + '=' + FormatDateTime('yyyy-mm-dd', AQ.Params[I].AsDate)
    else
      Result := Result + AQ.Params[I].Name + '=' + AQ.Params[I].AsString;
  end;
  if Result = '' then
    Result := '(sem parâmetros)';
end;

function TComparador.Linhas(AQ: TFDQuery; ACampos: TStrings): TStringList;
var
  Campos: TArray<TField>;
  I: Integer;
  SB: TStringBuilder;
begin
  SetLength(Campos, ACampos.Count);
  for I := 0 to ACampos.Count - 1 do
    Campos[I] := AQ.FindField(ACampos[I]);
  Result := TStringList.Create;
  SB := TStringBuilder.Create;
  try
    AQ.First;
    while not AQ.Eof do
    begin
      SB.Clear;
      for I := 0 to High(Campos) do
      begin
        if I > 0 then
          SB.Append(' | ');
        if Campos[I] = nil then
          SB.Append('<ausente>')
        else
          SB.Append(Normalizar(Campos[I]));
      end;
      Result.Add(SB.ToString);
      AQ.Next;
    end;
  finally
    SB.Free;
  end;
end;

procedure TComparador.CompararQuery(ACompPG: TComponenteDfm; const ASqlFB, ASqlPG: string);
var
  QF, QP: TFDQuery;
  Ctx: TContexto;
  Vistos: TDictionary<string, Boolean>;
  Campos: TStringList;
  LF, LP: TStringList;
  Chave, Rot: string;
  I, NCen, NDif, NLinhas: Integer;
  TemOrderBy, AvisouOrdem: Boolean;
begin
  Rot := ACompPG.Arquivo + ' ' + ACompPG.Nome;
  TemOrderBy := TRegEx.IsMatch(ASqlPG, '\border\s+by\b', [roIgnoreCase]);
  QF := NovaQuery(FFB);
  QP := NovaQuery(FPG);
  Vistos := TDictionary<string, Boolean>.Create;
  Campos := TStringList.Create;
  try
    try
      QF.SQL.Text := ASqlFB;
      QP.SQL.Text := ASqlPG;
    except
      on E: Exception do
      begin
        Saida('[ERRO] %s: %s', [Rot, E.Message]);
        Inc(FErros);
        Exit;
      end;
    end;
    NCen := 0;
    NDif := 0;
    NLinhas := 0;
    AvisouOrdem := False;
    for Ctx in FContextos do
    begin
      AtribuirParams(QF, Ctx);
      Chave := DescCenario(QF);
      if Vistos.ContainsKey(Chave) then
        Continue;
      Vistos.Add(Chave, True);
      if NCen >= FMaxCenarios then
        Break;
      Inc(NCen);
      AtribuirParams(QP, Ctx);
      try
        QF.Close;
        QF.Open;
      except
        on E: Exception do
        begin
          Saida('[ERRO] %s (FB) %s: %s', [Rot, Chave, E.Message.Replace(sLineBreak, ' | ')]);
          Inc(FErros);
          Exit;
        end;
      end;
      try
        QP.Close;
        QP.Open;
      except
        on E: Exception do
        begin
          Saida('[ERRO] %s (PG) %s: %s', [Rot, Chave, E.Message.Replace(sLineBreak, ' | ')]);
          Inc(FErros);
          Exit;
        end;
      end;
      if Campos.Count = 0 then
        for I := 0 to QF.FieldCount - 1 do
          Campos.Add(QF.Fields[I].FieldName);
      LF := Linhas(QF, Campos);
      LP := Linhas(QP, Campos);
      try
        Inc(NLinhas, LF.Count);
        if (LF.Text <> LP.Text) then
        begin
          LF.Sort;
          LP.Sort;
          if LF.Text = LP.Text then
          begin
            if TemOrderBy and not AvisouOrdem then
            begin
              Saida('[ORDEM] %s %s: mesmas linhas em ordem diferente', [Rot, Chave]);
              Inc(FAvisos);
              AvisouOrdem := True;
            end;
          end
          else
          begin
            Inc(NDif);
            if NDif <= 3 then
            begin
              Saida('[DIF] %s %s: FB %d linhas, PG %d linhas', [Rot, Chave, LF.Count, LP.Count]);
              Saida('       campos: %s', [string.Join(' | ', Campos.ToStringArray)]);
              for I := 0 to Max(LF.Count, LP.Count) - 1 do
                if (I >= LF.Count) or (I >= LP.Count) or (LF[I] <> LP[I]) then
                begin
                  if I < LF.Count then
                    Saida('       FB: %s', [LF[I]]);
                  if I < LP.Count then
                    Saida('       PG: %s', [LP[I]]);
                  Break;
                end;
            end;
          end;
        end;
      finally
        LF.Free;
        LP.Free;
      end;
    end;
    Inc(FCenarios, NCen);
    if NDif = 0 then
    begin
      Saida('[OK]   %s: %d cenários, %d linhas', [Rot, NCen, NLinhas]);
      Inc(FOk);
    end
    else
    begin
      Saida('[DIF]  %s: %d de %d cenários diferentes', [Rot, NDif, NCen]);
      Inc(FDif);
    end;
  finally
    Campos.Free;
    Vistos.Free;
    QP.Free;
    QF.Free;
  end;
end;

function TComparador.Executar(const APastaFB, APastaPG: string; AAmostra, AMaxCenarios: Integer;
  const AFiltro: string): Integer;

  procedure Ler(const APasta: string; ALista: TObjectList<TComponenteDfm>);
  var
    Arq: string;
  begin
    for Arq in TDirectory.GetFiles(APasta, '*.dfm') do
      LerDfm(Arq, ALista);
  end;

  function SqlSelect(AComp: TComponenteDfm): string;
  var
    S: TSqlDfm;
  begin
    Result := '';
    if not SameText(AComp.Classe, 'TFDQuery') then
      Exit;
    for S in AComp.Sqls do
      if SameText(S.Propriedade, 'SQL') and
        TRegEx.IsMatch(S.Texto, '\A\s*(select|with)\b', [roIgnoreCase]) then
        Exit(S.Texto);
  end;

var
  CompsFB, CompsPG: TObjectList<TComponenteDfm>;
  MapaFB: TDictionary<string, string>;
  C: TComponenteDfm;
  SqlFB, SqlPG: string;
begin
  FMaxCenarios := AMaxCenarios;
  MontarContextos(AAmostra);
  Saida('Cenários: %d (amostra de %d por temporada)', [FContextos.Count, AAmostra]);
  Saida('', []);
  CompsFB := TObjectList<TComponenteDfm>.Create(True);
  CompsPG := TObjectList<TComponenteDfm>.Create(True);
  MapaFB := TDictionary<string, string>.Create;
  try
    Ler(APastaFB, CompsFB);
    Ler(APastaPG, CompsPG);
    for C in CompsFB do
    begin
      SqlFB := SqlSelect(C);
      if SqlFB <> '' then
        MapaFB.AddOrSetValue(LowerCase(C.Arquivo + '.' + C.Nome), SqlFB);
    end;
    for C in CompsPG do
    begin
      if (AFiltro <> '') and not ContainsText(C.Arquivo + '.' + C.Nome, AFiltro) then
        Continue;
      SqlPG := SqlSelect(C);
      if SqlPG = '' then
        Continue;
      if not MapaFB.TryGetValue(LowerCase(C.Arquivo + '.' + C.Nome), SqlFB) then
      begin
        Saida('[AVISO] %s %s: não existe na versão Firebird', [C.Arquivo, C.Nome]);
        Inc(FAvisos);
        Continue;
      end;
      CompararQuery(C, SqlFB, SqlPG);
    end;
    Saida('', []);
    Saida('Resumo dados: %d iguais, %d com diferença, %d erros, %d avisos, %d cenários executados',
      [FOk, FDif, FErros, FAvisos, FCenarios]);
  finally
    MapaFB.Free;
    CompsPG.Free;
    CompsFB.Free;
  end;
  if (FDif > 0) or (FErros > 0) then
    Result := 1
  else
    Result := 0;
end;

initialization
  FS := TFormatSettings.Invariant;

end.
