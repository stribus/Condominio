# Entradas e Saídas, Fluxos

> Unit: `entradas_saidas` | Arquivo: `ufrmCadEntradasSaidas.pas`

## Fluxo 1 — Inserir Lançamento Financeiro (`inserir`)

```mermaid
flowchart TD
    A(["inserir(owner, AIdTemporada)"]) --> B["Cria TfrmEntradasSaidas\n(variável global frmEntradasSaidas)"]
    B --> C[fdqEdicao.Open → Insert]
    C --> D[FK_TEMPORADA := AIdTemporada]
    D --> E[ShowModal — usuário preenche TIPO, VALOR, DESCRICAO]
    E --> F{btnOkClick → verificaCampos}
    F -- False --> E
    F -- True → mrOk --> G[fdqEdicao.Post]
    G --> H["fdqEdicao.ApplyUpdates()"]
    H --> I([Lançamento inserido em ENTRADA_SAIDA])
    E -- mrCancel --> J[buffer descartado pelo destrutor]
    J --> K([Sem alteração])
    I --> L[finally: tryFreeAndNil frmEntradasSaidas]
    K --> L
```

> 🟢 CONFIRMADO — Sem transação explícita (`StartTransaction`/`Commit`): `ApplyUpdates()` delega ao mecanismo de auto-commit do FireDAC. Difere dos módulos `caderneta`, `pedidos` e `mesas` que usam transação explícita.

> 🟢 CONFIRMADO — Sem chamada a `fdqEdicao.Cancel` no ramo `mrCancel`; o buffer é descartado pelo destrutor do form. Comportamento funcional, mas inconsistente com os demais módulos.

> 🔴 LACUNA — O campo `ID` (PK não-IDENTITY) não é atribuído no código. O mecanismo de geração deve estar em um trigger `BEFORE INSERT` no banco. Confirmar em `Database.sql`.

---

## Fluxo 2 — Validação de Campos (`verificaCampos`)

> Ordem real no código: **TIPO → VALOR → DESCRICAO** (a cada falha, `exit` interrompe imediatamente sem acumular erros).

```mermaid
flowchart TD
    A([verificaCampos]) --> B{TIPO = 1 ou -1?}
    B -- Não --> C["ShowMessage: 'Informe se é uma entrada ou saída.'"]
    C --> D([Result = False — exit])
    B -- Sim --> E{VALOR > 0?}
    E -- Não --> F["ShowMessage: 'Informe o valor da movimentação.'"]
    F --> D
    E -- Sim --> G{"Trim(DESCRICAO) = '' ?"}
    G -- Sim --> H["ShowMessage: 'Informe a descrição.'"]
    H --> D
    G -- Não --> I([Result = True])
```

> 🟢 CONFIRMADO — A ordem de validação no código (`TIPO → VALOR → DESCRICAO`) difere do flowchart extraído pelo Archaeologist, que mostrava `DESCRICAO → VALOR → TIPO`. A ordem desta spec reflete o código real (`ufrmCadEntradasSaidas.pas:83-100`).

> 🟢 CONFIRMADO — Apenas um aviso é exibido por chamada (uso de `exit` após cada falha). O operador pode ser informado de uma validação por vez.

---

## Fluxo 3 — Editar (Stub)

```mermaid
flowchart TD
    A(["editar(owner, AId)"]) --> B([Result := False])
```

> 🟢 CONFIRMADO — Edição intencionalmente não implementada. A tela de listagem de entradas/saídas (se existente) não pode editar registros; apenas inserção e consulta estão no escopo atual.
