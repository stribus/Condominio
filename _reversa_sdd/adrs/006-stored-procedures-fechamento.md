# ADR-006 — Fechamento de Pedido via Stored Procedures

**Status:** Decidido
**Confiança:** 🟡 INFERIDO (padrão consistente nas 4 SPs identificadas)

---

## Contexto

O fechamento de pedido envolve múltiplas operações atômicas que precisam ser executadas consistentemente:
- Atualizar PEDIDO (`DTHR_FEXAMENTO`, `PAGO`, `ANOTAR`, `FK_CLIENTE`, `TP_PAGAMENTO`)
- Inserir registros em `CADERNETA_CLIENTE` (no caso de anotação)
- Atualizar `MOV_PRODUTO.FK_CADERNETA` para vincular ao lançamento da caderneta

## Decisão

Encapsular as operações de fechamento em **stored procedures** Firebird:

| SP | Operação |
|----|----------|
| `PR_FECHAR_PAGAR` | Fecha pedido como PAGO — atualiza PEDIDO.PAGO=true e DTHR_FEXAMENTO |
| `PR_FECHAR_ANOTAR` | Fecha pedido como ANOTADO — atualiza PEDIDO.ANOTAR=true e insere em CADERNETA_CLIENTE |
| `PR_LANCAR_CADERNETA_DIRETO` | Lançamento direto sem pedido — cria PEDIDO virtual e insere em CADERNETA_CLIENTE |
| `PR_PAGAR_CADERNETA_DIRETO` | Pagamento do saldo da caderneta — insere lançamento negativo em CADERNETA_CLIENTE |

## Consequências

**Positivas:**
- Atomicidade garantida pelo banco — sem risco de estado inconsistente (pedido fechado sem caderneta atualizada)
- Lógica de negócio de fechamento centralizada no banco — independente do cliente Delphi
- Stored procedures são executadas em uma única chamada de rede (relevante se migrar para modo servidor)

**Negativas:**
- Lógica de negócio dividida entre código Delphi e banco — debugging requer acesso ao banco
- Stored procedures não são versionadas junto com o código Delphi (sem migration framework)
- Mudanças nas SPs exigem acesso direto ao banco de produção — não há deploy automatizado

## Alternativas consideradas

| Alternativa | Por que descartada |
|-------------|-------------------|
| Transação multi-statement no Delphi | Possível, mas centralizar no banco garante consistência mesmo em futuros clientes |
| Triggers automáticos | Mais difícil de depurar e controlar a ordem de execução |
