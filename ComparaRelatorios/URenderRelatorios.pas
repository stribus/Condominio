unit URenderRelatorios;

{ F4, parte 2: gera em PDF os relatórios do udtmRelatorios a partir do
  PostgreSQL, abrindo as queries como o ufrmMain faz, para a temporada ativa.
  Usa o udtmCon do app (lê o config.ini ao lado do .exe). Erros de script ou
  de campo do FastReport aparecem aqui sem precisar abrir a tela. }

interface

uses
  System.SysUtils;

function RenderizarRelatorios(const APastaSaida: string; ALog: TProc<string>): Integer;

implementation

uses
  System.Classes, System.IOUtils, Data.DB, FireDAC.Comp.Client, frxClass,
  frxExportPDF, udtmCon, udtmRelatorios;

function RenderizarRelatorios(const APastaSaida: string; ALog: TProc<string>): Integer;
var
  R: TdtmRelatorios;
  Q: TFDQuery;
  IdTemp: Int64;
  Ini, Fim: TDate;
  Ok, Erros: Integer;

  procedure Render(const ANome: string; APreparar: TProc; ARel: TfrxReport);
  var
    Pdf: TfrxPDFExport;
    Arq: string;
  begin
    Arq := TPath.Combine(APastaSaida, ANome + '.pdf');
    try
      APreparar();
      ARel.EngineOptions.SilentMode := True;
      ARel.ShowProgress := False;
      ARel.Errors.Clear;
      if not ARel.PrepareReport(True) or (ARel.Errors.Count > 0) then
        raise Exception.Create('PrepareReport: ' + ARel.Errors.Text.Trim);
      Pdf := TfrxPDFExport.Create(nil);
      try
        Pdf.ShowDialog := False;
        Pdf.ShowProgress := False;
        Pdf.OpenAfterExport := False;
        Pdf.FileName := Arq;
        if not ARel.Export(Pdf) then
          raise Exception.Create('Export falhou');
      finally
        Pdf.Free;
      end;
      ALog(Format('[OK]   %-26s %3d página(s)  %s', [ANome, ARel.PreviewPages.Count, Arq]));
      Inc(Ok);
    except
      on E: Exception do
      begin
        ALog(Format('[ERRO] %-26s %s', [ANome, E.Message.Replace(sLineBreak, ' | ')]));
        Inc(Erros);
      end;
    end;
  end;

begin
  Ok := 0;
  Erros := 0;
  ForceDirectories(APastaSaida);
  dtmcon := Tdtmcon.Create(nil);
  try
    Q := TFDQuery.Create(nil);
    try
      Q.Connection := dtmcon.conexao;
      Q.Open('select id_temporadas, periodo_inicial, coalesce(periodo_final, current_date) ' +
        'from temporadas where ativo');
      if Q.IsEmpty then
        raise Exception.Create('Nenhuma temporada ativa');
      IdTemp := Q.Fields[0].AsLargeInt;
      Ini := Trunc(Q.Fields[1].AsDateTime);
      Fim := Trunc(Q.Fields[2].AsDateTime);
    finally
      Q.Free;
    end;
    ALog(Format('Relatórios: temporada %d, %s a %s, banco %s',
      [IdTemp, DateToStr(Ini), DateToStr(Fim), dtmcon.conexao.Params.Values['Database']]));

    R := TdtmRelatorios.Create(nil);
    try
      Render('ExtratoDiarioCaderno',
        procedure
        begin
          R.fdqExtratoDiario.Close;
          R.fdqExtratoDiario.Open;
        end, R.frepExtratoDiarioCaderno);

      Render('ExtratoCaderno',
        procedure
        begin
          R.fdqProdutoslookup.Close;
          R.fdqProdutoslookup.Open;
          R.fdqRelClientes.Close;
          R.fdqRelClientes.ParamByName('id_temporada').AsInteger := IdTemp;
          R.fdqRelClientes.Open;
          R.fdqExtratoCliente.Close;
          R.fdqExtratoCliente.Open;
        end, R.frepExtratoCaderno);

      Render('Saldo',
        procedure
        begin
          R.fdqSaldo.Close;
          R.fdqSaldo.Open;
        end, R.frepSaldo);

      Render('Pagamentos',
        procedure
        begin
          R.fdqRelPagamentos.Close;
          R.fdqRelPagamentos.ParamByName('DATAINICIO').Value := Ini;
          R.fdqRelPagamentos.ParamByName('DATAFIM').Value := Fim;
          R.fdqRelPagamentos.Open;
        end, R.frepPagamentos);

      Render('PagtoTipo',
        procedure
        begin
          R.fdqPagamentosTipo.Close;
          R.fdqPagamentosTipo.ParamByName('DATA_INI').Value := Ini;
          R.fdqPagamentosTipo.ParamByName('DATA_FIM').Value := Fim;
          R.fdqPagamentosTipo.Open;
        end, R.frepPagtoTipo);

      Render('RelExcluido',
        procedure
        begin
          R.fdqRelExluido.Close;
          R.fdqRelExluido.Open;
        end, R.frepRelExcluido);

      Render('IOS',
        procedure
        begin
          R.fdqIOS.Close;
          R.fdqIOS.Open;
        end, R.frepIOS);

      Render('RelPedidos',
        procedure
        begin
          R.fdqRelPedidos.Close;
          R.fdqrelPedidoProdutos.Close;
          R.fdqRelPedidosPagto.Close;
          R.fdqRelPedidos.ParamByName('DATAI').Value := Ini;
          R.fdqRelPedidos.ParamByName('DATAF').Value := Fim;
          R.fdqRelPedidos.Open;
          R.fdqrelPedidoProdutos.Open;
          R.fdqRelPedidosPagto.Open;
        end, R.frepRelPedidos);

      Render('ProdutosGrpDia',
        procedure
        begin
          R.fdqProdutosVendidos.Close;
          R.fdqProdutosVendidos.IndexFieldNames := R.fdqProdutosVendidosDIA.FieldName;
          R.fdqProdutosVendidos.ParamByName('DATAINI').Value := Ini;
          R.fdqProdutosVendidos.ParamByName('DATAFIM').Value := Fim;
          R.fdqProdutosVendidos.Open;
        end, R.frepProdutosGrpDia);

      Render('DebitosAcom',
        procedure
        begin
          R.fdqDebitosAcom.Close;
          R.fdqDebitosAcom.Open;
        end, R.frepDebitosAcom);

      Render('VendaTipos',
        procedure
        begin
          R.fdqVendaTipos.Close;
          R.fdqVendaTipos.Open;
        end, R.frepVendaTipos);

      Render('ProdutosGrpProd',
        procedure
        begin
          R.fdqProdutosVendidos.Close;
          R.fdqProdutosVendidos.IndexFieldNames := R.fdqProdutosVendidosCODIGO.FieldName;
          R.fdqProdutosVendidos.ParamByName('DATAINI').Value := Ini;
          R.fdqProdutosVendidos.ParamByName('DATAFIM').Value := Fim;
          R.fdqProdutosVendidos.Open;
        end, R.frepProdutosGrpProd);
    finally
      R.Free;
    end;
  finally
    FreeAndNil(dtmcon);
  end;
  ALog(Format('Resumo relatórios: %d gerados, %d com erro', [Ok, Erros]));
  if Erros > 0 then
    Result := 1
  else
    Result := 0;
end;

end.
