# Mesas, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmCadMesas.inserir` | `(Aowner: TComponent): Boolean` | `Boolean` | Class function. Cadastro de nova mesa. |
| `TfrmCadMesas.editar` | `(Aowner: TComponent; AId: Integer): Boolean` | `Boolean` | Class function. Edição de mesa existente. |
| `TfrmCadMesas.verificaCampos` | `(): Boolean` | `Boolean` | Valida `DESCRICAO` obrigatória e `CODIGO` único. |
| `TfrmManutencaoMesa.Editar` | `(Aowner: TComponent; AMesa, AIdTemporada, AIdPedido: Integer): Boolean` | `Boolean` | Class function. Abre mesa para operação. |
| `TfrmManutencaoMesa.getPedidoId` | `(): Integer` | `Integer` | Cria pedido lazy se ainda não existe. |
| `TfrmManutencaoMesa.btnAdicionarClick` | `(Sender: TObject)` | — | Adiciona produto à comanda. |
| `TfrmManutencaoMesa.btnExcluirClick` | `(Sender: TObject)` | — | Remove item da comanda (hard delete em memória). |
| `TfrmManutencaoMesa.btnFecharClick` | `(Sender: TObject)` | — | Persiste e fecha o pedido. |
| `TfrmManutencaoMesa.btnPagarClick` | `(Sender: TObject)` | — | Processa pagamento parcial dos itens marcados. |
| `TfrmManutencaoMesa.btnMoveMesaClick` | `(Sender: TObject)` | — | Transfere pedido para outra mesa. |
| `TfrmManutencaoMesa.dbgrdMovProdutoDblClick` | `(Sender: TObject)` | — | Toggle do flag `PARCIAL` no item selecionado. |

## Fluxo Principal — Cadastro de Mesa

1. `inserir` pré-preenche `CODIGO` = `dtmcon.getNextCod('MESA', 'CODIGO', '')`
2. Exibe form modal com campos de descrição, posição (X, Y), tamanho e imagem
3. `verificaCampos`: valida `DESCRICAO` obrigatória e `CODIGO` único
4. Válido: `INSERT MESA` com `ATIVA = true` via `fdqMesa.ApplyUpdates(-1)`

## Fluxo Principal — Operação de Mesa

1. `Editar` recebe `AMesa` (ID da mesa), `AIdTemporada` e `AIdPedido` (0 se não há pedido aberto)
2. Abre `fdqPedido`: `SELECT * FROM PEDIDO WHERE FK_MESA = :mesa AND FK_TEMPORADA = :temp AND DTHR_FEXAMENTO IS NULL`
3. Se pedido não encontrado: `fdqPedido.Append` (novo registro em memória — ainda não persistido) 🟢
4. Se pedido encontrado: `fdqPedido.Edit`
5. Exibe form operacional com grade de itens (`fdqMovProduto`)

**Adição de produto (`btnAdicionarClick`):**
```
1. getPedidoId()
   └─ Se fdqPedido.ID_PEDIDO é null:
        fdqPedidoID_PEDIDO := genNextId('gen_pedido')    ← ID alocado aqui    🟢
2. Lê edtProduto.Text como código do produto
3. fdqProduto.Open: SELECT * FROM PRODUTO
   WHERE CODIGO = :cod AND FK_TEMPORADA = :temp
4. Produto não encontrado → ShowMessage → retorna
5. fdqMovProduto.Append:
   FK_PEDIDO   = getPedidoId()
   FK_PRODUTO  = produto.ID
   QUANTIDADE  = edtQtd.Value (default 1)
   VALOR_UNI   = produto.VALOR
   VALOR_TOTAL = QUANTIDADE × VALOR_UNI
   PAGAMENTO   = false
   PARCIAL     = false
```

**Atalho quantidade (`edtProdutoKeyDown`):**
```
Se tecla digitada = 'x' ou '*':
  partes = Split(edtProduto.Text, separador)
  edtQtd.Value   := partes[0]    (o número antes do separador)
  edtProduto.Text := partes[1]   (o código após o separador)
  Foco vai para edtQtd → usuário confirma com Enter
```

