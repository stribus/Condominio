# Flowchart — mesas

> Módulos: `ufrmCadMesas.pas`, `ufrmManutencaoMesa.pas`

## Cadastro de Mesa (ufrmCadMesas)

```mermaid
flowchart TD
    A([TfrmCadMesas.inserir Aowner]) --> B[CODIGO = MAX(CODIGO)+1]
    B --> C[Exibe form em branco]
    C --> D[Usuário preenche DESCRICAO, configura posição/tamanho/imagem]
    D --> E[verificaCampos]
    E --> F{Descrição preenchida?}
    F -- Não --> G[Aviso]
    G --> C
    F -- Sim --> H[INSERT MESA com ATIVA=true]
    H --> I([Mesa cadastrada])
```

## Operação de Mesa — TfrmManutencaoMesa.Editar

```mermaid
flowchart TD
    A([Editar AMesa AIdTemporada AIdPedido]) --> B["fdqPedido: SELECT por AMesa + AIdTemporada + DTHR_FEXAMENTO IS NULL"]
    B --> C{Pedido existente?}
    C -- Não → AIdPedido=0 --> D[fdqPedido.Append — novo registro em memória]
    C -- Sim --> E[fdqPedido.Edit]
    D --> F[Exibe form operacional da mesa]
    E --> F
    F --> G{Ação do usuário}
    G -- Digitar código produto --> H{Contém 'x' ou '*'?}
    H -- Sim --> I[Split: parte antes = código, parte após = qtd]
    I --> J[Popula edtProduto e edtQuantidade]
    J --> G
    H -- Não --> G
    G -- Botão Adicionar --> K[btnAdicionarClick]
    K --> L[getPedidoId]
    L --> M{fdqPedido.ID_PEDIDO é null?}
    M -- Sim --> N["genNextId('gen_pedido') → novo ID"]
    N --> O[fdqPedido.ID_PEDIDO = novo ID]
    O --> P[fdqProduto.Open: busca produto por código + temporada]
    M -- Não --> P
    P --> Q{Produto encontrado?}
    Q -- Não --> R[Aviso: produto não encontrado]
    R --> G
    Q -- Sim --> S[fdqMovProduto.Append]
    S --> T["VALOR_TOTAL = qtd × VALOR_UNI"]
    T --> G
    G -- Marcar para pagamento parcial --> U[Toggle PARCIAL no item selecionado]
    U --> V[Grid colorize: itens marcados em verde]
    V --> G
    G -- Botão Pagar itens marcados --> W{totalMarcado > 0?}
    W -- Não --> X[valorTotal = total geral]
    W -- Sim --> Y[valorTotal = totalMarcado]
    X --> Z[TfrmPagamento.pagar valorTotal]
    Y --> Z
    Z --> AA{Confirmado?}
    AA -- Não --> G
    AA -- Sim --> BB[fdqMovProduto.Append — PAGAMENTO=true]
    BB --> CC["VALOR_TOTAL = -1 × valorPago"]
    CC --> G
    G -- Botão Fechar conta --> DD[btnFecharClick]
    DD --> EE[StartTransaction]
    EE --> FF[fdqPedido.ApplyUpdates]
    FF --> GG[fdqMovProduto.ApplyUpdates]
    GG --> HH[Commit]
    HH --> II{Total > 0?}
    II -- Não/pedido vazio --> JJ([Fecha sem pagamento])
    II -- Sim --> KK[TfrmPagamento.FecharConta]
    KK --> LL{Resultado?}
    LL -- mrOk PAGO --> MM([Pedido fechado PAGO])
    LL -- mrOk ANOTADO --> NN([Pedido fechado na caderneta])
    LL -- Cancelado --> OO[Reabre fdqPedido.Edit]
    OO --> G
```
