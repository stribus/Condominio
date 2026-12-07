# Flowchart — produtos

> Módulo: `ufrmCadProdutos.pas`

## inserir — Cadastro de Produto

```mermaid
flowchart TD
    A([TfrmCadProdutos.inserir Aowner AIdTemporada]) --> B["CODIGO = MAX(CODIGO)+1 WHERE FK_TEMPORADA=AIdTemporada"]
    B --> C[Exibe form em branco vinculado à temporada]
    C --> D[Usuário preenche NOME e VALOR_UNI]
    D --> E[btnOkClick → verificaCampos]
    E --> F{Código único por temporada?}
    F -- Não --> G[Aviso: código duplicado na temporada]
    G --> C
    F -- Sim --> H{Nome único por temporada?}
    H -- Não --> I[Aviso: nome duplicado na temporada]
    I --> C
    H -- Sim --> J{VALOR_UNI < 0?}
    J -- Sim --> K["MessageDlg: Preço negativo. Confirma?"]
    K --> L{Usuário confirma?}
    L -- Não --> C
    L -- Sim --> M[INSERT PRODUTOS]
    J -- Não --> M
    M --> N["genNextId('gen_produtos') → ID_RODUTOS"]
    N --> O([Produto criado])
```

## editar — Edição de Produto

```mermaid
flowchart TD
    A([TfrmCadProdutos.editar Aowner AId]) --> B["SELECT * FROM PRODUTOS WHERE ID_RODUTOS=AId"]
    B --> C[Exibe form com dados]
    C --> D[Usuário edita campos]
    D --> E[verificaCampos → ApplyUpdates]
    E --> F([Produto atualizado])
```

## verificaCampos

```mermaid
flowchart TD
    A([verificaCampos]) --> B{CODIGO único na temporada?}
    B -- Não --> C[Result = false: código duplicado]
    B -- Sim --> D{NOME único na temporada?}
    D -- Não --> E[Result = false: nome duplicado]
    D -- Sim --> F{VALOR_UNI < 0?}
    F -- Sim --> G[MessageDlg: confirma preço negativo]
    G --> H{Confirmado?}
    H -- Não --> I[Result = false]
    H -- Sim --> J[Result = true]
    F -- Não --> J
```
