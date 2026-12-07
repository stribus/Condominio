# Flowchart — entradas_saidas

> Módulo: `ufrmCadEntradasSaidas.pas`

## inserir — Lançamento Financeiro Avulso

```mermaid
flowchart TD
    A([TfrmCadEntradasSaidas.inserir Aowner AIdTemporada]) --> B[Exibe form em branco]
    B --> C[Usuário informa DESCRICAO, VALOR, TIPO 1=entrada -1=saída]
    C --> D[btnOkClick → verificaCampos]
    D --> E{DESCRICAO preenchida?}
    E -- Não --> F[Aviso: informe descrição]
    F --> B
    E -- Sim --> G{VALOR > 0?}
    G -- Não --> H[Aviso: informe valor positivo]
    H --> B
    G -- Sim --> I{TIPO definido?}
    I -- Não --> J[Aviso: selecione tipo]
    J --> B
    I -- Sim --> K["INSERT ENTRADA_SAIDA (DESCRICAO, VALOR, TIPO, DATA_HORA=now, FK_TEMPORADA, EXCLUIDO=false)"]
    K --> L([Lançamento registrado])
```

## editar — Stub (não implementado)

```mermaid
flowchart TD
    A([TfrmCadEntradasSaidas.editar]) --> B[Return False]
    B --> C([Encerra sem ação])
```

## Regras de negócio

| Campo | Regra |
|-------|-------|
| VALOR | Sempre positivo (> 0) |
| TIPO | 1 = entrada de caixa; -1 = saída de caixa |
| EXCLUIDO | Soft delete disponível (campo existe, UI não implementada) |
| FK_TEMPORADA | Sempre vinculado à temporada ativa passada como parâmetro |
