# Pagamento

> Unit: `pagamento` | Arquivo: `ufrmPagamento.pas`

## Visão Geral

Processa o encerramento financeiro de pedidos, oferecendo dois modos: fechamento completo (pagar no balcão ou anotar na caderneta) e pagamento parcial sem fechar o pedido. É o ponto central de integração entre a operação de mesas e a persistência financeira via stored procedures.

## Responsabilidades

- Apresentar ao operador a escolha entre pagar (balcão) e anotar (caderneta) ao fechar um pedido
- Validar tipo de pagamento, valor e suficiência do saldo antes de persistir
- Calcular e exibir troco de forma informativa (não armazenado)
- Executar as SPs de fechamento (`PR_FECHAR_PAGAR`, `PR_FECHAR_ANOTAR`)
- Coletar tipo e valor de pagamento para o fluxo de pagamento parcial (sem persistir — retorna dados ao chamador)

## Regras de Negócio

- Tipo de pagamento é obrigatório para fechar via balcão 🟢 CONFIRMADO
- Valor pago deve ser ≥ 0 e ≥ total do pedido para fechar 🟢 CONFIRMADO
- Troco (`(total - pago) × -1`) é exibido na tela mas **não é armazenado** no banco 🟢 CONFIRMADO (RN-09)
- Fechamento via balcão exclui o tipo `ANOTAR` da lista de tipos de pagamento disponíveis 🟢 CONFIRMADO
- Pagamento parcial inclui o tipo `DESCONTO` na lista (permite abater sem receber) 🟢 CONFIRMADO
- Anotação na caderneta exige dependente selecionado 🟢 CONFIRMADO
- Anotação valida saldo do cliente: se `PERMITIR_SALDO_NEGATIVO=false`, bloqueia quando saldo insuficiente 🟢 CONFIRMADO
- O método `pagar` retorna dados ao chamador mas **não persiste nada** — a persistência é responsabilidade do chamador 🟢 CONFIRMADO
- O método `FecharConta` persiste via SP e encerra o pedido definitivamente 🟢 CONFIRMADO

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Exibir tela de escolha entre Pagar (balcão) e Anotar (caderneta) ao fechar pedido | Must | Modal abre com abas de escolha; operador seleciona o modo antes de prosseguir |
| RF-02 | Validar tipo de pagamento obrigatório para fechamento no balcão | Must | Sem tipo selecionado → aviso "Informe tipo"; pagamento não prossegue |
| RF-03 | Validar que valor pago ≥ 0 e ≥ total do pedido | Must | Valor inválido ou insuficiente → aviso específico; campo permanece editável |
| RF-04 | Calcular e exibir troco quando valor pago > total | Should | Troco = `(total - pago) × -1` exibido na tela; não armazenado no banco |
| RF-05 | Fechar pedido como PAGO via `PR_FECHAR_PAGAR` | Must | SP executada com pedido, tipo e valor; PEDIDO atualizado com `DTHR_FEXAMENTO`, `ANOTAR=false`, `TP_PAGAMENTO` (⚠️ **[Revisor]** o campo `PAGO` **não** é setado — ver correção abaixo) |
| RF-06 | Fechar pedido como ANOTADO via `PR_FECHAR_ANOTAR` | Must | SP executada; PEDIDO atualizado com `ANOTAR=true`; lançamento gerado em CADERNETA_CLIENTE |
| RF-07 | Validar dependente obrigatório para anotação | Must | Sem dependente selecionado → aviso "Informe dependente"; anotação não prossegue |
| RF-08 | Verificar saldo disponível do cliente antes de anotar | Must | Se `PERMITIR_SALDO_NEGATIVO=false` e saldo insuficiente → aviso "Saldo indisponível" |
| RF-09 | Coletar tipo e valor de pagamento para pagamento parcial (sem persistir) | Must | `pagar` retorna `OValorPago` e `OTipoPag` ao chamador via parâmetros `out`; `Result=True` se confirmado |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Atomicidade | Fechamento de pedido delegado inteiramente a SPs Firebird — nenhum UPDATE parcial em Delphi | `ufrmPagamento.pas` — chamadas a `PR_FECHAR_PAGAR` e `PR_FECHAR_ANOTAR` via `TFDStoredProc` | 🟢 |
| Segurança | Nenhuma autenticação adicional para fechar pedido — acesso implícito pelo operador logado | Ausência de chamada a `TfrmValidaUsuario` em `ufrmPagamento.pas` | 🟢 |
| Usabilidade | Troco calculado e exibido em tempo real ao alterar valor pago | Campo `edtPago` com evento `OnChange` recalculando exibição | 🟡 |

