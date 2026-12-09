# Plano de migração: Firebird 3 → PostgreSQL

Branch: `feature/postgres` (saiu de `develop`). Objetivo: sair do Firebird embarcado, migrando os dados existentes dos clientes.

## 1. Levantamento (estado atual)

Fonte: DDL real extraído do `DADOS.FDB` (`isql -x`). O `Database.sql` está incompleto: não tem os generators, os domínios nem o `COMPUTED BY`.

| Item | Quantidade / detalhe |
|---|---|
| Tabelas | 12 (+ `IBE$LOG_*`, criadas pelo IBExpert: **não migrar**) |
| Generators | `GEN_CLIENTE`, `GEN_ENTRADA_SAIDA_ID`, `GEN_MOV_PRODUTO`, `GEN_PEDIDO`, `GEN_PRODUTO`, `GEN_TEMPORADAS`, `GEN_USUARIOS_ID` |
| Domínios | `D_ANO`, `D_DESCRICAO` (`WIN1252 COLLATE WIN_PTBR`, 16 colunas), `D_FIELD_TYPE`, `D_FK`, `D_ID` |
| Views | `MESA_PEDIDO` (com trigger `MESA_PEDIDO_BI0`, que a torna atualizável), `SALDO_CLIENTE` (window function), `VENDAS_ACOMULADO` (lê da SP selecionável) |
| SPs | `PR_FECHAR_ANOTAR`, `PR_FECHAR_PAGAR`, `PR_LANCAR_CADERNETA_DIRETO`, `PR_PAGAR_CADERNETA_DIRETO` (via `TFDStoredProc`), `PR_VENDAS_ACOMULADO` (selecionável, com `SUSPEND`) |
| Triggers | `TR_TEMPOR_ATIVO`, `TR_TEMPOR_DATA_FIM`, `CADERNETA_CLIENTE_AI0`, `CADERNETA_CLIENTE_BIU0`, `MESA_PEDIDO_BI0`, `USUARIOS_BI`, `MOV_PRODUTO_BI0`, `ENTRADA_SAIDA_BI` |
| Coluna calculada | `MOV_PRODUTO.DIA_MOV COMPUTED BY (cast(data_hora as date))` |
| Charset | Banco com **default `WIN1250`**; conexão em `WIN1252`. As colunas sem domínio (`CLIENTE.OBS`, `DEPENDENTES.OBS`, `CONFIGURACOES.T_VARCHAR`, `USUARIOS.PWD`) estão em WIN1250 |
| App | 57 `TFDQuery`, 3 `TFDUpdateSQL`, 15 `TfrxReport` |

### SQL específico de Firebird no app

| Construção | Onde | PostgreSQL |
|---|---|---|
| `iif(c, a, b)` | `udtmRelatorios.dfm` (maioria), `ufrmAnotar.dfm`, `uFrmConta.dfm`, `ufrmPagamento.dfm`, `ufrmMain.dfm` | `CASE WHEN c THEN a ELSE b END` |
| `first 1` | `udtmCon.pas:135`, `ufrmCadClientes.pas:216`, `ufrmCadProdutos.pas:104` | `LIMIT 1` |
| `gen_id(%s,%d) from rdb$database` | `udtmCon.pas:163` | `select nextval('%s')` |
| `update or insert ... matching` | `ufrmManutencaoMesa.dfm:1196`, `:1223` | `insert ... on conflict (id_pedido) do update` |
| `coalesce(fk_produto, 'T'\|\|tipo_pagamento)` | `ufrmManutencaoMesa.dfm:899`, `uFrmConta.dfm:604`, `udtmRelatorios.dfm:1509`, view `SALDO_CLIENTE` | `coalesce(fk_produto::text, 'T'\|\|tipo_pagamento)`: no PG o `coalesce(bigint, text)` dá erro de tipo |
| `dateadd(day, -1, x)` | trigger `TR_TEMPOR_DATA_FIM` | `x - 1` (date) |
| `RETURNING ... INTO :var`, `SUSPEND` | SPs | PL/pgSQL `RETURNING ... INTO v`, `RETURN NEXT` / `RETURNS TABLE` |
| `UpdateOptions.GeneratorName` | `ufrmCadClientes`, `ufrmCadEntradasSaidas`, `ufrmCadUsuario`, `ufrmValidaUsuario`, `ufrmManutencaoMesa` (`.dfm`) | Continua valendo: no driver PG do FireDAC é o nome da sequence (nomes em minúsculas) |

