# Pedidos, Tarefas de Implementação

> Unit: `pedidos` | Arquivos: `ufrmManutencaoMesa.pas`, `ufrmAnotar.pas`

## Pré-requisitos

- [ ] Unit `conexao` implementada e disponível (conexão FireDAC + `genNextId` + `fdtrans1`)
- [ ] Unit `mesas` implementada (MESA existe no banco, `TfrmManutencaoMesa` recebe `AIdMesa`)
- [ ] Unit `produtos` implementada (tabela PRODUTOS populada na temporada ativa)
- [ ] Unit `pagamento` implementada (`TfrmPagamento.FecharConta` e `TfrmPagamento.pagar` disponíveis)
- [ ] Tabelas `PEDIDO` e `MOV_PRODUTO` criadas conforme DDL em `Database.sql`
- [ ] Generator `gen_pedido` criado no banco Firebird
- [ ] SP `PR_LANCAR_CADERNETA_DIRETO` criada e validada no banco

## Tarefas

- [ ] T-01 — Implementar abertura de sessão de mesa (`Editar`)
  - Origem no legado: `ufrmManutencaoMesa.pas` — método `Editar` (class function)
  - Critério de pronto: modal abre, `fdqPedido` carrega pedido aberto da mesa na temporada ou dataset vazio; `fdqMovProduto` carrega itens existentes
  - Confiança: 🟢

- [ ] T-02 — Implementar `getPedidoId` com criação lazy
  - Origem no legado: `ufrmManutencaoMesa.pas` — método `getPedidoId`
  - Critério de pronto: retorna `ID_PEDIDO` existente se não-null; se null, executa `genNextId('gen_pedido')`, grava no dataset e retorna o novo ID; banco não recebe INSERT até `ApplyUpdates`
  - Confiança: 🟢

- [ ] T-03 — Implementar adição de produto com cálculo de total
  - Origem no legado: `ufrmManutencaoMesa.pas` — `btnAdicionarClick`
  - Critério de pronto: código do produto é buscado em PRODUTOS por `CODIGO` + `FK_TEMPORADA`; se não encontrado → aviso; se encontrado → `Append` em `fdqMovProduto` com `VALOR_TOTAL = QUANTIDADE × VALOR_UNI`
  - Confiança: 🟢

- [ ] T-04 — Implementar atalho `x`/`*` para separar código de quantidade
  - Origem no legado: `ufrmManutencaoMesa.pas` — lógica de parsing em `btnAdicionarClick` / `edtProdutoKeyDown`
  - Critério de pronto: `'3x2'` e `'3*2'` são interpretados como código=3, quantidade=2; entrada sem separador usa quantidade=1
  - Confiança: 🟡

- [ ] T-05 — Implementar remoção de item em memória
  - Origem no legado: `ufrmManutencaoMesa.pas` — `btnExcluirClick`
  - Critério de pronto: item selecionado no grid é removido via `fdqMovProduto.Delete`; sem acesso ao banco; sem confirmação adicional
  - Confiança: 🟢

- [ ] T-06 — Implementar fechamento de pedido em transação atômica
  - Origem no legado: `ufrmManutencaoMesa.pas` — `btnFecharClick`
  - Critério de pronto: `StartTransaction` → `fdqPedido.ApplyUpdates` → `fdqMovProduto.ApplyUpdates` → `Commit`; em exceção → `Rollback`; se total > 0 → chama `TfrmPagamento.FecharConta(ID_PEDIDO)`
  - Confiança: 🟢

- [ ] T-07 — Implementar seleção de itens para pagamento parcial (flag PARCIAL)
  - Origem no legado: `ufrmManutencaoMesa.pas` — `dbgrdMovProdutoDblClick` (toggle `PARCIAL`)
  - Critério de pronto: duplo-clique no item alterna flag visual; itens marcados ficam destacados em verde; `totalMarcado` é recalculado
  - Confiança: 🟡

- [ ] T-08 — Implementar pagamento parcial (`btnPagarClick`)
  - Origem no legado: `ufrmManutencaoMesa.pas` — `btnPagarClick`
  - Critério de pronto: calcula `valorTotal` = `totalMarcado` se > 0, senão total geral; chama `TfrmPagamento.pagar`; se confirmado → `Append` em `fdqMovProduto` com `PAGAMENTO=true`, `VALOR_TOTAL = -1 × valorPago`; pedido permanece aberto
  - Confiança: 🟢

