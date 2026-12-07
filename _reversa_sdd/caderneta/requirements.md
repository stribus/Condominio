# Caderneta

> Unit: `caderneta` | Arquivo: `uFrmConta.pas` | Classe: `TfrmConta`

## Visão Geral

Tela de visualização e gestão da caderneta (crédito/débito) de um sócio dentro de uma temporada. Exibe os dados do cliente, o extrato de lançamentos (consumo e pagamentos) e os totais (gasto, pago, saldo), e oferece quatro operações: incluir lançamento direto, excluir lançamento (com auditoria), pagar saldo da caderneta e imprimir o extrato. É o ponto de consulta e quitação da "comanda fiada" do clube.

## Responsabilidades

- Carregar e exibir os dados do sócio (`fdqCliente`) e seus dependentes (`fdqDependente`) por `ID_CLIENTE`
- Apresentar o extrato de movimentos da caderneta filtrado por cliente + temporada (`fdqCaderneta`, sobre a view `SALDO_CLIENTE`)
- Exibir os totais consolidados: valor gasto, valor pago e saldo (`fdqTotais`)
- Incluir lançamento direto de produto na caderneta delegando a `TfrmAnotar.anotar`
- Excluir lançamento de consumo via soft delete, exigindo re-autenticação de usuário
- Pagar (quitar) o saldo da caderneta delegando a coleta a `TfrmPagamento.pagar` e persistindo via `PR_PAGAR_CADERNETA_DIRETO`
- Imprimir o extrato da caderneta via FastReport (`frepConta`)
- Manter a tela sincronizada após cada operação mutante (`refreshConta`)

## Regras de Negócio

