unit UVerificaSQL;

{ Verificador de SQL dos .dfm contra o PostgreSQL (F3 do plano, item E1).

  Lê os .dfm da pasta de fontes e, para cada componente FireDAC:
  - TFDQuery com SELECT: abre no PG com os parâmetros trocados por NULL e
    compara a classe de cada campo persistente com a que o FireDAC cria para
    o PG, com as regras de mapeamento do app (UMapeamentoPg). Depois abre de
    novo com os campos persistentes do .dfm, como o app faz;
  - demais comandos (TFDUpdateSQL, TFDQuery sem SELECT): EXPLAIN, que valida
    o SQL sem executar;
  - TFDStoredProc: Prepare e confere os parâmetros com o ParamData do .dfm.
  Não grava nada no banco. SQL montado em código (.pas) fica de fora. }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  TConfigVerifica = record
    PastaFontes: string;
    PastaLibPq: string;
    PgServidor: string;
    PgPorta: Integer;
    PgBanco: string;
    PgUsuario: string;
    PgSenha: string;
    ArquivoRelatorio: string;
    Filtro: string;        // trecho de "arquivo.componente"; vazio = todos
  end;

  TCampoDfm = record
    Componente: string;
    Classe: string;
    FieldName: string;
    Size: Integer;         // 0 = não gravado no .dfm (padrão da classe)
    Precision: Integer;
    FieldKind: string;     // '' = fkData
  end;

  TParamDfm = record
    Nome: string;
    DataType: string;
  end;

  TSqlDfm = record
    Propriedade: string;   // SQL, InsertSQL, ModifySQL...
    Texto: string;
    Linha: Integer;
  end;

  TComponenteDfm = class
  public
    Arquivo: string;
    Nome: string;
    Classe: string;
    Linha: Integer;
    Proc: string;
    Sqls: TList<TSqlDfm>;
    Campos: TList<TCampoDfm>;
    Params: TList<TParamDfm>;
    constructor Create;
    destructor Destroy; override;
  end;

function LerDfm(const AArquivo: string; ALista: TObjectList<TComponenteDfm>): Integer;
function TrocarParamsPorNull(const ASQL: string): string;
function Verificar(const ACfg: TConfigVerifica): Integer;

implementation

uses
  System.TypInfo, System.RegularExpressions, System.IOUtils, System.Character,
  System.StrUtils, Data.DB, Data.FMTBcd, Data.SqlTimSt,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.Stan.Def,
  FireDAC.Stan.Async, FireDAC.Stan.Param, FireDAC.Phys, FireDAC.Phys.Intf,
  FireDAC.Phys.PG, FireDAC.Phys.PGDef, FireDAC.DApt, FireDAC.Comp.Client,
  FireDAC.Comp.DataSet, UMapeamentoPg;

const
  CLASSES_FD: array[0..4] of string =
    ('TFDQuery', 'TFDUpdateSQL', 'TFDStoredProc', 'TFDTable', 'TFDCommand');

{ TComponenteDfm }

constructor TComponenteDfm.Create;
begin
  inherited;
  Sqls := TList<TSqlDfm>.Create;
  Campos := TList<TCampoDfm>.Create;
  Params := TList<TParamDfm>.Create;
end;

destructor TComponenteDfm.Destroy;
begin
  Params.Free;
  Campos.Free;
  Sqls.Free;
  inherited;
end;

{ Leitura do .dfm }

// Lê os pedaços de literal do .dfm ('abc', #13, concatenados) a partir de AIni.
// ACont: a linha termina com '+'. AFecha: achou o ')' que fecha a lista.
function LerLiteral(const S: string; AIni: Integer; out ACont, AFecha: Boolean): string;
var
  P, N, Cod: Integer;
