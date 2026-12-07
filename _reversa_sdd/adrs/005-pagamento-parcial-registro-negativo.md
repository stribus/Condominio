# ADR-005 — Representação de Pagamento Parcial com VALOR_TOTAL Negativo

**Status:** Decidido · Introduzido em 2018-11-02
**Confiança:** 🟢 CONFIRMADO (commit "pagamento de itens selecionados na mesa" + código)

---

## Contexto

O sistema precisava permitir que clientes pagassem parte dos itens de uma mesa sem fechar o pedido. A pergunta de design foi: como representar esse pagamento dentro da mesma tabela `MOV_PRODUTO`?

## Decisão

Representar pagamentos parciais como **registros especiais em `MOV_PRODUTO`** com:
- `PAGAMENTO = true`
- `VALOR_TOTAL = -1 × valorPago` (negativo)
- `FK_PRODUTO = null` (não é produto consumido)
- `TIPO_PAGAMENTO` preenchido com o tipo escolhido

Isso permite que o total exibido na tela (`SUM(VALOR_TOTAL) WHERE EXCLUIDO=false`) já desconte automaticamente os pagamentos parciais realizados.

## Consequências

**Positivas:**
- Cálculo de saldo simplificado: `SUM(VALOR_TOTAL)` por pedido já produz o saldo correto
- Um único registro no grid da mesa mostra consumo e pagamentos na mesma lista
- Compatível com a VIEW `MESA_PEDIDO` existente

**Negativas:**
- `FK_PRODUTO = null` em registros de pagamento viola a expectativa semântica da coluna (não é um produto)
- `VALOR_TOTAL < 0` é uma convenção implícita — sem constraint no banco para garantir `PAGAMENTO=true → VALOR_TOTAL < 0`
- Relatórios precisam filtrar `PAGAMENTO = false` para contar apenas consumo real, e `PAGAMENTO = true` para contar recebimentos
- A VIEW `SALDO_CLIENTE` acumula todos os lançamentos de `CADERNETA_CLIENTE` — o mesmo padrão de registro negativo é esperado para pagamentos de caderneta, mas via stored procedure (`PR_PAGAR_CADERNETA_DIRETO`)

## Alternativas consideradas

| Alternativa | Por que descartada |
|-------------|-------------------|
| Tabela separada de pagamentos | Aumentaria joins e complexidade de cálculo de saldo |
| Campo `VALOR_PAGO` no PEDIDO | Não permitiria múltiplos pagamentos parciais registrados |
| Fechar e reabrir pedido após cada pagamento | Complexidade de negócio inaceitável — clientes pagam conforme vão saindo da mesa |
