# ERD Completo — pCondominios

> Gerado pelo Architect em 2026-06-28

```mermaid
erDiagram
    TEMPORADAS {
        bigint ID_TEMPORADAS PK
        smallint COD_TEMP UK
        date PERIODO_INICIAL
        date PERIODO_FINAL
        varchar DESCRICAO
        boolean ATIVO
    }

    USUARIOS {
        bigint ID PK
        varchar NOME
        varchar PWD
        boolean HABILITADO
    }

    TIPO_PAGAMENTO {
        bigint ID PK
        smallint CODIGO UK
        varchar DESCRICAO
        boolean ATIVO
    }

    CLIENTE {
        bigint ID_CLIENTE PK
        bigint CODIGO UK
        varchar NOME UK
        varchar ENDERECO
        varchar CONTATO
        blob OBS
        boolean PERMITIR_SALDO_NEGATIVO
        boolean ATIVO
    }

    DEPENDENTES {
        bigint ID_DEPENDENTES PK
        bigint CODIGO
        varchar NOME
        bigint FK_CLIENTE FK
        varchar FONE
        blob OBS
        boolean PERMITIR_RETIRAR
    }

    MESA {
        bigint ID_MESA PK
        bigint CODIGO UK
        varchar DESCRICAO UK
        integer LEFT
        integer TOP
        integer TAMANHO
        blob IMAGEM
        boolean ATIVA
    }

    PRODUTOS {
        bigint ID_RODUTOS PK
        bigint CODIGO
        bigint FK_TEMPORADA FK
        varchar NOME
        numeric VALOR_UNI
    }

    PEDIDO {
        bigint ID_PEDIDO PK
        bigint FK_TEMPORADA FK
        timestamp DTHR_ABERTURA
        timestamp DTHR_FEXAMENTO
        bigint FK_MESA FK
        bigint FK_DEPENDENTE FK
        boolean DESCONTO
        numeric VALOR_DESCONTO
        boolean PAGO
        bigint FK_CLIENTE FK
        varchar NOME_DEPENDENTE
        boolean ANOTAR
        integer TP_PAGAMENTO
    }

    MOV_PRODUTO {
        bigint ID_MOV_PRODUTO PK
        bigint FK_PEDIDO FK
        bigint FK_PRODUTO FK
        numeric QUANTIDADE
        boolean PAGAMENTO
        numeric VALOR_TOTAL
        bigint FK_CADERNETA FK
        timestamp DATA_HORA
        integer TIPO_PAGAMENTO
        boolean EXCLUIDO
        varchar USER_DEL
        date DIA_MOV
        timestamp DATA_HORA_EXC
    }

    CADERNETA_CLIENTE {
        bigint ID_CADERNETA PK
        timestamp DTHR_LANCAMENTO
        bigint FK_CLIENTE FK
        bigint FK_DEPENDENTE FK
        bigint FK_PEDIDO FK
        bigint FK_TEMPORADA FK
    }

    ENTRADA_SAIDA {
        bigint ID PK
        varchar DESCRICAO
        numeric VALOR
        integer TIPO
        timestamp DATA_HORA
        boolean EXCLUIDO
        bigint FK_TEMPORADA FK
    }

    %% Relacionamentos
    TEMPORADAS ||--o{ PRODUTOS : "tem produtos"
    TEMPORADAS ||--o{ PEDIDO : "contém pedidos"
    TEMPORADAS ||--o{ CADERNETA_CLIENTE : "escopa caderneta"
    TEMPORADAS ||--o{ ENTRADA_SAIDA : "registra financeiro"

    CLIENTE ||--o{ DEPENDENTES : "tem dependentes"
    CLIENTE ||--o{ PEDIDO : "paga (anotar)"
    CLIENTE ||--o{ CADERNETA_CLIENTE : "tem caderneta"

    DEPENDENTES ||--o{ PEDIDO : "consome"
    DEPENDENTES ||--o{ CADERNETA_CLIENTE : "é consumidor"

    MESA ||--o{ PEDIDO : "abre pedido"

    PEDIDO ||--o{ MOV_PRODUTO : "contém movimentos"
    PEDIDO ||--o| CADERNETA_CLIENTE : "gera lançamento (ANOTAR)"

    PRODUTOS ||--o{ MOV_PRODUTO : "é consumido em"

    CADERNETA_CLIENTE ||--o{ MOV_PRODUTO : "referenciada por (FK_CADERNETA)"
```

---

## Views e Procedimentos

### Views

| View | Descrição | Tabelas base |
|------|-----------|-------------|
| `MESA_PEDIDO` | Pedidos em aberto por mesa (`DTHR_FEXAMENTO IS NULL`) | PEDIDO, MESA |
| `SALDO_CLIENTE` | Saldo atual da caderneta por cliente (soma de MOV_PRODUTO vinculados via CADERNETA) | CADERNETA_CLIENTE, MOV_PRODUTO, CLIENTE |
| `VENDAS_ACOMULADO` | Vendas acumuladas por produto e período | MOV_PRODUTO, PRODUTOS, PEDIDO |

### Stored Procedures

| SP | Operação atômica |
|----|-----------------|
| `PR_FECHAR_PAGAR` | Fecha pedido como PAGO — seta DTHR_FEXAMENTO, PAGO=true, TP_PAGAMENTO |
| `PR_FECHAR_ANOTAR` | Fecha pedido como ANOTADO — seta ANOTAR=true, insere em CADERNETA_CLIENTE, vincula MOV_PRODUTO.FK_CADERNETA |
| `PR_LANCAR_CADERNETA_DIRETO` | Lançamento sem mesa — cria PEDIDO virtual + insere MOV_PRODUTO + insere CADERNETA_CLIENTE |
| `PR_PAGAR_CADERNETA_DIRETO` | Pagamento do saldo da caderneta — insere MOV_PRODUTO com valor negativo vinculado à caderneta |

### Generators (Sequences)

| Generator | Usado por |
|-----------|---------|
| `gen_usuario` | USUARIOS.ID |
| `gen_cliente` | CLIENTE.ID_CLIENTE |
| `gen_pedido` | PEDIDO.ID_PEDIDO |
| `gen_produtos` | PRODUTOS.ID_RODUTOS |
| (outros) | Inferido: gen para cada entidade com PK por generator |

---

## Cardinalidades e notas

| Relacionamento | Cardinalidade | Observação |
|---------------|--------------|------------|
| TEMPORADAS → PRODUTOS | 1:N | Produtos são escopados por temporada |
| CLIENTE → DEPENDENTES | 1:N | Sócio pode ter múltiplos dependentes |
| MESA → PEDIDO | 1:N | Uma mesa pode ter histórico de pedidos |
| PEDIDO → MOV_PRODUTO | 1:N | Pedido acumula produtos e pagamentos |
| PEDIDO → CADERNETA_CLIENTE | 1:0..1 | Apenas pedidos ANOTAR geram entrada na caderneta |
| CADERNETA_CLIENTE → MOV_PRODUTO | 1:N | Lançamentos de caderneta são referenciados pelos mov_produto |
| CLIENTE → CADERNETA_CLIENTE | 1:N | Todo o histórico de caderneta por cliente |
