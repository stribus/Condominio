unit UConexao;

{ Configuração da conexão com o PostgreSQL a partir do config.ini.

  [Condominio]
  Server=127.0.0.1
  Port=5433
  Database=condominio
  User_Name=condominio_app
  Password=...

  Sem Password, a libpq procura a senha no pgpass.conf do usuário do Windows. }

interface

uses
  System.SysUtils, System.IniFiles, FireDAC.Comp.Client;

type
  TConexao = class
  private
    FPath: string;
    FSecao: string;
    FServidor: string;
    FPorta: Integer;
    FDatabase: string;
    FUsuario: string;
    FSenha: string;
  public
    constructor Create(const APath: string; const ASecao: string = 'Condominio');
    procedure LeINI;
    procedure GravaINI;
    procedure Configurar(AConexao: TFDConnection);
    function Descricao: string;
    property Path: string read FPath;
    property Secao: string read FSecao;
    property Servidor: string read FServidor write FServidor;
    property Porta: Integer read FPorta write FPorta;
    property Database: string read FDatabase write FDatabase;
    property Usuario: string read FUsuario write FUsuario;
    property Senha: string read FSenha write FSenha;
  end;

implementation

constructor TConexao.Create(const APath: string; const ASecao: string);
begin
  inherited Create;
  if not FileExists(APath) then
    raise Exception.CreateFmt('Arquivo de configuração não encontrado: %s', [APath]);
  FPath := APath;
  FSecao := ASecao;
end;

procedure TConexao.LeINI;
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(FPath);
  try
    FServidor := Ini.ReadString(FSecao, 'Server', '127.0.0.1');
    FPorta := Ini.ReadInteger(FSecao, 'Port', 5433); // D6b: serviço próprio na 5433
    FDatabase := Ini.ReadString(FSecao, 'Database', 'condominio');
    FUsuario := Ini.ReadString(FSecao, 'User_Name', 'condominio_app');
    FSenha := Ini.ReadString(FSecao, 'Password', '');
  finally
    Ini.Free;
  end;
end;

procedure TConexao.GravaINI;
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(FPath);
  try
    Ini.WriteString(FSecao, 'Server', FServidor);
    Ini.WriteInteger(FSecao, 'Port', FPorta);
    Ini.WriteString(FSecao, 'Database', FDatabase);
    Ini.WriteString(FSecao, 'User_Name', FUsuario);
    Ini.WriteString(FSecao, 'Password', FSenha);
  finally
    Ini.Free;
  end;
end;

procedure TConexao.Configurar(AConexao: TFDConnection);
begin
  AConexao.Connected := False;
  AConexao.LoginPrompt := False;
  AConexao.Params.Clear;
  AConexao.Params.Add('DriverID=PG');
  AConexao.Params.Add('Server=' + FServidor);
  AConexao.Params.Add('Port=' + IntToStr(FPorta));
  AConexao.Params.Add('Database=' + FDatabase);
  AConexao.Params.Add('User_Name=' + FUsuario);
  if FSenha <> '' then
    AConexao.Params.Add('Password=' + FSenha);
  AConexao.Params.Add('CharacterSet=UTF8');
  AConexao.Params.Add('ApplicationName=pCondominios');
end;

function TConexao.Descricao: string;
begin
  Result := Format('%s@%s:%d/%s', [FUsuario, FServidor, FPorta, FDatabase]);
end;

end.
