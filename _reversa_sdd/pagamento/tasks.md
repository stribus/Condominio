# Pagamento, Tarefas de Implementação

> Unit: `pagamento` | Arquivo: `ufrmPagamento.pas`

## Pré-requisitos

- [ ] Unit `conexao` implementada (FireDAC disponível)
- [ ] Tabela `TIPO_PAGAMENTO` populada com tipos: DINHEIRO, CHEQUE, CREDITO, DEBITO, DESCONTO, ANOTAR
- [ ] Tabela `PEDIDO` existente com campos `DTHR_FEXAMENTO`, `PAGO`, `ANOTAR`, `TP_PAGAMENTO`
- [ ] SP `PR_FECHAR_PAGAR(in_pedido, in_tp_pagamento, in_valor)` criada e validada no banco
- [ ] SP `PR_FECHAR_ANOTAR(in_pedido, in_cliente, in_dependente, in_desc_dependente)` criada e validada
- [ ] View ou query de saldo do cliente disponível (campo `PERMITIR_SALDO_NEGATIVO` em CLIENTE)
- [ ] Unit `pedidos` implementada (é o chamador de `pagar` e `FecharConta`)

## Tarefas

- [ ] T-01 — Implementar `FecharConta` — abertura do modal e carregamento do pedido
  - Origem no legado: `ufrmPagamento.pas` — método `FecharConta` (class function)
  - Critério de pronto: modal abre, `fdqPedido` carrega pedido por `AIdPedido`, total exibido corretamente; `fdqTipoPagamento` carregado excluindo `ANOTAR`
  - Confiança: 🟢

- [ ] T-02 — Implementar ramo "Pagar": validações de tipo e valor
  - Origem no legado: `ufrmPagamento.pas` — aba `tsPagamento` em `FecharConta`
  - Critério de pronto: sem tipo → aviso; `valor < 0` → aviso; `valor < total` → aviso; cada validação impede prosseguir; campo permanece editável após aviso
  - Confiança: 🟢

- [ ] T-03 — Implementar cálculo e exibição de troco
  - Origem no legado: `ufrmPagamento.pas` — lógica após validação `valor > total`
  - Critério de pronto: `troco = (total - valorPago) × -1` exibido em campo dedicado quando `valorPago > total`; campo de troco oculto ou zerado quando `valorPago = total`; troco **não enviado à SP**
  - Confiança: 🟢

- [ ] T-04 — Implementar chamada a `PR_FECHAR_PAGAR`
  - Origem no legado: `ufrmPagamento.pas` — `TFDStoredProc` executada após validações no ramo Pagar
  - Critério de pronto: SP executada com `(in_pedido=AIdPedido, in_tp_pagamento=id_tipo, in_valor=total)`; em exceção Firebird → mensagem de erro ao operador; modal encerra com `mrOk`
  - Confiança: 🟢

- [ ] T-05 — Implementar ramo "Anotar": carregamento de clientes e dependentes
  - Origem no legado: `ufrmPagamento.pas` — aba `tsAnotar` em `FecharConta`
  - Critério de pronto: lista de clientes carregada; ao selecionar cliente, dependentes filtrados por `FK_CLIENTE`; saldo do cliente consultado e exibido
  - Confiança: 🟢

- [ ] T-06 — Implementar validações do ramo "Anotar"
  - Origem no legado: `ufrmPagamento.pas` — validações antes de chamar `PR_FECHAR_ANOTAR`
  - Critério de pronto: sem dependente selecionado → aviso "Informe dependente"; se `PERMITIR_SALDO_NEGATIVO=false` e saldo insuficiente → aviso "Saldo indisponível"; ambos impedem prosseguir
  - Confiança: 🟢

- [ ] T-07 — Implementar chamada a `PR_FECHAR_ANOTAR`
  - Origem no legado: `ufrmPagamento.pas` — `TFDStoredProc` executada após validações no ramo Anotar
  - Critério de pronto: SP executada com `(in_pedido, in_cliente, in_dependente, in_desc_dependente)`; em exceção → mensagem ao operador; modal encerra com `mrOk`
  - Confiança: 🟢

- [ ] T-08 — Implementar `pagar` — coleta de tipo e valor para pagamento parcial
  - Origem no legado: `ufrmPagamento.pas` — método `pagar` (class function)
  - Critério de pronto: `fdqTipoPagamento` carregado **incluindo** `DESCONTO`; campo `edtPago` pré-preenchido com `AValorTotal`; ao confirmar → `Result=True`, `OValorPago` e `OTipoPag` preenchidos; ao cancelar → `Result=False`; **nenhum acesso ao banco durante o método**
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01 — Fechar pedido como PAGO: verificar que `PR_FECHAR_PAGAR` é chamada e pedido tem `DTHR_FEXAMENTO` preenchida
- [ ] TT-02 — Fechar pedido como ANOTADO: verificar lançamento em `CADERNETA_CLIENTE` e `ANOTAR=true` no PEDIDO
- [ ] TT-03 — Valor insuficiente: verificar aviso e que SP não é chamada
- [ ] TT-04 — Troco: valor pago > total exibe troco correto; pedido fechado pelo total (não pelo valor pago)
- [ ] TT-05 — Anotar sem dependente: verificar aviso e bloqueio
- [ ] TT-06 — Anotar com saldo insuficiente (`PERMITIR_SALDO_NEGATIVO=false`): verificar bloqueio
- [ ] TT-07 — `pagar` cancelado: verificar `Result=False` e nenhum registro no banco
- [ ] TT-08 — `pagar` confirmado com DESCONTO: verificar `Result=True` e `OTipoPag` = id do tipo DESCONTO

## Ordem Sugerida

1. T-08 (`pagar`) primeiro — é o mais simples e não depende de SPs
2. T-01 (abertura de `FecharConta`) → T-02 (validações Pagar) → T-03 (troco) → T-04 (SP PAGAR)
3. T-05 (carregar Anotar) → T-06 (validações Anotar) → T-07 (SP ANOTAR)
4. Testes TT-01 a TT-08 somente após SPs validadas em banco real

## Lacunas Pendentes (🔴)

- Assinatura exata de `PR_FECHAR_PAGAR` e `PR_FECHAR_ANOTAR`: validar parâmetros em `Database.sql` antes de implementar T-04 e T-07
- Confirmar se a SP recebe o valor do consumo total ou o valor efetivamente pago (impacta T-03 e TT-04)
- Convenção de sinal do saldo do cliente para validação em T-06 (ver `pedidos/questions.md`, Q-01)
