# Pedidos, Lacunas e Perguntas

> Unit: `pedidos` | Arquivos: `ufrmManutencaoMesa.pas`, `ufrmAnotar.pas`
> Estas questões requerem validação humana antes da reimplementação.
>
> ✅ **STATUS [Revisor, 2026-06-29]:** Q-01, Q-02, Q-03 e Q-04 **respondidas pelo usuário** e incorporadas às specs (`requirements.md`/`design.md`/`tasks.md` desta unit). Confiança da unit elevada a ~94%.

---

## Q-01 — Semântica de saldo na validação de lançamento direto 🔴

**Contexto:** Em `TfrmAnotar.btnOkClick`, o bloqueio de saldo usa a condição `(saldo_atual + valor_total) > 0`. O dicionário de dados (`data-dictionary.md`) indica que `VALOR_TOTAL` é negativo para consumo, mas a convenção de sinal do campo `SALDO` em `SALDO_CLIENTE` não foi confirmada.

**Pergunta:** Na view `SALDO_CLIENTE`, o saldo de um cliente que deve R$100 ao restaurante é representado como `-100` (negativo = dívida) ou `+100` (positivo = dívida)?

**Impacto:** A lógica de bloqueio `(saldo + total) > 0` só faz sentido se saldo negativo = dívida. Se a convenção for inversa, a condição está invertida e o sistema **não bloqueia quando deveria**.

**Como resolver:** Executar `SELECT * FROM SALDO_CLIENTE` em um banco com dados reais e verificar o sinal do campo `SALDO` para um cliente devedor.
segue a definição da view `SALDO_CLIENTE`:
```sql
CREATE OR ALTER VIEW SALDO_CLIENTE (ID_CADERNETA, DTHR_LANCAMENTO, FK_TEMPORADA, FK_CLIENTE, FK_DEPENDENTE, ID_MOV_PRODUTO, FKS, QUANTIDADE, PAGAMENTO, VALOR_TOTAL, SALDO, TOTAL_PEDIDO)
AS
select
  cc.id_caderneta
  , cc.dthr_lancamento
  ,	ped.fk_temporada
  , cc.fk_cliente
  , cc.fk_dependente
  , mv.id_mov_produto
  , cast(coalesce(mv.fk_produto, 'T'||mv.tipo_pagamento) as varchar(20)) fks
  , mv.quantidade
  , mv.pagamento
  , mv.valor_total
/* valor pagamento passou a ser armazenado como negativo para facilitar as coisas
  ,sum(iif(mv.pagamento,1,-1)*mv.valor_total) over (partition by pr.fk_temporada,cc.fk_cliente order by mv.id_mov_produto) Saldo
  ,sum(iif(mv.pagamento,1,-1)*mv.valor_total) over (partition by mv.fk_pedido order by mv.id_mov_produto) Total_pedido
*/
  ,sum(mv.valor_total) over (partition by ped.fk_temporada,cc.fk_cliente order by mv.id_mov_produto) Saldo
  ,sum(mv.valor_total) over (partition by mv.fk_pedido order by mv.id_mov_produto) Total_pedido

from
  caderneta_cliente cc
  join mov_produto mv on cc.id_caderneta = mv.fk_caderneta
  left join produtos pr on pr.id_rodutos = mv.fk_produto
  left join pedido ped on ped.id_pedido = mv.fk_pedido;
```sql

considerando a validação de saldo:
```pascal
    Total := edtQtd.Value * fdqProdutoVALOR_UNI.AsCurrency;
    if (not fdqTotaisPERMITIR_SALDO_NEGATIVO.AsBoolean) and
      ((varToCurrDef(fdqTotaisSALDO.AsVariant, 0) + Total) > 0) then
    begin
      Application.MessageBox('Saldo indisponivel.', '', MB_OK + MB_ICONWARNING);
      Exit;
    end;
```
o saldo é obtido de `fdqTotaisSALDO`, que é a coluna `SALDO` da view `SALDO_CLIENTE`. Portanto, a convenção de sinal do saldo é **positivo = dívida** e **negativo = crédito**. Considerando que Total é o valor do produto a ser lançado (positivo=>um debito), a condição `(saldo + total) > 0` significa que o saldo do cliente mais o valor do produto é maior que zero, ou seja, o cliente não tem crédito suficiente para cobrir o lançamento. Portanto, a lógica de bloqueio está correta e não precisa ser alterada.

