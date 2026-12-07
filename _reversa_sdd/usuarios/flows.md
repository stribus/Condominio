# Usuários, Fluxos

> Unit: `usuarios` | Arquivo: `ufrmCadUsuario.pas` | Classe: `TfrmCadUsuario`

## Fluxo 1 — Cadastro de Novo Usuário (`inserir`)

Ponto de entrada público para criação de usuário. Abre formulário modal, valida campos e persiste no banco via `fdqEdicao`. Retorna `True` se o usuário foi criado, `False` se cancelou.

```mermaid
flowchart TD
    A([TfrmCadUsuario.inserir Aowner]) --> B[Cria instância do form em branco]
    B --> C[ShowModal — aguarda preenchimento]
    C --> D{ModalResult = mrOk?}
    D -- Não cancelado --> E[verificaCampos → ModalResult := mrOk se válido]
    E --> D
    D -- Sim --> F["dtmcon.genNextId('gen_usuarios', 1) → FId"]
    F --> G["Preenche fdqEdicao:\nNOME = edtNome.Text\nPWD = MD5(edtPassword.Text)\nHABILITADO = true"]
    G --> H[fdqEdicao.Post]
    H --> I["fdqEdicao.ApplyUpdates(-1)"]
    I --> J[Result := True]
    J --> K([Form destruído — usuário criado])
    D -- mrCancel --> L[Result := False]
    L --> K
```

> 🟢 CONFIRMADO — O ID é gerado via generator (`gen_usuarios`) **antes** do `Post`, diferente de outros módulos que usam `getNextCod`. Esse padrão é necessário para pré-alocar o ID antes de chamar `fdqEdicao.Post`.

> 🟢 CONFIRMADO — `ApplyUpdates(-1)` persiste imediatamente no banco sem limite de erros tolerados; qualquer falha propaga como exceção.

> 🟡 INFERIDO — Erros de banco (ex.: violação de constraint de unicidade) propagam via `madExcept` sem tratamento específico no módulo. O usuário vê a tela de exceção do `madExcept`.

---

## Fluxo 2 — Validação de Campos (`verificaCampos`)

Chamado por `btnOkClick` (herdado de `TfrmCadBase`) ao clicar em OK. Verifica as três condições em sequência; qualquer falha exibe aviso e retorna `False`, mantendo o form aberto.

```mermaid
flowchart TD
    A([verificaCampos]) --> B{edtNome.Text vazio?}
    B -- Sim --> C["ShowMessage: informe o nome do usuário"]
    C --> Z[Result := False]
    B -- Não --> D{edtPassword.Text ≠ edtConfirma.Text?}
    D -- Sim --> E["ShowMessage: senhas não conferem"]
    E --> Z
    D -- Não --> F{edtSenhaAdmin.Text ≠ 'xcontrole1983'?}
    F -- Sim --> G["ShowMessage: senha de administrador inválida"]
    G --> Z
    F -- Não --> H[ModalResult := mrOk]
    H --> I[Result := True]
    Z --> J([Form permanece aberto — usuário deve corrigir])
    I --> K([btnOkClick fecha o form])
```

> 🟢 CONFIRMADO — As três validações são executadas em sequência; ao primeiro erro, a função retorna `False` sem verificar as demais.

> 🟢 CONFIRMADO (RNF-Segurança) — A senha de administrador `'xcontrole1983'` está hardcoded como literal string neste método. Qualquer pessoa com acesso ao source ou ao binário descompilado pode recuperar este valor.

> 🟡 INFERIDO — Não há verificação de duplicidade de nome antes do INSERT; dois usuários com o mesmo nome podem ser criados, e o módulo de autenticação usaria o primeiro retornado pela query.

---

## Fluxo 3 — Editar Usuário (`editar` — Stub Não Implementado)

O método existe na interface pública da classe (`class function`) mas retorna `False` imediatamente sem abrir qualquer formulário. Edição de usuários não está implementada no legado.

```mermaid
flowchart TD
    A([TfrmCadUsuario.editar Aowner AId]) --> B[Result := False]
    B --> C([Retorna sem nenhuma ação])
```

> 🟢 CONFIRMADO — O método é um stub deliberado. Não há `ShowModal`, não há `fdqEdicao`, não há validação. A consequência prática é que usuários criados com nome ou senha errados não têm como ser corrigidos pela UI — precisam ser recriados (o registro incorreto permanece no banco indefinidamente).

> 🔴 LACUNA — Não existe interface para desabilitar ou excluir um usuário existente. O campo `HABILITADO` da tabela `USUARIO` só é gravado como `true` na criação; alterá-lo requer acesso direto ao banco de dados.

---

## Relação entre os Fluxos

| Fluxo | Quem chama | Quem é chamado |
|-------|-----------|----------------|
| `inserir` | Form principal / menu de administração 🟡 | `verificaCampos`, `dtmcon.genNextId`, `fdqEdicao` |
| `verificaCampos` | `btnOkClick` (herdado de `TfrmCadBase`) | — |
| `editar` | Chamador externo 🟡 | — (stub) |

> 🟡 INFERIDO — O ponto de chamada de `inserir` e `editar` não foi lido (`ufrmMain.pas` ou equivalente). A tabela acima assume o padrão dos demais módulos do sistema.
