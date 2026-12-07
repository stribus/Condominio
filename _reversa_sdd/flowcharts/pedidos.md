# Flowchart — pedidos / mesas

> Módulos: `ufrmManutencaoMesa.pas`, `ufrmAnotar.pas`

## Ciclo de Vida do Pedido (Mesa)

```mermaid
flowchart TD
    A([Abrir Mesa — TfrmManutencaoMesa.Editar]) --> B[Abre fdqPedido filtrado por Mesa + temporada]
    B --> C[fdqPedido.Edit — coloca em modo edição]
    C --> D{Usuário adiciona produto?}
    D -- Sim --> E[btnAdicionarClick]
    E --> F[getPedidoId — cria gen_pedido se null]
    F --> G[fdqProduto.Open com código digitado]
    G --> H{Produto existe?}
    H -- Não --> I[Aviso: produto não encontrado]
    I --> D
    H -- Sim --> J[Append em fdqMovProduto]
    J --> K["VALOR_TOTAL = qtd × VALOR_UNI"]
    K --> D
    D -- Usuário fecha conta --> L[btnFecharClick]
    L --> M[StartTransaction]
    M --> N[fdqPedido.ApplyUpdates]
    N --> O[fdqMovProduto.ApplyUpdates]
    O --> P[Commit]
    P --> Q{Total > 0?}
    Q -- Sim --> R[TfrmPagamento.FecharConta]
    R --> S{Resultado?}
    S -- Pago --> T([Pedido fechado PAGO])
    S -- Anotado --> U([Pedido fechado ANOTADO na caderneta])
    S -- Cancelado --> V[Reabre pedido em edição]
    V --> D
    Q -- Não/Vazio --> T
```

## Pagamento Parcial de Itens

```mermaid
flowchart TD
    A([btnPagarClick]) --> B{totalMarcado ≠ 0?}
    B -- Sim → itens selecionados --> C[valorTotal = totalMarcado]
    B -- Não → tudo --> D[valorTotal = total geral]
    C --> E[TfrmPagamento.pagar]
    D --> E
    E --> F{Usuário confirmou?}
    F -- Não --> G([Cancelado])
    F -- Sim --> H[Append em fdqMovProduto]
    H --> I[PAGAMENTO = true]
    I --> J["VALOR_TOTAL = -1 × valorPago"]
    J --> K([Item de pagamento inserido])
```

## Lançamento Direto na Caderneta (TfrmAnotar)

```mermaid
flowchart TD
    A([TfrmAnotar.anotar]) --> B[Abre produtos, dependentes, totais]
    B --> C[Usuário informa produto + qtd + dependente + data]
    C --> D{Dependente autorizado?}
    D -- Não --> E[Aviso: Não Permitido retirada]
    E --> G([Cancelado])
    D -- Sim --> F{Cliente permite saldo negativo?}
    F -- Não --> H{"(saldo + total) > 0?"}
    H -- Sim → ficaria credor → I[Aviso: Saldo indisponível]
    I --> G
    H -- Não → ainda devedor --> J[Executa SP]
    F -- Sim → J
    J --> K["PR_LANCAR_CADERNETA_DIRETO(data, cliente, dependente, temporada, produto, qtd, valor)"]
    K --> L([Lançamento registrado])
```
