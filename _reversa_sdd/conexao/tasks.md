# Conexão, Tarefas de Implementação

> Unit: `conexao` | Arquivos: `udtmCon.pas`, `UConexao.pas`

## Pré-requisitos

- [ ] Firebird 3.0 Embedded disponível (DLLs: `fbclient.dll`, `engine12.dll`, `fbintl.dll`, `zlib1.dll`)
- [ ] Arquivo `DADOS.FDB` criado (via `Database.sql` ou cópia do banco de referência)
- [ ] FireDAC configurado no projeto (componentes `TFDConnection`, `TFDTransaction`, `TFDPhysFBDriverLink`)

## Tarefas

- [ ] T-01 — Implementar detecção de ambiente dev/prod por presença de arquivos
  - Origem no legado: `udtmCon.pas` — bloco inicial de `DataModuleCreate`
  - Lógica: verificar se `fbclient.dll` **e** `DADOS.FDB` existem em `ExtractFilePath(exe) + '..\..'`; se sim, usar essa raiz; senão, usar pasta do executável
  - Critério de pronto: aplicação iniciada a partir de `Win32\Debug\` usa arquivos da raiz do projeto; iniciada a partir da pasta de instalação usa a própria pasta
  - Confiança: 🟢

- [ ] T-02 — Configurar `TFDPhysFBDriverLink` em runtime para Firebird Embedded
  - Origem no legado: `udtmCon.pas:DataModuleCreate` — atribuições `fdpdl1.Embedded := True` e `fdpdl1.VendorLib`
  - Lógica: definir `Embedded = True` e `VendorLib = <raiz_resolvida>\fbclient.dll` antes de abrir conexão
  - Critério de pronto: `fdpdl1.Embedded = True` e `VendorLib` aponta para o `fbclient.dll` correto para o ambiente
  - Confiança: 🟢

- [ ] T-03 — Configurar e abrir `TFDConnection` com parâmetros Firebird Embedded
  - Origem no legado: `udtmCon.pas:113-120`
  - Parâmetros: `DriverID=FB`, `Database=<raiz>/DADOS.FDB`, `User_Name=SYSDBA`, `Password=masterkey`, `CharacterSet=WIN1252`, `Protocol=Local`
  - Critério de pronto: `conexao.Connected = True` após execução; exceção descritiva lançada em caso de falha (incluir `VendorLib` na mensagem)
  - Confiança: 🟢

- [ ] T-04 — Implementar `getNextCod(ATabela, ACampo, AWhere): Int64`
  - Origem no legado: `udtmCon.pas` — função `getNextCod`
  - Lógica: executar `SELECT COALESCE(MAX(<ACampo>), 0) FROM <ATabela> [WHERE <AWhere>]` e retornar resultado + 1
  - Atenção: SQL montado por concatenação — manter mesmo comportamento; não introduzir bind parameters sem revisar todos os chamadores
  - Critério de pronto: retorna 1 para tabela vazia; retorna MAX+1 para tabela com dados; filtra por `AWhere` quando fornecido
  - Confiança: 🟢

- [ ] T-05 — Implementar `genNextId(AGenerator, Aincremento): Integer`
  - Origem no legado: `udtmCon.pas` — função `genNextId`
  - Lógica: executar `SELECT gen_id(<AGenerator>, <Aincremento>) FROM rdb$database` via `ExecSQLScalar`
  - Critério de pronto: retorna ID único e crescente; cada chamada com incremento 1 retorna valor anterior + 1
  - Confiança: 🟢

- [ ] T-06 — Implementar `existsCod(AValId, AValCod, ATabela, ANomeId, ANomeCod): Boolean`
  - Origem no legado: `udtmCon.pas` — função `existsCod`
  - Lógica: executar `SELECT FIRST 1 1 FROM <ATabela> WHERE <ANomeCod> = <AValCod> AND <ANomeId> <> <AValId>`; retornar `True` se resultado não vazio
  - Critério de pronto: retorna `True` quando existe duplicata (excluindo o próprio registro); retorna `False` quando código é único
  - Confiança: 🟢

- [ ] T-07 — Expor singleton `dtmcon` como variável global
  - Origem no legado: `udtmCon.pas` — declaração `var dtmcon: Tdtmcon` e criação automática via DPR
  - Critério de pronto: todos os módulos do sistema acessam `dtmcon.conexao` e `dtmcon.fdtrans1` sem instanciar `Tdtmcon` diretamente
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01 — Teste de inicialização em modo dev: executar a partir de `Win32\Debug\` com arquivos na raiz; verificar `conexao.Connected = True`
- [ ] TT-02 — Teste de inicialização em modo prod: executar com arquivos na pasta do executável; verificar `conexao.Connected = True`
- [ ] TT-03 — Teste de falha: remover `fbclient.dll`; verificar que exceção descritiva é lançada com o caminho tentado
- [ ] TT-04 — Teste de `getNextCod`: inserir 3 registros com CODIGO 1, 2, 3; chamar `getNextCod`; esperar retorno 4
- [ ] TT-05 — Teste de `getNextCod` em tabela vazia: esperar retorno 1
- [ ] TT-06 — Teste de `genNextId`: chamar duas vezes consecutivas com incremento 1; verificar que segundo retorno = primeiro + 1
- [ ] TT-07 — Teste de `existsCod`: inserir registro com CODIGO='001'; chamar `existsCod` com outro ID e mesmo código; esperar `True`
- [ ] TT-08 — Teste de `existsCod` com próprio ID: chamar `existsCod` com o ID do próprio registro; esperar `False`

## Ordem Sugerida

1. T-01, T-02, T-03 — estabelecer conexão (bloqueante para todas as demais tarefas)
2. T-04, T-05, T-06 — utilitários de ID (podem ser implementados em paralelo após T-03)
3. T-07 — exposição do singleton (depende de T-03)
4. TT-01 a TT-08 — testes após todos os utilitários implementados

## Lacunas Pendentes (🔴)

- Credenciais `SYSDBA/masterkey` estão hardcoded — decisão arquitetural a tomar: manter (aceitável para embedded single-user) ou externalizar para `config.ini`
- Se o sistema evoluir para multi-usuário, `getNextCod` precisa ser substituído por `genNextId` ou usar `SELECT ... FOR UPDATE` para evitar race condition
