# Relatórios

> Unit: `relatorios` | Arquivo: `udtmRelatorios.pas`
> Classe: `TdtmRelatorios` (herda de `TDataModule`)

## Visão Geral

DataModule centralizado que declara e gerencia todos os datasets e objetos de relatório FastReport do sistema. Não exibe relatórios diretamente — serve de repositório compartilhado de `TFDQuery`/`TfrxDBDataset`/`TfrxReport` consumidos pelo formulário principal (`ufrmMain.pas`). Dois comportamentos próprios: conectar todos os datasets à conexão embedded Firebird na construção, e fechar/reconectar todos os datasets quando solicitado (cleanup entre sessões de relatório).

## Responsabilidades

- Na inicialização (`AfterConstruction`), varrer todos os componentes e injetar `dtmcon.conexao` em cada `TFDQuery` e `TFDStoredProc` do DataModule
- Limpar o estado de todos os datasets via `fechaTodosDataSets` (fecha e reconecta sem destruir objetos)
- Hospedar os 12 relatórios ativos + 1 legado/obsoleto com seus respectivos datasets e pontes FastReport (`TfrxDBDataset`)
- Disponibilizar dataset de lookup de produtos (`fdqProdutoslookup`) para relatórios que precisam resolver código→nome

## Regras de Negócio

- Todos os datasets são conectados à mesma conexão Firebird embedded (`dtmcon.conexao`) via iteração em `AfterConstruction` — ConnectionName é explicitamente zerado para evitar conflito com o design-time 🟢 CONFIRMADO (`udtmRelatorios.pas:207-226`)
- `fechaTodosDataSets` fecha cada `TFDQuery` e **reconecta** (não desconecta) à `dtmcon.conexao` — o flowchart Archaeologist indicou `Connection := nil`, mas o código real mantém a conexão 🟢 CONFIRMADO (`udtmRelatorios.pas:228-244`) ← **correção de divergência**
- `frepPagamentos_old` é um relatório obsoleto/legado — mantido no DataModule mas sem uso ativo 🟢 CONFIRMADO (sufixo `_old`; `code-analysis.md`)
- `fdqProdutosVendidos` é compartilhado entre `frepProdutosGrpProd` (agrupado por produto) e `frepProdutosGrpDia` (agrupado por dia) — o mesmo dataset alimenta dois layouts de relatório diferentes 🟢 CONFIRMADO (`udtmRelatorios.pas:17-19`)
- `frepRelPedidos` usa estrutura master-detail com três datasets: `fdqRelPedidos` (cabeçalho), `fdqrelPedidoProdutos` (itens), `fdqRelPedidosPagto` (pagamentos) 🟢 CONFIRMADO (`udtmRelatorios.pas:107-143`)
- Parametrização dos datasets (filtros de temporada, cliente, período) e chamada a `ShowReport` são responsabilidade de `ufrmMain.pas` — fora do escopo deste DataModule 🟡 INFERIDO (ausência de qualquer `ShowReport` ou `Open` com parâmetros em `udtmRelatorios.pas`)

## Catálogo de Relatórios

