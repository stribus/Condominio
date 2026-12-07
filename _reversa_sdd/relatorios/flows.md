# Relatórios, Fluxos

> Unit: `relatorios` | Arquivo: `udtmRelatorios.pas`
> Nota: a lógica de acionamento de cada relatório está em `ufrmMain.pas` (não lido). Os fluxos abaixo cobrem apenas o comportamento implementado em `udtmRelatorios.pas`.

## Fluxo 1 — Inicialização (`AfterConstruction`)

Executado automaticamente ao criar `dtmRelatorios`. Garante que todos os datasets e stored procedures usem a conexão embedded ativa.

```mermaid
flowchart TD
    A([TdtmRelatorios criado]) --> B[inherited AfterConstruction]
    B --> C["Para I := 0 to ComponentCount - 1"]
    C --> D{Components[I] é TFDQuery?}
    D -- Sim --> E["Connection := dtmcon.conexao\nConnectionName := ''"]
    E --> F{Mais componentes?}
    D -- Não --> G{Components[I] é TFDStoredProc?}
    G -- Sim --> H["Connection := dtmcon.conexao\nConnectionName := ''"]
    H --> F
    G -- Não --> F
    F -- Sim --> C
    F -- Não --> I([DataModule pronto — todos datasets conectados])
```

> 🟢 CONFIRMADO — Necessário porque DFMs VCL armazenam `ConnectionName` como string; em modo embedded, a `TFDConnection` de `udtmCon` é criada em runtime sem nome registrado, então todos os datasets herdariam uma conexão inválida se não fosse esta inicialização.

---

## Fluxo 2 — Cleanup (`fechaTodosDataSets`)

Fecha todos os cursores abertos e reconecta os datasets. Chamado pelo form principal antes de recarregar dados entre relatórios ou ao trocar de temporada.

```mermaid
flowchart TD
    A([fechaTodosDataSets]) --> B["Para I := 0 to ComponentCount - 1"]
    B --> C{Components[I] é TFDQuery?}
    C -- Sim --> D[TFDQuery.Close]
    D --> E["Connection := dtmcon.conexao"]
    E --> F["ConnectionName := ''"]
    F --> G{Mais componentes?}
    C -- Não --> G
    G -- Sim --> B
    G -- Não --> H([Todos datasets fechados e prontos para reabertura])
```

> 🟢 CONFIRMADO — O método **não desconecta** os datasets (`Connection` permanece apontando para `dtmcon.conexao`). O flowchart extraído pelo Archaeologist indicava `Connection := nil`, mas o código real faz o oposto — reconecta. Esta spec prevalece sobre o flowchart anterior.

---

## Fluxo 3 — Geração de Relatório (padrão geral — responsabilidade de `ufrmMain.pas`)

Este fluxo não é implementado em `udtmRelatorios.pas`, mas é documentado aqui como referência para quem reimplementar a integração.

```mermaid
flowchart TD
    A([Usuário solicita relatório]) --> B[ufrmMain parametriza fdq* com filtros]
    B --> C["fdq*.Close → fdq*.Open"]
    C --> D{fdq*.IsEmpty?}
    D -- Sim --> E[Aviso: sem dados para o período]
    D -- Não --> F["frep*.ShowReport — FastReport exibe preview/print"]
    F --> G([Relatório exibido])
```

> 🟡 INFERIDO — Padrão derivado do flowchart Archaeologist e da estrutura dos componentes. O comportamento exato (quais parâmetros, como verificar `IsEmpty`, tratamento de erro) depende da leitura de `ufrmMain.pas`.

---

## Catálogo de Pares Dataset → Relatório

| Dataset | Campos-chave | Relatório | Canal |
|---------|-------------|-----------|-------|
| `fdqRelPagamentos` | DATA, tipos de pagamento | `frepPagamentos` | Caixa |
| `fdqProdutosVendidos` | DIA, NOME, QUANT_TOTAL, VALOR_TOT | `frepProdutosGrpProd` + `frepProdutosGrpDia` | Estoque/vendas |
| `fdqExtratoCliente` + `fdqRelClientes` | VALOR_TOTAL, SALDO, SIGNATARIO | `frepExtratoCaderno` | Caderneta |
| `fdqExtratoDiario` | ANTERIOR, VENDAS, PAGAMENTOS, ARECEBER | `frepExtratoDiarioCaderno` | Caderneta |
| `fdqPagamentosTipo` | 8 colunas tipo×canal | `frepPagtoTipo` | Caixa/Caderneta |
| `fdqIOS` | ENTRADA, SAIDA, SALDO_CAIXA, ACOM | `frepIOS` | Financeiro |
| `fdqVendaTipos` | VENDAS, BALCAO, CONTA | `frepVendaTipos` | Financeiro |
| `fdqRelPedidos` + details | + `fdqrelPedidoProdutos` + `fdqRelPedidosPagto` | `frepRelPedidos` | Operacional |
| `fdqDebitosAcom` | ANTERIOR, VENDAS, PAGAMENTOS, ARECEBER | `frepDebitosAcom` | Financeiro |
| `fdqSaldo` | GASTO, PAGO, SALDO por cliente | `frepSaldo` | Caderneta |
| `fdqRelExluido` | USER_DEL, DATA_HORA_EXC, VALOR_TOTAL | `frepRelExcluido` | Auditoria |
| `fdqRelPagamentos_old` | — | `frepPagamentos_old` | **Obsoleto** |
