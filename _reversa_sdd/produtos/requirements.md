# Produtos

> Unit: `produtos` | Arquivos: `ufrmCadProdutos.pas`, `ufrmPesqProduto.pas`
> Classes: `TfrmCadProduto` (herda de `TfrmCadBase`) · `TfrmPesqProduto`

## Visão Geral

Gerencia o catálogo de produtos do clube por temporada. `TfrmCadProduto` cobre o ciclo de vida de criação e edição de produtos (código, nome, preço), com unicidade garantida por código e por nome dentro da temporada. `TfrmPesqProduto` é um seletor modal reutilizado por pedidos e caderneta para localizar um produto por digitação incremental.

## Responsabilidades

- Inserir produto com código sequencial (`MAX(CODIGO)+1`) por temporada e ID via generator Firebird
- Editar produto existente pelo `ID_RODUTOS`
- Validar unicidade de código **e** nome dentro da temporada antes de persistir
- Alertar o usuário sobre preço unitário negativo, permitindo corrigir ou aceitar
- Exibir lista de produtos para busca incremental por nome (case-insensitive, match parcial)
- Retornar o `CODIGO` do produto selecionado ao chamador

## Regras de Negócio

- Produto é sempre escopado por temporada (`FK_TEMPORADA`) — códigos e nomes são únicos **dentro da temporada** 🟢 CONFIRMADO (`data-dictionary.md` — UK_NOME_TEMPORADA, UK_PRODUTO_TEMPORADA)
- Código é gerado como `MAX(CODIGO)+1` filtrado por `FK_TEMPORADA` via `dtmcon.getNextCod` — nunca reutilizado 🟢 CONFIRMADO (`ufrmCadProdutos.pas:81-82`)
- `ID_RODUTOS` é alocado **após** confirmação do modal e **antes** do `Post`, via `genNextId('gen_produto', 1)` 🟢 CONFIRMADO (`ufrmCadProdutos.pas:86`) — nota: typo histórico no nome da coluna (`ID_RODUTOS` em vez de `ID_PRODUTOS`)
- Código e nome são verificados de forma independente; ambos devem ser únicos na temporada 🟢 CONFIRMADO (`ufrmCadProdutos.pas:99-165`)
- `VALOR_UNI` nulo é normalizado para zero antes da validação 🟢 CONFIRMADO (`ufrmCadProdutos.pas:148-149`)
- Preço negativo gera alerta do tipo Yes/No/Cancel; "Sim" (corrigir) e "Cancelar" ambos retornam `Result=False` — persistência não ocorre 🟢 CONFIRMADO (`ufrmCadProdutos.pas:151-163`)
- "Não" (manter negativo) não está explicitamente tratado: ausência de `IDNO` no `case` significa `Result` permanece `True` → preço negativo **é aceito** se o usuário responder "Não" 🟡 INFERIDO (comportamento por omissão do `case`)
- Pesquisa de produto (`TfrmPesqProduto`) retorna o `CODIGO` do produto selecionado (não o `ID_RODUTOS`) 🟢 CONFIRMADO (`ufrmPesqProduto.pas:113`)
- `fdqProdutos` na pesquisa usa campo `descricao` para `Locate` — divergência com o nome do campo na tabela (`NOME`) 🔴 LACUNA (pode ser alias em query ou coluna calculada no DFM não lido)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Inserir produto em uma temporada com código sequencial automático | Must | `inserir(owner, idTemporada)` abre form com código pré-calculado; ao confirmar, produto salvo em `PRODUTOS` com `ID_RODUTOS`, `CODIGO`, `FK_TEMPORADA`, `NOME`, `VALOR_UNI` |
| RF-02 | Editar produto existente pelo ID | Must | `editar(owner, id)` abre form com dados atuais; ao confirmar, `ApplyUpdates(-1)` persiste; ao cancelar, `Cancel` desfaz alterações |
| RF-03 | Validar unicidade de código por temporada | Must | Código duplicado na mesma temporada → aviso e bloqueio de persistência |
| RF-04 | Validar unicidade de nome por temporada | Must | Nome duplicado na mesma temporada → aviso e bloqueio de persistência |
| RF-05 | Alertar sobre preço unitário negativo e permitir corrigir ou aceitar | Should | VALOR_UNI < 0 → diálogo Sim/Não/Cancelar; "Sim" ou "Cancelar" → form permanece aberto; "Não" → persistência prossegue com valor negativo |
| RF-06 | Normalizar VALOR_UNI nulo para zero | Should | Campo vazio ao salvar → `VALOR_UNI = 0` |
| RF-07 | Exibir lista de produtos para pesquisa por nome (incremental) | Must | `pesquisa` abre modal com lista; digitação filtra por `Locate` case-insensitive/parcial; duplo-clique ou Enter confirma seleção |
| RF-08 | Retornar o CODIGO do produto selecionado na pesquisa | Must | `pesquisa` retorna `fdqProdutosCODIGO.AsString` ao confirmar; retorna `''` ao cancelar |
| RF-09 | Ordenar lista de pesquisa por coluna clicada | Could | Clique no cabeçalho do grid aciona `sortColumn` e reordena a lista |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Integridade | Unicidade de código e nome garantida por constraint de banco (UK) e validação em Delphi antes do `Post` | `data-dictionary.md` (UK_NOME_TEMPORADA, UK_PRODUTO_TEMPORADA); `ufrmCadProdutos.pas:99-165` | 🟢 |
| Segurança | SQL de verificação de unicidade montado por interpolação (`AppendFormat`) — superfície de injeção baixa em desktop embedded mono-usuário, mas sem parametrização | `ufrmCadProdutos.pas:101-124` | 🟡 |
| Usabilidade | Busca incremental via `Locate` mantém buffer local de teclas (`localiza`) e aceita Backspace para apagar | `ufrmPesqProduto.pas:71-79` | 🟢 |