- [ ] T-09 — Implementar movimentação de mesa (`btnMoveMesaClick`)
  - Origem no legado: `ufrmManutencaoMesa.pas` — `btnMoveMesaClick`
  - Critério de pronto: abre seletor de mesa disponível; atualiza `fdqPedido['FK_MESA']`; não executa se pedido ainda não foi persistido
  - Confiança: 🟡

- [ ] T-10 — Implementar `TfrmAnotar.anotar` — lançamento direto na caderneta
  - Origem no legado: `ufrmAnotar.pas` — método `anotar` (class function) + `btnOkClick`
  - Critério de pronto: carrega produtos e dependentes do cliente; valida `PERMITIR_RETIRAR`; valida saldo se `PERMITIR_SALDO_NEGATIVO=false`; executa `PR_LANCAR_CADERNETA_DIRETO`; retorna sucesso
  - Confiança: 🟢

- [ ] T-11 — Validar saldo antes de lançamento direto
  - Origem no legado: `ufrmAnotar.pas` — `btnOkClick` (bloco de validação de saldo)
  - Critério de pronto: se `PERMITIR_SALDO_NEGATIVO=false` e `(saldo_atual + valor_total) > 0` → exibe aviso e cancela; se `PERMITIR_SALDO_NEGATIVO=true` → prossegue sem verificar saldo
  - Confiança: 🟢

- [ ] T-12 — Implementar chamada à SP `PR_LANCAR_CADERNETA_DIRETO`
  - Origem no legado: `ufrmAnotar.pas` — `TFDStoredProc` chamada em `btnOkClick`; DDL em `Database.sql:335-410`
  - Critério de pronto: SP executada com os **8** parâmetros confirmados `(IN_DTHR_LANCAMENTO, IN_CLIENTE, IN_DEPENDENTE, IN_DESC_DEPENDENTE, IN_TEMPORADA, IN_PRODUTO, IN_QUANT, IN_VALOR_TOTAL)`; em caso de erro de banco → exceção propagada com mensagem ao usuário
  - Confiança: 🟢 *(assinatura confirmada no DDL na revisão)*

## Tarefas de Teste

- [ ] TT-01 — Happy path: adicionar 3 produtos à mesa, fechar e pagar no balcão
- [ ] TT-02 — Cancelar antes do primeiro produto: verificar que PEDIDO não foi criado no banco
- [ ] TT-03 — Produto inexistente: verificar aviso sem adicionar item ao grid
- [ ] TT-04 — Pagamento parcial: verificar MOV_PRODUTO negativo e pedido ainda aberto
- [ ] TT-05 — Lançamento direto com dependente sem permissão: verificar bloqueio
- [ ] TT-06 — Lançamento direto com saldo insuficiente: verificar bloqueio e aviso
- [ ] TT-07 — Falha na transação de fechamento: verificar rollback sem registros no banco

## Ordem Sugerida

1. T-01 (abertura de mesa) → T-02 (getPedidoId) → T-03 (adição de produto) — caminho crítico base
2. T-05 (remoção) pode ser feito em paralelo com T-03
3. T-06 (fechamento) depende de T-02 e T-03 e da unit `pagamento` (T-06 de `pagamento`)
4. T-07 → T-08 (pagamento parcial) dependem de T-03
5. T-10 → T-11 → T-12 (lançamento direto) são independentes e podem ser implementados após T-01
6. T-04 (atalho) e T-09 (mover mesa) são melhorias e podem ser deixados por último

## Lacunas Pendentes (🔴)

> ✅ **Todas as lacunas 🔴 desta unit foram resolvidas na revisão** (respostas do usuário em `pedidos/questions.md` + DDL em `Database.sql`):

- ✅ Semântica do saldo: **positivo = dívida, negativo = crédito**; a condição `(saldo + total) > 0` está correta (Q-01).
- ✅ Assinatura de `PR_LANCAR_CADERNETA_DIRETO`: 8 parâmetros confirmados no DDL (Q-02 / `Database.sql:335`).
- ✅ `btnMoveMesaClick`: habilitar somente após o primeiro produto (pedido persistido) (Q-03).
- ✅ Destino dos pagamentos parciais no fechamento: o valor passado a `PR_FECHAR_PAGAR` é o **saldo restante** (já líquido dos parciais), não o total bruto (Q-04).
