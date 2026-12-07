# Pagamento, Fluxos

> Unit: `pagamento` | Arquivo: `ufrmPagamento.pas`

## Fluxo 1 — FecharConta (Fechamento Completo de Pedido)

Invocado por `TfrmManutencaoMesa.btnFecharClick` após persistir pedido e movimentos.

```mermaid
flowchart TD
    A([TfrmPagamento.FecharConta AIdPedido]) --> B[Carrega pedido por AIdPedido]
    B --> C["Carrega tipos pagamento — exclui DESCRICAO = 'ANOTAR'"]
    C --> D[Exibe tsModoFechamento — escolha: Pagar ou Anotar]
    D --> E{Operador escolhe}

    E -- Pagar --> F[Abre tsPagamento]
    F --> G{Tipo de pagamento selecionado?}
    G -- Não --> H[Aviso: Informe tipo]
    H --> F
    G -- Sim --> I{Valor >= 0?}
    I -- Não --> J[Aviso: Valor inválido]
    J --> F
    I -- Sim --> K{Valor >= total do pedido?}
    K -- Não --> L[Aviso: Valor insuficiente]
    L --> F
    K -- Sim --> M{Valor > total?}
    M -- Sim --> N["Exibe Troco = (total - pago) × -1  — apenas informativo"]
    M -- Não --> O
    N --> O[Executa SP PR_FECHAR_PAGAR in_pedido, in_tp_pagamento, in_valor]
    O --> P([Pedido fechado como PAGO])

    E -- Anotar --> Q[Abre tsAnotar]
    Q --> R[Carrega clientes e dependentes]
    R --> S{Dependente selecionado?}
    S -- Não --> T[Aviso: Informe dependente]
    T --> Q
    S -- Sim --> U[Consulta saldo do cliente]
    U --> V{"PERMITIR_SALDO_NEGATIVO=false\nE saldo insuficiente?"}
    V -- Sim --> W[Aviso: Saldo indisponível]
    W --> Q
    V -- Não --> X[Executa SP PR_FECHAR_ANOTAR in_pedido, in_cliente, in_dependente, in_desc_dependente]
    X --> Y([Pedido fechado como ANOTADO])
```

> 🟢 CONFIRMADO — O troco é calculado como `(edtTotal.Value - edtPago.Value) × (-1)` e exibido em um campo da tela. Não é passado para a SP nem armazenado no banco.

> 🟢 CONFIRMADO — A lista de tipos de pagamento exclui `ANOTAR` no fechamento via balcão, impedindo que o operador selecione "anotar" como tipo de pagamento neste ramo.

---

## Fluxo 2 — pagar (Coleta para Pagamento Parcial)

Invocado por `TfrmManutencaoMesa.btnPagarClick`. Não persiste — apenas coleta tipo e valor.

```mermaid
flowchart TD
    A([TfrmPagamento.pagar AValorTotal]) --> B["Carrega tipos pagamento — inclui DESCRICAO = 'DESCONTO'"]
    B --> C[Exibe tsPagamento com AValorTotal pré-preenchido em edtPago]
    C --> D{Operador confirma?}
    D -- Não / Cancel --> E([Result = False — chamador não persiste])
    D -- Sim / mrOk --> F[OValorPago = edtPago.Value]
    F --> G[OTipoPag = ID do tipo selecionado]
    G --> H([Result = True — chamador persiste o pagamento parcial])
```

> 🟢 CONFIRMADO — `pagar` não executa nenhuma query nem stored procedure. A inserção do registro de pagamento parcial em `MOV_PRODUTO` (com `PAGAMENTO=true` e `VALOR_TOTAL` negativo) é responsabilidade exclusiva do chamador `TfrmManutencaoMesa.btnPagarClick`.

> 🟢 CONFIRMADO — O tipo `DESCONTO` está disponível apenas neste fluxo (pagamento parcial), não no fechamento completo. Permite abater um valor do pedido sem receber dinheiro.
