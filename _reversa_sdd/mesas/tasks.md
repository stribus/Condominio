# Mesas, Tarefas de Implementação

## Pré-requisitos

- [ ] Tabela `MESA` criada com colunas `ID`, `CODIGO`, `DESCRICAO`, `ATIVA`, atributos visuais (posição, tamanho, imagem)
- [ ] Tabela `PEDIDO` criada com colunas `ID_PEDIDO`, `FK_MESA`, `FK_TEMPORADA`, `FK_DEPENDENTE`, `NOME_DEPENDENTE`, `DTHR_ABERTURA`, `DTHR_FEXAMENTO`, `ANOTAR`, `TP_PAGAMENTO`
- [ ] Tabela `MOV_PRODUTO` criada com colunas `ID_MOV_PRODUTO`, `FK_PEDIDO`, `FK_PRODUTO`, `QUANTIDADE`, `VALOR_TOTAL`, `PAGAMENTO`, `FK_CADERNETA`, `DATA_HORA`, `TIPO_PAGAMENTO`, `EXCLUIDO`, `USER_DEL`, `DIA_MOV`, `DATA_HORA_EXC` (⚠️ **[Revisor]** `VALOR_UNI` e `PARCIAL` **não** são colunas de `MOV_PRODUTO` — `VALOR_UNI` pertence a `PRODUTOS`; `PARCIAL` é apenas flag visual em memória no grid)
- [ ] Generator `gen_pedido` configurado no Firebird
- [ ] Módulos `conexao`, `produtos` e `pagamento` disponíveis

## Tarefas — Cadastro de Mesa

- [ ] T-01 — Implementar geração de `CODIGO` via `MAX(CODIGO)+1` ao criar mesa
  - Origem no legado: `ufrmCadMesas.pas:inserir` → `dtmcon.getNextCod('MESA', 'CODIGO', '')`
  - Critério de pronto: campo `CODIGO` pré-preenchido ao abrir o form de cadastro
  - Confiança: 🟢

- [ ] T-02 — Implementar `verificaCampos`: `DESCRICAO` obrigatória e `CODIGO` único
  - Origem no legado: `ufrmCadMesas.pas:verificaCampos`
  - Critério de pronto: form bloqueado com mensagem se `DESCRICAO` vazia ou `CODIGO` duplicado
  - Confiança: 🟢

- [ ] T-03 — Persistir mesa com `ATIVA=true` ao confirmar cadastro
  - Origem no legado: `ufrmCadMesas.pas:btnOkClick` → `INSERT MESA com ATIVA=true`
  - Critério de pronto: mesa disponível para operação após criação
  - Confiança: 🟢

- [ ] T-04 — Implementar edição de dados cadastrais da mesa
  - Origem no legado: `ufrmCadMesas.pas:editar`
  - Critério de pronto: alterações em `DESCRICAO`, posição e tamanho persistidas
  - Confiança: 🟢

## Tarefas — Operação de Mesa

- [ ] T-05 — Implementar abertura de mesa: carregar pedido aberto ou iniciar novo registro em memória
  - Origem no legado: `ufrmManutencaoMesa.pas:Editar` → `SELECT PEDIDO WHERE DTHR_FEXAMENTO IS NULL`; se não encontrado: `fdqPedido.Append`
  - Critério de pronto: form operacional exibe itens do pedido existente ou grade vazia para novo pedido
  - Confiança: 🟢

- [ ] T-06 — Implementar `getPedidoId`: criação lazy do ID do pedido via `genNextId('gen_pedido')`
  - Origem no legado: `ufrmManutencaoMesa.pas:getPedidoId`
  - Critério de pronto: ID gerado apenas no momento da primeira adição de produto; cancelar antes disso não gera registro no banco
  - Confiança: 🟢

- [ ] T-07 — Implementar adição de produto por código com cálculo de `VALOR_TOTAL`
  - Origem no legado: `ufrmManutencaoMesa.pas:btnAdicionarClick`
  - Critério de pronto: produto localizado por `CODIGO` + `FK_TEMPORADA`; item inserido na grade com `VALOR_TOTAL = QUANTIDADE × VALOR_UNI`
  - Confiança: 🟢

- [ ] T-08 — Implementar atalho de quantidade via separador `x` ou `*` no campo código
  - Origem no legado: `ufrmManutencaoMesa.pas:edtProdutoKeyDown`
  - Critério de pronto: digitar `2x05` popula automaticamente quantidade=2 e código=05
  - Confiança: 🟢

