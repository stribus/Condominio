# Relatórios, Design Técnico

> Unit: `relatorios` | Arquivo: `udtmRelatorios.pas`
> Classe: `TdtmRelatorios` (herda de `TDataModule`)

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TdtmRelatorios.AfterConstruction` | `()` override | — | Injeta `dtmcon.conexao` em todos os `TFDQuery`/`TFDStoredProc` do DataModule |
| `TdtmRelatorios.fechaTodosDataSets` | `()` | — | Fecha e reconecta todos os `TFDQuery`; não destrói objetos |

### Inventário de componentes declarados

#### Relatórios ativos (12) + 1 obsoleto

| Relatório | Dataset principal | Bridge FastReport | Observação |
|-----------|-------------------|-------------------|------------|
| `frepPagamentos` | `fdqRelPagamentos` | `fdsRelPagamentos` | Pagamentos por tipo/dia |
| `frepProdutosGrpProd` | `fdqProdutosVendidos` | `fdsProdutosVendidos` | Dataset compartilhado com GrpDia |
| `frepProdutosGrpDia` | `fdqProdutosVendidos` | `fdsProdutosVendidos` | Mesmo dataset, layout diferente |
| `frepExtratoCaderno` | `fdqExtratoCliente` | `fdsExtratoCliente` | + `fdqRelClientes`/`fdsRelClientes` |
| `frepExtratoDiarioCaderno` | `fdqExtratoDiario` | `fdsExtratoDiario` | Extrato diário por cliente |
| `frepPagtoTipo` | `fdqPagamentosTipo` | `fdsPagamentosTipo` | 8 colunas de tipo×canal |
| `frepIOS` | `fdqIOS` | `fdsIOS` | Caixa acumulado |
| `frepVendaTipos` | `fdqVendaTipos` | `fdsVendaTipos` | Balcão vs. caderneta |
| `frepRelPedidos` | `fdqRelPedidos` | `fdsRelPedidos` | Master com dois sub-datasets |
| `frepDebitosAcom` | `fdqDebitosAcom` | `fdsDebitosAcom` | Débitos acumulados |
| `frepSaldo` | `fdqSaldo` | `fdsSaldo` | Saldo por cliente |
| `frepRelExcluido` | `fdqRelExluido` | `fdsRelExcluidos` | Auditoria de exclusões (typo: "Exluido") |
| `frepPagamentos_old` | `fdqRelPagamentos_old` | `fdsRelPagamentos_old` | **Obsoleto** |

#### Campos conhecidos dos datasets principais

| Dataset | Campos declarados |
|---------|------------------|
| `fdqProdutosVendidos` | DIA, ID_RODUTOS, CODIGO, NOME, QUANT_TOTAL, VALOR_TOT |
| `fdqPagamentosTipo` | DATA, CHEQUE/DINHEIRO/CREDITO/DEBITO × BALCAO/CADERNO (8 colunas) |
| `fdqExtratoCliente` | ID_CADERNETA, DTHR_LANCAMENTO, FK_TEMPORADA, ID_CLIENTE, FK_DEPENDENTE, ID_MOV_PRODUTO, FKS, QUANTIDADE, PAGAMENTO, VALOR_TOTAL, EXCLUIDO, SIGNATARIO, SALDO, Produto |
| `fdqRelClientes` | NOME, ENDERECO, CONTATO, FK_TEMPORADA, ID_CLIENTE, PERMITIR_SALDO_NEGATIVO, VALOR_GASTO, VALOR_PAGO, SALDO |
| `fdqExtratoDiario` | ID_CLIENTE, NOME, ENDERECO, CONTATO, DATA_LANCAMENTO, ANTERIOR, VENDAS, PAGAMENTOS, ARECEBER, VENDAS_ACOM, CODIGO |
| `fdqIOS` | DATA, ENTRADA, SAIDA, PAGAMENTOS, SALDO_CAIXA, ACOM |
| `fdqVendaTipos` | DIA_MOV, VENDAS, BALCAO, CONTA |
| `fdqRelPedidos` | ID_MESA, CODIGO, DESCRICAO, ATIVA, ID_PEDIDO, FK_TEMPORADA, DTHR_ABERTURA, DTHR_FEXAMENTO, FK_DEPENDENTE, PAGO, NOME_DEPENDENTE, ANOTAR, NOME, COD_CLIENTE, ID_CLIENTE, TP_PAGAMENTO |
| `fdqrelPedidoProdutos` | ID_PEDIDO, CODIGO, NOME, QUANTIDADE, PAGAMENTO, VALOR_TOTAL |
| `fdqRelPedidosPagto` | DATA_HORA, ID_PEDIDO, DESCRICAO, PAGAMENTO, VALOR_TOTAL, ATIVO |
| `fdqDebitosAcom` | DIA_MOV, ANTERIOR, VENDAS, PAGAMENTOS, ARECEBER, VENDAS_ACOM |
| `fdqSaldo` | ID_CLIENTE, CODIGO, NOME, ENDERECO, CONTATO, GASTO, PAGO, SALDO |
| `fdqRelExluido` | CODIGO, NOME, DESCRICAO, TIPO, DATA_HORA, DATA_HORA_EXC, QUANTIDADE, VALOR_TOTAL, USER_DEL |

#### Componentes auxiliares

| Componente | Tipo | Uso |
|-----------|------|-----|
| `fdqProdutoslookup` | `TFDQuery` | Lookup código→nome de produto para relatórios |
| `frxPDFExport1` | `TfrxPDFExport` | Exportação PDF disponível para qualquer relatório |
| `frxHTMLObject1` | `TfrxHTMLObject` | Suporte a conteúdo HTML em relatórios |

## Fluxo Principal — `AfterConstruction` (`:207-226`)

1. Chama `inherited AfterConstruction`
2. Itera `for I := 0 to ComponentCount - 1`
3. Para cada `TFDQuery`: `Connection := dtmcon.conexao; ConnectionName := ''`
4. Para cada `TFDStoredProc`: idem
5. DataModule pronto — todos os datasets apontam para a conexão embedded ativa

> Necessário porque DFMs VCL persistem `ConnectionName` como string; em modo embedded, a conexão criada dinamicamente em `udtmCon` não tem nome registrado no gerenciador de conexões FireDAC do form-designer.

## Fluxo Alternativo — `fechaTodosDataSets` (`:228-244`)

1. Itera `for I := 0 to ComponentCount - 1`
2. Para cada `TFDQuery`: `Close` → `Connection := dtmcon.conexao` → `ConnectionName := ''`
3. **Não desconecta** — mantém `Connection` ativa (divergência com flowchart Archaeologist que indicava `Connection := nil`)

> Padrão de uso: chamado por `ufrmMain` antes de recarregar dados de relatórios entre temporadas ou ao reinicializar a tela. Fecha cursores abertos sem destruir a infraestrutura.

## Padrão de Geração de Relatório (responsabilidade de `ufrmMain.pas`)

Cada relatório segue o padrão (implementado externamente):
1. Chamar `dtmRelatorios.fechaTodosDataSets` (opcional, para limpar estado anterior)
2. Parametrizar `fdq*` com filtros (temporada, período, cliente)
3. `fdq*.Open`
4. Verificar `fdq*.IsEmpty` — exibir aviso se sem dados
5. `frep*.ShowReport` — FastReport abre preview/print/export

## Estrutura Master-Detail de `frepRelPedidos`

```
fdqRelPedidos (master — uma linha por pedido)
  ├── fdqrelPedidoProdutos (detail 1 — itens do pedido, filtrado por ID_PEDIDO)
  └── fdqRelPedidosPagto  (detail 2 — pagamentos do pedido, filtrado por ID_PEDIDO)
