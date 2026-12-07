# Pedidos, Design Técnico

> Unit: `pedidos` | Arquivos: `ufrmManutencaoMesa.pas`, `ufrmAnotar.pas`

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmManutencaoMesa.Editar` | `(Aowner: TComponent; AIdMesa, AIdTemporada: Int64)` class | — | Abre modal de operação da mesa |
| `TfrmManutencaoMesa.getPedidoId` | `(): Int64` | `ID_PEDIDO` | Cria PEDIDO lazily se ainda não existe |
| `TfrmManutencaoMesa.btnAdicionarClick` | `(Sender: TObject)` | — | Lê código+qtd dos campos, busca produto, appends MOV_PRODUTO |
| `TfrmManutencaoMesa.btnFecharClick` | `(Sender: TObject)` | — | Persiste tudo e aciona `TfrmPagamento.FecharConta` |
| `TfrmManutencaoMesa.btnPagarClick` | `(Sender: TObject)` | — | Pagamento parcial — insere entrada negativa em MOV_PRODUTO |
| `TfrmManutencaoMesa.btnMoveMesaClick` | `(Sender: TObject)` | — | Atualiza FK_MESA do PEDIDO |
| `TfrmAnotar.anotar` | `(Aowner: TComponent; AIdCliente, AIdTemporada: Int64)` class | — | Abre modal de lançamento direto na caderneta |

## Fluxo Principal — Operação de Mesa

1. `TfrmManutencaoMesa.Editar` recebe `AIdMesa` e `AIdTemporada`
2. Abre `fdqPedido` filtrado por `FK_MESA = AIdMesa AND FK_TEMPORADA = AIdTemporada AND DTHR_FEXAMENTO IS NULL`
3. Coloca `fdqPedido` em modo `Edit` (permite alteração sem persistir ainda)
4. Operador digita código do produto em `edtProduto`; atalho `'x'` ou `'*'` separa código de quantidade
5. `btnAdicionarClick` → chama `getPedidoId` → se `ID_PEDIDO` é null, executa `genNextId('gen_pedido')` e grava no dataset
6. Abre `fdqProduto` com `WHERE CODIGO = :cod AND FK_TEMPORADA = :temp`; se não encontrar → aviso e retorna
7. `fdqMovProduto.Append` → preenche `FK_PEDIDO`, `FK_PRODUTO`, `QUANTIDADE`, `VALOR_TOTAL = qtd × VALOR_UNI`, `DATA_HORA = now`
8. Repete passos 4–7 para cada produto adicionado
9. `btnFecharClick` → transação explícita: `StartTransaction` → `fdqPedido.ApplyUpdates` → `fdqMovProduto.ApplyUpdates` → `Commit`
10. Se total > 0 → `TfrmPagamento.FecharConta(ID_PEDIDO)` → fluxo de pagamento ou anotação
11. Se total = 0 → encerra sem chamar pagamento

## Fluxos Alternativos

- **Cancelar antes do primeiro produto:** `fdqPedido.Cancel` — nenhum INSERT acontece; PEDIDO não existe no banco
- **Excluir item durante edição:** `fdqMovProduto.Delete` — hard delete no dataset em memória (sem SQL); não requer autenticação
- **Pagamento parcial (`btnPagarClick`):** calcula `totalMarcado` dos itens com flag `PARCIAL=true`; se zero, usa total geral; chama `TfrmPagamento.pagar(total, OValorPago, OTipoPag)`; se confirmado → `fdqMovProduto.Append` com `PAGAMENTO=true`, `VALOR_TOTAL = -1 × valorPago`
- **Mover mesa:** `btnMoveMesaClick` → abre seletor de mesa → atualiza `fdqPedido['FK_MESA']`; requer pedido já persistido
- **Falha na transação:** bloco `except` faz `Rollback`; pedido retorna ao estado anterior

## Dependências

- `udtmCon` (DataModule global `dtmcon`) — conexão FireDAC, `genNextId`, `fdtrans1`
- `TfrmPagamento` (`ufrmPagamento.pas`) — chamado em `FecharConta` e `pagar` para processamento de pagamento
- Tabelas: `PEDIDO`, `MOV_PRODUTO`, `PRODUTOS`, `MESA`, `TEMPORADAS`
- View: `MESA_PEDIDO` — usada pela tela principal para exibir mesas com pedidos abertos

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Criação lazy de PEDIDO — nenhum registro criado ao abrir a mesa, só ao adicionar produto | `getPedidoId` verifica `fdqPedidoID_PEDIDO.IsNull` antes de chamar `genNextId` | 🟢 |
| Dataset em memória (`fdqMovProduto`) acumula itens antes de persistir — não há INSERT por produto adicionado | `fdqMovProduto.Append` + `ApplyUpdates` apenas no fechamento | 🟢 |
| Pagamento parcial representado por linha negativa em MOV_PRODUTO (sem tabela separada) | `PAGAMENTO=true`, `VALOR_TOTAL = -1 × valor` em `btnPagarClick` | 🟢 |
| Separação de responsabilidades: `pedidos` acumula, `pagamento` persiste o fechamento via SPs | `btnFecharClick` → `TfrmPagamento.FecharConta` (que executa `PR_FECHAR_PAGAR` ou `PR_FECHAR_ANOTAR`) | 🟢 |

## Estado Interno

`TfrmManutencaoMesa` mantém em memória:

| Campo | Onde | Ciclo de vida |
|-------|------|---------------|
| `fdqPedido` (FDQuery) | Dataset único da mesa | Aberto ao entrar, `ApplyUpdates` ao fechar |
| `fdqMovProduto` (FDQuery) | Lista de itens da comanda | `Append` por produto, `Delete` para remoção, `ApplyUpdates` ao fechar |
| `totalMarcado` | Variável local | Calculado dinamicamente pelos itens com `PARCIAL=true` |
| `ID_PEDIDO` (via `fdqPedido`) | Coluna do dataset | null até primeiro produto, gerado via `gen_pedido` |

## Observabilidade

Nenhum log explícito no código. 🟡 INFERIDO — IBExpert audit tables (`IBE$LOG_*`) registram INSERTs/UPDATEs em `PEDIDO` e `MOV_PRODUTO` automaticamente se o trigger de auditoria estiver ativo.

## Fluxo de Lançamento Direto — TfrmAnotar

1. `TfrmAnotar.anotar(Aowner, AIdCliente, AIdTemporada)` abre modal
2. Carrega lista de produtos da temporada e dependentes do cliente
3. Operador informa: código do produto, quantidade, dependente e data/hora
4. `btnOkClick` valida:
   - Produto existe na temporada ativa
   - Dependente tem `PERMITIR_RETIRAR=true` — senão: aviso e cancela
   - Se `PERMITIR_SALDO_NEGATIVO=false`: verifica `(saldo_atual + valor_total) > 0` — se positivo (ficaria credor): bloqueia
5. Executa `PR_LANCAR_CADERNETA_DIRETO(data, cliente, dependente, temporada, produto, qtd, valor)` via `TFDStoredProc`
6. Encerra modal com sucesso

## Riscos e Lacunas

- 🟢 **[Revisor — RESOLVIDO]** Semântica do saldo: confirmada pelo usuário (`pedidos/questions.md` Q-01) e pela view `SALDO_CLIENTE` (`Database.sql:264-288`, `SUM(valor_total)`): **saldo positivo = dívida do cliente; negativo = crédito**. A condição `(saldo + total) > 0` (Total = débito positivo) bloqueia corretamente quando o cliente não tem crédito suficiente. Lógica correta, sem alteração necessária.
- 🟢 **[Revisor — RESOLVIDO]** Assinatura de `PR_LANCAR_CADERNETA_DIRETO` confirmada no DDL (`Database.sql:335`): `(IN_DTHR_LANCAMENTO TIMESTAMP, IN_CLIENTE INTEGER, IN_DEPENDENTE INTEGER, IN_DESC_DEPENDENTE VARCHAR(150), IN_TEMPORADA INTEGER, IN_PRODUTO INTEGER, IN_QUANT NUMERIC(15,4), IN_VALOR_TOTAL NUMERIC(15,4))`. A SP insere em `PEDIDO` (aberto e fechado no mesmo timestamp, `ANOTAR=true`, `TP_PAGAMENTO=1`), em `MOV_PRODUTO` e em `CADERNETA_CLIENTE`. **Atenção:** os parâmetros antes inferidos omitiam `IN_DESC_DEPENDENTE` — a assinatura tem 8 parâmetros, não 7.
- 🟢 **[Revisor — decisão do usuário]** `btnMoveMesaClick` (`pedidos/questions.md` Q-03): mover mesa só faz sentido **após** o primeiro produto (pedido já persistido). A reimplementação deve manter o botão habilitado somente quando `ID_PEDIDO` não é null.
- 🟡 `totalMarcado` para pagamento parcial: a lógica de seleção de itens (flag `PARCIAL`) é estado em memória (não há coluna `PARCIAL` em `MOV_PRODUTO`) — se o formulário fechar inesperadamente, a seleção é perdida.
