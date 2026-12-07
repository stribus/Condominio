# Flowchart — temporadas

> Módulos: `UfrmCadTemporada.pas`, `ufrmTemporada.pas`

## inserir — Cadastro de Temporada

```mermaid
flowchart TD
    A([TfrmCadTemporada.inserir Aowner]) --> B[Pré-preenche COD_TEMP = MAX(COD_TEMP)+1]
    B --> C[DESCRICAO = CurrentYear, ATIVO = true]
    C --> D[Exibe form]
    D --> E[Usuário informa descrição e datas]
    E --> F[btnOkClick]
    F --> G[verificaCampos]
    G --> H{Campos válidos?}
    H -- Não --> I[Aviso de campo faltante]
    I --> D
    H -- Sim --> J[StartTransaction]
    J --> K["INSERT TEMPORADAS (COD_TEMP, DESCRICAO, PERIODO_INICIAL, ATIVO)"]
    K --> L[ApplyUpdates]
    L --> M[Commit]
    M --> N([Temporada criada])
```

## editar — Edição de Temporada

```mermaid
flowchart TD
    A([TfrmCadTemporada.editar Aowner AId]) --> B["SELECT * FROM TEMPORADAS WHERE ID=AId"]
    B --> C[Exibe form com dados existentes]
    C --> D[Usuário edita campos]
    D --> E[btnOkClick → verificaCampos]
    E --> F{Válido?}
    F -- Não --> G[Aviso]
    G --> C
    F -- Sim --> H[fdqTemporada.ApplyUpdates]
    H --> I([Temporada atualizada])
```

## Trigger de unicidade — Lógica no banco

```mermaid
flowchart TD
    A([ATIVO alterado para true em TEMPORADAS]) --> B{Banco — trigger BIU_TEMPORADAS}
    B --> C["UPDATE TEMPORADAS SET ATIVO=false WHERE ID != novo_id"]
    C --> D([Apenas a nova temporada permanece ativa])
```

## ufrmTemporada — Listagem (stubs)

```mermaid
flowchart TD
    A([ufrmTemporada aberto]) --> B[Carrega lista de temporadas]
    B --> C{Botão clicado}
    C -- Incluir --> D[stub vazio]
    C -- Editar --> E[stub vazio]
    C -- Excluir --> F[stub vazio]
    C -- Sair --> G([Fecha form])
```
