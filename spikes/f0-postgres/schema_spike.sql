-- Schema mínimo do spike F0 (não é o schema final)
-- Uso: psql -h 127.0.0.1 -p 5433 -U postgres -d condominio_spike -f schema_spike.sql

-- D2a: collation case/acento-insensível
create collation if not exists ci_ai (provider = icu, locale = 'und-u-ks-level1', deterministic = false);

create domain d_descricao as varchar(150) collate ci_ai;

-- D4a: uma sequence por tabela, com o nome do generator atual
create sequence gen_produto;
create sequence gen_mov_produto;

create table produtos (
  id_rodutos   bigint not null default nextval('gen_produto') primary key,
  codigo       bigint not null default 0,
  nome         d_descricao not null,
  valor_uni    numeric(15,4) not null,
  ativo        boolean not null default true,
  obs          text,
  imagem       bytea,
  constraint uk_nome unique (nome)
);

create table mov_produto (
  id_mov_produto bigint not null default nextval('gen_mov_produto') primary key,
  fk_produto     bigint references produtos(id_rodutos),
  quantidade     numeric(15,4) not null default 1,
  pagamento      boolean not null default false,
  valor_total    numeric(15,2) not null default 0,
  tipo_pagamento integer,
  data_hora      timestamp not null default current_timestamp,
  dia_mov        date generated always as (data_hora::date) stored
);

-- D5a: SP de ação como function returns void.
-- Parâmetros com os MESMOS tipos da SP Firebird (integer), senão o ParamData
-- persistido nos .dfm (ftInteger) e os AsInteger do app dão erro -338.
create or replace function pr_fechar_pagar(in_produto integer, in_tp_pagamento integer, in_valor numeric(15,2))
returns void language plpgsql as $$
begin
  insert into mov_produto (fk_produto, quantidade, pagamento, valor_total, tipo_pagamento)
  values (in_produto, 1, true, in_valor * -1, in_tp_pagamento);
end $$;

-- SP selecionável como returns table
create or replace function pr_vendas_dia()
returns table (dia_mov date, vendas numeric(18,2), pagamentos numeric(18,2))
language sql as $$
  select m.dia_mov,
         sum(case when m.pagamento then 0 else m.valor_total end)::numeric(18,2),
         sum(case when m.pagamento then -m.valor_total else 0 end)::numeric(18,2)
  from mov_produto m
  group by m.dia_mov
  order by m.dia_mov
$$;

create view vendas_dia as select * from pr_vendas_dia();

insert into produtos (codigo, nome, valor_uni) values
  (1, 'Água', 3.50), (2, 'Coca', 6.00), (3, 'Açaí', 12.75), (4, 'cerveja', 9.90);
