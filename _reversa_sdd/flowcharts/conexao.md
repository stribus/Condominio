# Flowchart — conexao

> Módulo: `udtmCon.pas` + `UConexao.pas`

## DataModuleCreate — Inicialização da Conexão

```mermaid
flowchart TD
    A([DataModuleCreate]) --> B[Calcula lBasePath = pasta do exe]
    B --> C[Calcula lRootPath = exe/../..]
    C --> D{fbclient.dll E DADOS.FDB\nexistem em lRootPath?}
    D -- Sim → modo dev --> E[Usa arquivos da raiz do projeto]
    D -- Não → modo produção --> F[Usa arquivos da pasta do exe]
    E --> G[fdpdl1.Embedded = True]
    F --> G
    G --> H[fdpdl1.VendorLib = caminho do fbclient.dll]
    H --> I[conexao.Params: DriverID=FB, Database, SYSDBA, masterkey, WIN1252, Protocol=Local]
    I --> J[conexao.Connected = True]
    J --> K{Sucesso?}
    K -- Sim --> L([Conexão estabelecida])
    K -- Não --> M[raise Exception com DLL path + msg]
```

## getNextCod — Próximo Código de Negócio

```mermaid
flowchart TD
    A([getNextCod Atabela, Acampo, AWhere]) --> B["SQL: SELECT COALESCE(MAX(campo),0) FROM tabela [WHERE ...]"]
    B --> C[conexao.ExecSQLScalar]
    C --> D[Result = valor + 1]
    D --> E([Retorna próximo código])
```

## genNextId — Próximo ID via Generator

```mermaid
flowchart TD
    A([genNextId AGenerator, Aincremento]) --> B["SQL: select gen_id(generator, n) from rdb$database"]
    B --> C[conexao.ExecSQLScalar]
    C --> D([Retorna ID gerado])
```

## existsCod — Verifica Unicidade de Código

```mermaid
flowchart TD
    A([existsCod]) --> B["SELECT FIRST 1 1 FROM tabela WHERE codigo = val AND id <> valId"]
    B --> C{Resultado vazio?}
    C -- Não → duplicado --> D([Result = True])
    C -- Sim → único --> E([Result = False])
```