`IIF` dentro de memos do FastReport (`[IIF(<...>)]`) é função do FastReport, não SQL: **não mexer**.

Não há `LIKE`, `CONTAINING` nem `UPPER` no SQL. A collation case-insensitive (`WIN_PTBR`) afeta só ordenação, igualdade e `UNIQUE`.

## 2. Decisões em aberto (preciso da sua escolha)

| # | Decisão | Opções | Recomendação |
|---|---|---|---|
| D1 | Plataforma | **a)** Win32 + `libpq` da versão 10 (último build 32-bit), conectando num servidor PG 17<br>**b)** Migrar o app para Win64 (FastReport, JVCL e madExcept têm Win64) | **Decidido: b (Win64).** Plataforma habilitada no `.dproj` (commit "Habilita plataforma Win64 no projeto"); compila em Debug Win32 e Win64. FastReport Win64 compilado a partir de `Source` (só há DCUs Win32 em `LibD29`) |
| D2 | Case/acento em `D_DESCRICAO` | **a)** Collation ICU não determinística (`und-u-ks-level1`) nas colunas que hoje usam `D_DESCRICAO`: mantém `'Coca' = 'coca'` e o `UNIQUE (FK_TEMPORADA, NOME)` igual ao de hoje<br>**b)** Collation `pt-BR-x-icu` determinística: case-sensitive, comportamento muda | **a**. Ressalva: `LIKE` não funciona em collation não determinística antes do PG 18. Hoje não há `LIKE`, mas um filtro futuro vai exigir `ILIKE` com `COLLATE` explícito |
| D3 | Coluna `MESA."LEFT"` | **a)** Renomear para `POS_LEFT` (e `TOP` para `POS_TOP`)<br>**b)** Manter `"left"` entre aspas em todo SQL | **a**: `LEFT` é palavra reservada no PG e o quoting é frágil |
| D4 | IDs | **a)** Uma sequence por tabela, com os nomes atuais dos generators, como `DEFAULT nextval(...)` da PK (sem `IDENTITY`)<br>**b)** `IDENTITY` + sequences separadas, como hoje | **a**: hoje `CLIENTE` tem `IDENTITY` **e** `GEN_CLIENTE`, duas fontes para a mesma PK |
| D5 | SPs | **a)** Manter no banco como `FUNCTION ... RETURNS void` (`TFDStoredProc` continua funcionando, a validar no spike)<br>**b)** Mover para Delphi com transação explícita | **a**: menos mudança no app; regra crítica continua atômica no banco |
| D6 | Instalação no cliente | **a)** Instalador EDB em modo `--mode unattended`<br>**b)** Binários zip + `initdb` + `pg_ctl register` dentro do instalador do app | **b**: serviço com nome e porta próprios (ex. `pgcondominio`, porta **5433**), sem conflito com um PG que já exista no cliente, a mesma lição do Firebird |
| D7 | Bug conhecido | `ufrmManutencaoMesa.pas:322` gera o ID de `MOV_PRODUTO` com `GEN_PRODUTO` (ver `data-dictionary.md`) | Corrigir na migração para `gen_mov_produto` |

## 3. Mapeamento de tipos

