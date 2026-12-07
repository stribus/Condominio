# domain.md — Glossário e Regras de Domínio

> Sistema: pCondominios — Gestão do restaurante do Condomínio de Veraneio
> Gerado pelo Detective em 2026-06-28

---

## Glossário de Domínio

| Termo | Definição de domínio |
|-------|---------------------|
| **Temporada** | Período de operação do restaurante (geralmente um ano). Toda a movimentação financeira, produtos e pedidos são escoped por temporada. Apenas uma temporada pode estar ativa por vez. |
| ** Cliente** | Membro do restaurante. Possui uma caderneta de crédito/débito pessoal. Pode ter dependentes autorizados a consumir em seu nome. |
| **Dependente** | Familiar ou autorizado do cliente. Pode ou não ter permissão de retirada (`PERMITIR_RETIRAR`). É identificado na caderneta do titular. |
| **Mesa** | Ponto físico de atendimento do restaurante (mesa de bar/restaurante, espaço reservado). Pode ter posição e tamanho configuráveis para exibição em planta baixa. |
| **Pedido** | Comanda/aba aberta em uma mesa. Acumula produtos consumidos até ser fechado. Pode ser fechado como PAGO (dinheiro/cartão) ou ANOTADO (caderneta). |
| **Produto** | Item do cardápio disponível para consumo na temporada ativa. Preço definido por temporada. |
| **Caderneta** | Livro de crédito/débito por cliente. Equivalente a uma "comanda fiada" — o cliente consome e paga ao final da temporada. |
| **Saldo** | Posição financeira atual do cliente na caderneta. Saldo positivo = cliente deve dinheiro ao restaurante. Saldo negativo = restaurante deve dinheiro ao cliente (crédito). |
| **Lançamento direto** | Inclusão de produto na caderneta sem passar por mesa (ex.: retirada no balcão, serviço pontual). Via `TfrmAnotar`. |
| **Entrada** | Receita avulsa do restaurante não vinculada a pedido (ex.: taxa de admissão, aluguel de espaço). `TIPO = 1`. |
| **Saída** | Despesa avulsa do restaurante (ex.: compra de insumos). `TIPO = -1`. |
| **Fechamento de conta** | Processo de encerrar um pedido em aberto. Pode resultar em pagamento imediato ou anotação na caderneta. |
| **Pagamento parcial** | Pagamento de itens selecionados de um pedido sem fechar a comanda. Gera registro com `PAGAMENTO=true` e `VALOR_TOTAL` negativo. |
| **Desconto** | Tipo especial de pagamento parcial onde o valor é abatido sem recebimento. Disponível como `TIPO_PAGAMENTO` na lista de tipos. |
| **Tipo de pagamento** | Modalidade de recebimento: dinheiro, cartão débito, cartão crédito, Pix, caderneta, desconto — conforme tabela `TIPO_PAGAMENTO`. |

---

## Regras de Negócio

### RN-01 — Unicidade de temporada ativa 🟢 CONFIRMADO
> Apenas uma temporada pode ter `ATIVO = true` por vez.
> **Mecanismo:** trigger de banco de dados (não código Delphi). O método `desativaOutrasTemporadas` em `UfrmCadTemporada` é um stub vazio — a regra foi migrada integralmente para o banco.
> **Risco:** se o trigger for removido, o sistema permite múltiplas temporadas ativas sem aviso.

### RN-02 — Pedido criado lazily 🟢 CONFIRMADO
> O registro de PEDIDO no banco só é criado quando o primeiro produto é adicionado à mesa.
> **Mecanismo:** `getPedidoId()` verifica `fdqPedido.FieldByName('ID_PEDIDO').IsNull`; se nulo, chama `genNextId('gen_pedido')`.
> **Consequência:** uma mesa pode estar em modo edição sem gerar PEDIDO no banco — cancelar antes de adicionar qualquer produto não deixa rastro.

### RN-03 — Saldo negativo configurável por cliente 🟢 CONFIRMADO
> O campo `PERMITIR_SALDO_NEGATIVO` em CLIENTE controla se o cliente pode acumular débito além do saldo disponível.
> **Padrão:** `true` ao criar cliente — todos os clientes podem ter saldo negativo por padrão.
> **Validação:** `(saldo + total) > 0` bloqueado apenas quando `PERMITIR_SALDO_NEGATIVO = false`.
> **Atenção:** a condição é "maior que zero" — um saldo exatamente zero não é bloqueado.