| # | Relatório (`TfrxReport`) | Dataset principal | Descrição |
|---|--------------------------|-------------------|-----------|
| 1 | `frepPagamentos` | `fdqRelPagamentos` | Pagamentos por tipo e dia |
| 2 | `frepProdutosGrpProd` | `fdqProdutosVendidos` | Produtos vendidos agrupados por produto |
| 3 | `frepProdutosGrpDia` | `fdqProdutosVendidos` | Produtos vendidos agrupados por dia |
| 4 | `frepExtratoCaderno` | `fdqExtratoCliente` | Extrato detalhado de um cliente |
| 5 | `frepExtratoDiarioCaderno` | `fdqExtratoDiario` | Extrato diário acumulado por cliente |
| 6 | `frepPagtoTipo` | `fdqPagamentosTipo` | Pagamentos balcão vs. caderneta por tipo |
| 7 | `frepIOS` | `fdqIOS` | Entradas/Saídas e saldo de caixa acumulado |
| 8 | `frepVendaTipos` | `fdqVendaTipos` | Vendas por canal (balcão vs. caderneta) |
| 9 | `frepRelPedidos` | `fdqRelPedidos` + detail | Detalhe de pedidos com itens e pagamentos |
| 10 | `frepDebitosAcom` | `fdqDebitosAcom` | Débitos acumulados por cliente |
| 11 | `frepSaldo` | `fdqSaldo` | Saldo atual por cliente |
| 12 | `frepRelExcluido` | `fdqRelExluido` | Auditoria de itens excluídos (soft delete) |
| — | `frepPagamentos_old` | `fdqRelPagamentos_old` | **Obsoleto** — mantido por compatibilidade |

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Conectar todos os `TFDQuery`/`TFDStoredProc` à conexão embedded na construção | Must | Após `AfterConstruction`, toda query no DataModule usa `dtmcon.conexao`; `ConnectionName` está vazio |
| RF-02 | Fechar e reconectar todos os datasets via `fechaTodosDataSets` | Must | Após chamada, todos os `TFDQuery` estão fechados e reconectados (não desconectados) |
| RF-03 | Hospedar os 12 relatórios ativos com datasets e pontes FastReport (`TfrxDBDataset`) | Must | Cada par `fdq*` / `fds*` / `frep*` declarado e conectável |
| RF-04 | Hospedar `fdqProdutoslookup` para resolução código→nome de produto em relatórios | Should | Lookup disponível para joins em relatórios de extrato |
| RF-05 | Fornecer estrutura master-detail para `frepRelPedidos` | Must | `fdqRelPedidos`, `fdqrelPedidoProdutos` e `fdqRelPedidosPagto` declarados e configurados como sub-reports no FastReport |
| RF-06 | Disponibilizar exportação PDF (`TfrxPDFExport`) | Should | `frxPDFExport1` declarado e associável a qualquer `TfrxReport` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Inicialização | DataModule deve ser instanciado **após** `udtmCon` (depende de `dtmcon.conexao` já ativa) | `AfterConstruction` usa `dtmcon.conexao` (`:217`) | 🟢 |
| Reutilização | DataModule é global (`dtmRelatorios: TdtmRelatorios`) — criado uma vez e compartilhado | `var dtmRelatorios: TdtmRelatorios;` (`:193`) | 🟢 |
| Limpeza | `fechaTodosDataSets` deve ser chamado antes de recarregar dados entre relatórios para evitar leitura de dados stale | Ausência de auto-refresh; caller é responsável | 🟡 |

> Inferido a partir do código. Validar com equipe de operações.

## Critérios de Aceitação

```gherkin
# RF-01 — Conexão na inicialização
Dado que dtmcon já está conectado ao Firebird embedded
Quando dtmRelatorios é criado
Então todos os TFDQuery e TFDStoredProc do DataModule têm Connection = dtmcon.conexao
E todos têm ConnectionName = ''

# RF-02 — fechaTodosDataSets
Dado que um ou mais TFDQuery estão abertos
Quando fechaTodosDataSets é chamado
Então todos os TFDQuery estão fechados
E todos os TFDQuery mantêm Connection = dtmcon.conexao (não são desconectados)

# RF-03 / RF-05 — frepRelPedidos master-detail
Dado pedidos com itens e pagamentos
Quando ufrmMain exibe frepRelPedidos
Então o relatório exibe cabeçalho de pedido, lista de itens (fdqrelPedidoProdutos) e lista de pagamentos (fdqRelPedidosPagto)
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Conexão automática na inicialização (RF-01) | Must | Sem isso, nenhum relatório abre (dataset sem conexão) |
| fechaTodosDataSets (RF-02) | Must | Chamado entre sessões para evitar dados stale |
| Hospedar os 12 relatórios ativos (RF-03) | Must | Produto principal do módulo |
| Master-detail de pedidos (RF-05) | Must | Relatório mais complexo — sem a estrutura de 3 datasets não renderiza |
| Lookup de produtos (RF-04) | Should | Auxilia resolução de nomes em extratos |
| Exportação PDF (RF-06) | Should | `frxPDFExport1` disponível para uso pelos relatórios |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `udtmRelatorios.pas` | `TdtmRelatorios.AfterConstruction` | 🟢 |
| `udtmRelatorios.pas` | `TdtmRelatorios.fechaTodosDataSets` | 🟢 |
| `udtmRelatorios.pas` | Declaração dos 13 relatórios e datasets | 🟢 |
| `ufrmMain.pas` | Parametrização e chamada a `ShowReport` por relatório | 🔴 *(não lido)* |
| `Database.sql` | Queries SQL de cada `fdq*` (no DFM, não lido) | 🔴 *(não lido)* |
