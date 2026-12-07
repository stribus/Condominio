# Pedidos, Fluxos

> Unit: `pedidos` | Arquivos: `ufrmManutencaoMesa.pas`, `ufrmAnotar.pas`

## Fluxo 1 — Ciclo de Vida do Pedido via Mesa

Fluxo principal de operação: abertura, acúmulo de produtos e fechamento da comanda.

```mermaid
flowchart TD
    A([Operador abre mesa — TfrmManutencaoMesa.Editar]) --> B[Abre fdqPedido filtrado por Mesa + Temporada]
    B --> C[fdqPedido.Edit — modo edição sem persistir]
    C --> D{Operador adiciona produto?}
    D -- Sim --> E[btnAdicionarClick]
    E --> F[getPedidoId — gera gen_pedido se ID_PEDIDO é null]
    F --> G[Busca produto por CODIGO + FK_TEMPORADA]
    G --> H{Produto encontrado?}
    H -- Não --> I[Aviso: produto não encontrado]
    I --> D
    H -- Sim --> J[fdqMovProduto.Append]
    J --> K[VALOR_TOTAL = QUANTIDADE × VALOR_UNI]
    K --> D
    D -- Excluir item --> L[fdqMovProduto.Delete — hard delete em memória]
    L --> D
    D -- Fechar conta --> M[btnFecharClick]
    M --> N[StartTransaction]
    N --> O[fdqPedido.ApplyUpdates]
    O --> P[fdqMovProduto.ApplyUpdates]
    P --> Q[Commit]
    Q --> R{Total do pedido > 0?}
    R -- Sim --> S[TfrmPagamento.FecharConta AIdPedido]
    S --> T{Resultado do pagamento}
    T -- PAGO --> U([Pedido fechado como PAGO])
    T -- ANOTADO --> V([Pedido fechado como ANOTADO na caderneta])
    T -- Cancelado --> W[Reopen — retorna ao grid]
    W --> D
    R -- Não / Vazio --> U
    N --> ERR{Exceção?}
    ERR -- Sim --> X[Rollback]
    X --> D
```

---

## Fluxo 2 — Pagamento Parcial de Itens

Permite que o operador cobre parte do consumo sem fechar o pedido.

```mermaid
flowchart TD
    A([Operador seleciona itens e clica Pagar — btnPagarClick]) --> B{Algum item marcado PARCIAL?}
    B -- Sim --> C[valorTotal = totalMarcado dos itens marcados]
    B -- Não --> D[valorTotal = total geral do pedido]
    C --> E[TfrmPagamento.pagar valorTotal]
    D --> E
    E --> F{Operador confirmou?}
    F -- Não --> G([Cancelado — pedido inalterado])
    F -- Sim --> H[fdqMovProduto.Append]
    H --> I[PAGAMENTO = true]
    I --> J[VALOR_TOTAL = -1 × valorPago]
    J --> K[TIPO_PAGAMENTO = tipo selecionado pelo operador]
    K --> L([Item de pagamento inserido — pedido permanece aberto])
```

> 🟢 CONFIRMADO — O pedido permanece aberto após pagamento parcial. Os itens pagos continuam visíveis no grid. O total exibido desconta automaticamente o valor do item de pagamento (negativo).

---

## Fluxo 3 — Lançamento Direto na Caderneta (TfrmAnotar)

Canal alternativo ao pedido de mesa para registrar consumo diretamente na caderneta do cliente.

```mermaid
flowchart TD
    A([TfrmAnotar.anotar AIdCliente AIdTemporada]) --> B[Carrega produtos da temporada]
    B --> C[Carrega dependentes do cliente]
    C --> D[Operador informa: produto, qtd, dependente, data/hora]
    D --> E[btnOkClick]
    E --> F{Produto existe na temporada?}
    F -- Não --> G[Aviso: produto não encontrado]
    G --> D
    F -- Sim --> H{Dependente tem PERMITIR_RETIRAR = true?}
    H -- Não --> I[Aviso: Não Permitido retirada]
    I --> J([Operação cancelada])
    H -- Sim --> K{PERMITIR_SALDO_NEGATIVO = false?}
    K -- Não → permite negativo --> N[Executa SP]
    K -- Sim → validar saldo --> L{"(saldo_atual + valor_total) > 0?"}
    L -- Sim → ficaria credor --> M[Aviso: Saldo indisponível]
    M --> J
    L -- Não → ainda devedor ou zerado --> N
    N --> O["PR_LANCAR_CADERNETA_DIRETO(data, cliente, dependente, temporada, produto, qtd, valor)"]
    O --> P([Lançamento registrado na caderneta])
```

> 🟡 INFERIDO — A data/hora no lançamento direto é informada manualmente pelo operador, diferente do pedido de mesa onde `DATA_HORA = current_timestamp` é definido automaticamente. Isso permite lançamentos retroativos.

> 🔴 LACUNA — A semântica exata de `saldo_atual` na validação `(saldo_atual + valor_total) > 0` depende da convenção de sinal da view `SALDO_CLIENTE`. Requer validação no DDL.