- Toda operação mutante (incluir, excluir, pagar) roda dentro de uma transação explícita com `Commit`/`Rollback` 🟢 CONFIRMADO (`uFrmConta.pas:148-154,166-173,188-200`)
- Exclusão de lançamento exige re-autenticação: `TfrmValidaUsuario.confirmaUsuario` deve retornar nome não-vazio 🟢 CONFIRMADO (RN-05) (`uFrmConta.pas:141`)
- Somente lançamentos de **consumo** (`ID_MOV_PRODUTO > 0`) podem ser excluídos; lançamentos de pagamento de caderneta **não são excluíveis** 🟢 CONFIRMADO (RN-05) (`uFrmConta.pas:142`)
- A exclusão é **soft delete**: grava `EXCLUIDO=true`, `USER_DEL=<usuario>`, `DATA_HORA_EXC=current_timestamp` — o registro nunca é removido fisicamente 🟢 CONFIRMADO (ADR-002) (`uFrmConta.pas:127-134`)
- O pagamento da caderneta só é persistido se `valorPago > 0` (cancelar ou pagar zero não gera lançamento) 🟢 CONFIRMADO (`uFrmConta.pas:185`)
- O valor proposto para pagamento é o **saldo atual** do cliente (`fdqTotaisSALDO`) 🟢 CONFIRMADO (`uFrmConta.pas:182`)
- O pagamento é persistido pela SP `PR_PAGAR_CADERNETA_DIRETO` (`Database.sql:412-461`), que insere em `CADERNETA_CLIENTE` associando ao **primeiro dependente** do cliente (`select first 1 d.id_dependentes from dependentes d where d.fk_cliente = :in_cliente`) e em `MOV_PRODUTO` com `PAGAMENTO=true`, `VALOR_TOTAL = (:in_valor_total * -1)`, `TIPO_PAGAMENTO=:in_tp_pagamento` 🟢 CONFIRMADO **(corpo da SP lido na revisão)** (ADR-005)
- A inclusão de lançamento direto delega a `TfrmAnotar.anotar`, que valida produto, dependente autorizado e saldo (RN-03) 🟢 CONFIRMADO (`uFrmConta.pas:167`)
- Após qualquer operação, `refreshConta` reabre extrato e totais e posiciona no último lançamento 🟢 CONFIRMADO (`uFrmConta.pas:260-267`)
- O extrato e os totais são sempre escopados por `ID_CLIENTE` + `ID_TEMPORADA` 🟢 CONFIRMADO (`uFrmConta.pas:248-258`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Abrir a caderneta de um cliente em uma temporada via `Editar(owner, AId_Cliente, AIdTemporada)` | Must | Form abre modal; `fdqCliente` carrega o sócio por `ID_CLIENTE`; dependentes carregados; extrato e totais exibidos |
| RF-02 | Exibir extrato de movimentos (consumo e pagamentos) filtrado por cliente + temporada | Must | `fdqCaderneta` lista lançamentos com produto, quantidade, valor, signatário; posiciona no último registro |
| RF-03 | Exibir totais consolidados (gasto, pago, saldo) | Must | `fdqTotais` exibe `VALOR_GASTO`, `VALOR_PAGO`, `SALDO` para o par cliente/temporada |
| RF-04 | Incluir lançamento direto de produto na caderneta | Should | Botão Incluir abre `TfrmAnotar.anotar`; ao confirmar, transação é commitada e extrato atualizado; em erro, rollback |
| RF-05 | Excluir lançamento de consumo com re-autenticação e auditoria | Must | Exclusão só prossegue se `confirmaUsuario` retorna nome **e** `ID_MOV_PRODUTO > 0`; grava `EXCLUIDO/USER_DEL/DATA_HORA_EXC`; extrato atualizado |
| RF-06 | Bloquear exclusão de lançamentos de pagamento | Must | Lançamento com `ID_MOV_PRODUTO = 0` (pagamento) não é excluído mesmo com usuário autenticado |
| RF-07 | Pagar (quitar) o saldo da caderneta | Must | Botão Pagar abre `TfrmPagamento.pagar` com o saldo pré-proposto; se confirmado e `valorPago > 0`, executa `PR_PAGAR_CADERNETA_DIRETO`; extrato atualizado |
| RF-08 | Não persistir pagamento quando cancelado ou valor zero | Must | `pagar` retorna `False` **ou** `valorPago = 0` → nenhum registro inserido; nenhuma transação efetivada |
| RF-09 | Imprimir o extrato da caderneta | Could | Botão Relatório atualiza dados, posiciona no primeiro registro e abre `frepConta.ShowReport` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Integridade transacional | Cada operação mutante usa `StartTransaction`/`Commit` com `Rollback` em exceção; nenhuma escrita fora de transação | `uFrmConta.pas:148-154,166-173,187-200` | 🟢 |
| Segurança | Exclusão de lançamento exige re-autenticação explícita por usuário cadastrado | `uFrmConta.pas:141` (`confirmaUsuario`) | 🟢 |
| Auditabilidade | Soft delete preserva o registro e grava autor e timestamp da exclusão | `uFrmConta.pas:127-134`; ADR-002 | 🟢 |
| Segurança | Comando de exclusão montado via interpolação de string (`AppendFormat` com `%s`/`%d`) — `usuario` provém de `confirmaUsuario` (nome de usuário) e o id é inteiro; superfície de injeção limitada mas não parametrizada | `uFrmConta.pas:126-134,145-146` | 🟡 |

> Inferido a partir do código. Validar com equipe de operações.

## Critérios de Aceitação

```gherkin
# RF-01 / RF-02 / RF-03 — Abertura e exibição
Dado um cliente existente e uma temporada
Quando o operador abre a caderneta via Editar(owner, idCliente, idTemporada)
Então os dados do cliente são exibidos
E o extrato lista os lançamentos da temporada, posicionado no último
E os totais (gasto, pago, saldo) são exibidos

# RF-05 — Exclusão com autenticação
Dado um lançamento de consumo selecionado (ID_MOV_PRODUTO > 0)
Quando o operador clica em Excluir e autentica um usuário válido
Então o lançamento recebe EXCLUIDO=true, USER_DEL=<usuario>, DATA_HORA_EXC=agora
E o extrato é atualizado sem o item excluído

Dado um lançamento de consumo selecionado
Quando o operador clica em Excluir e cancela a autenticação (usuário vazio)
Então nenhuma alteração é persistida

# RF-06 — Pagamento não é excluível
Dado um lançamento de pagamento selecionado (ID_MOV_PRODUTO = 0)
Quando o operador clica em Excluir e autentica um usuário válido
Então o lançamento NÃO é excluído

# RF-07 / RF-08 — Pagamento da caderneta
Dado um cliente com saldo a quitar
Quando o operador clica em Pagar, confirma com um tipo de pagamento e valor > 0
Então PR_PAGAR_CADERNETA_DIRETO é executada com (IN_CLIENTE, IN_TP_PAGAMENTO, IN_TEMPORADA, IN_VALOR_TOTAL=valorPago)
E um lançamento de pagamento (VALOR_TOTAL negativo) aparece no extrato

Dado o diálogo de pagamento aberto
Quando o operador cancela, ou confirma com valor 0
Então nenhum lançamento é inserido

# RF-04 — Inclusão direta
Dado a caderneta aberta
Quando o operador clica em Incluir e confirma um produto em TfrmAnotar
Então a transação é commitada e o novo lançamento aparece no extrato
E, em caso de exceção, a transação é revertida (rollback)
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Exibir extrato + totais (RF-02, RF-03) | Must | Função primária da tela — consulta da posição financeira do sócio |
| Pagar saldo via SP (RF-07) | Must | Fluxo de receita: quitação da caderneta |
| Exclusão com auditoria (RF-05, RF-06) | Must | Integridade financeira e rastreabilidade (ADR-002) |
| Não persistir pagamento inválido (RF-08) | Must | Evita lançamentos espúrios na caderneta |
| Abertura da tela (RF-01) | Must | Gate de entrada para todos os fluxos |
| Inclusão direta (RF-04) | Should | Importante, mas alternativa ao consumo via mesa (`TfrmAnotar`) |
| Impressão do extrato (RF-09) | Could | Apoio operacional; não afeta persistência |

> Prioridade inferida por frequência de chamada e posição na cadeia de dependências.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `uFrmConta.pas` | `TfrmConta.Editar` (class function) | 🟢 |
| `uFrmConta.pas` | `TfrmConta.refreshConta` | 🟢 |
| `uFrmConta.pas` | `TfrmConta.btn_incluirClick` | 🟢 |
| `uFrmConta.pas` | `TfrmConta.btn_excluirClick` | 🟢 |
| `uFrmConta.pas` | `TfrmConta.btn_pagarClick` | 🟢 |
| `uFrmConta.pas` | `TfrmConta.btn_relatorioClick` | 🟢 |
| `uFrmConta.pas` | `fdqCadernetaBeforeOpen` / `fdqTotaisBeforeOpen` | 🟢 |
| `Database.sql` | `PR_PAGAR_CADERNETA_DIRETO` (412-461) | 🟢 *(corpo lido na revisão)* |
| `Database.sql` | view `SALDO_CLIENTE` (264-288, fonte de `fdqCaderneta`) | 🟢 *(DDL lido; saldo positivo = dívida)* |
