# Conexão, Design Técnico

> Unit: `conexao` | Arquivos: `udtmCon.pas`, `UConexao.pas`

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `Tdtmcon.DataModuleCreate` | `(Sender: TObject)` | — | Inicializa conexão; chamado automaticamente ao criar o DataModule |
| `Tdtmcon.getNextCod` | `(ATabela, ACampo: string; AWhere: string)` | `Int64` | `AWhere` pode ser string vazia; não usa parâmetros bind |
| `Tdtmcon.existsCod` | `(AValId, AValCod: Largeint; ATabela, ANomeId, ANomeCod: string)` | `Boolean` | Retorna `true` se outro registro já usa o mesmo código |
| `Tdtmcon.genNextId` | `(AGenerator: string; Aincremento: Integer)` | `Integer` | Executa `gen_id(generator, n)` no servidor Firebird |
| `dtmcon` | variável global `Tdtmcon` | — | Singleton criado automaticamente pelo DPR; acessível por todos os forms |

**Propriedades expostas (lidas por outros módulos):**

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `dtmcon.conexao` | `TFDConnection` | Conexão FireDAC compartilhada por todos os DataModules |
| `dtmcon.fdtrans1` | `TFDTransaction` | Transação global usada pelos formulários de cadastro |

## Fluxo Principal

**Inicialização (`DataModuleCreate`):**

1. Calcula `lBasePath` = pasta do executável (`ExtractFilePath(Application.ExeName)`)
2. Calcula `lRootPath` = dois níveis acima (`lBasePath + '..\..'`)
3. Verifica se `fbclient.dll` **e** `DADOS.FDB` existem em `lRootPath`
4. Se sim (modo dev) → usa `lRootPath` como raiz dos arquivos
5. Se não (modo prod) → usa `lBasePath` como raiz
6. Define `fdpdl1.Embedded := True` e `fdpdl1.VendorLib` com o caminho do `fbclient.dll`
7. Preenche `conexao.Params`: `DriverID=FB`, `Database=<path>/DADOS.FDB`, `User_Name=SYSDBA`, `Password=masterkey`, `CharacterSet=WIN1252`, `Protocol=Local`
8. Executa `conexao.Connected := True`
9. Se falhar → lança `Exception` com mensagem contendo o caminho de `VendorLib` e a mensagem do erro original

## Fluxos Alternativos

- **Falha de conexão:** exceção é propagada para cima — o formulário principal do sistema a captura e encerra a aplicação com mensagem ao usuário
- **Modo dev detectado incorretamente:** se `fbclient.dll` existir em `lRootPath` mas `DADOS.FDB` não, o sistema usa modo produção (ambos precisam existir)

## Dependências

- `FireDAC` (VCL) — componentes `TFDConnection`, `TFDTransaction`, `TFDPhysFBDriverLink`, `TFDQuery`, `TFDStoredProc`
- `Firebird 3.0 Embedded` — DLLs: `fbclient.dll`, `engine12.dll`, `fbintl.dll`, `zlib1.dll`
- `DADOS.FDB` — arquivo de banco de dados Firebird; deve estar presente no caminho resolvido

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Firebird Embedded forçado em runtime (`fdpdl1.Embedded := True`) em vez de configurado via IDE | `udtmCon.pas` — atribuição em `DataModuleCreate` | 🟢 |
| Detecção dev/prod por presença de arquivos, não por variável de ambiente ou config | `udtmCon.pas` — bloco `if FileExists(lRootPath+'\fbclient.dll') and FileExists(...)` | 🟢 |
| Credenciais hardcoded (`SYSDBA/masterkey`) — não lidas de `config.ini` ou variável de ambiente | `udtmCon.pas:113-114` | 🟢 |
| `getNextCod` usa SQL dinâmico com concatenação de strings (sem bind parameters) | `udtmCon.pas` — `Format('SELECT COALESCE(MAX(%s),0) FROM %s...', [ACampo, ATabela])` | 🟢 |
| `genNextId` usa `ExecSQLScalar` para retornar valor do generator atomicamente | `udtmCon.pas` | 🟢 |
| `TConexao` (classe em `UConexao.pas`) completamente bypassada — código legado mantido sem uso | `udtmCon.pas` — todo código de uso de `TConexao` está comentado | 🟢 |

## Estado Interno

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `conexao` | `TFDConnection` | Única instância de conexão — compartilhada via `dtmcon.conexao` |
| `fdtrans1` | `TFDTransaction` | Transação reutilizável; alguns módulos verificam `fdtrans1.Active` antes de iniciar |
| `fdpdl1` | `TFDPhysFBDriverLink` | Driver link para Firebird; configurado com `Embedded=True` e `VendorLib` |

O DataModule `dtmcon` é criado automaticamente pelo `pcondominios.dpr` como primeiro objeto da aplicação — antes dos formulários principais.

## Observabilidade

- Nenhum log estruturado implementado 🟡
- Erros de conexão resultam em `raise Exception(mensagem)` — exibidos via handler padrão do Delphi (dialog de erro)
- `madExcept` captura exceções não tratadas e envia relatório de crash (configurado no projeto)

## Riscos e Lacunas

- 🔴 Credenciais `SYSDBA/masterkey` hardcoded — qualquer pessoa com acesso ao executável (ou ao source) conhece a senha do banco
- 🟡 `getNextCod` não usa transação exclusiva — em cenário hipotético de multi-usuário, dois processos podem obter o mesmo MAX simultaneamente; aceitável apenas no contexto single-user embedded atual
- 🟡 SQL dinâmico com concatenação em `getNextCod` e `existsCod` — superfície de injeção SQL se parâmetros viessem de input externo; no contexto atual os chamadores passam nomes de tabelas/campos fixos, risco baixo
- 🟡 Ausência de timeout de conexão configurado explicitamente — depende do default do FireDAC
- 🟢 `UConexao.TConexao` é código morto — pode ser removida sem impacto funcional