```

A vinculação master-detail é configurada no `.dfm` do DataModule e nos datasets FastReport (`fdsRelPedidos`, `fdsPedidoProdutos`, `fdsPedidoPagto`).

## Dependências

- `udtmCon` (`dtmcon`) — `conexao` (TFDConnection) injetada em todos os datasets
- `frxClass`, `frxDBSet` (FastReport VCL Enterprise 2023.1.3) — `TfrxReport`, `TfrxDBDataset`
- `frxExportPDF` — exportação PDF
- `frxHTML` — objetos HTML em relatórios
- `frxCross` — relatórios cross-tab (disponível, uso não confirmado neste DataModule)

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Injeção de conexão em `AfterConstruction` em vez de design-time | Loop por `ComponentCount` (`:213-225`); ConnectionName zerado — necessário para embedded | 🟢 |
| DataModule separado para relatórios (ADR-004) | `udtmRelatorios.pas` independente de `udtmCon.pas`; `TdtmRelatorios` ≠ `TdtmCon` | 🟢 |
| `fdqProdutosVendidos` compartilhado entre dois relatórios | Único `TFDQuery` referenciado por `frepProdutosGrpProd` e `frepProdutosGrpDia` (`:17-19`) | 🟢 |
| `fechaTodosDataSets` reconecta (não desconecta) | `Connection := dtmcon.conexao` após `Close` (`:236-238`) — prontos para reuso imediato | 🟢 |
| Relatório obsoleto mantido (`frepPagamentos_old`) | Componentes declarados (`:14-16`) mas sem uso ativo documentado | 🟢 |

## Estado Interno

`TdtmRelatorios` é um DataModule global (`dtmRelatorios`) instanciado uma vez pela aplicação. Não mantém estado de negócio — apenas objetos de infraestrutura (queries, reports). O estado relevante é o estado aberto/fechado dos `TFDQuery`, gerenciado pelo chamador via `fechaTodosDataSets`.

## Observabilidade

Nenhum log de aplicação. Erros de query propagam como exceções FireDAC ao chamador (`ufrmMain`). 🟡 INFERIDO

## Riscos e Lacunas

- 🔴 SQLs dos datasets (no `.dfm`, não lido): nenhuma query SQL foi lida. Parâmetros de filtro (temporada, período, cliente) e joins com views são 🔴 LACUNA total — sem o `.dfm`, é impossível especificar o comportamento exato de cada relatório.
- 🔴 Lógica de parametrização e chamada `ShowReport` está em `ufrmMain.pas` (não lido) — a unit `relatorios` é apenas o container; o orquestrador real dos relatórios é o form principal.
- 🟡 `frepPagamentos_old` — relatório obsoleto presente; pode causar confusão em manutenção. Remoção segura requer verificação de referências em `ufrmMain.pas`.
- 🟡 `fdqRelExluido` tem typo histórico ("Exluido" em vez de "Excluido") — presente nos nomes dos componentes e datasets; qualquer reimplementação deve preservar o typo para compatibilidade com o DFM, ou migrar consistentemente.
- 🟡 `frxCross` importado mas sem `TfrxCrossView` declarado nos componentes — pode ser usado internamente por um dos relatórios no `.dfm` não lido.
