# Flowchart — clientes

> Módulos: `ufrmCadClientes.pas`, `ufrmCadDependentes.pas`

## inserir — Cadastro de Cliente

```mermaid
flowchart TD
    A([TfrmCadClientes.inserir Aowner AIdTemporada]) --> B["genNextId('gen_cliente') → ID pré-alocado"]
    B --> C[CODIGO = MAX(CODIGO)+1, ATIVO=true, PERMITIR_SALDO_NEGATIVO=true]
    C --> D[Exibe form em branco]
    D --> E[Usuário preenche nome, endereço, contato, obs]
    E --> F[btnOkClick → verificaCampos]
    F --> G{Nome preenchido?}
    G -- Não --> H[Aviso: informe nome]
    H --> D
    G -- Sim --> I{Nome único na tabela?}
    I -- Não --> J[Aviso: nome já cadastrado]
    J --> D
    I -- Sim --> K[INSERT CLIENTE com ID pré-alocado]
    K --> L([Cliente criado])
```

## editar — Edição de Cliente com Dependentes

```mermaid
flowchart TD
    A([TfrmCadClientes.editar Aowner AId]) --> B[Carrega cliente + dependentes por FK_CLIENTE]
    B --> C[Exibe form com dados e grid de dependentes]
    C --> D{Ação}
    D -- Editar cliente --> E[Modifica campos do cliente]
    E --> C
    D -- Adicionar dependente --> F[TfrmCadDependentes.inserir]
    F --> G[INSERT DEPENDENTES com PERMITIR_RETIRAR=true default]
    G --> H[Refresh grid dependentes]
    H --> C
    D -- Confirmar --> I[fdqCliente.ApplyUpdates]
    I --> J[fdqDependentes.ApplyUpdates]
    J --> K([Cliente + dependentes atualizados])
    D -- Cancelar --> L([Sem persistência])
```

## verificaCampos

```mermaid
flowchart TD
    A([verificaCampos]) --> B{Nome preenchido?}
    B -- Não --> C[Result = false: informe nome]
    B -- Sim --> D["SELECT COUNT(*) FROM CLIENTE WHERE NOME=edtNome AND ID!=ID_atual"]
    D --> E{Count > 0?}
    E -- Sim --> F[Result = false: nome duplicado]
    E -- Não --> G[Result = true]
```