| Firebird | PostgreSQL |
|---|---|
| `BIGINT` / `D_ID` / `D_FK` | `bigint` (domínios `d_id`, `d_fk` recriados) |
| `VARCHAR(n)` / `D_DESCRICAO` | `varchar(n)` (+ collation da D2) |
| `BLOB SUB_TYPE TEXT` | `text` |
| `BLOB SUB_TYPE BINARY` (`MESA.IMAGEM`, `CONFIGURACOES.T_BLOB`) | `bytea` |
| `NUMERIC(15,2)` / `(15,4)` | `numeric(15,2)` / `numeric(15,4)` |
| `BOOLEAN` | `boolean` |
| `TIMESTAMP` / `DATE` | `timestamp` (sem time zone) / `date` |
| `DIA_MOV COMPUTED BY` | `dia_mov date GENERATED ALWAYS AS (data_hora::date) STORED` |
| Identificadores | sem aspas, todos minúsculos |

## 4. Fases

### F0. Spike de validação (antes de qualquer conversão)
PG 17 local (o serviço `postgresql-x64-17` já existe nesta máquina) e um projeto de teste Win32:
- [x] Conectar com `TFDPhysPgDriverLink` + `libpq` 17 x64 (D1b) (e DLLs: `libssl`, `libcrypto`, `libintl`, `libiconv`, `zlib`)
- [x] `TFDStoredProc` chamando `FUNCTION ... RETURNS void` (D5)
- [x] `UpdateOptions.GeneratorName` com sequence PG
- [x] FastReport: `TfrxDBDataset` com campos vindos em minúsculas e referências `<ds."CAMPO">` em maiúsculas nos `.dfm`. **Se o lookup for case-sensitive**, a saída é usar alias com aspas maiúsculas no SQL ou renomear nos relatórios
- [x] Campos persistentes (`fdqXxxNOME: TStringField`, `FieldName = 'NOME'`) abrindo sem erro com campo `nome`
- [x] Mapeamento de `numeric` → `TFMTBCDField`/`TBCDField` igual ao atual (conferir `FormatOptions.MapRules`)

**Saída:** ok/ajuste para D1, D5 e para a estratégia de nomes de campo. Se algo falhar aqui, o plano muda antes de gastar esforço.

#### Resultado do F0 (2026-12-07)

Executado em Win64 com `spikes/f0-postgres/SpikePg.dpr` contra PG 17.6 (instância isolada, porta 5433, ICU pt-BR) usando a `libpq` 17 x64.

| # | Teste | Resultado | Consequência |
|---|---|---|---|
| T01 | Conexão Win64 + `libpq` 17 x64 | OK | D1b viável. Deploy: `libpq.dll` + dependências da pasta `bin` do PG |
| T02 | Tipos devolvidos | `varchar` → `TWideStringField`; `text` → `TWideMemoField`; `numeric(15,2)`/`(15,4)` → `TBCDField`; `sum(numeric)` e `sum(bigint)` → `TFMTBCDField` (size 64); `bigint`/`count(*)` → `TLargeintField`; `boolean`, `timestamp`, `date`, `bytea` como no FB | Ver T03/T04 e a tarefa do verificador de campos |
| T03 | Campo persistente `TStringField` (como nos `.dfm`) | **FALHA**: `Type mismatch for field 'NOME', expecting: String actual: WideString` | Afeta 87 `TStringField` e 9 `TMemoField` |
| T04 | `FormatOptions.MapRules` `dtWideString→dtAnsiString` e `dtWideMemo→dtMemo` | OK, as classes atuais dos `.dfm` abrem sem mudança | Solução para o T03 (decisão D8) |
| T05a | `TFDStoredProc` + function `void`, metadados buscados, `.Value` (como o app faz) | OK, valores gravados corretamente | D5a confirmada |
| T05b | `AsCurrency` em parâmetro `numeric` | **FALHA** -338 (tipo do param mudou) | Usar `.Value` (o app já usa). Regra para código novo |
| T05c | `ParamData` persistido como no `ufrmPagamento.dfm` (`ftInteger`, `ftFMTBcd/dtCurrency`, `Position` fora de ordem) | OK **se os args da function tiverem os mesmos tipos do FB** (`integer`); com `bigint` dá -338 | Regra do F1: assinatura das functions = tipos das SPs Firebird |
| T06 | Function `returns table` via `TFDStoredProc` e view sobre ela | OK | `pr_vendas_acomulado` / `vendas_acomulado` viáveis |
| T07 | `GeneratorName` = `gen_produto` e `GEN_PRODUTO` com `gpImmediate` | OK nos dois | D4a confirmada; nomes dos `.dfm` não precisam mudar |
| T08 | Insert via dataset em tabela com `dia_mov GENERATED ALWAYS` | OK | Coluna gerada funciona sem ajuste |
| T09 | Params + cast `::` + booleano; timestamp passado como string em `.Value` (`ufrmAnotar.pas:143`) | OK | — |
| T10 | `INSERT ... RETURNING` + `bytea` | OK | — |
| T11 | FastReport com `<ds."NOME">` (maiúsculo) sobre campo `nome` | OK | Relatórios não precisam mudar os nomes de campo |
| — | Collation `ci_ai` (ICU `und-u-ks-level1`, não determinística) | OK: ordena com acento, `'COCA' = 'Coca'`, `UNIQUE` barra `CERVEJA` × `cerveja` | D2a confirmada |

