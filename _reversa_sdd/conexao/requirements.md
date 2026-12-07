# Conexão

> Unit: `conexao` | Granularidade: feature | doc_level: completo
> Arquivos do legado: `udtmCon.pas`, `UConexao.pas`

## Visão Geral

Módulo responsável pela inicialização e gerenciamento da conexão com o banco de dados Firebird 3.0 Embedded. Atua como singleton global (`dtmcon`) e expõe utilitários de geração de IDs e códigos de negócio usados por todos os demais módulos.

## Responsabilidades

- Detectar automaticamente o ambiente de execução (desenvolvimento vs. produção) e localizar os arquivos do banco de dados e DLLs do Firebird
- Inicializar a conexão FireDAC com o banco Firebird Embedded (`DADOS.FDB`)
- Fornecer geração de próximo código sequencial de negócio (`getNextCod`)
- Fornecer geração de IDs via generators do Firebird (`genNextId`)
- Fornecer verificação de unicidade de código (`existsCod`)

## Regras de Negócio

- A conexão é **sempre** inicializada em modo Embedded (`fdpdl1.Embedded = True`) — não há suporte a conexão remota 🟢
- Se `fbclient.dll` **e** `DADOS.FDB` existirem dois níveis acima do executável (modo dev), os arquivos daquela pasta são usados; caso contrário, usa a pasta do executável (modo produção) 🟢
- Credenciais fixas: `SYSDBA` / `masterkey`, `CharacterSet=WIN1252`, `Protocol=Local` 🟢
- `getNextCod` retorna `MAX(campo) + 1`; em tabela vazia retorna `1` (via `COALESCE(..., 0) + 1`) 🟢
- `genNextId` executa `gen_id(generator, n)` no Firebird — geração atômica no lado do banco 🟢
- `existsCod` retorna `true` se já existe outro registro com o mesmo código (exclui o próprio ID da verificação) 🟢
- A classe `TConexao` (`UConexao.pas`) existe no código-fonte mas está completamente ignorada — toda lógica de conexão está em `Tdtmcon` 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Detectar ambiente dev/prod e localizar `DADOS.FDB` e `fbclient.dll` automaticamente | Must | Aplicação inicia sem erro tanto a partir de `Win32\Debug\` quanto da pasta de instalação |
| RF-02 | Estabelecer conexão Firebird Embedded ao criar o DataModule | Must | `dtmcon.conexao.Connected = True` após `DataModuleCreate` |
| RF-03 | Lançar exceção descritiva (com caminho das DLLs) se a conexão falhar | Must | Mensagem de erro inclui o caminho do `fbclient.dll` tentado |
| RF-04 | Retornar próximo código de negócio via `getNextCod(tabela, campo, where)` | Must | Retorna `MAX(campo)+1`; retorna `1` quando tabela está vazia |
| RF-05 | Gerar próximo ID via `genNextId(generator, incremento)` | Must | Retorna valor único garantido pelo generator do Firebird |
| RF-06 | Verificar se código já existe em outra linha via `existsCod` | Must | Retorna `true` se duplicado (excluindo o próprio ID), `false` se único |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Credenciais de banco (`SYSDBA/masterkey`) hardcoded — sem mecanismo de rotação | `udtmCon.pas:113-114` | 🟢 |
| Disponibilidade | Falha de conexão levanta exceção imediatamente — sem retry automático | `udtmCon.pas` (bloco try/except em `DataModuleCreate`) | 🟢 |
| Compatibilidade | Requer `fbclient.dll`, `engine12.dll`, `fbintl.dll`, `zlib1.dll` na pasta do executável | `surface.json → infrastructure.runtime_dlls` | 🟢 |
| Concorrência | `getNextCod` (MAX+1) não usa lock exclusivo — race condition teórica, aceita para single-user embedded | `udtmCon.pas` (query sem transação exclusiva) | 🟡 |

## Critérios de Aceitação

```gherkin
Dado que a aplicação é iniciada a partir da pasta de desenvolvimento (Win32\Debug\)
  E fbclient.dll e DADOS.FDB existem em ../../
Quando o DataModule é criado
Então a conexão FireDAC está ativa (Connected = True)
  E os arquivos utilizados são os da raiz do projeto

Dado que a aplicação é iniciada a partir da pasta de instalação
  E fbclient.dll e DADOS.FDB existem na mesma pasta do executável
Quando o DataModule é criado
Então a conexão FireDAC está ativa usando os arquivos da pasta do executável

Dado que fbclient.dll não está presente no caminho esperado
Quando o DataModule tenta inicializar
Então uma exceção é lançada com mensagem descritiva contendo o caminho tentado

Dado que a tabela CLIENTE tem registros com CODIGO máximo = 10
Quando getNextCod('CLIENTE', 'CODIGO', '') é chamado
Então o retorno é 11

Dado que a tabela CLIENTE está vazia
Quando getNextCod('CLIENTE', 'CODIGO', '') é chamado
Então o retorno é 1

Dado que já existe um PRODUTO com CODIGO='001' na temporada 1 (id != 5)
Quando existsCod(5, '001', 'PRODUTOS', 'ID_RODUTOS', 'CODIGO') é chamado
Então o retorno é True (código duplicado)
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Inicialização da conexão Firebird Embedded | Must | Pré-requisito de todo o sistema — nenhum módulo funciona sem isso |
| Detecção automática dev/prod | Must | Necessário para o ciclo de desenvolvimento funcionar sem reconfiguração |
| `genNextId` | Must | Chamado em módulos críticos: pedidos, clientes, produtos |
| `getNextCod` | Must | Usado para geração de códigos de negócio visíveis ao usuário |
| `existsCod` | Must | Usado para validação de unicidade em formulários de cadastro |
| Mensagem de erro descritiva ao falhar | Should | Facilita diagnóstico em campo, mas não é bloqueante para o fluxo |
| Remoção da classe `TConexao` (código morto) | Won't | Legacy não utilizado; remoção é refactoring, não requisito funcional |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `udtmCon.pas` | `Tdtmcon.DataModuleCreate` | 🟢 |
| `udtmCon.pas` | `Tdtmcon.getNextCod` | 🟢 |
| `udtmCon.pas` | `Tdtmcon.genNextId` | 🟢 |
| `udtmCon.pas` | `Tdtmcon.existsCod` | 🟢 |
| `UConexao.pas` | `TConexao` (classe não utilizada) | 🟢 |