begin
  Result := '';
  ACont := False;
  AFecha := False;
  P := AIni;
  N := Length(S);
  while P <= N do
  begin
    case S[P] of
      '''':
        begin
          ACont := False;
          Inc(P);
          while P <= N do
          begin
            if S[P] = '''' then
            begin
              if (P < N) and (S[P + 1] = '''') then
              begin
                Result := Result + '''';
                Inc(P, 2);
                Continue;
              end;
              Inc(P);
              Break;
            end;
            Result := Result + S[P];
            Inc(P);
          end;
        end;
      '#':
        begin
          ACont := False;
          Inc(P);
          Cod := 0;
          while (P <= N) and CharInSet(S[P], ['0'..'9']) do
          begin
            Cod := Cod * 10 + Ord(S[P]) - Ord('0');
            Inc(P);
          end;
          Result := Result + Char(Cod);
        end;
      '+':
        begin
          ACont := True;
          Inc(P);
        end;
      ')':
        begin
          AFecha := True;
          Break;
        end;
    else
      Inc(P);
    end;
  end;
end;

function ValorLiteral(const S: string): string;
var
  Cont, Fecha: Boolean;
begin
  Result := LerLiteral(S, Pos('=', S) + 1, Cont, Fecha);
end;

// Lê um "X.Strings = (" a partir da linha seguinte a I; deixa I na linha do ')'.
function LerListaStrings(ALinhas: TStrings; var I: Integer): string;
var
  Itens: TStringList;
  Item, S: string;
  Cont, Fecha: Boolean;
begin
  Itens := TStringList.Create;
  try
    Item := '';
    while I < ALinhas.Count - 1 do
    begin
      Inc(I);
      S := Trim(ALinhas[I]);
      if S = '' then
        Continue;
      Item := Item + LerLiteral(S, 1, Cont, Fecha);
      if not Cont then
      begin
        Itens.Add(Item);
        Item := '';
      end;
      if Fecha then
        Break;
    end;
    Result := string.Join(sLineBreak, Itens.ToStringArray);
  finally
    Itens.Free;
  end;
end;

function LerDfm(const AArquivo: string; ALista: TObjectList<TComponenteDfm>): Integer;
var
  Linhas: TStringList;
  Enc: TEncoding;
  I, Prof, ProfComp, ProfCampo, Colecao: Integer;
  ColecaoParam, TemCampo, TemParam: Boolean;
  Comp: TComponenteDfm;
  Campo: TCampoDfm;
  Param: TParamDfm;
  Sql: TSqlDfm;
  S, Classe: string;
  M: TMatch;
begin
  Result := 0;
  Enc := TEncoding.GetEncoding(1252);
  Linhas := TStringList.Create;
  try
    Linhas.LoadFromFile(AArquivo, Enc);
    Prof := 0;
    ProfComp := -1;
    ProfCampo := -1;
    Colecao := 0;
    ColecaoParam := False;
    TemCampo := False;
    TemParam := False;
    Comp := nil;
    I := 0;
    while I < Linhas.Count do
    begin
      S := Trim(Linhas[I]);

      if Colecao > 0 then
      begin
        // dentro de "X = <" ... "end>": item/end não são objetos
        if S = 'item' then
        begin
          if ColecaoParam and (Colecao = 1) then
          begin
            Param := Default(TParamDfm);
            TemParam := True;
          end;
        end
        else if (S = 'end') or (S = 'end>') then
        begin
          if ColecaoParam and TemParam and (Colecao = 1) then
          begin
            Comp.Params.Add(Param);
            TemParam := False;
          end;
          if S = 'end>' then
          begin
            Dec(Colecao);
            if Colecao = 0 then
              ColecaoParam := False;
          end;
        end
        else if S.EndsWith('= <') then
          Inc(Colecao)
        else if ColecaoParam and TemParam and (Colecao = 1) then
        begin
          if S.StartsWith('Name = ') then
            Param.Nome := ValorLiteral(S)
          else if S.StartsWith('DataType = ') then
            Param.DataType := Trim(Copy(S, Pos('=', S) + 1, MaxInt));
        end;
        Inc(I);
        Continue;
      end;

      M := TRegEx.Match(S, '^(object|inherited|inline) (\w+): (\w+)');
      if M.Success then
      begin
        Inc(Prof);
        Classe := M.Groups[3].Value;
        if (Comp = nil) and MatchText(Classe, CLASSES_FD) then
        begin
          Comp := TComponenteDfm.Create;
          Comp.Arquivo := ExtractFileName(AArquivo);
          Comp.Nome := M.Groups[2].Value;
          Comp.Classe := Classe;
          Comp.Linha := I + 1;
          ProfComp := Prof;
        end
        else if (Comp <> nil) and (Prof = ProfComp + 1) and Classe.EndsWith('Field') then
        begin
          Campo := Default(TCampoDfm);
          Campo.Componente := M.Groups[2].Value;
          Campo.Classe := Classe;
          TemCampo := True;
          ProfCampo := Prof;
        end;
      end
      else if S = 'end' then
      begin
        if TemCampo and (Prof = ProfCampo) then
        begin
          Comp.Campos.Add(Campo);
          TemCampo := False;
        end
        else if (Comp <> nil) and (Prof = ProfComp) then
        begin
          ALista.Add(Comp);
          Inc(Result);
          Comp := nil;
        end;
        Dec(Prof);
      end
      else if S.EndsWith('= <') then
      begin
        Inc(Colecao);
        ColecaoParam := (Comp <> nil) and (Prof = ProfComp) and S.StartsWith('ParamData');
      end
      else if (Comp <> nil) and (Prof = ProfComp) then
      begin
        M := TRegEx.Match(S, '^(\w*SQL)\.Strings = \($');
        if M.Success then
        begin
          Sql.Propriedade := M.Groups[1].Value;
          Sql.Linha := I + 1;
          Sql.Texto := LerListaStrings(Linhas, I);
          Comp.Sqls.Add(Sql);
        end
        else if S.StartsWith('StoredProcName = ') then
          Comp.Proc := ValorLiteral(S);
      end
      else if TemCampo and (Prof = ProfCampo) then
      begin
        if S.StartsWith('FieldName = ') then
          Campo.FieldName := ValorLiteral(S)
        else if S.StartsWith('Size = ') then
          Campo.Size := StrToIntDef(Trim(Copy(S, Pos('=', S) + 1, MaxInt)), 0)
        else if S.StartsWith('Precision = ') then
          Campo.Precision := StrToIntDef(Trim(Copy(S, Pos('=', S) + 1, MaxInt)), 0)
        else if S.StartsWith('FieldKind = ') then
          Campo.FieldKind := Trim(Copy(S, Pos('=', S) + 1, MaxInt));
      end;
      Inc(I);
    end;
  finally
    Linhas.Free;
    Enc.Free;
  end;
end;

{ Utilitários de SQL }

// Troca :param por NULL fora de literais, identificadores e comentários.
// Mantém os casts do PG (::tipo).
function TrocarParamsPorNull(const ASQL: string): string;
var
  SB: TStringBuilder;
  I, J, N: Integer;
  C: Char;
begin
  SB := TStringBuilder.Create;
  try
    I := 1;
    N := Length(ASQL);
    while I <= N do
    begin
      C := ASQL[I];
      if (C = '''') or (C = '"') then
      begin
        SB.Append(C);
        Inc(I);
        while I <= N do
        begin
          SB.Append(ASQL[I]);
          if ASQL[I] = C then
          begin
            if (I < N) and (ASQL[I + 1] = C) then
            begin
              SB.Append(C);
              Inc(I, 2);
              Continue;
            end;
            Inc(I);
            Break;
          end;
          Inc(I);
        end;
      end
      else if (C = '-') and (I < N) and (ASQL[I + 1] = '-') then
      begin
        while (I <= N) and not CharInSet(ASQL[I], [#10, #13]) do
        begin
          SB.Append(ASQL[I]);
          Inc(I);
        end;
      end
      else if (C = '/') and (I < N) and (ASQL[I + 1] = '*') then
      begin
        J := Pos('*/', ASQL, I + 2);
        if J = 0 then
          J := N
        else
          J := J + 1;
        SB.Append(Copy(ASQL, I, J - I + 1));
        I := J + 1;
      end
      else if (C = ':') and (I < N) and (ASQL[I + 1] = ':') then
      begin
        SB.Append('::');
        Inc(I, 2);
      end
      else if (C = ':') and (I < N) and (ASQL[I + 1].IsLetter or (ASQL[I + 1] = '_')) then
      begin
        Inc(I);
        while (I <= N) and (ASQL[I].IsLetterOrDigit or (ASQL[I] = '_') or (ASQL[I] = '$')) do
          Inc(I);
        SB.Append('NULL');
      end
      else
      begin
        SB.Append(C);
        Inc(I);
      end;
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

function EhSelect(const ASQL: string): Boolean;
begin
  Result := TRegEx.IsMatch(ASQL,
    '\A\s*((--[^\n]*\n|/\*.*?\*/)\s*)*(select|with)\b', [roIgnoreCase, roSingleLine]);
end;

function Mensagem(E: Exception): string;
begin
  Result := E.Message.Replace(#13#10, ' | ').Replace(#10, ' | ').Replace(#13, ' | ');
end;

function CampoDeDados(const ACampo: TCampoDfm): Boolean;
begin
  Result := (ACampo.FieldName <> '') and not SameText(ACampo.Classe, 'TAggregateField') and
    ((ACampo.FieldKind = '') or SameText(ACampo.FieldKind, 'fkData'));
end;

function DescCampoDfm(const ACampo: TCampoDfm): string;
begin
  Result := ACampo.Classe;
  if ACampo.Precision > 0 then
    Result := Format('%s(%d,%d)', [Result, ACampo.Precision, ACampo.Size])
  else if ACampo.Size > 0 then
    Result := Format('%s(%d)', [Result, ACampo.Size]);
end;

function DescFieldDef(AFD: TFieldDef): string;
begin
  Result := AFD.FieldClass.ClassName;
  case AFD.DataType of
    ftBCD, ftFMTBcd:
      Result := Format('%s(%d,%d)', [Result, AFD.Precision, AFD.Size]);
    ftString, ftWideString, ftFixedChar, ftFixedWideChar:
      Result := Format('%s(%d)', [Result, AFD.Size]);
  end;
end;

{ TVerificador }

type
  TVerificador = class
  private
    FCfg: TConfigVerifica;
    FLink: TFDPhysPgDriverLink;
    FConn: TFDConnection;
    FRel: TStreamWriter;
    FOk, FErros, FDifTipos, FAvisos: Integer;
    FPares: TDictionary<string, Integer>;
    procedure Saida(const AMsg: string); overload;
    procedure Saida(const AFmt: string; const AArgs: array of const); overload;
    procedure Conectar;
    function NovaQuery: TFDQuery;
    function Rotulo(AComp: TComponenteDfm; const ASql: TSqlDfm): string;
    procedure VerificarSelect(AComp: TComponenteDfm; const ASql: TSqlDfm);
    procedure VerificarExplain(AComp: TComponenteDfm; const ASql: TSqlDfm);
    procedure VerificarProc(AComp: TComponenteDfm);
  public
    constructor Create(const ACfg: TConfigVerifica);
    destructor Destroy; override;
    function Executar: Integer;
  end;

constructor TVerificador.Create(const ACfg: TConfigVerifica);
begin
  inherited Create;
  FCfg := ACfg;
  FPares := TDictionary<string, Integer>.Create;
  FRel := TStreamWriter.Create(FCfg.ArquivoRelatorio, False, TEncoding.UTF8);
end;

destructor TVerificador.Destroy;
begin
  FConn.Free;
  FLink.Free;
  FRel.Free;
  FPares.Free;
  inherited;
end;

procedure TVerificador.Saida(const AMsg: string);
begin
  Writeln(AMsg);
  FRel.WriteLine(AMsg);
end;

procedure TVerificador.Saida(const AFmt: string; const AArgs: array of const);
begin
  Saida(Format(AFmt, AArgs));
end;

procedure TVerificador.Conectar;
begin
  FLink := TFDPhysPgDriverLink.Create(nil);
  FLink.VendorLib := IncludeTrailingPathDelimiter(FCfg.PastaLibPq) + 'libpq.dll';
  FConn := TFDConnection.Create(nil);
  FConn.LoginPrompt := False;
  FConn.Params.Add('DriverID=PG');
  FConn.Params.Add('Server=' + FCfg.PgServidor);
  FConn.Params.Add('Port=' + IntToStr(FCfg.PgPorta));
  FConn.Params.Add('Database=' + FCfg.PgBanco);
  FConn.Params.Add('User_Name=' + FCfg.PgUsuario);
  if FCfg.PgSenha <> '' then
    FConn.Params.Add('Password=' + FCfg.PgSenha);
  FConn.Params.Add('CharacterSet=UTF8');
  AplicarMapeamentoPg(FConn.FormatOptions);
  FConn.Connected := True;
end;

function TVerificador.NovaQuery: TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConn;
  Result.ResourceOptions.ParamCreate := False;
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
  Result.FetchOptions.Mode := fmOnDemand;
  Result.FetchOptions.RowsetSize := 10;
end;

function TVerificador.Rotulo(AComp: TComponenteDfm; const ASql: TSqlDfm): string;
begin
  Result := Format('%s:%d %s.%s', [AComp.Arquivo, ASql.Linha, AComp.Nome, ASql.Propriedade]);
end;

procedure TVerificador.VerificarSelect(AComp: TComponenteDfm; const ASql: TSqlDfm);
var
  Q, Q2: TFDQuery;
  Campo: TCampoDfm;
  Idx, NDif, NCampos, Tam, Qtd: Integer;
  FD: TFieldDef;
  ClassePg, Rot, SqlPg, Par: string;
  ClasseF: TPersistentClass;
  F: TField;
begin
  Rot := Rotulo(AComp, ASql);
  SqlPg := TrocarParamsPorNull(ASql.Texto);
  Q := NovaQuery;
  try
    try
      Q.Open(SqlPg);
    except
      on E: Exception do
      begin
        Saida('[ERRO] %s: %s', [Rot, Mensagem(E)]);
        Inc(FErros);
        Exit;
      end;
    end;

    // 1) classe esperada pelo .dfm x classe que o FireDAC cria para o PG
    NDif := 0;
    NCampos := 0;
    for Campo in AComp.Campos do
    begin
      if not CampoDeDados(Campo) then
        Continue;
      Inc(NCampos);
      Idx := Q.FieldDefs.IndexOf(Campo.FieldName);
      if Idx < 0 then
      begin
        Saida('[ERRO] %s: campo %s não vem no resultado do PG', [Rot, Campo.FieldName]);
        Inc(FErros);
        Inc(NDif);
        Continue;
      end;
      FD := Q.FieldDefs[Idx];
      ClassePg := FD.FieldClass.ClassName;
      if not SameText(ClassePg, Campo.Classe) then
      begin
        Saida('[TIPO] %s: %s  dfm %s  PG %s',
          [Rot, Campo.FieldName, DescCampoDfm(Campo), DescFieldDef(FD)]);
        Inc(FDifTipos);
        Inc(NDif);
        Par := Campo.Classe + ' -> ' + ClassePg;
        if FPares.TryGetValue(Par, Qtd) then
          FPares[Par] := Qtd + 1
        else
          FPares.Add(Par, 1);
      end
      else if SameText(Campo.Classe, 'TStringField') then
      begin
        Tam := Campo.Size;
        if Tam = 0 then
          Tam := 20; // padrão do TStringField, não gravado no .dfm
        if Tam <> FD.Size then
        begin
          Saida('[AVISO] %s: %s  tamanho dfm %d  PG %d', [Rot, Campo.FieldName, Tam, FD.Size]);
          Inc(FAvisos);
        end;
      end;
    end;
  finally
    Q.Free;
  end;

  // 2) abre com os campos persistentes do .dfm, como o app
  Q2 := NovaQuery;
  try
    for Campo in AComp.Campos do
    begin
      if not CampoDeDados(Campo) then
        Continue;
      ClasseF := GetClass(Campo.Classe);
      if (ClasseF = nil) or not ClasseF.InheritsFrom(TField) then
        Continue;
      F := TFieldClass(ClasseF).Create(Q2);
      F.FieldName := Campo.FieldName;
      if (F is TBCDField) or (F is TFMTBCDField) then
      begin
        if Campo.Precision > 0 then
        begin
          if F is TBCDField then
            TBCDField(F).Precision := Campo.Precision
          else
            TFMTBCDField(F).Precision := Campo.Precision;
        end;
        if Campo.Size > 0 then
          F.Size := Campo.Size;
      end
      else if (F is TStringField) or (F is TWideStringField) or (F is TBytesField) then
      begin
        if Campo.Size > 0 then
          F.Size := Campo.Size;
      end;
      F.DataSet := Q2;
    end;
    try
      Q2.Open(SqlPg);
      Inc(FOk);
      if NDif = 0 then
        Saida('[OK]   %s (%d campos)', [Rot, NCampos])
      else
        Saida('[OK*]  %s (%d campos, %d divergências acima; abre mesmo assim)', [Rot, NCampos, NDif]);
    except
      on E: Exception do
      begin
        Saida('[ABRE] %s: %s', [Rot, Mensagem(E)]);
        Inc(FErros);
      end;
    end;
  finally
    Q2.Free;
  end;
end;

procedure TVerificador.VerificarExplain(AComp: TComponenteDfm; const ASql: TSqlDfm);
var
  Q: TFDQuery;
  Rot: string;
begin
  Rot := Rotulo(AComp, ASql);
  Q := NovaQuery;
  try
    try
      Q.Open('explain ' + TrocarParamsPorNull(ASql.Texto));
      Saida('[OK]   %s (explain)', [Rot]);
      Inc(FOk);
    except
      on E: Exception do
      begin
        Saida('[ERRO] %s: %s', [Rot, Mensagem(E)]);
        Inc(FErros);
      end;
    end;
  finally
    Q.Free;
  end;
end;

procedure TVerificador.VerificarProc(AComp: TComponenteDfm);
var
  SP: TFDStoredProc;
  P: TParamDfm;
  Par: TFDParam;
  I, NErr: Integer;
  Rot, TipoPg: string;
  Achou: Boolean;
begin
  Rot := Format('%s:%d %s(%s)', [AComp.Arquivo, AComp.Linha, AComp.Nome, AComp.Proc]);
  SP := TFDStoredProc.Create(nil);
  try
    SP.Connection := FConn;
    SP.StoredProcName := AComp.Proc;
    try
      SP.Prepare;
    except
      on E: Exception do
      begin
        Saida('[ERRO] %s: %s', [Rot, Mensagem(E)]);
        Inc(FErros);
        Exit;
      end;
    end;
    NErr := 0;
    for P in AComp.Params do
    begin
      Par := SP.Params.FindParam(P.Nome);
      if Par = nil then
      begin
        Saida('[ERRO] %s: parâmetro %s do .dfm não existe na função', [Rot, P.Nome]);
        Inc(FErros);
        Inc(NErr);
        Continue;
      end;
      TipoPg := GetEnumName(TypeInfo(TFieldType), Ord(Par.DataType));
      if (P.DataType <> '') and not SameText(P.DataType, TipoPg) then
      begin
        Saida('[TIPO] %s: parâmetro %s  dfm %s  PG %s', [Rot, P.Nome, P.DataType, TipoPg]);
        Inc(FDifTipos);
      end;
    end;
    for I := 0 to SP.Params.Count - 1 do
    begin
      if not (SP.Params[I].ParamType in [ptInput, ptInputOutput]) then
        Continue;
      Achou := False;
      for P in AComp.Params do
        if SameText(P.Nome, SP.Params[I].Name) then
          Achou := True;
      if not Achou then
      begin
        Saida('[AVISO] %s: parâmetro %s da função não está no .dfm', [Rot, SP.Params[I].Name]);
        Inc(FAvisos);
      end;
    end;
    if NErr = 0 then
    begin
      Saida('[OK]   %s (%d parâmetros)', [Rot, SP.Params.Count]);
      Inc(FOk);
    end;
  finally
    SP.Free;
  end;
end;

function TVerificador.Executar: Integer;
var
  Arquivos: TArray<string>;
  Arq: string;
  Comps: TObjectList<TComponenteDfm>;
  Comp: TComponenteDfm;
  Sql: TSqlDfm;
  Par: TPair<string, Integer>;
begin
  Conectar;
  Comps := TObjectList<TComponenteDfm>.Create(True);
  try
    Arquivos := TDirectory.GetFiles(FCfg.PastaFontes, '*.dfm');
    TArray.Sort<string>(Arquivos);
    for Arq in Arquivos do
      LerDfm(Arq, Comps);
    Saida('VerificaSQL %s', [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)]);
    Saida('Banco: %s:%d/%s', [FCfg.PgServidor, FCfg.PgPorta, FCfg.PgBanco]);
    Saida('Fontes: %s (%d .dfm, %d componentes FireDAC)',
      [FCfg.PastaFontes, Length(Arquivos), Comps.Count]);
    if FCfg.Filtro <> '' then
      Saida('Filtro: %s', [FCfg.Filtro]);
    Saida('');

    for Comp in Comps do
    begin
      if (FCfg.Filtro <> '') and not ContainsText(Comp.Arquivo + '.' + Comp.Nome, FCfg.Filtro) then
        Continue;
      if SameText(Comp.Classe, 'TFDStoredProc') then
      begin
        VerificarProc(Comp);
        Continue;
      end;
      if Comp.Sqls.Count = 0 then
      begin
        if Comp.Campos.Count > 0 then
        begin
          Saida('[AVISO] %s:%d %s: sem SQL no .dfm (vem do código ou do form base); %d campos não conferidos',
            [Comp.Arquivo, Comp.Linha, Comp.Nome, Comp.Campos.Count]);
          Inc(FAvisos);
        end;
        Continue;
      end;
      for Sql in Comp.Sqls do
      begin
        if Trim(Sql.Texto) = '' then
          Continue;
        if SameText(Sql.Propriedade, 'SQL') and EhSelect(Sql.Texto) then
          VerificarSelect(Comp, Sql)
        else
          VerificarExplain(Comp, Sql);
      end;
    end;

    Saida('');
    Saida('Resumo: %d OK, %d erros, %d divergências de tipo, %d avisos',
      [FOk, FErros, FDifTipos, FAvisos]);
    for Par in FPares do
      Saida('  %3d x %s', [Par.Value, Par.Key]);
    Saida('Relatório: %s', [FCfg.ArquivoRelatorio]);
  finally
    Comps.Free;
  end;
  if FErros > 0 then
    Result := 1
  else
    Result := 0;
end;

function Verificar(const ACfg: TConfigVerifica): Integer;
var
  V: TVerificador;
begin
  V := TVerificador.Create(ACfg);
  try
    Result := V.Executar;
  finally
    V.Free;
  end;
end;

initialization
  RegisterClasses([TStringField, TWideStringField, TSmallintField, TShortintField,
    TByteField, TIntegerField, TLongWordField, TWordField, TLargeintField,
    TAutoIncField, TBooleanField, TFloatField, TSingleField, TExtendedField,
    TCurrencyField, TBCDField, TFMTBCDField, TDateField, TTimeField,
    TDateTimeField, TSQLTimeStampField, TMemoField, TWideMemoField, TBlobField,
    TBytesField, TVarBytesField, TGuidField]);

end.