**Novas decisões/tarefas que saíram do F0**

| # | Decisão | Opções | Recomendação |
|---|---|---|---|
| D8 | Strings Wide × campos persistentes | **a)** `MapRules` na `TFDConnection` (`dtWideString→dtAnsiString`, `dtWideMemo→dtMemo`): nenhum `.dfm` muda; caracteres fora do CP1252 viram `?` (os dados atuais já são WIN1252)<br>**b)** Converter os 87 `TStringField` e 9 `TMemoField` para `TWideStringField`/`TWideMemoField` (`.dfm` + declarações nos `.pas`) | **Decidido: a** (MapRules na conexão). **b** pode vir depois, sem pressa |
| T-F3 | `numeric`: o FB pode ter mapeado cada campo para `TBCDField` ou `TFMTBCDField` de forma diferente do PG (64 `TFMTBCDField` + 17 `TBCDField` nos `.dfm`) | — | Criar no F3 um **verificador de campos**: cria cada form/data module, abre cada `TFDQuery` no PG e lista os *type mismatch*. Corrigir com cast no SQL ou trocando a classe do campo |

### F1. Schema PostgreSQL
- [x] `Database.pg.sql` (era `postgres/schema.sql`): domínios, sequences (setval na migração), tabelas, índices, FKs, coluna gerada
- [x] Views: `mesa_pedido` (`FULL OUTER JOIN` é igual), `saldo_cliente` (window function é igual; ajustar o `coalesce`), `vendas_acomulado` → `select * from pr_vendas_acomulado()`
- [x] Functions: as 4 SPs de ação em PL/pgSQL; `pr_vendas_acomulado` como `RETURNS TABLE`
- [x] Triggers: função de trigger + `CREATE TRIGGER` para cada um. `mesa_pedido_bi0` vira `INSTEAD OF` na view, ou é removido, se confirmado que ninguém grava na view (o `TFDUpdateSQL` de `ufrmManutencaoMesa` grava direto em `pedido`). Os 3 triggers de ID somem com a D4a
- [x] Banco criado com `ENCODING 'UTF8'`
- [x] Pasta de migrações PG: `migrations/pg/NNN_*.sql` só para mudanças depois do corte (ver resultado abaixo)

#### Resultado do F1 (2026-12-07)

- DDL completo em **`Database.pg.sql`** (raiz, espelhando o `Database.sql`). Não criei `migrations/pg/001`: o schema inicial é o próprio `Database.pg.sql`, e `migrations/pg/` começa na primeira mudança incremental depois do corte.
- Teste de fumaça em **`postgres/smoke_test.sql`** (12 cenários com `assert`, em transação com rollback): temporadas, `UNIQUE` ci_ai, `mesa_pedido`, `dia_mov`, as 4 functions de ação, `saldo_cliente`, `vendas_acomulado`, ID com NULL explícito, parâmetro obrigatório e `CHECK`. **Todos passam.**
- Objetos: 12 tabelas, 3 views, 12 sequences, 7 triggers, 5 functions de negócio + 7 de trigger.

