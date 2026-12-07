# Dicionário de Dados — pCondominios

> Gerado pelo Archaeologist em 2026-06-28  
> Fonte: `Database.sql` + análise dos arquivos `.pas`  
> 🟢 CONFIRMADO | 🟡 INFERIDO | 🔴 LACUNA

---

## Tabelas

### CLIENTE

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID_CLIENTE` | BIGINT (IDENTITY) | sim | auto | Chave primária |
| `CODIGO` | BIGINT | sim | 0 | Código de negócio sequencial (MAX+1) |
| `NOME` | VARCHAR(150) | sim | — | Nome do cliente/sócio. Único na tabela. |
| `ENDERECO` | VARCHAR(150) | não | — | Endereço do cliente |
| `CONTATO` | VARCHAR(150) | não | — | Telefone/contato |
| `OBS` | BLOB TEXT | não | — | Observações livres |
| `PERMITIR_SALDO_NEGATIVO` | BOOLEAN | sim | true | Permite que cliente tenha saldo devedor acima do disponível |
| `ATIVO` | BOOLEAN | sim | true | Indica se cliente está ativo |

**Constraint:** PK_CLIENTE (ID_CLIENTE)  
**Unicidade lógica:** NOME (verificada em código, sem UNIQUE constraint no DDL)

---

### DEPENDENTES

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID_DEPENDENTES` | BIGINT (IDENTITY) | sim | auto | Chave primária |
| `CODIGO` | BIGINT | sim | 0 | Código sequencial do dependente |
| `NOME` | VARCHAR(150) | sim | — | Nome do dependente |
| `FK_CLIENTE` | BIGINT | sim | — | FK → CLIENTE.ID_CLIENTE (CASCADE) |
| `FONE` | VARCHAR(150) | não | — | Telefone do dependente |
| `OBS` | BLOB TEXT | não | — | Observações |
| `PERMITIR_RETIRAR` | BOOLEAN | sim | true | Autoriza o dependente a retirar produtos na caderneta |

**Constraint:** PK_DEPENDENTES, FK_DEPENDENTES_CLIENTES (CASCADE DELETE/UPDATE)

---

### USUARIOS

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID` | BIGINT | sim | 0 | Chave primária (não é IDENTITY — gerado manualmente) |
| `NOME` | VARCHAR(150) | sim | — | Nome de usuário. Único. |
| `PWD` | VARCHAR(255) | sim | — | Senha em hash MD5 |
| `HABILITADO` | BOOLEAN | sim | true | Usuário está habilitado |

**Constraint:** PK_USUARIOS (ID), UNQ1_USUARIOS (NOME)

---

### MESA

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID_MESA` | BIGINT (IDENTITY) | sim | auto | Chave primária |
| `CODIGO` | BIGINT | sim | 0 | Código de negócio (MAX+1) |
| `DESCRICAO` | VARCHAR(150) | sim | — | Nome/identificação da mesa |
| `LEFT` | INTEGER | não | — | Posição X na tela (layout visual) |
| `TOP` | INTEGER | não | — | Posição Y na tela (layout visual) |
| `TAMANHO` | INTEGER | não | — | Tamanho visual da mesa |
| `IMAGEM` | BLOB BINARY | não | — | Imagem customizada da mesa |
| `ATIVA` | BOOLEAN | sim | true | Mesa está disponível para uso |

**Constraint:** PK_MESA (ID_MESA)

---

### TEMPORADAS

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID_TEMPORADAS` | BIGINT (IDENTITY) | sim | auto | Chave primária |
| `COD_TEMP` | SMALLINT | sim | — | Código da temporada (sequencial, MAX+1) |
| `PERIODO_INICIAL` | DATE | sim | current_date | Data de início da temporada |
| `PERIODO_FINAL` | DATE | não | — | Data de fim (null = temporada ainda aberta) |
| `DESCRICAO` | VARCHAR(150) | sim | — | Descrição/nome da temporada (geralmente o ano) |
| `ATIVO` | BOOLEAN | sim | false | Apenas uma temporada deve estar ATIVO=true por vez |

**Constraint:** PK_TEMPORADAS (ID_TEMPORADAS)  
**Regra:** Apenas uma temporada ativa por vez — controlado por trigger do banco.

---

### TIPO_PAGAMENTO

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID` | INTEGER (IDENTITY) | sim | auto | Chave primária |
| `DESCRICAO` | VARCHAR(150) | sim | — | Nome do tipo (ex: DINHEIRO, CHEQUE, CARTAO_C, ANOTAR) |
| `ATIVO` | BOOLEAN | sim | true | Tipo disponível para uso |