---

## Q-02 — Assinatura real de `PR_LANCAR_CADERNETA_DIRETO` 🔴

**Contexto:** A stored procedure `PR_LANCAR_CADERNETA_DIRETO` é chamada em `TfrmAnotar.btnOkClick` via `TFDStoredProc`. Os parâmetros foram inferidos como `(data, cliente, dependente, temporada, produto, qtd, valor)`, mas não foram verificados diretamente no DDL.

**Pergunta:** Quais são exatamente os parâmetros de `PR_LANCAR_CADERNETA_DIRETO` (nome, tipo, ordem)?

**Impacto:** Implementar com parâmetros errados causa exceção em runtime sem erro de compilação em linguagens dinamicamente tipadas.

**Como resolver:** Localizar e ler a definição da SP em `Database.sql` ou executar `SHOW PROCEDURE PR_LANCAR_CADERNETA_DIRETO` no Firebird.

```sql
CREATE OR ALTER PROCEDURE PR_LANCAR_CADERNETA_DIRETO (IN_DTHR_LANCAMENTO TIMESTAMP, IN_CLIENTE INTEGER, IN_DEPENDENTE INTEGER, IN_DESC_DEPENDENTE VARCHAR(150), IN_TEMPORADA INTEGER, IN_PRODUTO INTEGER, IN_QUANT NUMERIC(15,4), IN_VALOR_TOTAL NUMERIC(15,4))
AS
declare variable id_pedido type of column pedido.id_pedido;
BEGIN
INSERT
  INTO
    PEDIDO (
      FK_TEMPORADA,
      DTHR_ABERTURA,
      DTHR_FEXAMENTO,
      FK_MESA,
      FK_DEPENDENTE,
      FK_CLIENTE,
      NOME_DEPENDENTE,
      ANOTAR,
      TP_PAGAMENTO
    )
  VALUES
    (
      :in_temporada,
      :IN_DTHR_LANCAMENTO,
      :IN_DTHR_LANCAMENTO,
      null,
      :IN_DEPENDENTE,
      :IN_CLIENTE,
      :IN_DESC_DEPENDENTE,
      true,
      1
    )
  RETURNING
    ID_PEDIDO
  into
    :id_pedido
  ;

  INSERT
  INTO
    MOV_PRODUTO (
      id_mov_produto,
      FK_PEDIDO,
      FK_PRODUTO,
      QUANTIDADE,
      PAGAMENTO,
      VALOR_TOTAL,
      FK_CADERNETA,
      DATA_HORA
    )
  VALUES(
    gen_id( gen_mov_produto,1),
    :id_pedido,
    :IN_PRODUTO,
    :IN_QUANT,
    FALSE,
    :IN_VALOR_TOTAL,
    null,
    :IN_DTHR_LANCAMENTO
  );


INSERT
  INTO
    CADERNETA_CLIENTE (
      DTHR_LANCAMENTO,
      FK_CLIENTE,
      FK_DEPENDENTE,
      FK_PEDIDO,
      FK_TEMPORADA
    )
  VALUES(
    :IN_DTHR_LANCAMENTO,
    :in_cliente,
    :in_dependente,
    :id_pedido,
    :in_temporada
  );
END;
```
---

## Q-03 — Comportamento de `btnMoveMesaClick` com pedido não persistido 🟡

**Contexto:** `btnMoveMesaClick` atualiza `FK_MESA` do PEDIDO. Se o pedido ainda não foi persistido (nenhum produto adicionado → `ID_PEDIDO` é null), a atualização em `fdqPedido['FK_MESA']` pode não ter efeito ou causar inconsistência.

**Pergunta:** O botão "Mover Mesa" deve estar habilitado somente após o primeiro produto ser adicionado, ou é permitido mover a mesa antes de qualquer produto?

**Impacto:** Se habilitado antes do primeiro produto, a mudança de mesa pode ser perdida quando o operador cancelar (sem produtos, o pedido não é persistido).