Ajustes que o teste mostrou (já aplicados):

| Achado | Ajuste |
|---|---|
| `NOT NULL` de **domínio** é checado antes dos triggers `BEFORE` no PG (no FB, depois). Com `d_id` na PK, um `INSERT` com ID nulo explícito falhava antes de o trigger gerar o ID | PKs como `bigint not null default nextval(...)`; `d_id` fica para as demais colunas |
| Variável `tabela.coluna%type` herda o domínio `d_id` (`NOT NULL`) e não pode começar nula | Variáveis de ID nas functions como `bigint` |
| SPs do FB tinham parâmetros `NOT NULL`; o PG ignora isso em argumentos de function | `raise exception` explícito nos parâmetros obrigatórios |
| `first 1` sem `order by` em `PR_PAGAR_CADERNETA_DIRETO` | `order by d.id_dependentes limit 1` (determinístico) |

Mantidos como no FB, de propósito:
- Os triggers de ID (`mov_produto_bi0`, `usuarios_bi`, `entrada_saida_bi`) continuam existindo além do `DEFAULT`, para cobrir `INSERT` com NULL explícito.
- `mesa_pedido_bi0` **não** foi portado: o app grava em `pedido` pelo `fduPedidos`, e a view só é lida.
- `fk_caderneta_dependente ... on delete set null` em coluna `NOT NULL` (já era assim).

**D9, view `saldo_cliente` (decidido: corrigir).** No FB a view particiona o saldo por `ped.fk_temporada`, a temporada do **pedido**, e os pagamentos diretos (sem pedido) não abatem o saldo. A view **não é usada pelo app**: as telas e relatórios calculam o saldo com SQL próprio, por `cc.fk_temporada` (`uFrmConta.dfm:611`, `udtmRelatorios.dfm:1517`). No PG a view foi alinhada a esse SQL (`cc.fk_temporada`, `order by cc.dthr_lancamento, mv.id_mov_produto`), sem impacto no app. Consequência para o F2: a validação de saldos não pode comparar a view do FB com a do PG; compara pelo SQL das telas.

### F2. Ferramenta de migração de dados (`MigraDados/`, console Delphi Win64)
- [x] Origem: FB 3 **embarcado x64** (`fbclient.dll` x64 + `engine12`), `CharacterSet=WIN1252`, transação snapshot somente leitura. Destino: PG `UTF8`
- [x] `TFDBatchMove` por tabela, na ordem das FKs: `temporadas` → `tipo_pagamento` → `cliente` → `dependentes` → `mesa` → `produtos` → `pedido` → `caderneta_cliente` → `mov_produto` → `entrada_saida` → `usuarios` → `configuracoes`
- [x] Carga numa transação única, com `alter table ... disable trigger user` (em vez de `session_replication_role = replica`, que também desligaria as FKs). Triggers religados antes do commit
- [x] `setval` de cada sequence para `greatest(max(pk), generator do FB)`
- [x] Não copiar `dia_mov` (gerada): o `ReadSQL` do escritor lista só as colunas vindas do FB
- [x] **Validação automática**: todas as tabelas linha a linha e campo a campo; saldo por temporada/cliente com o critério das telas (D9); movimento por dia; entradas/saídas; `vendas_acomulado`
- [x] Charset: avisa as linhas com `?` nas colunas que estavam em WIN1250
- [ ] Rodar contra uma cópia do banco real de pelo menos um cliente antes do corte

#### Resultado do F2 (2026-12-07)

