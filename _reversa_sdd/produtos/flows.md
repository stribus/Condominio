# Produtos, Fluxos

> Unit: `produtos` | Arquivos: `ufrmCadProdutos.pas`, `ufrmPesqProduto.pas`

## Fluxo 1 — Inserir Produto (`TfrmCadProduto.inserir`)

```mermaid
flowchart TD
    A(["inserir(owner, AIdTemporada)"]) --> B["CODIGO := getNextCod('PRODUTOS','codigo','fk_temporada=<id>)"]
    B --> C[fdqEdicao.Insert — buffer novo]
    C --> D[Preenche CODIGO e FK_TEMPORADA]
    D --> E[ShowModal — usuário preenche NOME e VALOR_UNI]
    E --> F{btnOkClick → verificaCampos}
    F -- False --> E
    F -- True → mrOk --> G["ID_RODUTOS := genNextId('gen_produto', 1)"]
    G --> H[fdqEdicao.Post]
    H --> I[fdqEdicao.ApplyUpdates -1]
    I --> J([Produto criado no banco])
    E -- mrCancel --> K[fdqEdicao.Cancel]
    K --> L([Sem alteração])
```

> 🟢 CONFIRMADO — `ID_RODUTOS` é alocado **após** a confirmação do modal e **antes** do `Post` (`:86`). Isso evita buracos no sequence causados por cancelamentos.

> 🟢 CONFIRMADO — `CODIGO` é calculado **antes** do modal via `getNextCod` (`:81`). Em caso de cancelamento, o código calculado é descartado (sem registro no banco).

---

## Fluxo 2 — Editar Produto (`TfrmCadProduto.editar`)

```mermaid
flowchart TD
    A(["editar(owner, AId)"]) --> B["fdqEdicao.Open — filtra por FId=AId"]
    B --> C[fdqEdicao.Edit]
    C --> D[ShowModal — usuário altera NOME ou VALOR_UNI]
    D --> E{btnOkClick → verificaCampos}
    E -- False --> D
    E -- True → mrOk --> F[fdqEdicao.Post]
    F --> G[fdqEdicao.ApplyUpdates -1]
    G --> H([Produto atualizado])
    D -- mrCancel --> I[fdqEdicao.Cancel]
    I --> J([Sem alteração])
```

> 🟢 CONFIRMADO — A edição usa `ApplyUpdates(-1)`, que persiste todas as atualizações pendentes no buffer sem limite de erros. Exceções Firebird (ex.: violação de UK) propagam ao chamador.

---

## Fluxo 3 — Validação (`verificaCampos`)

```mermaid
flowchart TD
    A([verificaCampos]) --> B{"exists: CODIGO duplicado\nna temporada?"}
    B -- Sim --> C[ShowMessage: código já cadastrado]
    C --> D[Result := False]
    B -- Não --> E{"exists: NOME duplicado\nna temporada?"}
    E -- Sim --> F[ShowMessage: produto já cadastrado]
    F --> D
    E -- Não --> G{VALOR_UNI nulo?}
    G -- Sim --> H[VALOR_UNI := 0]
    H --> I([Result = True])
    G -- Não --> J{VALOR_UNI < 0?}
    J -- Não --> I
    J -- Sim --> K["MessageBox: Deseja CORRIGIR o valor?\n(Sim / Não / Cancelar)"]
    K --> L{Resposta}
    L -- IDYES corrigir --> D
    L -- IDCANCEL --> D
    L -- IDNO aceitar --> I
    D --> M([Result = False — form permanece aberto])
```

> 🟢 CONFIRMADO — As verificações de código e nome são independentes; ambas podem resultar em avisos na mesma chamada, mas ambas definem `Result=False` e o controle retorna ao form.

> 🟡 INFERIDO — A ausência de `IDNO` no `case` é comportamento de omissão do Pascal: `IDNO` não altera `Result`, que permanece `True` (inicializado em `:129`). Preço negativo **é aceito** se o usuário responder "Não".

---

## Fluxo 4 — Pesquisa de Produto (`TfrmPesqProduto.pesquisa`)

```mermaid
flowchart TD
    A([pesquisa]) --> B[fdqProdutos.Close / Open]
    B --> C[ShowModal]
    C --> D{Operador digita no grid}
    D --> E["Locate('descricao', localiza, [loCaseInsensitive, loPartialKey])"]
    E --> F{tecla = Enter ou duplo-clique?}
    F -- Não --> D
    F -- Sim → mrOk --> G["Result := fdqProdutosCODIGO.AsString"]
    C --> H{mrCancel}
    H --> I["Result := ''"]
    G --> J[fdqProdutos.Close]
    I --> J
    J --> K([Retorna CODIGO ou ''])
```

> 🟢 CONFIRMADO — A pesquisa retorna o `CODIGO` (campo de negócio sequencial por temporada), não o `ID_RODUTOS` (chave técnica). Os chamadores usam o `CODIGO` para localizar o produto em outros datasets.

> 🔴 LACUNA — `Locate` usa o campo `'descricao'` (`:79`), mas a tabela `PRODUTOS` tem coluna `NOME`. O alias é provavelmente definido no `.dfm` de `ufrmPesqProduto` (não lido). Validar antes da implementação.
