# Pedidos

> Unit: `pedidos` | Arquivos: `ufrmManutencaoMesa.pas`, `ufrmAnotar.pas`

## Visão Geral

Gerencia o ciclo de vida de pedidos (comandas) vinculados a mesas, desde a adição de produtos até o fechamento por pagamento ou anotação na caderneta. Também oferece lançamento direto na caderneta de clientes sem passar por uma mesa física (`TfrmAnotar`).

## Responsabilidades

- Abrir sessão de edição de uma mesa e acumular produtos no pedido
- Criar o registro de PEDIDO no banco de forma lazy (somente ao adicionar o primeiro produto)
- Processar pagamento parcial de itens selecionados sem fechar o pedido
- Lançar consumo diretamente na caderneta de um cliente via `TfrmAnotar`
- Persistir pedido e movimentos de produtos em transação atômica ao fechar

## Regras de Negócio

- O PEDIDO só é criado no banco ao adicionar o primeiro produto — uma mesa em edição sem produtos não deixa rastro 🟢 CONFIRMADO (RN-02, `getPedidoId` em `ufrmManutencaoMesa.pas`)
- `VALOR_TOTAL` de cada item = `QUANTIDADE × VALOR_UNI` do produto 🟢 CONFIRMADO
- Pagamento parcial insere um `MOV_PRODUTO` com `PAGAMENTO=true` e `VALOR_TOTAL` negativo, sem fechar o pedido 🟢 CONFIRMADO (RN-06)
- Lançamento direto (`TfrmAnotar`) exige dependente com `PERMITIR_RETIRAR=true` 🟢 CONFIRMADO (RN-04)
- Lançamento direto valida saldo quando `PERMITIR_SALDO_NEGATIVO=false`: bloqueia se `(saldo_atual + total_novo) > 0` 🟢 CONFIRMADO (RN-03)
- Data/hora do lançamento direto é informada manualmente pelo operador (≠ pedido de mesa, que usa `current_timestamp`) 🟢 CONFIRMADO
- Exclusão de item durante operação da mesa é hard delete em memória (`fdqMovProduto.Delete`) antes da persistência 🟢 CONFIRMADO
- Produtos escopados por temporada ativa — código de produto deve existir na temporada corrente 🟢 CONFIRMADO (RN-07)
- Atalho de digitação: `'x'` ou `'*'` no campo de produto transfere o texto para o campo quantidade 🟡 INFERIDO

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Adicionar produto à mesa pelo código, calculando `VALOR_TOTAL = qtd × VALOR_UNI` | Must | Produto inexistente exibe aviso; produto válido aparece no grid com total calculado |
| RF-02 | Criar PEDIDO no banco lazily ao adicionar o primeiro produto (`gen_pedido`) | Must | Cancelar antes de adicionar qualquer produto não gera registro em PEDIDO |
| RF-03 | Remover item do pedido antes de persistir (hard delete em memória) | Should | Item removido desaparece do grid; remoção não requer autenticação |
| RF-04 | Fechar pedido em transação atômica: persistir PEDIDO + MOV_PRODUTO e acionar fechamento | Must | Falha na transação reverte tudo; sucesso abre `TfrmPagamento.FecharConta` |
| RF-05 | Realizar pagamento parcial de itens marcados sem fechar o pedido | Should | Insere MOV_PRODUTO com `PAGAMENTO=true` e `VALOR_TOTAL` negativo; pedido permanece aberto |
| RF-06 | Mover pedido para outra mesa (`btnMoveMesaClick`) | Could | FK_MESA do PEDIDO atualizada; mesa original volta a aparecer como livre |
| RF-07 | Lançar produto diretamente na caderneta via `TfrmAnotar` | Must | Requer dependente autorizado; valida saldo se necessário; executa `PR_LANCAR_CADERNETA_DIRETO` |
| RF-08 | Pesquisa de produto por código com suporte ao atalho `x`/`*` para separar código de quantidade | Should | `'3x2'` ou `'3*2'` interpreta código=3, quantidade=2 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Atomicidade | Persistência de PEDIDO + MOV_PRODUTO dentro de uma transação explícita com rollback em exceção | `ufrmManutencaoMesa.pas` — `btnFecharClick` + `StartTransaction` / `Commit` / `Rollback` | 🟢 |
| Consistência | Em ambiente embedded single-user, sem risco de concorrência na geração de IDs | `udtmCon.pas` — protocolo `Local`, embedded | 🟢 |
| Usabilidade | Operação otimizada para entrada rápida via teclado (atalhos `x`/`*`) | `ufrmManutencaoMesa.pas` — lógica de atalho no campo produto | 🟡 |

