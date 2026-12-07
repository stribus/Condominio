# Configuração do Ambiente de Desenvolvimento - pCondominios

## Dependências Externas

### 1. madExcept
**Localização:** `C:\Program Files (x86)\madCollection\`

**Componentes utilizados:**
- `madExcept` - Tratamento de exceções e geração de relatórios de erro
- `madLinkDisAsm` - Desmontador de código
- `madListHardware` - Listagem de hardware
- `madListProcesses` - Listagem de processos
- `madListModules` - Listagem de módulos carregados

**Configuração:**
- Adicionar os caminhos da madCollection ao Library Path do Delphi:
  - `C:\Program Files (x86)\madCollection\madBasic\Delphi<Version>\`
  - `C:\Program Files (x86)\madCollection\madDisAsm\Delphi<Version>\`
  - `C:\Program Files (x86)\madCollection\madExcept\Delphi<Version>\`
  - `C:\Program Files (x86)\madCollection\madKernel\Delphi<Version>\`

**Arquivo de configuração:** `pcondominios.mes`

### 2. FastReport VCL Enterprise
**Localização:** `D:\Delphi\FastReport VCL Enterprise v2023.1.3 for Delphi 12 Athens\`

**Versão:** v2023.1.3 for Delphi 12 Athens

**Componentes utilizados:**
- FastReport VCL - Motor de relatórios
- frxDB - Componentes de conexão com banco de dados
- frxTee - Integração com gráficos TeeChart

**Configuração:**
- Adicionar os caminhos do FastReport ao Library Path do Delphi:
  - `D:\Delphi\FastReport VCL Enterprise v2023.1.3 for Delphi 12 Athens\LibD29\`
  - `D:\Delphi\FastReport VCL Enterprise v2023.1.3 for Delphi 12 Athens\Source\`

### 3. JEDI VCL (Provavelmente usado)
Alguns componentes podem requerer JEDI VCL. Verificar se `JvPageControl` e outras units `Jv*` estão disponíveis.

## Firebird Embedded

### Estrutura Minimalista
O projeto usa **Firebird 3.0 Embedded** com a seguinte estrutura enxuta:

```
pcondominios.exe
fbclient.dll (x86, 32 bits)
zlib1.dll
msvcp100.dll
msvcr100.dll
firebird.conf (Providers = Engine12, ServerMode = Embedded)
databases.conf
config.ini
DADOS.FDB
intl/
  fbintl.conf
  fbintl.dll
plugins/
  engine12.dll
udf/
  (arquivos UDF se necessário)
```

### Pós-Build Automático
O script `PostBuild.bat` copia automaticamente todos os artefatos Firebird para a pasta de saída (`Win32\Debug` ou `Win32\Release`).

**Para ativar no Delphi:**
1. Project > Options > Building > Build Events
2. Post-build events > Commands:
   ```
   $(PROJECTDIR)PostBuild.bat $(Platform) $(Config)
   ```

## Compilação

### Via Delphi IDE
1. Abrir `pcondominios.dproj`
2. Build > Build pcondominios (Shift+F9)
3. O pós-build copiará os arquivos automaticamente

### Via Linha de Comando (DCC32)
```powershell
# Compilar
& "C:\Program Files (x86)\Embarcadero\Studio\23.0\bin\dcc32.exe" -B pcondominios.dpr

