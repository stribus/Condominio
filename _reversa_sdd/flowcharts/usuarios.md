# Flowchart — usuarios

> Módulo: `ufrmCadUsuario.pas`

## inserir — Cadastro de Usuário

```mermaid
flowchart TD
    A([TfrmCadUsuario.inserir Aowner]) --> B[Abre form em branco]
    B --> C[Usuário informa nome + senha + confirmação + senha admin]
    C --> D[btnOkClick]
    D --> E[verificaCampos]
    E --> F{Nome preenchido?}
    F -- Não --> G[Aviso: informe nome]
    G --> C
    F -- Sim --> H{Senha == confirmação?}
    H -- Não --> I[Aviso: senhas não conferem]
    I --> C
    H -- Sim --> J{Senha admin == 'xcontrole1983'?}
    J -- Não --> K[Aviso: senha admin inválida]
    K --> C
    J -- Sim --> L["genNextId('gen_usuarios') → ID"]
    L --> M["INSERT USUARIOS (ID, NOME, PWD=MD5(senha), HABILITADO=true)"]
    M --> N([Usuário criado])
```

## editar — Stub (não implementado)

```mermaid
flowchart TD
    A([TfrmCadUsuario.editar]) --> B[Return False]
    B --> C([Encerra sem ação])
```