**Como resolver:** Verificar no código se há `btnMoveMesaClick.Enabled := ID_PEDIDO <> null` ou lógica equivalente; se não houver, é uma lacuna funcional.

Não há sentido em permitir mover a mesa antes de qualquer produto, pois o pedido ainda não existe no banco. É como se o cliente estivesse saido de uma mesa e indo para outra, mas sem ter feito nenhum pedido. A mudança de mesa só deve ser permitida após o primeiro produto ser adicionado, garantindo que o pedido exista e a alteração seja persistida corretamente.

---

## Q-04 — Destino dos pagamentos parciais no fechamento final 🟡

**Contexto:** Quando o operador fecha um pedido que já teve pagamentos parciais (linhas com `PAGAMENTO=true` em MOV_PRODUTO), a SP `PR_FECHAR_PAGAR` ou `PR_FECHAR_ANOTAR` recebe o total bruto ou o saldo restante?

**Pergunta:** As SPs de fechamento recalculam o saldo devedor descontando os pagamentos parciais já registrados, ou o sistema exibe o total já descontado na tela e passa o valor visível?

**Impacto:** Define se há risco de cobrar em duplicidade os valores já pagos parcialmente.

**Como resolver:** Ler o corpo das SPs `PR_FECHAR_PAGAR` e `PR_FECHAR_ANOTAR` em `Database.sql` e verificar se há `SUM` excluindo `PAGAMENTO=true`.

conforme a implementação atual, as SPs de fechamento não recalculam o saldo devedor. `PR_FECHAR_PAGAR` apenas registram o pagamento com base no valor fornecido pelo operador, sendo que a diferença entre o valor pago e o total restante a pagar é verificado pelo sistema antes de chamar a SP. Portanto, o valor passado para a SP deve ser o saldo restante, e não o total bruto do pedido.
Ja no caso de `PR_FECHAR_ANOTAR`, a SP apenas registra o pedido como anotado, registrando os pagamentos parciais e os produtosconsumidos na caderneta do cliente, sem recalcular o saldo devedor.não há valor passado para SP, apenas os IDs do pedido, cliente e dependente, e a descrição do dependente.

```sql

CREATE OR ALTER PROCEDURE PR_FECHAR_PAGAR (IN_PEDIDO INTEGER NOT NULL, IN_TP_PAGAMENTO INTEGER NOT NULL, IN_VALOR DECIMAL(15,2) NOT NULL)
AS
begin

  INSERT INTO MOV_PRODUTO
  (ID_MOV_PRODUTO,FK_PEDIDO,  QUANTIDADE, PAGAMENTO, VALOR_TOTAL, DATA_HORA, TIPO_PAGAMENTO )
  VALUES(GEN_ID(gen_mov_produto,1),:in_pedido,  1, TRUE, (:in_valor*-1),  current_timeStamp, :in_tp_pagamento);

  UPDATE PEDIDO
  SET
    DTHR_FEXAMENTO=current_timestamp,
    ANOTAR=false,
    TP_PAGAMENTO=:in_tp_pagamento
  WHERE
    ID_PEDIDO=:in_pedido;
end;


CREATE OR ALTER PROCEDURE PR_FECHAR_ANOTAR (IN_PEDIDO INTEGER NOT NULL, IN_CLIENTE INTEGER NOT NULL, IN_DEPENDENTE INTEGER NOT NULL, IN_DESC_DEPENDENTE VARCHAR(150) NOT NULL)
AS
begin

  INSERT INTO CADERNETA_CLIENTE
    (DTHR_LANCAMENTO, FK_CLIENTE, FK_DEPENDENTE, FK_PEDIDO)
    VALUES(Current_timestamp, :in_cliente, :in_dependente, :in_pedido);


  UPDATE PEDIDO p
  SET
    p.DTHR_FEXAMENTO=current_timestamp,
    p.ANOTAR=true,
    p.TP_PAGAMENTO=1,
    p.fk_dependente=:in_dependente,
    p.fk_cliente= :in_cliente,
    p.nome_dependente = :in_desc_dependente
  WHERE
    ID_PEDIDO=:in_pedido;
end;

```