**Valores conhecidos (inferidos dos relatórios):** DINHEIRO, CHEQUE, CREDITO (CARTAO_C), DEBITO (CARTAO_D), DESCONTO, ANOTAR

---

### PRODUTOS

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID_RODUTOS` | BIGINT (IDENTITY) | sim | auto | Chave primária (typo no nome: "RODUTOS") |
| `CODIGO` | BIGINT | sim | 0 | Código de negócio (MAX+1 por temporada) |
| `FK_TEMPORADA` | BIGINT | sim | 0 | FK → TEMPORADAS.ID_TEMPORADAS (CASCADE) |
| `NOME` | VARCHAR(150) | sim | — | Nome do produto |
| `VALOR_UNI` | NUMERIC(15,4) | sim | — | Valor unitário com 4 casas decimais |

**Constraint:** PK_PRODUTOS, UK_NOME_TEMPORADA (FK_TEMPORADA, NOME), UK_PRODUTO_TEMPORADA (CODIGO, FK_TEMPORADA)  
**Regra:** Código e Nome únicos dentro de cada temporada.

---

### PEDIDO

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID_PEDIDO` | BIGINT (IDENTITY) | sim | auto | Chave primária |
| `FK_TEMPORADA` | BIGINT | sim | — | FK → TEMPORADAS (CASCADE) |
| `DTHR_ABERTURA` | TIMESTAMP | sim | current_timestamp | Quando o pedido foi aberto |
| `DTHR_FEXAMENTO` | TIMESTAMP | não | null | Quando fechado (null = pedido aberto) [typo: FEXAMENTO] |
| `FK_MESA` | BIGINT | não | — | FK → MESA (CASCADE). Null se lançamento direto. |
| `FK_DEPENDENTE` | BIGINT | não | — | FK → DEPENDENTES (SET NULL) |
| `DESCONTO` | BOOLEAN | sim | true | Aplica desconto no pedido |
| `VALOR_DESCONTO` | NUMERIC(15,2) | sim | 0 | Valor do desconto |
| `PAGO` | BOOLEAN | sim | false | Pedido foi pago no balcão |
| `FK_CLIENTE` | BIGINT | não | — | FK → CLIENTE (CASCADE) |
| `NOME_DEPENDENTE` | VARCHAR(150) | não | — | Nome do dependente (snapshot, desnormalizado) |
| `ANOTAR` | BOOLEAN | sim | false | Pedido foi anotado na caderneta |
| `TP_PAGAMENTO` | INTEGER | não | — | FK → TIPO_PAGAMENTO (SET NULL) |

**Constraint:** PK_PEDIDO + múltiplas FKs

---

### MOV_PRODUTO

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID_MOV_PRODUTO` | BIGINT (IDENTITY) | sim | auto | Chave primária |
| `FK_PEDIDO` | BIGINT | não | — | FK → PEDIDO (CASCADE) |
| `FK_PRODUTO` | BIGINT | não | — | FK → PRODUTOS (CASCADE). Null para lançamentos de pagamento. |
| `QUANTIDADE` | NUMERIC(15,4) | sim | 1 | Quantidade do produto |
| `PAGAMENTO` | BOOLEAN | sim | false | true = é um lançamento de pagamento (VALOR negativo) |
| `VALOR_TOTAL` | NUMERIC(15,2) | sim | 0 | Valor total. Negativo quando PAGAMENTO=true. |
| `FK_CADERNETA` | BIGINT | não | — | FK → CADERNETA_CLIENTE (SET NULL) |
| `DATA_HORA` | TIMESTAMP | sim | current_timestamp | Data/hora do lançamento |
| `TIPO_PAGAMENTO` | INTEGER | não | — | FK → TIPO_PAGAMENTO (CASCADE). Para lançamentos de pagamento. |
| `EXCLUIDO` | BOOLEAN | sim | false | Soft delete |
| `USER_DEL` | VARCHAR(150) | não | — | Usuário que fez a exclusão lógica |
| `DIA_MOV` | DATE | não | — | Data do movimento (sem hora, para agrupamentos) |
| `DATA_HORA_EXC` | TIMESTAMP | não | — | Timestamp da exclusão lógica |

**Regra semântica:** `VALOR_TOTAL` é negativo quando `PAGAMENTO=true`. A view `SALDO_CLIENTE` usa `SUM(valor_total)` para calcular saldo (positivo = crédito, negativo = débito).

---

### CADERNETA_CLIENTE

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID_CADERNETA` | BIGINT (IDENTITY) | sim | auto | Chave primária |
| `DTHR_LANCAMENTO` | TIMESTAMP | sim | current_timestamp | Data/hora do lançamento |
| `FK_CLIENTE` | BIGINT | sim | — | FK → CLIENTE (CASCADE) |
| `FK_DEPENDENTE` | BIGINT | sim | — | FK → DEPENDENTES (SET NULL) |
| `FK_PEDIDO` | BIGINT | não | — | FK → PEDIDO (CASCADE). Null para pagamentos diretos. |
| `FK_TEMPORADA` | BIGINT | não | — | FK → TEMPORADAS (sem restrição no DDL) |

