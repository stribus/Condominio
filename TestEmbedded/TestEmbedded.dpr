program TestEmbedded;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.VCLUI.Wait,
  FireDAC.Comp.Client,
  FireDAC.DApt,
  FireDAC.ConsoleUI.Wait,
  Data.DB;

procedure TestarConexaoEmbedded;
var
  Conexao: TFDConnection;
  Query: TFDQuery;
  CaminhoFbClient: string;
  CaminhoDB: string;
  DriverLink: TFDPhysFBDriverLink;
begin
  Conexao := TFDConnection.Create(nil);
  Query := TFDQuery.Create(nil);
  DriverLink := TFDPhysFBDriverLink.Create(nil);
  try
    try
  // Caminho do fbclient.dll embedded (x86 no diretório pai)
  CaminhoFbClient := ExtractFilePath(ParamStr(0)) + '..\fbclient.dll';
      CaminhoDB := ExtractFilePath(ParamStr(0)) + '..\DADOS.FDB';
      
  DriverLink.VendorLib := CaminhoFbClient;
      
      Writeln('=== TESTE DE CONEXAO EMBEDDED FIREBIRD ===');
      Writeln('');
      Writeln('fbclient.dll: ' + CaminhoFbClient);
      Writeln('Database: ' + CaminhoDB);
      Writeln('');
      Writeln('Verificando arquivos...');
      
      if not FileExists(CaminhoFbClient) then
      begin
        Writeln('ERRO: fbclient.dll nao encontrado!');
        Exit;
      end;
      
      if not FileExists(CaminhoDB) then
      begin
        Writeln('ERRO: DADOS.FDB nao encontrado!');
        Exit;
      end;
      
      Writeln('Arquivos encontrados. OK');
      Writeln('');
      Writeln('Configurando conexao...');
      
      // Configurar parametros da conexao
      Conexao.Params.Clear;
      Conexao.Params.Add('DriverID=FB');
      Conexao.Params.Add('Database=' + CaminhoDB);
      Conexao.Params.Add('User_Name=SYSDBA');
      Conexao.Params.Add('Password=masterkey');
      Conexao.Params.Add('ClientLibrary=' + CaminhoFbClient);
      // Conexao.Params.Add('Server=');
      // Conexao.Params.Add('Port=');
      // Conexao.Params.Add('Protocol=Local'); // Removido para evitar forcar XNET
      Conexao.Params.Add('DropDatabase=No');
      
      Writeln('Tentando conectar...');
      Conexao.Connected := True;
      
      Writeln('');
      Writeln('*** CONEXAO ESTABELECIDA COM SUCESSO! ***');
      Writeln('');
      
      // Testar uma query simples
      Query.Connection := Conexao;
      Query.SQL.Text := 'SELECT COUNT(*) AS TOTAL FROM TEMPORADAS';
      Query.Open;
      
      Writeln('Teste de query executado com sucesso!');
      Writeln('Total de temporadas no banco: ' + Query.FieldByName('TOTAL').AsString);
      Writeln('');
      
      // Informações adicionais
      Writeln('=== INFORMACOES DA CONEXAO ===');
      Writeln('Connected: ' + BoolToStr(Conexao.Connected, True));
      Writeln('DriverName: ' + Conexao.DriverName);
      
      Query.Close;
      
      Writeln('');
      Writeln('=== TESTE CONCLUIDO COM SUCESSO! ===');
      
    except
      on E: Exception do
      begin
        Writeln('');
        Writeln('*** ERRO: ' + E.ClassName + ' ***');
        Writeln('Mensagem: ' + E.Message);
        Writeln('');
        Writeln('=== TESTE FALHOU ===');
      end;
    end;
  finally
    DriverLink.Free;
    Query.Free;
    Conexao.Free;
  end;
end;

begin
  try
    TestarConexaoEmbedded;
  except
    on E: Exception do
      Writeln(E.ClassName, ': ', E.Message);
  end;
  
  Writeln('');
//   Writeln('Pressione ENTER para sair...');
//   Readln;
end.
