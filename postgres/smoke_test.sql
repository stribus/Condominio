-- Teste de fumaça do Database.pg.sql: exercita triggers, functions e views.
-- Roda numa transação e desfaz tudo no final (rollback).
-- Uso: psql -h 127.0.0.1 -p 5433 -U postgres -d condominio_dev -v ON_ERROR_STOP=1 -f postgres/smoke_test.sql

begin;

do $$
declare
  t1 bigint; t2 bigint; cli bigint; dep1 bigint; dep2 bigint; prod bigint; m1 bigint;
  ped1 bigint; ped2 bigint; cad bigint; n int; v numeric; r record;
begin
  -- 1) Temporadas: só uma ativa e período anterior fechado
  insert into temporadas (cod_temp, periodo_inicial, descricao, ativo)
  values (2025, date '2025-12-01', 'Temporada 2025', true) returning id_temporadas into t1;
  insert into temporadas (cod_temp, periodo_inicial, descricao, ativo)
  values (2026, date '2026-12-01', 'Temporada 2026', true) returning id_temporadas into t2;
  select count(*) into n from temporadas where ativo;
  assert n = 1, 'mais de uma temporada ativa';
  assert (select not ativo from temporadas where id_temporadas = t1), 'T1 deveria estar inativa';
  assert (select periodo_final from temporadas where id_temporadas = t1) = date '2026-11-30',
    'periodo_final da T1 deveria ser 2026-11-30';
  raise notice 'OK 1 temporadas';

  -- Cadastros base
  insert into tipo_pagamento (id, descricao) values
    (1, 'Caderneta'), (3, 'Cheque'), (4, 'Dinheiro'), (5, 'Desconto'), (6, 'Cartão Crédito'), (7, 'Cartão Débito');
  insert into cliente (codigo, nome) values (1, 'José da Silva') returning id_cliente into cli;
  insert into dependentes (codigo, nome, fk_cliente) values (1, 'Maria', cli) returning id_dependentes into dep1;
  insert into dependentes (codigo, nome, fk_cliente) values (2, 'João', cli) returning id_dependentes into dep2;
  insert into produtos (codigo, fk_temporada, nome, valor_uni) values (10, t2, 'Água', 3.5) returning id_rodutos into prod;
  insert into mesa (codigo, descricao) values (1, 'Mesa 1') returning id_mesa into m1;

  -- 2) UNIQUE case/acento-insensível (nome por temporada)
  begin
    insert into produtos (codigo, fk_temporada, nome, valor_uni) values (11, t2, 'AGUA', 1);
    raise exception 'UNIQUE ci_ai não barrou AGUA x Água';
  exception when unique_violation then
    raise notice 'OK 2 unique ci_ai';
  end;

  -- 3) Pedido aberto aparece na mesa_pedido; dia_mov é gerado
  insert into pedido (fk_temporada, fk_mesa, fk_cliente) values (t2, m1, cli) returning id_pedido into ped1;
  insert into mov_produto (fk_pedido, fk_produto, quantidade, valor_total, data_hora)
  values (ped1, prod, 2, 7.00, timestamp '2026-12-05 21:30'),
         (ped1, prod, 1, 3.50, timestamp '2026-12-05 22:10');
  select total into v from mesa_pedido where id_mesa = m1;
  assert v = 10.50, format('total na mesa_pedido = %s, esperado 10.50', v);
  assert (select dia_mov from mov_produto where fk_pedido = ped1 limit 1) = date '2026-12-05', 'dia_mov errado';
  raise notice 'OK 3 mesa_pedido e dia_mov';

  -- 4) pr_fechar_anotar: lança na caderneta, vincula itens e fecha o pedido
  perform pr_fechar_anotar(ped1::integer, cli::integer, dep1::integer, 'Maria');
  select id_caderneta into cad from caderneta_cliente where fk_pedido = ped1;
  assert cad is not null, 'caderneta não criada';
  assert (select fk_temporada from caderneta_cliente where id_caderneta = cad) = t2, 'fk_temporada não veio do pedido';
  select count(*) into n from mov_produto where fk_pedido = ped1 and fk_caderneta = cad;
  assert n = 2, 'itens não vinculados à caderneta';
  select * into r from pedido where id_pedido = ped1;
  assert r.dthr_fexamento is not null and r.anotar and r.tp_pagamento = 1, 'pedido não fechado como anotado';
  select count(*) into n from mesa_pedido where id_pedido = ped1;
  assert n = 0, 'pedido fechado ainda aparece na mesa_pedido';
  raise notice 'OK 4 pr_fechar_anotar';

  -- 5) pr_fechar_pagar: grava pagamento negativo e fecha o pedido
  insert into pedido (fk_temporada, fk_mesa) values (t2, m1) returning id_pedido into ped2;
  insert into mov_produto (fk_pedido, fk_produto, quantidade, valor_total) values (ped2, prod, 1, 3.50);
  perform pr_fechar_pagar(ped2::integer, 4, 3.50);
  select sum(valor_total) into v from mov_produto where fk_pedido = ped2;
  assert v = 0, format('saldo do pedido pago = %s, esperado 0', v);
  assert (select not anotar and tp_pagamento = 4 and dthr_fexamento is not null from pedido where id_pedido = ped2),
    'pedido pago não fechado corretamente';
  raise notice 'OK 5 pr_fechar_pagar';

  -- 6) pr_lancar_caderneta_direto: pedido fantasma + item + caderneta vinculados
  perform pr_lancar_caderneta_direto(timestamp '2026-12-06 10:00', cli::integer, dep2::integer, 'João',
                                     t2::integer, prod::integer, 3, 10.50);
  select count(*) into n
    from caderneta_cliente cc
    join mov_produto mv on mv.fk_caderneta = cc.id_caderneta
    join pedido p on p.id_pedido = cc.fk_pedido
   where cc.fk_dependente = dep2 and p.fk_mesa is null and p.anotar and mv.valor_total = 10.50;
  assert n = 1, 'lançamento direto incompleto';
  raise notice 'OK 6 pr_lancar_caderneta_direto';

  -- 7) pr_pagar_caderneta_direto: crédito negativo, dependente = menor id
  perform pr_pagar_caderneta_direto(timestamp '2026-12-06 11:00', cli::integer, 4, t2::integer, 5.00);
  select cc.fk_dependente, mv.valor_total into r
    from caderneta_cliente cc join mov_produto mv on mv.fk_caderneta = cc.id_caderneta
   where cc.fk_pedido is null;
  assert r.fk_dependente = dep1 and r.valor_total = -5.00, 'pagamento direto incorreto';
  raise notice 'OK 7 pr_pagar_caderneta_direto';

  -- 8) saldo_cliente. Comportamento herdado do FB: a partição é por
  -- ped.fk_temporada (temporada do PEDIDO). O pagamento direto não tem pedido,
  -- então fica numa partição própria (temporada nula) e não abate o saldo
  -- acumulado dos consumos. Consumos: 10.50 + 10.50 = 21.00; pagamento: -5.00.
  select saldo into v from saldo_cliente where fk_cliente = cli and fk_temporada = t2
   order by id_mov_produto desc limit 1;
  assert v = 21.00, format('saldo dos consumos = %s, esperado 21.00', v);
  select saldo into v from saldo_cliente where fk_cliente = cli and fk_temporada is null;
  assert v = -5.00, format('saldo do pagamento direto = %s, esperado -5.00', v);
  select count(*) into n from saldo_cliente where fks = 'T4';
  assert n = 1, 'fks do pagamento deveria ser T4';
  raise notice 'OK 8 saldo_cliente';

  -- 9) pr_vendas_acomulado / vendas_acomulado
  select count(*) into n from vendas_acomulado;
  -- 05/12 (itens), 06/12 (lançamento e pagamento diretos) e hoje
  -- (pr_fechar_pagar grava com current_timestamp)
  assert n = 3, format('vendas_acomulado com %s dias, esperado 3', n);
  select vendas, pagamentos into r from vendas_acomulado where dia_mov = date '2026-12-05';
  raise notice 'OK 9 vendas_acomulado (05/12: vendas=%, pagamentos=%)', r.vendas, r.pagamentos;

  -- 10) NULL explícito no ID é preenchido pelo trigger (como no FB)
  insert into mov_produto (id_mov_produto, fk_pedido, valor_total) values (null, ped2, 0);
  insert into usuarios (id, nome, pwd) values (null, 'admin', 'x');
  insert into entrada_saida (id, descricao, valor, tipo, fk_temporada) values (null, 'Troco', 50, 1, t2);
  raise notice 'OK 10 ID com NULL explícito';

  -- 11) Parâmetro obrigatório nulo dá erro (NOT NULL da SP no FB)
  begin
    perform pr_fechar_pagar(null, 4, 1);
    raise exception 'pr_fechar_pagar aceitou in_pedido nulo';
  exception when raise_exception then
    if sqlerrm not like 'pr_fechar_pagar: parâmetros%' then raise; end if;
    raise notice 'OK 11 parâmetro obrigatório';
  end;

  -- 12) CHECK de entrada_saida.tipo
  begin
    insert into entrada_saida (descricao, valor, tipo, fk_temporada) values ('X', 1, 2, t2);
    raise exception 'CHECK de tipo não barrou 2';
  exception when check_violation then
    raise notice 'OK 12 check entrada_saida.tipo';
  end;
end $$;

rollback;
