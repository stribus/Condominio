# Flowchart — autenticacao

> Módulo: `ufrmValidaUsuario.pas`

## confirmaUsuario — Fluxo Principal

```mermaid
flowchart TD
    A([confirmaUsuario Aowner]) --> B[Cria TfrmValidaUsuario]
    B --> C[fdqUsuario.Open — carrega usuários habilitados]
    C --> D[ShowModal — aguarda usuário interagir]
    D --> E{ModalResult = mrOk?}
    E -- Sim --> F[Result = fdqUsuarioNOME.AsString]
    E -- Não --> G[Result = '']
    F --> H([Retorna nome do usuário])
    G --> H
```

## btnOkClick — Validação de Login

```mermaid
flowchart TD
    A([btnOkClick]) --> B{edtPassword.Text vazio?}
    B -- Sim --> C[ShowMessage: Informe a Senha]
    C --> D([Exit])
    B -- Não --> E{Usuário selecionado?}
    E -- Não --> F[ShowMessage: Informe o usuario]
    F --> D
    E -- Sim --> G["md5senha = THashMD5.GetHashString(senha)"]
    G --> H{md5senha = PWD do banco?}
    H -- Não --> I[ShowMessage: Senha não confere]
    I --> D
    H -- Sim --> J[ModalResult = mrOk]
```
