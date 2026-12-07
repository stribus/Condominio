# Flowchart — pagamento

> Módulo: `ufrmPagamento.pas`

## FecharConta — Fechamento Completo de Pedido

```mermaid
flowchart TD
    A([TfrmPagamento.FecharConta AIdPedido]) --> B[Carrega pedido por AIdPedido]
    B --> C[Carrega tipos pagamento excluindo ANOTAR]
    C --> D[Exibe tsModoFechamento]
    D --> E{Usuário escolhe}
    E -- Pagar --> F[Abre tsPagamento]
    F --> G{Tipo de pagamento selecionado?}
    G -- Não --> H[Aviso: Informe tipo]
    H --> F
    G -- Sim --> I{Valor >= 0?}
    I -- Não --> J[Aviso: Valor inválido]
    J --> F
    I -- Sim --> K{Valor >= total?}
    K -- Não --> L[Aviso: Valor insuficiente]
    L --> F
    K -- Sim --> M{Valor > total?}
    M -- Sim --> N["Exibe Troco = (total - pago) × -1"]
    M -- Não --> O[SP PR_FECHAR_PAGAR]
    N --> O
    O --> P([Pedido fechado como PAGO])
    E -- Anotar --> Q[Abre tsAnotar]
    Q --> R[Carrega clientes e dependentes]
    R --> S{Dependente selecionado?}
    S -- Não --> T[Aviso: Informe dependente]
    T --> Q
    S -- Sim --> U[Verifica saldo do cliente]
    U --> V{Permite saldo negativo\nOU saldo suficiente?}
    V -- Não --> W[Aviso: Saldo indisponível]
    W --> Q
    V -- Sim --> X[SP PR_FECHAR_ANOTAR]
    X --> Y([Pedido fechado como ANOTADO])
```

## pagar — Pagamento Parcial (sem fechar pedido)

```mermaid
flowchart TD
    A([TfrmPagamento.pagar AValorTotal]) --> B[Carrega tipos pagamento incluindo DESCONTO]
    B --> C[Exibe tsPagamento com total pré-preenchido]
    C --> D{Usuário confirma?}
    D -- Não --> E([Result = False])
    D -- Sim → mrOk --> F[OValorPago = edtPago.Value]
    F --> G[OTipoPag = tipo selecionado]
    G --> H([Result = True])
```
