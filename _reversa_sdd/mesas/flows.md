# Mesas, Fluxos Detalhados

> Complementa `design.md`. Cobre os 4 fluxos distintos do módulo: cadastro, abertura/operação, pagamento parcial e fechamento.

---

## Fluxo 1 — Cadastrar Mesa

**Origem:** `ufrmCadMesas.pas:inserir`  
**Disparador:** usuário aciona "Nova Mesa" no painel de cadastros

```
[Menu principal → Cadastro → Mesas → Nova]
    │
    ▼
TfrmCadMesas.inserir(Aowner)
    │
    ├─ CODIGO := getNextCod('MESA','CODIGO','') → MAX+1                 🟢
    │
    ▼
[Form exibido com CODIGO pré-preenchido]
    │
    ├─ Usuário preenche: DESCRICAO (obrigatória)
    ├─ Usuário configura: posição X/Y, tamanho, imagem (opcionais)
    │
    ▼
btnOkClick → verificaCampos
    │
    ├─ DESCRICAO vazia → ShowMessage → volta ao form
    ├─ CODIGO duplicado → ShowMessage → volta ao form
    │
    ▼ (válido)
INSERT MESA (CODIGO, DESCRICAO, ATIVA=true, ...)                        🟢
fdqMesa.ApplyUpdates(-1)
    │
    ▼
[Mesa disponível para operação]
```

---

## Fluxo 2 — Abrir Mesa para Operação

**Origem:** `ufrmManutencaoMesa.pas:Editar`  
**Disparador:** operador clica na mesa no painel principal

```
[Painel principal → clique na mesa]
    │
    ▼
TfrmManutencaoMesa.Editar(Aowner, AMesa, AIdTemporada, AIdPedido)
    │
    ├─ fdqPedido.Open:
    │   SELECT * FROM PEDIDO
    │   WHERE FK_MESA = :mesa
    │     AND FK_TEMPORADA = :temp
    │     AND DTHR_FEXAMENTO IS NULL                                     🟢
    │
    ├─ Pedido encontrado?
    │   ├─ SIM → fdqPedido.Edit                                         🟢
    │   └─ NÃO → fdqPedido.Append (novo em memória — banco não tocado)  🟢
    │
    ├─ fdqMovProduto.Open:
    │   SELECT * FROM MOV_PRODUTO
    │   WHERE FK_PEDIDO = :id AND EXCLUIDO = false
    │   ORDER BY DTHR_LANCAMENTO
    │
    ▼
[Form operacional exibido]
    │
    ├─ Grade mostra itens existentes (ou vazia para pedido novo)
    ├─ Total calculado: SOMA(VALOR_TOTAL) WHERE PAGAMENTO=false
    └─ Itens com PAGAMENTO=true exibidos em cor diferente (pagamentos parciais)
```

---

## Fluxo 3 — Adicionar Produto / Pagamento Parcial

**Origem:** `ufrmManutencaoMesa.pas:btnAdicionarClick`, `btnPagarClick`

```
[Operador no form de operação da mesa]
    │
    ├─ [3A] ADICIONAR PRODUTO
    │
    │   Digita código no edtProduto
    │   (Atalho: "2x05" → edtQtd=2, edtProduto="05")                   🟢
    │
    │   btnAdicionarClick
    │       │
    │       ▼
    │   getPedidoId()
    │       ├─ fdqPedidoID_PEDIDO.IsNull?
    │       │   └─ SIM: ID_PEDIDO := genNextId('gen_pedido')            🟢
    │       └─ Retorna ID_PEDIDO
    │       │
    │       ▼
    │   fdqProduto.Open:
    │   SELECT * FROM PRODUTO
    │   WHERE CODIGO = :cod AND FK_TEMPORADA = :temp
    │       │
    │       ├─ Não encontrado → ShowMessage → retorna ao form
    │       │
    │       ▼ (encontrado)
    │   fdqMovProduto.Append:
    │       FK_PEDIDO   = ID_PEDIDO
    │       FK_PRODUTO  = produto.ID
    │       QUANTIDADE  = edtQtd.Value
    │       VALOR_UNI   = produto.VALOR
    │       VALOR_TOTAL = QUANTIDADE × VALOR_UNI                        🟢
    │       PAGAMENTO   = false
    │       PARCIAL     = false
    │   → Item aparece na grade
    │
    ├─ [3B] MARCAR PARA PAGAMENTO PARCIAL
    │
    │   Duplo clique no item → dbgrdMovProdutoDblClick
    │       └─ Toggle: PARCIAL := NOT PARCIAL                           🟢
    │          Grade recolore: marcados em verde
    │          totalMarcado recalculado
    │
    └─ [3C] PAGAR ITENS MARCADOS
    
        btnPagarClick
            │
            ├─ totalMarcado > 0?
            │   ├─ SIM → valorPago = totalMarcado
            │   └─ NÃO → valorPago = total_geral
            │
            ▼
        TfrmPagamento.pagar(valorPago, out valorPagoReal, out tipoPag)
            │
            ├─ Cancelado → retorna ao form sem alteração
            │
            ▼ (confirmado)
        fdqMovProduto.Append:
            PAGAMENTO   = true
            VALOR_TOTAL = -1 × valorPagoReal                            🟢
            FK_PEDIDO   = getPedidoId()
        → Pedido permanece ABERTO
        → Total exibido atualizado (desconta pagamento)
```

---

## Fluxo 4 — Fechar Pedido

**Origem:** `ufrmManutencaoMesa.pas:btnFecharClick`  
**Disparador:** operador clica "Fechar Conta"

```
btnFecharClick
    │
    ▼
StartTransaction (fdtrans1)                                              🟢
    │
    ├─ fdqPedido.ApplyUpdates(-1)       ← persiste cabeçalho do pedido
    ├─ fdqMovProduto.ApplyUpdates(-1)   ← persiste todos os itens
    │
    ▼
Commit
    │
    ├─ total_pedido = SOMA(VALOR_TOTAL) de todos os itens
    │
    ├─ total_pedido = 0?
    │   └─ SIM → fecha form (ModalResult := mrOk) sem pagamento
    │
    ▼ (total > 0)
TfrmPagamento.FecharConta(ID_PEDIDO)
    │
    ├─ [PAGO]
    │   └─ SP PR_FECHAR_PAGAR executada no banco
    │      DTHR_FEXAMENTO preenchida
    │      TP_PAGAMENTO definido
    │      ModalResult := mrOk
    │      → Mesa liberada para novo pedido
    │
    ├─ [ANOTADO]
    │   └─ SP PR_FECHAR_ANOTAR executada no banco
    │      DTHR_FEXAMENTO preenchida
    │      ANOTAR = true, TP_PAGAMENTO = 1
    │      Lançamento inserido na caderneta do cliente
    │      ModalResult := mrOk
    │      → Mesa liberada para novo pedido
    │
    └─ [CANCELADO]
        └─ fdqPedido.Edit (reabre pedido no modo edição)                🟢
           fdqMovProduto permanece carregado
           → Operador pode continuar adicionando itens
           (Pedido já está persistido no banco desde o Commit acima)

EXCEÇÃO em transação:
    └─ Rollback
       Erro propagado via VCL
```

> **Nota:** após o `Commit` e antes do `FecharConta`, se o app fechar inesperadamente, o pedido
> estará persistido mas sem `DTHR_FEXAMENTO` — ficará como pedido aberto para ser retomado
> na próxima abertura da mesa. 🟡
