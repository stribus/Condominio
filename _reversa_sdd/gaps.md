# Lacunas Remanescentes — pCondominios

> Gerado pelo Revisor em 2026-06-29.
> Lacunas que permaneceram após a revisão cruzada. Divididas em: (A) decisões humanas pendentes, (B) lacunas que dependem de arquivos ainda não lidos, (C) pontos de atenção para a reimplementação.

---

## A. Decisões humanas pendentes (→ `questions.md`)

| # | Lacuna | Severidade | Pergunta |
|---|--------|-----------|----------|
| A-01 | Algoritmo de hash de senha (MD5 vs bcrypt/Argon2) | Crítico | P-01 |
| A-02 | Limite de tentativas de login | Moderado | P-02 |
| A-03 | Conceito de sessão pós-login | Moderado | P-03 |
| A-04 | Papéis de usuário / RBAC | Moderado | P-04 |
| A-05 | Log/auditoria de autenticação | Moderado | P-05 |
| A-06 | Credenciais hardcoded (banco + senha admin) | Crítico | P-06 |
| A-07 | Generator de `MOV_PRODUTO` (`GEN_PRODUTO` vs `gen_mov_produto`) — possível bug | Crítico | P-07 |
| A-08 | `PERIODO_FINAL` obrigatório na temporada ativa para relatórios | Cosmético | P-08 |

---

## B. Lacunas dependentes de arquivos ainda não lidos (`.dfm`, `ufrmMain.pas`)

> Estas **não** exigem decisão do usuário — são resolvíveis lendo os arquivos. Foram deixadas para uma próxima passada de extração ou para a fase de reconstrução.

| # | Lacuna | Severidade | Arquivo-fonte | Spec afetada |
|---|--------|-----------|---------------|--------------|
| B-01 | SQLs de **todos os 13 datasets de relatório** (filtros de período/temporada/cliente, joins) | Crítico | `udtmRelatorios.dfm` | `relatorios/tasks.md` T-06 |
| B-02 | Parametrização e chamada `ShowReport` de cada relatório | Crítico | `ufrmMain.pas` | `relatorios/tasks.md` T-07 |
| B-03 | Mapeamento do `TJvDBComboBox1` (valores `TIPO=1`/`TIPO=-1`) | Moderado | `ufrmCadEntradasSaidas.dfm` | `entradas_saidas/tasks.md` T-05 |
| B-04 | Campo `descricao` usado em `fdqProdutos.Locate` (a tabela tem `NOME`) — alias na query? | Moderado | `ufrmPesqProduto.dfm` | `produtos/design.md` |
| B-05 | Agregação exata de `fdqTotais` (VALOR_GASTO/VALOR_PAGO/SALDO) na caderneta | Moderado | `uFrmConta.dfm` | `caderneta/tasks.md` T-02 |
| B-06 | Nome real do generator de CLIENTE (via `UpdateOptions.GeneratorName`) | Cosmético | `ufrmCadClientes.dfm` | `clientes/design.md` |
| B-07 | Mapeamento de valores do combo de usuários e filtro `HABILITADO=true` no login | Cosmético | `ufrmValidaUsuario.dfm` | `autenticacao/requirements.md` |

---

## C. Pontos de atenção para a reimplementação (confirmados, mas exigem cuidado)

| # | Ponto | Severidade | Observação |
|---|-------|-----------|------------|
| C-01 | **View atualizável `MESA_PEDIDO`** | Moderado | O trigger `MESA_PEDIDO_BI0` faz `update or insert into pedido ... matching (id_pedido)`. Escritas na view propagam para `PEDIDO`. As specs descrevem escrita direta em `PEDIDO`; a reimplementação deve decidir se mantém o padrão de view atualizável ou escreve direto na tabela. |
| C-02 | **Vínculo MOV_PRODUTO ↔ caderneta por trigger** | Moderado | `CADERNETA_CLIENTE_AI0` é quem seta `mov_produto.fk_caderneta` ao anotar um pedido. Sem esse trigger, o extrato da caderneta não mostra os itens anotados. |
| C-03 | **Auto-preenchimento de `fk_temporada` na caderneta** | Cosmético | `CADERNETA_CLIENTE_BIU0` deriva `fk_temporada` quando nula. A spec de caderneta dizia "sem restrição no DDL"; na prática há o trigger. |
| C-04 | **`first 1` sem `ORDER BY` em `PR_PAGAR_CADERNETA_DIRETO`** | Moderado | A SP associa o pagamento ao "primeiro dependente" sem ordenação explícita — resultado depende da ordem física. Se o cliente tiver vários dependentes, definir critério na reimplementação. |
| C-05 | **Campo `PAGO` em `PEDIDO` é coluna morta** | Cosmético | Nunca setado para `true` (sempre `false`). O discriminador real pago/anotado é `ANOTAR`. Avaliar se a coluna é mantida por compatibilidade ou removida. |
| C-06 | **SQL por interpolação de string** (`getNextCod`, `existsCod`, validações de unicidade, exclusão de caderneta) | Cosmético | Risco de injeção baixíssimo (entradas internas/numéricas), mas a reimplementação deveria parametrizar. |
| C-07 | **Dois `ApplyUpdates` sequenciais sem transação** (cliente + dependentes) | Moderado | Se o segundo falhar, cliente fica persistido e dependentes não. Avaliar transação explícita. |
| C-08 | **`UConexao.TConexao` é código morto** | Cosmético | Classe inteira comentada/não usada. Não migrar. |
| C-09 | **`frepPagamentos_old` obsoleto** | Cosmético | Relatório legado mantido; confirmar ausência de referência em `ufrmMain.pas` antes de descartar. |

---

## Resumo de severidade

- **Crítico:** A-01, A-06, A-07, B-01, B-02 (5)
- **Moderado:** A-02, A-03, A-04, A-05, B-03, B-04, B-05, C-01, C-02, C-04, C-07 (11)
- **Cosmético:** A-08, B-06, B-07, C-03, C-05, C-06, C-08, C-09 (8)
