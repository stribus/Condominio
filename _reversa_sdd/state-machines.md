# state-machines.md — Máquinas de Estado

> Gerado pelo Detective em 2026-06-28

---

## 1. PEDIDO — Ciclo de vida da comanda

### Estados possíveis

| Estado | Condição no banco | Descrição |
|--------|-------------------|-----------|
| `ABERTO` | `DTHR_FEXAMENTO IS NULL` | Mesa em uso, produtos sendo consumidos |
| `FECHADO_PAGO` | `DTHR_FEXAMENTO IS NOT NULL` AND `ANOTAR = false` | Conta paga no ato |
| `FECHADO_ANOTADO` | `DTHR_FEXAMENTO IS NOT NULL` AND `ANOTAR = true` | Valor lançado na caderneta do cliente |

> 🟢 **CORREÇÃO [Revisor]** — A versão anterior condicionava os estados ao campo `PAGO` (`PAGO = true` / `PAGO = false`). Isso está **errado**: nenhuma SP nem o código Delphi setam `PAGO = true`. `PR_FECHAR_PAGAR` atualiza apenas `DTHR_FEXAMENTO`, `ANOTAR = false` e `TP_PAGAMENTO` (`Database.sql:318-333`); e `ufrmManutencaoMesa.pas:604` faz explicitamente `fdqPedidoPAGO.AsBoolean := False`. O campo `PAGO` (DDL `default false`) permanece sempre `false` em produção — é coluna morta. O discriminador real entre pago e anotado é **`ANOTAR`** (`false` = pago no balcão, `true` = anotado na caderneta).

### Transições

```mermaid
stateDiagram-v2
    [*] --> ABERTO : btnFechar inicia pedido em mesa\n(getPedidoId cria registro lazy)
    ABERTO --> ABERTO : addProduto / pagamentoParcial
    ABERTO --> FECHADO_PAGO : PR_FECHAR_PAGAR\n(total > 0, tipo pagamento selecionado)
    ABERTO --> FECHADO_ANOTADO : PR_FECHAR_ANOTAR\n(cliente + dependente selecionados,\nsaldo suficiente ou permitir_negativo=true)
    ABERTO --> [*] : cancelar antes de adicionar produto\n(sem pedido no banco — lazy não criou)
    FECHADO_PAGO --> [*]
    FECHADO_ANOTADO --> [*]
```

### Notas
- 🟢 Não existe transição de FECHADO → ABERTO (reabrir pedido não implementado)
- 🟡 Pedidos com `total = 0` ao fechar vão direto para FECHADO_PAGO sem tela de pagamento
- 🔴 LACUNA: não há estado CANCELADO explícito — uma comanda com itens excluídos que chegue a total zero segue o mesmo fluxo

---

## 2. TEMPORADA — Ativação de período

```mermaid
stateDiagram-v2
    [*] --> INATIVA : INSERT (padrão ATIVO=true criado pelo form,\nmas trigger desativa as demais)
    INATIVA --> ATIVA : UPDATE ATIVO=true\n(trigger desativa as demais automaticamente)
    ATIVA --> INATIVA : trigger — ativação de outra temporada
    ATIVA --> [*]
    INATIVA --> [*]
```

### Notas
- 🟢 A transição é controlada pelo trigger `TR_TEMPOR_ATIVO` (`Database.sql:522-534`, `AFTER INSERT OR UPDATE`) — o código Delphi tem um stub vazio. **(Correção [Revisor]: o nome anteriormente citado nas specs, `BIU_TEMPORADAS`, não existe; o trigger real é `TR_TEMPOR_ATIVO`.)**
- 🟢 **Encerramento automático da temporada anterior [Revisor]** — existe um segundo trigger não documentado antes: `TR_TEMPOR_DATA_FIM` (`Database.sql:536-543`, `AFTER INSERT`). Ao inserir uma nova temporada, ele preenche o `PERIODO_FINAL` da(s) temporada(s) ainda em aberto com `new.periodo_inicial - 1 dia`. Ou seja, `PERIODO_FINAL` nulo é um estado válido apenas para a temporada mais recente; a criação da próxima fecha a anterior automaticamente.
- 🔴 LACUNA: listagem de temporadas (`ufrmTemporada`) tem todos os botões como stubs — criação/edição/exclusão de temporadas via tela de lista não está implementada (ver respostas do usuário em `temporadas/questions.md`)

---

## 3. MOV_PRODUTO — Lançamento de consumo

```mermaid
stateDiagram-v2
    [*] --> ATIVO : Append em fdqMovProduto\n(produto adicionado ao pedido)
    [*] --> PAGAMENTO : Append com PAGAMENTO=true\n(pagamento parcial ou fechamento)
    ATIVO --> EXCLUIDO : btn_excluirClick\n(autenticação de usuário + USER_DEL + DATA_HORA_EXC)
    PAGAMENTO --> PAGAMENTO : estado final — não excluível
    EXCLUIDO --> [*]
```

### Tipo de lançamento

| PAGAMENTO | VALOR_TOTAL | Significado |
|-----------|-------------|-------------|
| `false` | > 0 | Produto consumido |
| `true` | < 0 | Pagamento parcial recebido |
| `true` | > 0 | (não deve ocorrer — invariante implícita) |

---

## 4. ENTRADA_SAIDA — Lançamento financeiro avulso

```mermaid
stateDiagram-v2
    [*] --> ATIVO : INSERT\n(descrição, valor, tipo, temporada)
    ATIVO --> EXCLUIDO : soft delete\n(campo EXCLUIDO — UI não implementada)
    EXCLUIDO --> [*]
```

### Notas
- 🔴 LACUNA: a UI de exclusão de ENTRADA_SAIDA não está implementada — o campo `EXCLUIDO` existe no banco mas não há botão ou lógica de exclusão na tela
- 🔴 LACUNA: edição de ENTRADA_SAIDA não implementada (`editar` retorna False)

---

## 5. USUARIO — Habilitação

```mermaid
stateDiagram-v2
    [*] --> HABILITADO : INSERT (HABILITADO=true — padrão ao criar)
    HABILITADO --> DESABILITADO : UPDATE HABILITADO=false\n(manual no banco — sem UI)
    DESABILITADO --> HABILITADO : UPDATE HABILITADO=true\n(manual no banco — sem UI)
```

### Notas
- 🔴 LACUNA: não há interface para habilitar/desabilitar usuários — o campo `HABILITADO` só é alterável direto no banco
- 🔴 LACUNA: edição de usuários não implementada (`editar` retorna False)