Com uma cópia do `DADOS.FDB` do repositório: 1.051 linhas em 12 tabelas, **0 diferenças, 0 avisos**, menos de 1 s. Testes adicionais:
- Adulterando 1 valor (+0,01) e 1 texto no PG, `--so-validar` acusou as duas diferenças (e o reflexo no "movimento por dia"); desfeitas, voltou a OK.
- Destino não vazio: recusa com erro, sem tocar em nada.
- Falha no meio da cópia: rollback, destino vazio (aconteceu durante o desenvolvimento, por causa da coluna gerada).
- Runtime mínimo (Firebird x64 ~19,5 MB + `libpq` ~7,9 MB, lista no `MigraDados/README.md`), sem Firebird/PG no `PATH`: OK.

Ponto de atenção para o F5: o `MigraDados` precisa do runtime Firebird **x64**, que não é o do repositório (`Fb3_0_embeded/` é 32-bit). Ele só é usado na migração e não vai para o app.
### F3. Aplicação
- [x] `udtmCon`: `TFDPhysPgDriverLink` (`libpq.dll` ao lado do `.exe`, senão a do PATH); parâmetros lidos do `config.ini` pelo `UConexao.pas` (reescrito); D8 em `UMapeamentoPg.pas`
- [x] `genNextId` → `nextval`; `existsCod` → `limit 1`; `exists()` dos cadastros de clientes e produtos com parâmetros (E5)
- [x] SQL dos `.dfm`: `iif` → `CASE`, `update or insert` → `on conflict`, `coalesce(fk_produto::text, ...)`, colunas ambíguas no `GROUP BY` qualificadas, casts onde a expressão perdia o tipo
- [x] `GeneratorName` nos `.dfm`: sem mudança (o PG dobra para minúsculas)
- [x] Units `FireDAC.Phys.FB*` / `IBBase` / dbExpress removidas do `udtmCon`
- [x] `PostBuild.bat`: copia a `libpq` x64 e dependências; `config.ini` fora do git (`config.ini.exemplo` versionado)
- [x] `TestEmbedded/` removido
- [x] Correção da D7
- [x] Verificador de campos (`VerificaSQL/`, E1)

Lembrete: os `.pas`/`.dfm` são editados em **Windows-1252, sem BOM, CRLF**.

#### Resultado do F3 (2026-12-08)

- **VerificaSQL**: abre no PG o SQL de todos os `.dfm` (65 componentes) e confere os campos persistentes com as mesmas regras de mapeamento do app. Primeira rodada: 29 erros; final: 63 OK, 0 erros, 0 divergências de tipo, 5 avisos de tamanho de string (abrem normalmente)
- **E2 (numeric)**: o FB entregava `numeric(15,2)` como FMTBcd e `numeric(15,4)` como BCD. Resolvido com uma regra em `UMapeamentoPg` (`dtBCD` de escala 2 → `dtFmtBCD`), sem mexer nas classes dos campos; os 5 casos de expressão sem precisão (`sum`, `CASE`/`UNION` com `null`) ganharam cast `::numeric(15,4)` no SQL
- Textos de `CASE` viravam `text` (→ `TMemoField`): cast `::varchar(n)` no SQL
- **Transação presa**: com o `CursorKind` padrão do FireDAC (`ckAutomatic`) cada dataset não lido até o fim deixava a conexão "idle in transaction" segurando locks. A conexão usa `FetchOptions.CursorKind := ckDefault`
- **E3**: usuário `condominio_app` (`postgres/usuario_app.sql`, com grants e default privileges); o app não usa mais o `postgres`. Porta padrão do `config.ini` 5433 (D6b); em desenvolvimento o `config.ini` local aponta para a 5432
- App compilado em Win64 abre a tela principal conectado como `condominio_app` no `condominio_mig`
- Falta: teste manual dos fluxos (abrir mesa, lançar, fechar pagando, anotar, caderneta, cadastros) e o SQL montado em `.pas` em tempo de execução (só `udtmCon` tinha SQL de Firebird; já corrigido)