## Critérios de Aceitação

```gherkin
# RF-01 — Adição de produto
Dado que uma mesa está aberta para edição
Quando o operador digita o código de um produto válido e confirma
Então o produto aparece no grid com VALOR_TOTAL = quantidade × VALOR_UNI

Dado que uma mesa está aberta para edição
Quando o operador digita um código de produto inexistente
Então um aviso "produto não encontrado" é exibido e o pedido permanece inalterado

# RF-02 — Criação lazy de PEDIDO
Dado que uma mesa foi aberta mas nenhum produto foi adicionado
Quando o operador cancela a operação
Então nenhum registro é criado na tabela PEDIDO

Dado que uma mesa está aberta e o operador adiciona o primeiro produto
Quando o sistema verifica o ID_PEDIDO
Então um ID é gerado via gen_pedido e o registro PEDIDO é criado

# RF-05 — Pagamento parcial
Dado que um pedido tem 3 itens no grid
Quando o operador marca 2 itens e clica em Pagar
Então um MOV_PRODUTO com PAGAMENTO=true e VALOR_TOTAL negativo é inserido
E o pedido permanece aberto com os itens ainda visíveis

# RF-07 — Lançamento direto na caderneta
Dado um cliente com PERMITIR_SALDO_NEGATIVO=false e saldo=0
Quando o operador tenta lançar R$50 na caderneta
Então o sistema bloqueia com aviso "Saldo indisponível"

Dado um dependente com PERMITIR_RETIRAR=false
Quando o operador tenta anotar na caderneta usando esse dependente
Então o sistema exibe aviso "Não Permitido retirada" e cancela a operação
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Adição de produtos à mesa (RF-01) | Must | Caminho crítico principal do sistema |
| Criação lazy de PEDIDO (RF-02) | Must | Regra de negócio central — ADR-003 |
| Fechamento em transação (RF-04) | Must | Integridade financeira dos dados |
| Lançamento direto caderneta (RF-07) | Must | Fluxo alternativo ao pedido de mesa |
| Pagamento parcial (RF-05) | Should | Importante mas com alternativa (fechar tudo) |
| Remoção de item (RF-03) | Should | Necessário mas raramente usado |
| Mover mesa (RF-06) | Could | Funcionalidade de conveniência operacional |
| Atalho `x`/`*` (RF-08) | Could | Melhoria de UX, não bloqueia fluxo sem o atalho |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `ufrmManutencaoMesa.pas` | `TfrmManutencaoMesa.Editar` | 🟢 |
| `ufrmManutencaoMesa.pas` | `TfrmManutencaoMesa.getPedidoId` | 🟢 |
| `ufrmManutencaoMesa.pas` | `TfrmManutencaoMesa.btnAdicionarClick` | 🟢 |
| `ufrmManutencaoMesa.pas` | `TfrmManutencaoMesa.btnFecharClick` | 🟢 |
| `ufrmManutencaoMesa.pas` | `TfrmManutencaoMesa.btnPagarClick` | 🟢 |
| `ufrmManutencaoMesa.pas` | `TfrmManutencaoMesa.btnMoveMesaClick` | 🟡 |
| `ufrmAnotar.pas` | `TfrmAnotar.anotar` | 🟢 |
| `ufrmAnotar.pas` | `TfrmAnotar.btnOkClick` | 🟢 |