**Regra:** Cada entrada de caderneta referencia um ou mais MOV_PRODUTO via `FK_CADERNETA`.

---

### ENTRADA_SAIDA

| Campo | Tipo | Obrigatório | Padrão | Descrição |
|-------|------|-------------|--------|-----------|
| `ID` | BIGINT | sim | 0 | Chave primária (não é IDENTITY) |
| `DESCRICAO` | VARCHAR(150) | sim | — | Descrição da movimentação |
| `VALOR` | NUMERIC(15,2) | sim | — | Valor absoluto (sempre positivo) |
| `TIPO` | INTEGER | sim | — | 1 = entrada, -1 = saída |
| `DATA_HORA` | TIMESTAMP | não | current_timestamp | Timestamp do lançamento |
| `EXCLUIDO` | BOOLEAN | sim | false | Soft delete (UI de exclusão não implementada) |
| `USER_DEL` | VARCHAR(150) | não | — | Usuário que excluiu |
| `DATA_HORA_EXC` | TIMESTAMP | não | — | Timestamp da exclusão |
| `FK_TEMPORADA` | BIGINT | sim | — | FK → TEMPORADAS (CASCADE) |

---

### CONFIGURACOES

| Campo | Tipo | Obrigatório | Descrição |
|-------|------|-------------|-----------|
| `ID` | INTEGER (IDENTITY) | sim | Chave primária |
| `NOME` | VARCHAR(150) | sim | Nome da configuração (chave) |
| `TIPO_CAMPO` | VARCHAR(10) | sim | Tipo do valor: BIGINT/BOOLEAN/VARCHAR/NUMERIC/TIMESTAMP/BLOB |
| `T_BIGINT` | BIGINT | não | Valor quando tipo=BIGINT |
| `T_BOOLEAN` | BOOLEAN | não | Valor quando tipo=BOOLEAN |
| `T_VARCHAR` | VARCHAR(255) | não | Valor quando tipo=VARCHAR |
| `T_NUMERIC` | NUMERIC(15,2) | não | Valor quando tipo=NUMERIC |
| `T_TIMESTAMP` | TIMESTAMP | não | Valor quando tipo=TIMESTAMP |
| `T_BLOB` | BLOB BINARY | não | Valor quando tipo=BLOB |

🟡 INFERIDO — Padrão EAV (Entity-Attribute-Value) para configurações genéricas. A coluna `TIPO_CAMPO` indica qual coluna `T_*` contém o valor real.

---

### Tabelas de Auditoria (IBE$LOG_*)

Geradas automaticamente por trigger de auditoria (produto IBExpert ou similar):

| Tabela | Propósito |
|--------|-----------|
| `IBE$LOG_TABLES` | Registro de cada operação (tabela, operação I/U/D, usuário, timestamp) |
| `IBE$LOG_FIELDS` | Valores antes/depois para campos simples |
| `IBE$LOG_BLOB_FIELDS` | Valores antes/depois para campos BLOB |
| `IBE$LOG_KEYS` | Chaves primárias dos registros afetados |

---

## Views

### MESA_PEDIDO

Combina MESA com o pedido aberto na temporada ativa:

| Campo | Origem | Descrição |
|-------|--------|-----------|
| `ID_MESA` | MESA | ID da mesa |
| `CODIGO` | MESA | Código da mesa |
| `DESCRICAO` | MESA | Nome da mesa |
| `ATIVA` | MESA | Mesa ativa |
| `ID_PEDIDO` | PEDIDO | Pedido aberto (null se sem pedido) |
| `FK_TEMPORADA` | PEDIDO | Temporada do pedido |
| `DTHR_ABERTURA` | PEDIDO | Abertura do pedido |
| `DTHR_FEXAMENTO` | PEDIDO | Fechamento (null = aberto) |
| `FK_DEPENDENTE` | PEDIDO | Dependente vinculado |
| `DESCONTO` | PEDIDO | Flag de desconto |
| `VALOR_DESCONTO` | PEDIDO | Valor do desconto |
| `PAGO` | PEDIDO | Flag pago |
| `NOME_DEPENDENTE` | PEDIDO | Nome do dependente (snapshot) |
| `ANOTAR` | PEDIDO | Flag anotado |
| `NOME` | CLIENTE | Nome do cliente |
| `COD_CLIENTE` | CLIENTE | Código do cliente |
| `ID_CLIENTE` | CLIENTE | ID do cliente |
| `TP_PAGAMENTO` | PEDIDO | Tipo de pagamento |
| `TOTAL` | calculado | `SUM(mov_produto.valor_total)` do pedido |