### F4. Relatórios (`udtmRelatorios.dfm`)
- [x] Converter o SQL das queries (feito no F3)
- [x] Rodar cada relatório com a base migrada e comparar com a versão Firebird (mesma base de origem, mesmo período): `ComparaRelatorios/`

#### Resultado do F4 (2026-12-08)

- Banco `condominio_f4` migrado de novo da mesma cópia do `.FDB` (MigraDados: 0 diferenças), para não sofrer com testes manuais no `condominio_mig`
- **Dados**: as 55 `TFDQuery` de `SELECT` de todos os `.dfm` (não só relatórios) rodadas no FB com o SQL antigo e no PG com o SQL novo, em 895 cenários de parâmetros (amostra de 40 clientes/pedidos/mesas/produtos por temporada): **55 iguais, 0 diferenças**. Um aviso de ordem em `fdqRelPagamentos` (`ORDER BY dia` com empate entre tipos de pagamento; a ordem dentro do dia já era indefinida no FB)
- **Relatórios**: os 12 `TfrxReport` usados do `udtmRelatorios` gerados em PDF a partir do PG, abertos como no `ufrmMain`, sem erro de script ou de campo. Conferidos a olho `ExtratoCaderno` e `IOS` (valores e acentos)
- **Bug antigo corrigido**: o relatório "Pagamentos" (opção 0 de `rdgrpRelPagamento`) passava `DATAINI`, mas a query usa `:DATAINICIO`; quebrava também no Firebird
- Fora da geração automática: `frepConta` (`uFrmConta`) e `frepRelMesa` (`ufrmManutencaoMesa`), que ficam em forms; as queries deles foram comparadas. Ficam para o teste manual

### F5. Implantação
- [ ] Instalador (Inno Setup): binários PG + `initdb` + `pg_ctl register -N pgcondominio` na porta 5433, criação do banco, schema e usuário de aplicação (não usar `postgres`)
- [ ] Senha do usuário de aplicação no `config.ini`; `pg_hba.conf` só `127.0.0.1`, se continuar monousuário
- [ ] Backup: `pg_dump -Fc` agendado ou acionado pelo app (substitui a cópia do `.FDB`)
- [ ] Roteiro de corte por cliente: backup do `.FDB` → instalar → `MigraDados` → validação → liberar

### F6. Documentação
- [ ] `CLAUDE.md` e `.github/copilot-instructions.md`: build, banco, gotchas
- [ ] `_reversa_sdd/`: `data-dictionary.md`, `erd-complete.md`, `conexao/`, e os módulos cujas SPs/triggers mudaram (`caderneta`, `pagamento`, `mesas`, `temporadas`, `relatorios`)
- [ ] `SETUP.md`: ambiente de dev com PG
- [ ] Skill `/nova-migracao`: apontar para `migrations/pg/` e para a sintaxe PG

## 5. Sequência de PRs para `develop`

1. F0 (spike) + F1 (schema), sem tocar no app
2. F2 (ferramenta de migração + validação)
3. F3 + F4 (app e relatórios): é o PR que efetivamente troca o banco
4. F5 + F6 (instalador e documentação)

Até o PR 3 entrar, `develop` continua funcionando com Firebird; fazer merge de `develop` em `feature/postgres` com frequência por causa do SQL nos `.dfm`.

## 6. Riscos

| Risco | Mitigação |
|---|---|
| Nomes de campo em minúsculas quebrando FastReport | Validado no F0, antes de converter qualquer coisa |
| `libpq` 10 32-bit com PG 17 (SCRAM, TLS) | Validado no F0; plano B = Win64 (D1b) |
| Divergência de valores após migração | Validação automática do F2 (somatórios e saldos) |
| Triggers alterando dados na carga | `session_replication_role = replica` |
| Acentos perdidos nas colunas WIN1250 | Log da ferramenta + conferência manual |
| Collation diferente mudando ordenação ou `UNIQUE` | D2a |