### RN-04 — Dependente como proxy de consumo 🟢 CONFIRMADO
> Todo pedido registra o dependente consumidor (não só o titular). `PEDIDO.FK_DEPENDENTE` e `PEDIDO.NOME_DEPENDENTE` (snapshot desnormalizado).
> **Rationale inferido:** o restaurante precisa saber quem de cada família estava presente e consumiu.
> **Nota:** `NOME_DEPENDENTE` é um snapshot — se o nome do dependente for alterado depois, o histórico preserva o nome original.

### RN-05 — Soft delete com autenticação de usuário 🟢 CONFIRMADO
> Exclusão de lançamentos de caderneta requer re-autenticação de qualquer usuário cadastrado.
> **Mecanismo:** `TfrmValidaUsuario.confirmaUsuario()` retorna string vazia se cancelado; se retornar nome, o delete prossegue.
> **Campos de auditoria:** `EXCLUIDO=true`, `USER_DEL=nome_usuario`, `DATA_HORA_EXC=now`.
> **Restrição:** apenas lançamentos com `ID_MOV_PRODUTO > 0` podem ser excluídos (pagamentos de caderneta não são excluíveis).

### RN-06 — Pagamento parcial não fecha pedido 🟢 CONFIRMADO
> Pagamento parcial insere um item especial em `MOV_PRODUTO` com `PAGAMENTO=true` e `VALOR_TOTAL` negativo.
> O pedido permanece aberto — os itens pagos continuam visíveis (marcados em verde no grid).
> **Consequência:** o total exibido na tela já desconta os pagamentos parciais realizados.

### RN-07 — Produtos escopados por temporada 🟢 CONFIRMADO
> Código e nome de produto são únicos **dentro de cada temporada** — o mesmo produto pode existir com preços diferentes em temporadas distintas.
> **Mecanismo:** constraints `UK_NOME_TEMPORADA` e `UK_PRODUTO_TEMPORADA` no banco.

### RN-08 — Administrador por senha hardcoded 🟡 INFERIDO
> Criação de usuários requer a senha `'xcontrole1983'` — não há tabela de permissões ou papel de administrador.
> **Inferência:** o sistema foi desenvolvido para uso por uma pessoa de confiança — a senha hardcoded é um controle de acesso operacional, não arquitetural.

### RN-09 — Troco apenas informativo 🟢 CONFIRMADO
> Quando o valor pago excede o total do pedido, o sistema exibe o troco (`(total - pago) × -1`) mas não o armazena.
> O pedido é fechado pelo valor total consumido, não pelo valor recebido.

### RN-10 — Relatórios reconectam ao embedded no startup 🟢 CONFIRMADO
> `dtmRelatorios.AfterConstruction()` reconecta programaticamente todos os FDQuery ao `dtmcon.conexao`.
> **Motivo:** Firebird Embedded requer que todos os componentes FireDAC usem exatamente a mesma instância de `TFDConnection`. O Designer de Forms do Delphi não consegue expressar essa restrição em tempo de design — a reconexão em runtime é a solução adotada.

### RN-11 — Senha MD5 sem salt, sem rotação 🔴 LACUNA
> Senhas armazenadas como `THashMD5.GetHashString(password)`.
> **Risco:** vulnerável a rainbow tables. Sem mecanismo de rotação de senha. Sem bloqueio por tentativas.
> **Inferência de contexto:** sistema desktop single-user em rede local fechada — o risco foi aceito implicitamente pela natureza do deployment.

### RN-12 — Campo com typo no banco 🟡 INFERIDO
> A chave primária da tabela PRODUTOS é `ID_RODUTOS` (falta o 'P'). Provavelmente um erro de digitação original que nunca foi corrigido para evitar migration de dados.

---

## Invariantes de sistema

| Invariante | Onde aplicada |
|-----------|--------------|
| `DTHR_FEXAMENTO IS NULL` ↔ pedido aberto | VIEW `MESA_PEDIDO`, consultas de mesa |
| `ATIVO = true` (temporada) ↔ somente uma | Trigger de banco |
| `VALOR_TOTAL < 0` ↔ `PAGAMENTO = true` | Convenção implícita em `MOV_PRODUTO` |
| `TIPO = 1` ↔ entrada; `TIPO = -1` ↔ saída | `ENTRADA_SAIDA` — sem enum formal |
| `EXCLUIDO = false` ↔ registro válido para relatórios | Soft delete em `MOV_PRODUTO` e `ENTRADA_SAIDA` |