**Pagamento parcial (`btnPagarClick`):**
```
totalMarcado = SOMA(VALOR_TOTAL) WHERE PARCIAL = true
valorPago = IF totalMarcado > 0 THEN totalMarcado ELSE total_geral

TfrmPagamento.pagar(valorPago, out valorPagoReal, out tipoPagamento)
  → Se confirmado:
      fdqMovProduto.Append:
        PAGAMENTO   = true
        VALOR_TOTAL = -1 × valorPagoReal
        FK_PEDIDO   = getPedidoId()
```

**Fechamento (`btnFecharClick`):**
```
StartTransaction (fdtrans1)
  fdqPedido.ApplyUpdates(-1)
  fdqMovProduto.ApplyUpdates(-1)
Commit

Se total_pedido > 0:
  TfrmPagamento.FecharConta(ID_PEDIDO)
    → mrOk PAGO   → pedido fechado como pago
    → mrOk ANOTADO → pedido fechado na caderneta
    → Cancelado   → fdqPedido.Edit (reabre sem perder itens)
Senão:
  fecha sem chamar TfrmPagamento
```

## Fluxos Alternativos

- **Produto não encontrado:** `ShowMessage` e retorno ao form sem inserir item
- **Cancelar operação antes do primeiro produto:** nenhum registro criado no banco (pedido lazy) 🟢
- **Excluir item:** `fdqMovProduto.Delete` — hard delete no buffer; se pedido ainda não persistido, sem efeito no banco
- **Mover mesa:** `fdqPedido.FK_MESA := novasMesa` + `ApplyUpdates` — altera apenas o vínculo da comanda

## Dependências

- `udtmCon.TdtmCon` (`dtmcon`) — `genNextId('gen_pedido')`, `fdtrans1`, conexão
- `ufrmPagamento.TfrmPagamento` — `pagar` (parcial) e `FecharConta` (fechamento completo)
- Tabelas: `MESA`, `PEDIDO`, `MOV_PRODUTO`, `PRODUTO`
- View: `MESA_PEDIDO` (usada na tela principal para exibir status das mesas)

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Pedido criado lazily — ID alocado apenas no primeiro produto | `getPedidoId()` verifica `fdqPedido.ID_PEDIDO.IsNull` | 🟢 |
| Fechamento usa transação explícita; adição de produto não | `btnFecharClick` tem `StartTransaction`; `btnAdicionarClick` não | 🟢 |
| Pagamento parcial como registro negativo em `MOV_PRODUTO` | `PAGAMENTO=true`, `VALOR_TOTAL = -1 × valor` | 🟢 |
| Exclusão de item antes do fechamento é hard delete em memória | `fdqMovProduto.Delete` (sem soft delete) | 🟢 |
| Atalho `x`/`*` para quantidade no campo código | `edtProdutoKeyDown` detecta separador e divide o texto | 🟢 |

## Estado Interno

- `fdqPedido` — buffer do pedido da mesa (pode estar em modo `Append` antes do primeiro produto)
- `fdqMovProduto` — buffer de itens da comanda (acumulados em memória até o fechamento)
- `totalMarcado` — soma calculada em runtime dos itens com `PARCIAL = true`
- Nenhum estado persiste entre chamadas; o form é destruído após `ModalResult`

## Observabilidade

Nenhum log estruturado. Erros de banco em `btnFecharClick` acionam `Rollback` e propagam exceção. 🟡

## Riscos e Lacunas

- 🟡 Adição de produtos acumula itens em `fdqMovProduto` sem transação — se o app fechar antes do fechamento, os itens em memória são perdidos (sem draft persistido)
- 🟡 `btnMoveMesaClick` — lógica de validação da mesa destino não documentada no código analisado; pode não verificar se a mesa destino já tem pedido aberto
- 🟡 `ATIVA` da mesa não é verificada ao abrir para operação — uma mesa inativa pode ser operada se seu ID for passado diretamente
- 🔴 Não há controle de concorrência — sistema single-user embedded (Firebird Embedded não suporta múltiplas conexões simultâneas), portanto duas instâncias do app não podem abrir a mesma mesa ao mesmo tempo por design