**Filtro:** apenas pedidos com `DTHR_FEXAMENTO IS NULL` na temporada com `ATIVO=true`.

---

### SALDO_CLIENTE

Visão acumulada do saldo do cliente por temporada:

| Campo | Descrição |
|-------|-----------|
| `ID_CADERNETA` | ID do lançamento |
| `DTHR_LANCAMENTO` | Data/hora |
| `FK_TEMPORADA` | Temporada |
| `FK_CLIENTE` | Cliente |
| `FK_DEPENDENTE` | Dependente |
| `ID_MOV_PRODUTO` | Movimentação vinculada |
| `FKS` | FK composto: ID do produto ou `'T' + tipo_pagamento` |
| `QUANTIDADE` | Quantidade consumida |
| `PAGAMENTO` | true = lançamento de pagamento |
| `VALOR_TOTAL` | Valor do lançamento (negativo = pagamento) |
| `SALDO` | Saldo acumulado por cliente na temporada (window function SUM OVER PARTITION BY) |
| `TOTAL_PEDIDO` | Total acumulado do pedido (window function SUM OVER PARTITION BY pedido) |

---

### VENDAS_ACOMULADO

Delegada à stored procedure `PR_VENDAS_ACOMULADO` (🟢 **presente no DDL — `Database.sql:463-520`**; a nota anterior "não presente no DDL extraído" estava incorreta [Revisor]):

| Campo | Descrição |
|-------|-----------|
| `DIA_MOV` | Dia |
| `ANTERIOR` | Saldo anterior |
| `VENDAS` | Total vendido |
| `PAGAMENTOS` | Total recebido |
| `ARECEBER` | Saldo a receber |
| `VENDAS_ACOM` | Vendas acumuladas |

---

## Stored Procedures

### PR_FECHAR_PAGAR

```sql
IN: in_pedido INTEGER, in_tp_pagamento INTEGER, in_valor DECIMAL(15,2)
```
1. INSERT em MOV_PRODUTO: pagamento=true, valor_total = `-in_valor`, tipo_pagamento = in_tp_pagamento
2. UPDATE PEDIDO: DTHR_FEXAMENTO=now, ANOTAR=false, TP_PAGAMENTO=in_tp_pagamento

---

### PR_FECHAR_ANOTAR

```sql
IN: in_pedido INTEGER, in_cliente INTEGER, in_dependente INTEGER, in_desc_dependente VARCHAR(150)
```
1. INSERT em CADERNETA_CLIENTE vinculando pedido ao cliente/dependente
2. UPDATE PEDIDO: DTHR_FEXAMENTO=now, ANOTAR=true, TP_PAGAMENTO=1, FK_CLIENTE, FK_DEPENDENTE, NOME_DEPENDENTE

---

### PR_LANCAR_CADERNETA_DIRETO

```sql
IN: in_dthr_lancamento TIMESTAMP, in_cliente INTEGER, in_dependente INTEGER,
    in_desc_dependente VARCHAR(150), in_temporada INTEGER, in_produto INTEGER,
    in_quant NUMERIC(15,4), in_valor_total NUMERIC(15,4)
```
1. INSERT em PEDIDO (aberto e fechado no mesmo timestamp, ANOTAR=true, TP_PAGAMENTO=1)
2. INSERT em MOV_PRODUTO vinculando ao pedido
3. INSERT em CADERNETA_CLIENTE vinculando ao cliente/dependente/pedido/temporada

---

### PR_PAGAR_CADERNETA_DIRETO

```sql
IN: in_dthr_lancamento TIMESTAMP, in_cliente INTEGER, in_tp_pagamento INTEGER,
    in_temporada INTEGER, in_valor_total NUMERIC(15,4)
```
1. INSERT em CADERNETA_CLIENTE (busca primeiro dependente do cliente)
2. INSERT em MOV_PRODUTO: pagamento=true, valor_total = `-in_valor_total`, FK_CADERNETA, TIPO_PAGAMENTO

---

## Generators / Sequences