## Critérios de Aceitação

```gherkin
# RF-03 / RF-04 — Valor e troco
Dado um pedido com total de R$50,00
Quando o operador informa R$60,00 como valor pago
Então o sistema exibe troco de R$10,00
E o pedido é fechado pelo valor de R$50,00 (não R$60,00)

Dado um pedido com total de R$50,00
Quando o operador informa R$30,00 como valor pago
Então o sistema exibe aviso "Valor insuficiente" e não prossegue

# RF-05 — Fechamento como PAGO
Dado um pedido aberto com total > 0
Quando o operador seleciona "Pagar", escolhe tipo "DINHEIRO" e informa valor >= total
Então SP PR_FECHAR_PAGAR é executada
E o pedido tem DTHR_FEXAMENTO preenchida, ANOTAR=false e TP_PAGAMENTO definido
# (o campo PAGO permanece false — não é alterado pela SP)

# RF-06 / RF-07 — Fechamento como ANOTADO
Dado um pedido aberto e um cliente com saldo suficiente
Quando o operador seleciona "Anotar" e escolhe um dependente
Então SP PR_FECHAR_ANOTAR é executada
E o pedido tem ANOTAR=true e um registro é gerado em CADERNETA_CLIENTE

Dado um pedido aberto
Quando o operador seleciona "Anotar" sem escolher dependente
Então o sistema exibe aviso "Informe dependente" e não prossegue

# RF-09 — Pagamento parcial (pagar)
Dado que o chamador invoca TfrmPagamento.pagar com AValorTotal=R$40,00
Quando o operador confirma com tipo "CARTAO" e valor R$40,00
Então o método retorna Result=True, OValorPago=40,00, OTipoPag=id_cartao
E nenhum registro é inserido no banco pelo método pagar
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Fechamento como PAGO via SP (RF-05) | Must | Fluxo principal de receita do clube |
| Fechamento como ANOTADO via SP (RF-06) | Must | Fluxo alternativo essencial — caderneta é o produto central |
| Validações de tipo e valor (RF-02, RF-03) | Must | Integridade financeira — sem validação, SP pode falhar com dados inválidos |
| Coleta de dados para pagamento parcial (RF-09) | Must | Chamado por `pedidos` — contrato de integração |
| Verificação de saldo para anotação (RF-08) | Must | Regra de crédito do clube |
| Exibição de troco (RF-04) | Should | Importante para operação mas sem impacto na persistência |
| Tela de escolha Pagar/Anotar (RF-01) | Must | Gate de entrada para ambos os fluxos |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `ufrmPagamento.pas` | `TfrmPagamento.FecharConta` | 🟢 |
| `ufrmPagamento.pas` | `TfrmPagamento.pagar` | 🟢 |
| `ufrmPagamento.pas` | `TfrmPagamento.btnOkClick` (aba pagar) | 🟢 |
| `ufrmPagamento.pas` | validação de saldo para anotação | 🟢 |
| `Database.sql` | `PR_FECHAR_PAGAR` (linhas 318-333) | 🟢 *(corpo lido na revisão)* |
| `Database.sql` | `PR_FECHAR_ANOTAR` (linhas 297-316) | 🟢 *(corpo lido na revisão)* |

> 🟢 **CORREÇÃO [Revisor] — campo `PAGO` não é usado no fechamento.** Os corpos das SPs foram lidos em `Database.sql`. `PR_FECHAR_PAGAR` faz: (1) `INSERT` em `MOV_PRODUTO` com `PAGAMENTO=true`, `VALOR_TOTAL = -in_valor`, `TIPO_PAGAMENTO=in_tp_pagamento`; (2) `UPDATE PEDIDO SET DTHR_FEXAMENTO=now, ANOTAR=false, TP_PAGAMENTO=in_tp_pagamento`. **Não existe** `SET PAGO=true`. `PR_FECHAR_ANOTAR` faz `INSERT` em `CADERNETA_CLIENTE` e `UPDATE PEDIDO SET DTHR_FEXAMENTO=now, ANOTAR=true, TP_PAGAMENTO=1, FK_CLIENTE, FK_DEPENDENTE, NOME_DEPENDENTE`. O vínculo dos `MOV_PRODUTO` à caderneta é feito pelo trigger `CADERNETA_CLIENTE_AI0` (`Database.sql:545-555`), que ao inserir a caderneta com `FK_PEDIDO` atualiza `mov_produto.fk_caderneta`. **O discriminador pago/anotado é `ANOTAR`, não `PAGO`.**
