# Pagamento, Design Técnico

> Unit: `pagamento` | Arquivo: `ufrmPagamento.pas`

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmPagamento.FecharConta` | `(AIdPedido: Int64)` class | — | Modal completo: escolha Pagar ou Anotar; persiste via SP |
| `TfrmPagamento.pagar` | `(AValorTotal: Currency; out OValorPago: Currency; out OTipoPag: Integer)` class | `Boolean` | Coleta tipo e valor; `True` se confirmado; **não persiste** |

## Fluxo Principal — FecharConta (Fechamento Completo)

1. `FecharConta(AIdPedido)` carrega o pedido via `fdqPedido` filtrado por `AIdPedido`
2. Abre `fdqTipoPagamento` excluindo `DESCRICAO = 'ANOTAR'` — tipos disponíveis para balcão
3. Exibe `tsModoFechamento` (aba de escolha: Pagar / Anotar)
4. **Ramo Pagar:**
   - Abre `tsPagamento`; operador escolhe tipo e informa valor
   - Valida: tipo selecionado → senão aviso "Informe tipo"
   - Valida: `valor >= 0` → senão aviso "Valor inválido"
   - Valida: `valor >= total` → senão aviso "Valor insuficiente"
   - Se `valor > total`: calcula `troco = (total - valor) × -1` e exibe (somente informativo)
   - Executa `PR_FECHAR_PAGAR(in_pedido, in_tp_pagamento, in_valor)` via `TFDStoredProc`
   - Encerra modal — pedido fechado como PAGO
5. **Ramo Anotar:**
   - Abre `tsAnotar`; carrega clientes e dependentes
   - Valida: dependente selecionado → senão aviso "Informe dependente"
   - Consulta saldo do cliente via `fdqSaldo`
   - Se `PERMITIR_SALDO_NEGATIVO = false` e saldo insuficiente → aviso "Saldo indisponível"
   - Executa `PR_FECHAR_ANOTAR(in_pedido, in_cliente, in_dependente, in_desc_dependente)` via `TFDStoredProc`
   - Encerra modal — pedido fechado como ANOTADO

## Fluxo Alternativo — pagar (Coleta para Pagamento Parcial)

1. `pagar(AValorTotal, out OValorPago, out OTipoPag)` abre `fdqTipoPagamento` **incluindo** `DESCRICAO = 'DESCONTO'`
2. Exibe `tsPagamento` com `AValorTotal` pré-preenchido no campo `edtPago`
3. Operador confirma ou cancela
4. Se cancelado (`mrCancel`): `Result := False`; parâmetros `out` não preenchidos
5. Se confirmado (`mrOk`): `OValorPago := edtPago.Value`; `OTipoPag := id_tipo_selecionado`; `Result := True`
6. **Nenhum acesso ao banco** — o chamador (`TfrmManutencaoMesa.btnPagarClick`) é responsável por persistir

## Dependências

- `udtmCon` (`dtmcon`) — conexão FireDAC para `TFDStoredProc` e `TFDQuery`
- `PR_FECHAR_PAGAR` (SP Firebird) — persiste fechamento como pago
- `PR_FECHAR_ANOTAR` (SP Firebird) — persiste fechamento como anotado e gera lançamento na caderneta
- Tabela `TIPO_PAGAMENTO` — lista de modalidades de recebimento
- Tabela `CLIENTE` — campo `PERMITIR_SALDO_NEGATIVO`
- Tabela `DEPENDENTES` — lista de dependentes por cliente
- View/query de saldo — `fdqSaldo` carrega posição financeira do cliente

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Responsabilidade de persistência separada: `pagar` só coleta, `FecharConta` persiste | `pagar` sem acesso a banco; `FecharConta` executa SPs | 🟢 |
| Fechamento delegado inteiramente a SPs — zero lógica de UPDATE em Delphi | Chamadas a `PR_FECHAR_PAGAR` e `PR_FECHAR_ANOTAR`; sem `ApplyUpdates` direto em PEDIDO | 🟢 |
| Troco é informativo — o pedido é fechado pelo valor do consumo, não pelo valor recebido | `troco = (total - pago) × -1` exibido; SP recebe `in_valor = total`, não `in_valor = pago` | 🟡 |
| Tipos de pagamento filtrados por contexto: `ANOTAR` excluído no balcão; `DESCONTO` incluído apenas no parcial | Dois `SELECT` distintos em `fdqTipoPagamento` com filtros diferentes | 🟢 |

## Estado Interno

`TfrmPagamento` é modal stateless entre chamadas — cada invocação cria uma nova instância:

| Campo | Origem | Ciclo de vida |
|-------|--------|---------------|
| `fdqPedido` | Dataset do pedido | Aberto com `AIdPedido` no `FormShow`; fechado ao destruir o form |
| `fdqTipoPagamento` | Lista de tipos | Aberto com filtro contextual (balcão ou parcial) |
| `fdqSaldo` | Saldo do cliente | Aberto somente no ramo "Anotar" após selecionar cliente |
| `edtPago.Value` | Campo de entrada | Pré-preenchido com `AValorTotal` em `pagar`; livre em `FecharConta` |

## Observabilidade

Nenhum log explícito. 🟡 INFERIDO — As SPs `PR_FECHAR_PAGAR` e `PR_FECHAR_ANOTAR` provavelmente registram timestamp de fechamento (`DTHR_FEXAMENTO`) e atualizam campos de status no PEDIDO — rastreabilidade via tabela `IBE$LOG_*` se trigger de auditoria ativo.

## Riscos e Lacunas

- 🟢 **[Revisor — RESOLVIDO]** Corpo das SPs `PR_FECHAR_PAGAR` e `PR_FECHAR_ANOTAR` lido em `Database.sql` (linhas 318-333 e 297-316). Comportamento confirmado: nenhuma usa o campo `PAGO`; o fechamento é discriminado por `ANOTAR`. Ver correção em `requirements.md`.
- 🟢 **[Revisor — RESOLVIDO]** Troco: `PR_FECHAR_PAGAR` insere `MOV_PRODUTO` com `VALOR_TOTAL = (:in_valor * -1)`. O sistema passa em `in_valor` o **saldo restante** (total líquido exibido, já descontados pagamentos parciais), não o valor entregue pelo cliente — confirmado pela resposta do usuário em `pedidos/questions.md` Q-04. O troco (pago − total) é apenas exibido, nunca persistido.
- 🟡 `fdqSaldo`: a query usada para buscar o saldo do cliente no ramo "Anotar" pode ser a view `SALDO_CLIENTE` ou uma query inline — não confirmado; convenção de sinal do saldo é 🔴 LACUNA (ver `pedidos/questions.md`, Q-01)
- 🟡 Sem controle de tentativas: o operador pode tentar fechar o mesmo pedido múltiplas vezes se o form for aberto novamente — as SPs devem ter guarda contra pedido já fechado
