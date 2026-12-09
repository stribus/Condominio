unit UMapeamentoPg;

{ Regras de mapeamento de tipos para o PostgreSQL (decisão D8 do plano de
  migração). Com CharacterSet=UTF8 o PG devolve texto como WideString/WideMemo,
  e os .dfm usam TStringField/TMemoField. Mapeando para Ansi, nenhum .dfm muda;
  caracteres fora do CP1252 viram '?'.
  Usado pela conexão do app e pelo VerificaSQL, para os dois verem os mesmos
  tipos de campo. }

interface

uses
  FireDAC.Stan.Option;

procedure AplicarMapeamentoPg(AOpcoes: TFDFormatOptions);

implementation

uses
  FireDAC.Stan.Intf;

procedure AplicarMapeamentoPg(AOpcoes: TFDFormatOptions);
begin
  AOpcoes.OwnMapRules := True;
  AOpcoes.MapRules.Clear;
  with AOpcoes.MapRules.Add do
  begin
    SourceDataType := dtWideString;
    TargetDataType := dtAnsiString;
  end;
  with AOpcoes.MapRules.Add do
  begin
    SourceDataType := dtWideMemo;
    TargetDataType := dtMemo;
  end;
  // numeric(p,2): o FB entregava como FMTBcd e os .dfm usam TFMTBCDField.
  // Os numeric(p,4) continuam BCD (TBCDField nos .dfm).
  with AOpcoes.MapRules.Add do
  begin
    SourceDataType := dtBCD;
    ScaleMin := 2;
    ScaleMax := 2;
    TargetDataType := dtFmtBCD;
  end;
end;

end.