# Copiar artefatos manualmente (se não usar pós-build)
.\PostBuild.bat Win32 Debug
```

### Via MSBuild
```powershell
msbuild pcondominios.dproj /p:Config=Debug /p:Platform=Win32
```

## Configuração da Conexão (Embedded)

O sistema **ignora** o `config.ini` na inicialização e força modo embedded via código (`udtmCon.pas`):

```pascal
// Força embedded/local: ignora ConnectionDef
conexao.ConnectionDefName := '';
conexao.Params.Clear;
conexao.Params.Add('DriverID=FB');
conexao.Params.Add('User_Name=SYSDBA');
conexao.Params.Add('Password=masterkey');
conexao.Params.Add('CharacterSet=WIN1252');
conexao.Params.Add('Protocol=Local');
conexao.Params.Add('Server=');
conexao.Params.Add('Port=');
conexao.Params.Add('Database=' + lDatabasePath);
```

**Importante:**
- `fbclient.dll` deve ser **32 bits** (x86) na raiz do executável
- `firebird.conf` deve ter `Providers = Engine12` e `ServerMode = Embedded`
- Pasta `plugins` deve conter **apenas** `engine12.dll`

## Troubleshooting

### Erro: "Unable to complete network request to host localhost/127.0.0.1"
**Causa:** Tentativa de conexão TCP/IP em vez de embedded.

**Solução:**
1. Verificar se `fbclient.dll` (32 bits) está na mesma pasta do executável
2. Confirmar que `ConnectionDefName` está vazio no código
3. Verificar `firebird.conf`: `Providers = Engine12`, `ServerMode = Embedded`

### Erro: "Cannot load vendor library - has unsupported architecture [x64]"
**Causa:** `fbclient.dll` é 64 bits, mas o executável é 32 bits.

**Solução:** Usar `fbclient.dll` da raiz do projeto (32 bits), não de `Fb3_0_embeded\`.

### Erro: "Unit 'madExcept' not found"
**Causa:** madCollection não instalado ou não está no Library Path.

**Solução:**
1. Instalar madCollection de `C:\Program Files (x86)\madCollection\`
2. Adicionar caminhos ao Library Path do Delphi

### Erro: "Unit 'frx22' not found"
**Causa:** FastReport não instalado ou não está no Library Path.

**Solução:**
1. Instalar FastReport de `D:\Delphi\FastReport VCL Enterprise v2023.1.3 for Delphi 12 Athens\`
2. Adicionar caminhos ao Library Path do Delphi

## Estrutura de Pastas do Projeto

```
Condominio/
??? pcondominios.dpr          # Projeto principal
??? pcondominios.dproj        # Arquivo de projeto Delphi
??? pcondominios.mes          # Configuração madExcept
??? PostBuild.bat             # Script de pós-build
??? config.ini                # Configuração de conexão (ignorado no embedded)
??? DADOS.FDB                 # Banco de dados Firebird
??? Database.sql              # Script de criação do BD
??? fbclient.dll              # Firebird client 32 bits
??? zlib1.dll                 # Compressão (requerido pelo fbclient)
??? msvcp100.dll              # Visual C++ Runtime
??? msvcr100.dll              # Visual C++ Runtime
??? firebird.conf             # Configuração Firebird embedded
??? databases.conf            # Aliases de bancos
??? intl/                     # Módulos de internacionalização
??? plugins/                  # Plugins Firebird (engine12.dll)
??? udf/                      # User-Defined Functions
??? udtmCon.pas/.dfm          # DataModule de conexão
??? udtmRelatorios.pas/.dfm   # DataModule de relatórios
??? ufrmMain.pas/.dfm         # Formulário principal
??? UConexao.pas              # Classe de configuração (legado)
??? UGeral.pas                # Funções utilitárias
??? ufrmCad*.pas              # Formulários de cadastro
??? TestEmbedded/             # Projeto de teste de conexão
??? Win32/                    # Saída de compilação
?   ??? Debug/
?   ??? Release/
??? Fb3_0_embeded/            # Backup do Firebird completo (não usado)
```

## Notas de Versão

- **Delphi:** RAD Studio 12 Athens (v36.0)
- **Firebird:** 3.0.4 Embedded (32 bits)
- **madExcept:** 5.1.5
- **FastReport:** v2023.1.3 Enterprise
- **FireDAC:** Incluído no Delphi

## Referências

- [Documentação madExcept](http://help.madshi.net/)
- [Documentação FastReport](https://www.fast-report.com/documentation/)
- [Firebird Embedded Guide](https://firebirdsql.org/file/documentation/html/en/firebirddocs/fbembed/firebird-embedded.html)
