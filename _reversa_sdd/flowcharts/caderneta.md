# Flowchart — caderneta

> Módulo: `uFrmConta.pas`

## Abertura da Caderneta

```mermaid
flowchart TD
    A([TfrmConta.Editar AId_Cliente, AIdTemporada]) --> B[Carrega dados do cliente]
    B --> C[Carrega dependentes]
    C --> D[refreshConta — abre caderneta e totais]
    D --> E[Exibe extrato de movimentos]
    E --> F{Ação do usuário}
    F -- Incluir lançamento --> G[TfrmAnotar.anotar]
    G --> H[refreshConta]
    H --> F
    F -- Excluir lançamento --> I[btn_excluirClick]
    I --> J[TfrmValidaUsuario.confirmaUsuario]
    J --> K{Usuário autenticado?}
    K -- Não/vazio --> F
    K -- Sim --> L{ID_MOV_PRODUTO > 0?}
    L -- Não → é lançamento de pagamento --> F
    L -- Sim --> M["UPDATE mov_produto SET excluido=true, user_del=usuario, data_hora_exc=now WHERE id_mov_produto=X"]
    M --> H
    F -- Pagar saldo --> N[TfrmPagamento.pagar]
    N --> O{Confirmado?}
    O -- Não --> F
    O -- Sim --> P[SP PR_PAGAR_CADERNETA_DIRETO]
    P --> H
    F -- Imprimir --> Q[refreshConta]
    Q --> R[frepConta.ShowReport]
    R --> F
    F -- Fechar --> S([Encerra])
```
