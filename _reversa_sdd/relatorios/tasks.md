# Relatórios, Tarefas de Implementação

> Unit: `relatorios` | Arquivo: `udtmRelatorios.pas`

## Pré-requisitos

- [ ] Unit `conexao` implementada (`dtmcon.conexao` disponível antes da criação de `dtmRelatorios`)
- [ ] FastReport VCL Enterprise 2023.1.3 instalado no ambiente de desenvolvimento
- [ ] Todas as views e queries do banco disponíveis (SALDO_CLIENTE, MESA_PEDIDO e queries de cada relatório)
- [ ] `.dfm` de `udtmRelatorios` lido/validado — as queries SQL e configurações master-detail estão no DFM, não no `.pas`
- [ ] `ufrmMain.pas` lido — é quem parametriza e aciona cada relatório

## Tarefas

- [ ] T-01 — Implementar `AfterConstruction` (injeção de conexão em todos os datasets)
  - Origem no legado: `udtmRelatorios.pas:207-226`
  - Critério de pronto: após `Create`, todo `TFDQuery` e `TFDStoredProc` do DataModule tem `Connection = dtmcon.conexao` e `ConnectionName = ''`; `inherited` chamado
  - Confiança: 🟢

- [ ] T-02 — Implementar `fechaTodosDataSets` (close + reconectar)
  - Origem no legado: `udtmRelatorios.pas:228-244`
  - Critério de pronto: todos os `TFDQuery` fechados e reconectados a `dtmcon.conexao`; nenhum destruído; ConnectionName zerado; **não** desconecta (Connection ≠ nil)
  - Confiança: 🟢

- [ ] T-03 — Declarar e configurar os 12 relatórios ativos com seus datasets e bridges FastReport
  - Origem no legado: `udtmRelatorios.pas:13-191` (declarações); `.dfm` (SQLs e configurações)
  - Critério de pronto: cada par `fdq*`/`fds*`/`frep*` declarado; `TfrxDBDataset` vinculado ao `TFDQuery` correspondente; `TfrxReport` vinculado ao dataset
  - Confiança: 🟢 (estrutura); 🔴 (SQLs dependem do DFM não lido)

- [ ] T-04 — Configurar estrutura master-detail de `frepRelPedidos`
  - Origem no legado: `udtmRelatorios.pas:107-143`; configuração no `.dfm`
  - Critério de pronto: `fdqRelPedidos` como master; `fdqrelPedidoProdutos` e `fdqRelPedidosPagto` como detail (filtrados por `ID_PEDIDO`); pontes FastReport (`fdsRelPedidos`, `fdsPedidoProdutos`, `fdsPedidoPagto`) configuradas como sub-reports
  - Confiança: 🟡 (estrutura inferida; parametrização de detail no DFM não confirmada)

- [ ] T-05 — Configurar `fdqProdutoslookup` e componentes auxiliares (PDF, HTML)
  - Origem no legado: `udtmRelatorios.pas:32-37,26,184`
  - Critério de pronto: lookup de produtos disponível; `frxPDFExport1` associado aos relatórios que precisam de exportação PDF
  - Confiança: 🟡

- [ ] T-06 — Replicar SQLs de cada dataset a partir do `.dfm` (leitura obrigatória)
  - Origem no legado: `.dfm` de `udtmRelatorios` (não lido)
  - Critério de pronto: SQL de cada `fdq*` reproduzido com filtros por `FK_TEMPORADA` e parâmetros de período/cliente; queries validadas contra schema do banco
  - Confiança: 🔴 (dependência bloqueante — DFM não lido)

- [ ] T-07 — Replicar lógica de parametrização e `ShowReport` a partir de `ufrmMain.pas`
  - Origem no legado: `ufrmMain.pas` (não lido)
  - Critério de pronto: cada relatório tem os parâmetros de filtro corretos definidos antes de `Open`; checagem de `IsEmpty` com aviso ao usuário; `ShowReport` chamado
  - Confiança: 🔴 (dependência bloqueante — ufrmMain não lido)

## Tarefas de Teste

- [ ] TT-01 — `AfterConstruction`: após criar `dtmRelatorios`, verificar que todos os `TFDQuery` têm `Connection = dtmcon.conexao`
- [ ] TT-02 — `fechaTodosDataSets`: abrir alguns datasets, chamar o método, verificar todos fechados e reconectados
- [ ] TT-03 — `frepPagamentos`: parametrizar e `ShowReport` — relatório renderiza sem erro
- [ ] TT-04 — `frepRelPedidos`: master-detail renderiza cabeçalho + itens + pagamentos
- [ ] TT-05 — `frepRelExcluido`: lista itens com `USER_DEL` e `DATA_HORA_EXC` preenchidos
- [ ] TT-06 — `frepSaldo`: todos os clientes da temporada aparecem com GASTO/PAGO/SALDO
- [ ] TT-07 — Dataset vazio: quando `fdq*.IsEmpty`, aviso é exibido e `ShowReport` não é chamado
- [ ] TT-08 — Exportação PDF: `frxPDFExport1` exporta um relatório para arquivo sem erro

## Ordem Sugerida

1. T-01 (`AfterConstruction`) — base para qualquer dataset abrir
2. T-02 (`fechaTodosDataSets`) — cleanup necessário para testes repetíveis
3. T-06 (SQLs do DFM) — **desbloqueante**: sem os SQLs, T-03 a T-07 não podem rodar
4. T-03 (declarar relatórios) após T-06
5. T-04 (master-detail) após T-03
6. T-07 (parametrização de ufrmMain) após T-06 — integração com form principal
7. Testes TT-01 a TT-08 ao final

## Lacunas Pendentes (🔴)

- **SQLs dos datasets**: o conteúdo SQL de cada `TFDQuery` está no `.dfm` de `udtmRelatorios` (não lido). Sem isso, T-06 e todos os testes de relatório são bloqueados.
- **`ufrmMain.pas` não lido**: parametrização dos filtros (período, temporada, cliente), verificação de `IsEmpty` e chamada a `ShowReport` para cada relatório. Leitura obrigatória antes de T-07.
- **`fdqRelExluido` typo**: nome do componente usa "Exluido" (sem 'c'). Ao reimplementar, decidir entre preservar o typo (compatibilidade com DFM) ou corrigir (mais claro, mas requer atualização no DFM e no FastReport).