| Generator | Uso | Confiança |
|-----------|-----|-----------|
| `gen_pedido` | IDs de PEDIDO — `ufrmManutencaoMesa.pas:356` (`genNextId('gen_pedido')`) | 🟢 |
| `gen_mov_produto` | IDs de MOV_PRODUTO — usado pelas SPs e pelo trigger `MOV_PRODUTO_BI0` (`Database.sql:628-633`) | 🟢 |
| `GEN_PRODUTO` / `gen_produto` | IDs de PRODUTOS — `ufrmCadProdutos.pas:86`, `ufrmMain.pas:553` | 🟢 |
| `gen_usuarios_id` | IDs de USUARIOS — trigger `USUARIOS_BI` (`Database.sql:621-626`) | 🟢 |
| `gen_ENTRADA_SAIDA_id` | IDs de ENTRADA_SAIDA — trigger `ENTRADA_SAIDA_BI` (`Database.sql:635-639`) | 🟢 |
| `GEN_TEMPORADAS` | IDs de TEMPORADAS (citado em código) | 🟡 |
| `UpdateOptions.GeneratorName` (gen do cliente) | IDs de CLIENTE — `ufrmCadClientes.pas:180`; nome no `.dfm` | 🟡 |
| identity columns | demais PKs com `GENERATED BY DEFAULT AS IDENTITY` (CLIENTE, DEPENDENTES, MESA, TEMPORADAS, TIPO_PAGAMENTO, PRODUTOS, PEDIDO, MOV_PRODUTO, CADERNETA_CLIENTE, CONFIGURACOES) | 🟢 |

> ⚠️ **Achado [Revisor] — risco de colisão de PK em MOV_PRODUTO.** `ufrmManutencaoMesa.pas:322` gera o ID de `MOV_PRODUTO` com `dtmcon.genNextId('GEN_PRODUTO')` — ou seja, usa o generator de **PRODUTOS**, não `gen_mov_produto`. Já as SPs e o trigger `MOV_PRODUTO_BI0` usam `gen_mov_produto`. Dois generators independentes alimentando a mesma PK podem, em teoria, colidir. Validar com o usuário se é intencional (ver `_reversa_sdd/questions.md`).

---

## Triggers (Adendo do Revisor)

> 🟢 Lidos diretamente de `Database.sql` na revisão. **A versão original do dicionário documentava apenas os triggers de auditoria `IBE$LOG_*` e omitia todos os triggers de negócio abaixo** — são essenciais para a reimplementação.

| Trigger | Tabela/View | Momento | Função | Linhas |
|---------|-------------|---------|--------|--------|
| `TR_TEMPOR_ATIVO` | TEMPORADAS | AFTER INSERT OR UPDATE | Se `new.ativo`, desativa todas as outras temporadas (garante unicidade de ativa) | 522-534 |
| `TR_TEMPOR_DATA_FIM` | TEMPORADAS | AFTER INSERT | Fecha a temporada anterior em aberto: `periodo_final = new.periodo_inicial − 1 dia` | 536-543 |
| `CADERNETA_CLIENTE_AI0` | CADERNETA_CLIENTE | AFTER INSERT | Se `new.fk_pedido` não nulo, vincula os `MOV_PRODUTO` do pedido à caderneta (`fk_caderneta`) | 545-555 |
| `CADERNETA_CLIENTE_BIU0` | CADERNETA_CLIENTE | BEFORE INSERT OR UPDATE | Se `fk_temporada` nula, deriva da temporada do pedido ou da temporada ativa | 557-586 |
| `MESA_PEDIDO_BI0` | VIEW MESA_PEDIDO | BEFORE INSERT OR UPDATE | View **atualizável**: `update or insert into pedido ... matching (id_pedido)` — escritas na view propagam para PEDIDO | 588-619 |
| `USUARIOS_BI` | USUARIOS | BEFORE INSERT | Gera `id` via `gen_usuarios_id` quando nulo | 621-626 |
| `MOV_PRODUTO_BI0` | MOV_PRODUTO | BEFORE INSERT | Gera `id_mov_produto` via `gen_mov_produto` quando nulo | 628-633 |
| `ENTRADA_SAIDA_BI` | ENTRADA_SAIDA | BEFORE INSERT | Gera `id` via `gen_ENTRADA_SAIDA_id` quando nulo | 635-639 |

> 🟢 **`TIPO_PAGAMENTO` id=5 = DESCONTO** — confirmado por `PR_VENDAS_ACOMULADO` (`Database.sql:483-484`), que trata `tipo_pagamento = 5` como desconto. Refina a lista "inferida" de `TIPO_PAGAMENTO`.
