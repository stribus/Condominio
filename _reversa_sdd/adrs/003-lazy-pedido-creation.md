# ADR-003 — Criação Lazy de Pedido (getPedidoId)

**Status:** Decidido
**Confiança:** 🟡 INFERIDO (padrão identificado no código, sem evidência explícita em commits)

---

## Contexto

Ao abrir a tela de operação de mesa (`ufrmManutencaoMesa`), o sistema precisa decidir quando criar o registro de PEDIDO no banco. Criar na abertura gera pedidos "fantasmas" sempre que um operador abre uma mesa e fecha sem consumir nada.

## Decisão

O registro de PEDIDO só é criado no banco quando o **primeiro produto é adicionado**. O método `getPedidoId()` verifica se `fdqPedido.FieldByName('ID_PEDIDO').IsNull`; se sim, chama `genNextId('gen_pedido')` e atribui o ID gerado ao campo em memória. O INSERT real ocorre em `fdqPedido.ApplyUpdates`, no momento do fechamento.

## Consequências

**Positivas:**
- Sem pedidos "fantasmas" no banco — apenas mesas efetivamente consumidas geram registro
- Operador pode abrir e fechar uma mesa sem deixar rastro se não adicionou produto

**Negativas:**
- O estado "mesa em uso mas sem produtos" não é persistido — se o sistema travar, não há como saber que a mesa estava em uso
- Lógica de pagamento parcial (que persiste `MOV_PRODUTO` antes do fechamento) pode ficar orfã se `ID_PEDIDO` ainda não tiver sido criado — o código garante que `getPedidoId()` é chamado antes de qualquer `Append` em `fdqMovProduto`
- Desenvolvedores precisam estar cientes de que `fdqPedido.ID_PEDIDO` pode ser `null` durante a sessão

## Alternativas consideradas

| Alternativa | Por que descartada |
|-------------|-------------------|
| Criar pedido ao abrir a mesa | Geraria registros órfãos para consultas, relatórios e views |
| Estado "em uso" na tabela MESA | Aumentaria complexidade — necessitaria limpeza em caso de crash |