- [ ] T-09 — Implementar exclusão de item antes do fechamento (hard delete em memória)
  - Origem no legado: `ufrmManutencaoMesa.pas:btnExcluirClick` → `fdqMovProduto.Delete`
  - Critério de pronto: item removido da grade sem rastro no banco se pedido ainda não foi persistido
  - Confiança: 🟢

- [ ] T-10 — Implementar toggle de flag `PARCIAL` por duplo clique no item da grade
  - Origem no legado: `ufrmManutencaoMesa.pas:dbgrdMovProdutoDblClick`
  - Critério de pronto: itens marcados exibidos em destaque visual (verde); total parcial calculado dinamicamente
  - Confiança: 🟢

- [ ] T-11 — Implementar pagamento parcial: inserir `MOV_PRODUTO` com `PAGAMENTO=true` e valor negativo
  - Origem no legado: `ufrmManutencaoMesa.pas:btnPagarClick`
  - Critério de pronto: após pagamento parcial, pedido permanece aberto; total exibido desconta o valor pago
  - Confiança: 🟢

- [ ] T-12 — Implementar fechamento de pedido em transação explícita
  - Origem no legado: `ufrmManutencaoMesa.pas:btnFecharClick` → `StartTransaction → ApplyUpdates pedido + movimentos → Commit`
  - Critério de pronto: pedido e todos os itens persistidos atomicamente antes de abrir a tela de pagamento
  - Confiança: 🟢

- [ ] T-13 — Integrar fechamento com `TfrmPagamento.FecharConta` e tratar retorno (pago / anotado / cancelado)
  - Origem no legado: `ufrmManutencaoMesa.pas:btnFecharClick` → `TfrmPagamento.FecharConta(ID_PEDIDO)`
  - Critério de pronto: (a) pago → `DTHR_FEXAMENTO` preenchida; (b) anotado → lançado na caderneta; (c) cancelado → `fdqPedido.Edit` reativado
  - Confiança: 🟢

- [ ] T-14 — Implementar movimentação de pedido entre mesas
  - Origem no legado: `ufrmManutencaoMesa.pas:btnMoveMesaClick`
  - Critério de pronto: `FK_MESA` do pedido atualizada para a mesa destino; pedido continua aberto com todos os itens
  - Confiança: 🟡 (lógica de seleção da mesa destino não documentada no código analisado)

## Tarefas de Teste

- [ ] TT-01 — Abrir mesa sem pedido: confirmar que nenhum registro é criado no banco ao cancelar sem adicionar produto
- [ ] TT-02 — Adicionar produto válido: verificar `VALOR_TOTAL = qtd × VALOR_UNI` e geração do ID do pedido
- [ ] TT-03 — Tentar adicionar código de produto inexistente: verificar aviso e ausência de inserção
- [ ] TT-04 — Atalho `x`/`*`: verificar parsing correto de código e quantidade
- [ ] TT-05 — Pagamento parcial: verificar inserção de `MOV_PRODUTO` negativo e pedido permanece aberto
- [ ] TT-06 — Fechar conta → pagar: verificar transação, `DTHR_FEXAMENTO` preenchida, tipo de pagamento registrado
- [ ] TT-07 — Fechar conta → anotar: verificar lançamento na caderneta e pedido marcado como anotado
- [ ] TT-08 — Cancelar fechamento: verificar que `fdqPedido` volta ao modo edição com itens intactos
- [ ] TT-09 — Excluir item antes do fechamento: verificar remoção da grade e ausência no banco

## Tarefas de Migração de Dados

- [ ] TM-01 — Verificar e criar generator `gen_pedido` no banco-alvo
- [ ] TM-02 — Confirmar que `DTHR_FEXAMENTO` aceita nulo (pedido aberto) no schema do banco-alvo

## Ordem Sugerida

1. T-01, T-02, T-03 (cadastro de mesa — pré-condição para operação)
2. T-04 (edição — independente)
3. T-05, T-06 (abertura de mesa e pedido lazy — base da operação)
4. T-07, T-08, T-09, T-10 (adição, atalho, exclusão e marcação de itens)
5. T-11 (pagamento parcial — depende de T-07 e T-10)
6. T-12, T-13 (fechamento — depende de todo o fluxo de itens)
7. T-14 (mover mesa — independente, pode ser feito em paralelo com T-12)

## Lacunas Pendentes (🔴)

- T-14: comportamento ao tentar mover pedido para uma mesa que já possui pedido aberto não está documentado no legado. Definir se deve bloquear, mesclar ou substituir.
