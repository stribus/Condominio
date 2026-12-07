# Caderneta, Design Técnico

> Unit: `caderneta` | Arquivo: `uFrmConta.pas` | Classe: `TfrmConta`

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmConta.Editar` | `(Aowner: TComponent; AId_Cliente: Integer; AIdTemporada: Integer)` class | `Boolean` | Cria e exibe o form modal; carrega cliente/dependentes; `Result` segue convenção do form (foco em efeito colateral, não no retorno) |
| `TfrmConta.refreshConta` | `()` private | — | Fecha/reabre `fdqCaderneta` e `fdqTotais`; `fdqCaderneta.Last` |
| `TfrmConta.btn_incluirClick` | `(Sender: TObject)` | — | Transação → `TfrmAnotar.anotar` → `refreshConta` → commit |
| `TfrmConta.btn_excluirClick` | `(Sender: TObject)` | — | `confirmaUsuario` + soft delete de `MOV_PRODUTO` |
| `TfrmConta.btn_pagarClick` | `(Sender: TObject)` | — | `TfrmPagamento.pagar` + `PR_PAGAR_CADERNETA_DIRETO` |
| `TfrmConta.btn_relatorioClick` | `(Sender: TObject)` | — | `refreshConta` + `frepConta.ShowReport(true)` |

### Estado protegido

| Campo | Tipo | Origem |
|-------|------|--------|
| `FIdCliente` | `Int64` | Parâmetro `AId_Cliente` de `Editar` |
| `FIdTemporada` | `Int64` | Parâmetro `AIdTemporada` de `Editar` |

### Datasets e parâmetros

| Dataset | Fonte | Parâmetros (`BeforeOpen`) | Conteúdo |
|---------|-------|--------------------------|----------|
| `fdqCliente` | tabela `CLIENTE` | `ID_CLIENTE = FIdCliente` | Dados do sócio + `PERMITIR_SALDO_NEGATIVO`, `ATIVO` |
| `fdqDependente` | tabela `DEPENDENTES` | — (aberto em `Editar`) | Dependentes do cliente |
| `fdqCaderneta` | view `SALDO_CLIENTE` | `ID_CLIENTE`, `id_temporada` | Extrato: `ID_CADERNETA`, `DTHR_LANCAMENTO`, `ID_MOV_PRODUTO`, `FKS`, `QUANTIDADE`, `PAGAMENTO`, `VALOR_TOTAL`, `SALDO`, `NomeProduto`, `Signatario` |
| `fdqTotais` | agregação por cliente/temporada | `ID_CLIENTE`, `id_temporada` | `VALOR_GASTO`, `VALOR_PAGO`, `SALDO` |
| `fdspPagar` | SP `PR_PAGAR_CADERNETA_DIRETO` | `IN_DTHR_LANCAMENTO`, `IN_CLIENTE`, `IN_TP_PAGAMENTO`, `IN_TEMPORADA`, `IN_VALOR_TOTAL` | Persiste pagamento de caderneta |

## Fluxo Principal — Abertura (`Editar`)

1. `Editar(Aowner, AId_Cliente, AIdTemporada)` cria a instância de `TfrmConta` (`uFrmConta.pas:221`)
2. Atribui `FIdCliente := AId_Cliente` e `FIdTemporada := AIdTemporada` (`:224-225`)
3. Abre `fdqCliente` com `ID_CLIENTE := FIdCliente` e `fdqDependente` (`:226-228`)
4. Chama `refreshConta` — abre extrato e totais, posiciona em `Last` (`:229,260-267`)
5. `ShowModal`; ao fechar com `mrOk`, abre e comita uma transação vazia (encerramento) (`:230-239`)
6. `finally` libera o form (`:242-243`)

## Fluxos Alternativos

- **Incluir lançamento (`btn_incluirClick`, `:163`):** abre transação → `TfrmAnotar.anotar(Self, FIdCliente, FIdTemporada)` → `refreshConta` → `Commit`; em exceção, `Rollback` se transação ativa.
- **Excluir lançamento (`btn_excluirClick`, `:124`):**
  - Se `fdqCaderneta` vazia → não faz nada além de `refreshConta` ao final.
  - `usuario := TfrmValidaUsuario.confirmaUsuario(self)`.
  - Prossegue somente se `usuario <> ''` **e** `fdqCadernetaID_MOV_PRODUTO.AsInteger > 0`.
  - Monta `UPDATE mov_produto SET excluido=true, user_del='<usuario>', data_hora_exc=current_timestamp WHERE id_mov_produto=<id>` via `TStringBuilder.AppendFormat`.
  - Executa em transação própria (`ExecSQL`); `Rollback` em exceção; `refreshConta` ao final.
- **Pagar saldo (`btn_pagarClick`, `:176`):**
  - `valortotal := varToCurrDef(fdqTotaisSALDO.AsVariant, 0)` — saldo atual é o valor proposto.
  - `TfrmPagamento.pagar(Self, valortotal, valorPago, tipoPag)`; se `True` **e** `valorPago > 0`:
    - Preenche params de `fdspPagar` (`IN_DTHR_LANCAMENTO=Now`, `IN_CLIENTE`, `IN_TP_PAGAMENTO=tipoPag`, `IN_TEMPORADA`, `IN_VALOR_TOTAL=valorPago`), `Prepare`, `ExecProc`, `Commit`.
    - Em exceção, `Rollback`.
  - `refreshConta` ao final (sempre, mesmo se cancelado).
- **Imprimir (`btn_relatorioClick`, `:207`):** `refreshConta` → `fdqCaderneta.First` → `frepConta.ShowReport(true)`.

## Dependências

- `udtmCon` (`dtmcon`) — conexão FireDAC; `fdtrans1` (transação), `conexao.ExecSQL` (exclusão)
- `ufrmPagamento` (`TfrmPagamento.pagar`) — coleta tipo e valor do pagamento (não persiste; ver unit `pagamento`)
- `ufrmAnotar` (`TfrmAnotar.anotar`) — lançamento direto de produto (ver unit `pedidos`)
- `ufrmvalidaUsuario` (`TfrmValidaUsuario.confirmaUsuario`) — re-autenticação para exclusão (ver unit `autenticacao`)
- `PR_PAGAR_CADERNETA_DIRETO` (SP Firebird) — persiste pagamento de caderneta
- View `SALDO_CLIENTE` — fonte do extrato (`fdqCaderneta`)
- Tabela `MOV_PRODUTO` — alvo do soft delete
- `frxClass`/`frxDBSet` (`frepConta`, `fdsCaderneta`, `fdsCliente`) — relatório do extrato (FastReport)

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Persistência do pagamento delegada à SP — Delphi só monta parâmetros | `fdspPagar.ExecProc` sem `ApplyUpdates` direto (`:189-195`) | 🟢 |
| Exclusão é soft delete com auditoria (não hard delete) | `UPDATE ... excluido=true, user_del, data_hora_exc` (`:127-134`); ADR-002 | 🟢 |
| Pagamento só persiste se `valorPago > 0` | Guarda `if (valorPago > 0)` antes de `ExecProc` (`:185`) | 🟢 |
| Apenas consumo é excluível; pagamento de caderneta não | Guarda `fdqCadernetaID_MOV_PRODUTO.AsInteger > 0` (`:142`) | 🟢 |
| Re-leitura completa após cada operação (sem update incremental do grid) | `refreshConta` fecha/reabre datasets (`:260-267`) | 🟢 |
| Exclusão via SQL interpolado (não parametrizado) com transação dedicada | `TStringBuilder.AppendFormat` + `dtmcon.conexao.ExecSQL` (`:145-149`) | 🟢 |

## Estado Interno

`TfrmConta` mantém apenas `FIdCliente` e `FIdTemporada` (escopo da consulta). Todo o resto é estado de datasets, recarregado por `refreshConta`:

| Campo | Origem | Ciclo de vida |
|-------|--------|---------------|
| `FIdCliente` / `FIdTemporada` | Parâmetros de `Editar` | Definidos na abertura; imutáveis durante a sessão da tela |
| `fdqCaderneta` | View `SALDO_CLIENTE` | Reaberto a cada `refreshConta`; posicionado em `Last` |
| `fdqTotais` | Agregação | Reaberto a cada `refreshConta` |
| `fdqCliente` / `fdqDependente` | Tabelas base | Abertos uma vez em `Editar` |

## Observabilidade

Sem log de aplicação explícito. A trilha de auditoria é via dados:
- **Exclusões:** `USER_DEL` + `DATA_HORA_EXC` em `MOV_PRODUTO` (relatório `frepRelExcluido`). 🟢
- **Pagamentos/lançamentos:** rastreados pelas triggers de auditoria `IBE$LOG_*` do Firebird, se ativas. 🟡 INFERIDO

## Riscos e Lacunas

- 🟢 **[Revisor — RESOLVIDO]** Corpo da SP `PR_PAGAR_CADERNETA_DIRETO` lido (`Database.sql:412-461`). Confirmado: seleciona o **primeiro dependente** do cliente via `select first 1 d.id_dependentes ... where d.fk_cliente = :in_cliente` (sem ordenação explícita — se o cliente tiver múltiplos dependentes, o "primeiro" depende da ordem física do banco; ponto de atenção para reimplementação, mas o comportamento do legado é esse). Insere `MOV_PRODUTO` com `VALOR_TOTAL = (:in_valor_total * -1)`.
- 🟢 **[Revisor — RESOLVIDO]** Convenção de sinal do saldo **não é mais ambígua**: confirmada como **positivo = dívida, negativo = crédito** (resposta do usuário em `pedidos/questions.md` Q-01 + view `SALDO_CLIENTE` usando `SUM(valor_total)`, com consumo positivo e pagamento negativo). O glossário em `domain.md` estava correto; a inferência oposta em `code-analysis.md` (Módulo 7) estava errada e deve ser desconsiderada. `btn_pagarClick` propõe `fdqTotaisSALDO` (o débito positivo) como valor a quitar — correto.
- 🟡 `confirmaUsuario` autoriza exclusão para **qualquer** usuário cadastrado — não há papel/permissão específica (sem RBAC formal; ver `permissions.md`).
- 🟡 Exclusão monta SQL por interpolação de string (`AppendFormat`). `usuario` vem de um nome de usuário cadastrado e o id é inteiro, então a exposição é baixa, mas o comando não é parametrizado.
- 🟡 `refreshConta` é chamado mesmo após `Rollback` ou cancelamento — a tela sempre reflete o estado persistido, o que é desejável, mas há recarga redundante quando nada mudou.
- 🟡 A transação "vazia" aberta e comitada ao fechar com `mrOk` (`:232-238`) não envolve operação visível — provável vestígio/garantia de flush; comportamento sem efeito de dados aparente.
