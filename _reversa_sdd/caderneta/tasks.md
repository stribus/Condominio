# Caderneta, Tarefas de Implementação

> Unit: `caderneta` | Arquivo: `uFrmConta.pas` | Classe: `TfrmConta`

## Pré-requisitos

- [ ] Unit `conexao` implementada (FireDAC + `fdtrans1` para transações explícitas)
- [ ] Unit `autenticacao` implementada (`TfrmValidaUsuario.confirmaUsuario`)
- [ ] Unit `pagamento` implementada (`TfrmPagamento.pagar` — coleta tipo e valor)
- [ ] Unit `pedidos` implementada (`TfrmAnotar.anotar` — lançamento direto)
- [ ] View `SALDO_CLIENTE` disponível (fonte de `fdqCaderneta`) e agregação de totais (`VALOR_GASTO`, `VALOR_PAGO`, `SALDO`)
- [ ] Tabela `MOV_PRODUTO` com campos de soft delete (`EXCLUIDO`, `USER_DEL`, `DATA_HORA_EXC`)
- [ ] SP `PR_PAGAR_CADERNETA_DIRETO(in_dthr_lancamento, in_cliente, in_tp_pagamento, in_temporada, in_valor_total)` criada e validada no banco
- [ ] Relatório FastReport `frepConta` (extrato) disponível

## Tarefas

> Cada tarefa referencia o arquivo do legado de onde o comportamento foi extraído.

- [ ] T-01 — Implementar `Editar` (abertura modal e carga inicial)
  - Origem no legado: `uFrmConta.pas:214-246`
  - Critério de pronto: recebe `AId_Cliente`/`AIdTemporada`, popula `FIdCliente`/`FIdTemporada`, abre `fdqCliente` por `ID_CLIENTE` e `fdqDependente`, chama `refreshConta`, exibe modal e libera no `finally`
  - Confiança: 🟢

- [ ] T-02 — Implementar `refreshConta` e os `BeforeOpen` de `fdqCaderneta`/`fdqTotais`
  - Origem no legado: `uFrmConta.pas:248-267`
  - Critério de pronto: `fdqCaderneta` e `fdqTotais` parametrizados por `ID_CLIENTE` + `id_temporada`; `refreshConta` fecha/reabre ambos e posiciona `fdqCaderneta.Last`
  - Confiança: 🟢

- [ ] T-03 — Implementar exibição de cliente, extrato e totais
  - Origem no legado: `uFrmConta.pas:42-93` (datasets/fields) + grid/labels do `.dfm`
  - Critério de pronto: dados do sócio exibidos; grid do extrato mostra produto, quantidade, valor, signatário; labels de gasto/pago/saldo ligados a `fdqTotais`
  - Confiança: 🟢

- [ ] T-04 — Implementar `btn_incluirClick` (lançamento direto)
  - Origem no legado: `uFrmConta.pas:163-174`
  - Critério de pronto: abre transação → `TfrmAnotar.anotar(Self, FIdCliente, FIdTemporada)` → `refreshConta` → `Commit`; em exceção, `Rollback` se transação ativa
  - Confiança: 🟢

- [ ] T-05 — Implementar `btn_excluirClick` (soft delete com autenticação)
  - Origem no legado: `uFrmConta.pas:124-161`
  - Critério de pronto: ignora se `fdqCaderneta` vazia; só prossegue se `confirmaUsuario` retorna nome **e** `ID_MOV_PRODUTO > 0`; executa `UPDATE mov_produto SET excluido=true, user_del=<usuario>, data_hora_exc=current_timestamp WHERE id_mov_produto=<id>` em transação própria com `Rollback` em exceção; `refreshConta` ao final
  - Confiança: 🟢

- [ ] T-06 — Implementar `btn_pagarClick` (quitação via SP)
  - Origem no legado: `uFrmConta.pas:176-205`
  - Critério de pronto: propõe `fdqTotaisSALDO` como valor; chama `TfrmPagamento.pagar`; se `True` e `valorPago > 0`, preenche params de `fdspPagar` (`IN_DTHR_LANCAMENTO=Now`, `IN_CLIENTE`, `IN_TP_PAGAMENTO`, `IN_TEMPORADA`, `IN_VALOR_TOTAL=valorPago`), `Prepare`/`ExecProc`/`Commit`; `Rollback` em exceção; `refreshConta` ao final
  - Confiança: 🟢

- [ ] T-07 — Implementar `btn_relatorioClick` (impressão do extrato)
  - Origem no legado: `uFrmConta.pas:207-212`
  - Critério de pronto: `refreshConta` → `fdqCaderneta.First` → `frepConta.ShowReport(true)`
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01 — Abrir caderneta: cliente, extrato (posicionado no último) e totais exibidos corretamente (RF-01/02/03)
- [ ] TT-02 — Excluir consumo: usuário autenticado + `ID_MOV_PRODUTO > 0` → grava `EXCLUIDO/USER_DEL/DATA_HORA_EXC`; item some do extrato
- [ ] TT-03 — Excluir cancelado: `confirmaUsuario` retorna vazio → nenhuma alteração
- [ ] TT-04 — Excluir pagamento: `ID_MOV_PRODUTO = 0` → exclusão bloqueada mesmo com usuário válido
- [ ] TT-05 — Pagar saldo: confirmado com `valorPago > 0` → `PR_PAGAR_CADERNETA_DIRETO` chamada; lançamento negativo no extrato
- [ ] TT-06 — Pagar cancelado / valor 0: nenhum registro inserido, sem transação efetivada
- [ ] TT-07 — Incluir direto: confirmação em `TfrmAnotar` → transação commitada e item no extrato; exceção → rollback
- [ ] TT-08 — Imprimir extrato: relatório abre com dados atualizados (RF-09)

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01 — Preservar histórico de `MOV_PRODUTO` incluindo registros com `EXCLUIDO=true` (auditoria não pode ser perdida na migração — ADR-002)
- [ ] TM-02 — Garantir consistência de `CADERNETA_CLIENTE` ↔ `MOV_PRODUTO` via `FK_CADERNETA` ao migrar lançamentos de pagamento

## Ordem Sugerida

1. T-02 (datasets/`refreshConta`) e T-03 (exibição) primeiro — base de leitura
2. T-01 (abertura) liga a tela aos datasets
3. T-05 (excluir) e T-04 (incluir) — operações sobre `MOV_PRODUTO`
4. T-06 (pagar) depois da SP validada em banco real
5. T-07 (relatório) por último
6. Testes TT-01 a TT-08 após a SP e a view `SALDO_CLIENTE` validadas

## Lacunas Pendentes (🔴)

> ✅ **Resolvidas na revisão** (DDL lido + resposta do usuário):

- ✅ `PR_PAGAR_CADERNETA_DIRETO` (`Database.sql:412-461`): seleciona o primeiro dependente do cliente, insere `MOV_PRODUTO` com `VALOR_TOTAL` negativo. Atenção apenas à ausência de ordenação no `select first 1` do dependente.
- ✅ Convenção de sinal do saldo: **positivo = dívida** (Q-01). `fdqTotaisSALDO` (débito) é o valor proposto a quitar.
- ✅ View `SALDO_CLIENTE` (`Database.sql:264-288`): `SALDO = SUM(valor_total) OVER (PARTITION BY temporada, cliente)`. **Nota:** a fonte real de `fdqTotais` (VALOR_GASTO/VALOR_PAGO/SALDO) ainda está no `.dfm`/query do form — agregação exata a confirmar no `.dfm` se necessário.