> Inferido a partir do código. Validar com equipe de operações.

## Critérios de Aceitação

```gherkin
# RF-01 / RF-03 / RF-04 — Inserção com validações
Dado uma temporada ativa
Quando o operador abre inserir e informa nome e preço únicos nessa temporada
Então o produto é criado com CODIGO = MAX(CODIGO)+1 e ID_RODUTOS via gen_produto

Dado uma temporada ativa com produto "Cerveja" já cadastrado
Quando o operador tenta inserir outro produto com nome "Cerveja" na mesma temporada
Então o sistema exibe aviso de nome duplicado e não persiste

Dado uma temporada ativa com produto de código 5 já cadastrado
Quando o inserir gera automaticamente código 5 (cenário de race condition) e o usuário confirma
Então o sistema exibe aviso de código duplicado e não persiste

# RF-05 — Preço negativo
Dado que o operador informa VALOR_UNI = -10,00
Quando clica em OK
Então o sistema exibe diálogo "Deseja CORRIGIR o valor?"
E ao responder "Sim" ou "Cancelar", o form permanece aberto
E ao responder "Não", o produto é salvo com VALOR_UNI = -10,00

# RF-07 / RF-08 — Pesquisa
Dado a lista de produtos carregada
Quando o operador digita "cer" no grid
Então a seleção salta para o primeiro produto cujo nome começa com "cer" (case-insensitive)
E ao pressionar Enter ou dar duplo-clique, pesquisa retorna o CODIGO do produto
E ao cancelar, pesquisa retorna ''
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Inserir produto (RF-01) | Must | Catálogo vazio impede pedidos e caderneta |
| Editar produto (RF-02) | Must | Correção de preço/nome é operação frequente por temporada |
| Unicidade código e nome (RF-03, RF-04) | Must | Constraints do banco — violação causaria erro de banco não tratado |
| Pesquisa e retorno de código (RF-07, RF-08) | Must | `TfrmPesqProduto` é o seletor padrão em pedidos e caderneta |
| Alerta de preço negativo (RF-05) | Should | Proteção de dados; preço negativo pode ser intencional (desconto) |
| Normalizar nulo para zero (RF-06) | Should | Evita violação de NOT NULL em VALOR_UNI |
| Ordenar por coluna (RF-09) | Could | Conveniência de UI, sem impacto na persistência |

> Prioridade inferida por frequência de chamada e posição na cadeia de dependências.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `ufrmCadProdutos.pas` | `TfrmCadProduto.inserir` (class function) | 🟢 |
| `ufrmCadProdutos.pas` | `TfrmCadProduto.editar` (class function) | 🟢 |
| `ufrmCadProdutos.pas` | `TfrmCadProduto.verificaCampos` | 🟢 |
| `ufrmPesqProduto.pas` | `TfrmPesqProduto.pesquisa` | 🟢 |
| `ufrmPesqProduto.pas` | `TfrmPesqProduto.dbgrdProdutoKeyPress` (busca incremental) | 🟢 |
| `ufrmPesqProduto.pas` | `TfrmPesqProduto.dbgrdProdutoTitleClick` (ordenação) | 🟢 |
| `Database.sql` | Generator `gen_produto` | 🟡 *(referenciado em código; nome exato não confirmado em DDL)* |
