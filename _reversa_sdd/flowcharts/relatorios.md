# Flowchart — relatorios

> Módulo: `udtmRelatorios.pas`

## AfterConstruction — Inicialização do DataModule de Relatórios

```mermaid
flowchart TD
    A([dtmRelatorios.AfterConstruction]) --> B[inherited AfterConstruction]
    B --> C[Para cada FDQuery/FDStoredProc no DataModule]
    C --> D[Component.Connection := dtmcon.conexao]
    D --> E{Mais componentes?}
    E -- Sim --> C
    E -- Não --> F([DataModule pronto — todos datasets conectados ao embedded])
```

## fechaTodosDataSets — Cleanup

```mermaid
flowchart TD
    A([fechaTodosDataSets]) --> B[Para cada FDQuery no DataModule]
    B --> C[fdq.Close]
    C --> D[fdq.Connection := nil]
    D --> E{Mais?}
    E -- Sim --> B
    E -- Não --> F([Todos datasets desconectados])
```

## Geração de Relatório — Padrão FastReport

```mermaid
flowchart TD
    A([Usuário solicita relatório]) --> B[Parametriza FDQuery com filtros da tela]
    B --> C[FDQuery.Open]
    C --> D{Retornou dados?}
    D -- Não --> E[Aviso: sem dados para o período]
    D -- Sim --> F[frxReport.DataSets.DataSet := fdqX]
    F --> G[frxReport.ShowReport — FastReport preview/print]
    G --> H([Relatório exibido ou impresso])
```

## Catálogo de Relatórios

| Nome | Dataset | Descrição |
|------|---------|-----------|
| `frepPagamentos` | fdqPagamentos | Pagamentos por tipo e dia |
| `frepProdutosGrpProd` | fdqProdGrpProd | Produtos vendidos agrupados por produto |
| `frepProdutosGrpDia` | fdqProdGrpDia | Produtos vendidos agrupados por dia |
| `frepExtratoCaderno` | fdqExtratoCaderno | Extrato detalhado de cliente |
| `frepExtratoDiarioCaderno` | fdqExtratoDiarioCaderno | Extrato diário acumulado |
| `frepPagtoTipo` | fdqPagtoTipo | Pagamentos por tipo: balcão vs caderneta |
| `frepIOS` | fdqIOS | Entradas/Saídas e caixa acumulado |
| `frepVendaTipos` | fdqVendaTipos | Vendas por canal |
| `frepRelPedidos` | fdqRelPedidos | Detalhe de pedidos |
| `frepDebitosAcom` | fdqDebitosAcom | Débitos acumulados |
| `frepSaldo` | fdqSaldo | Saldo por cliente |
| `frepRelExcluido` | fdqRelExcluido | Auditoria de itens excluídos |
| `frepPagamentos_old` | — | Legado/obsoleto |
