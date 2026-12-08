-- =====================================================================
-- pCondominios - DDL completo para PostgreSQL (>= 17)
-- Equivalente ao Database.sql (Firebird 3), portado na feature/postgres.
--
-- O banco deve ser criado antes, com UTF8 e ICU pt-BR:
--   create database condominio
--     encoding 'UTF8' locale_provider icu icu_locale 'pt-BR'
--     locale 'C' template template0;
--
-- Decisões aplicadas (ver _reversa_sdd/migracao-postgres/plano.md):
--   D2a  collation ci_ai (case/acento-insensível) no domínio d_descricao,
--        equivalente ao WIN_PTBR do Firebird
--   D3a  MESA."LEFT"/TOP renomeadas para pos_left/pos_top
--   D4a  uma sequence por tabela, com o nome dos generators do Firebird,
--        como DEFAULT da PK (sem IDENTITY)
--   D5a  SPs como functions; argumentos com os MESMOS tipos das SPs
--        Firebird (o ParamData persistido nos .dfm depende disso)
--   Identificadores sem aspas (minúsculos).
--   Tabelas IBE$LOG_* (IBExpert) e o trigger MESA_PEDIDO_BI0 não são
--   portados: o app grava em PEDIDO direto (fduPedidos).
-- =====================================================================

-- ---------------------------------------------------------------------
-- Collation e domínios
-- ---------------------------------------------------------------------
create collation if not exists ci_ai (
  provider = icu, locale = 'und-u-ks-level1', deterministic = false);

-- d_id não é usado nas PKs: o NOT NULL de domínio é checado antes dos triggers
-- BEFORE INSERT, o que impediria gerar o ID quando o INSERT manda NULL explícito.
create domain d_id as bigint default 0 not null;
create domain d_fk as bigint;
create domain d_ano as smallint;
create domain d_descricao as varchar(150) collate ci_ai;
create domain d_field_type as varchar(10) not null
  check (value in ('BIGINT', 'BOOLEAN', 'VARCHAR', 'NUMERIC', 'TIMESTAMP', 'BLOB'));

-- ---------------------------------------------------------------------
-- Sequences (D4a). As 7 primeiras existem no Firebird com estes nomes e
-- são usadas pelo app (UpdateOptions.GeneratorName e dtmcon.genNextId).
-- As demais substituem os IDENTITY das tabelas que não tinham generator.
-- ---------------------------------------------------------------------
create sequence gen_cliente;
create sequence gen_entrada_saida_id;
create sequence gen_mov_produto;
create sequence gen_pedido;
create sequence gen_produto;
create sequence gen_temporadas;
create sequence gen_usuarios_id;
create sequence gen_caderneta_cliente;
create sequence gen_configuracoes;
create sequence gen_dependentes;
create sequence gen_mesa;
create sequence gen_tipo_pagamento;

-- ---------------------------------------------------------------------
-- Tabelas
-- ---------------------------------------------------------------------
create table temporadas (
  id_temporadas    bigint not null default nextval('gen_temporadas'),
  cod_temp         d_ano not null,
  periodo_inicial  date not null default current_date,
  periodo_final    date,
  descricao        d_descricao not null,
  ativo            boolean not null default false,
  constraint pk_temporadas primary key (id_temporadas)
);

create table tipo_pagamento (
  id         integer not null default nextval('gen_tipo_pagamento'),
  descricao  d_descricao not null,
  ativo      boolean not null default true,
  constraint pk_tipo_pagamento primary key (id)
);

create table cliente (
  id_cliente               bigint not null default nextval('gen_cliente'),
  codigo                   d_id,
  nome                     d_descricao not null,
  endereco                 d_descricao,
  contato                  d_descricao,
  obs                      text,
  permitir_saldo_negativo  boolean not null default true,
  ativo                    boolean not null default true,
  constraint pk_cliente primary key (id_cliente)
);

create table dependentes (
  id_dependentes    bigint not null default nextval('gen_dependentes'),
  codigo            d_id,
  nome              d_descricao not null,
  fk_cliente        d_fk not null,
  fone              d_descricao,
  obs               text,
  permitir_retirar  boolean not null default true,
  constraint pk_dependentes primary key (id_dependentes),
  constraint fk_dependentes_clientes foreign key (fk_cliente)
    references cliente (id_cliente) on update cascade on delete cascade
);

create table mesa (
  id_mesa    bigint not null default nextval('gen_mesa'),
  codigo     d_id,
  descricao  d_descricao not null,
  pos_left   integer,           -- era "LEFT" no Firebird (D3a)
  pos_top    integer,           -- era TOP no Firebird (D3a)
  tamanho    integer,
  imagem     bytea,
  ativa      boolean not null default true,
  constraint pk_mesa primary key (id_mesa)
);

create table produtos (
  id_rodutos    bigint not null default nextval('gen_produto'),
  codigo        d_id,
  fk_temporada  d_id,
  nome          d_descricao not null,
  valor_uni     numeric(15,4) not null,
  constraint pk_produtos primary key (id_rodutos),
  constraint uk_nome_temporada unique (fk_temporada, nome),
  constraint uk_produto_temporada unique (codigo, fk_temporada),
  constraint fk_produtos_temporada foreign key (fk_temporada)
    references temporadas (id_temporadas) on update cascade on delete cascade
);

create table pedido (
  id_pedido        bigint not null default nextval('gen_pedido'),
  fk_temporada     d_fk not null,
  dthr_abertura    timestamp not null default current_timestamp,
  dthr_fexamento   timestamp,
  fk_mesa          d_fk,
  fk_dependente    d_fk,
  desconto         boolean not null default true,
  valor_desconto   numeric(15,2) not null default 0,
  pago             boolean not null default false,
  fk_cliente       d_fk,
  nome_dependente  d_descricao,
  anotar           boolean not null default false,
  tp_pagamento     integer,
  constraint pk_pedido primary key (id_pedido),
  constraint fk_pedido_1 foreign key (tp_pagamento)
    references tipo_pagamento (id) on update set null on delete set null,
  constraint fk_pedido_cliente foreign key (fk_cliente)
    references cliente (id_cliente) on update cascade on delete cascade,
  constraint fk_pedido_dependente foreign key (fk_dependente)
    references dependentes (id_dependentes) on update set null on delete set null,
  constraint fk_pedido_mesa foreign key (fk_mesa)
    references mesa (id_mesa) on update cascade on delete cascade,
  constraint fk_pedido_temp foreign key (fk_temporada)
    references temporadas (id_temporadas) on update cascade on delete cascade
);

comment on column pedido.desconto is 'USELESS';
comment on column pedido.valor_desconto is 'USELESS';
comment on column pedido.pago is 'USELESS';

create table caderneta_cliente (
  id_caderneta     bigint not null default nextval('gen_caderneta_cliente'),
  dthr_lancamento  timestamp not null default current_timestamp,
  fk_cliente       d_fk not null,
  fk_dependente    d_fk not null,
  fk_pedido        d_fk,
  fk_temporada     d_fk,
  constraint pk_caderneta_cliente primary key (id_caderneta),
  constraint fk_caderneta_cliente foreign key (fk_cliente)
    references cliente (id_cliente) on update cascade on delete cascade,
  -- Mantido como no Firebird: SET NULL em coluna NOT NULL faz o delete
  -- do dependente falhar se houver lançamentos (comportamento atual).
  constraint fk_caderneta_dependente foreign key (fk_dependente)
    references dependentes (id_dependentes) on update cascade on delete set null,
  constraint fk_caderneta_pedido foreign key (fk_pedido)
    references pedido (id_pedido) on update cascade on delete cascade
);

create table mov_produto (
  id_mov_produto  bigint not null default nextval('gen_mov_produto'),
  fk_pedido       d_fk,
  fk_produto      d_fk,
  quantidade      numeric(15,4) not null default 1,
  pagamento       boolean not null default false,
  valor_total     numeric(15,2) not null default 0,
  fk_caderneta    d_fk,
  data_hora       timestamp not null default current_timestamp,
  tipo_pagamento  integer,
  excluido        boolean not null default false,
  user_del        d_descricao,
  dia_mov         date generated always as (data_hora::date) stored,  -- era COMPUTED BY
  data_hora_exc   timestamp,
  constraint pk_mov_produto primary key (id_mov_produto),
  constraint fk_mov_produto_1 foreign key (tipo_pagamento)
    references tipo_pagamento (id) on update cascade on delete cascade,
  constraint fk_mov_produto_caderneta foreign key (fk_caderneta)
    references caderneta_cliente (id_caderneta) on update set null on delete set null,
  constraint fk_pedido foreign key (fk_pedido)
    references pedido (id_pedido) on update cascade on delete cascade,
  constraint fk_produto foreign key (fk_produto)
    references produtos (id_rodutos) on update cascade on delete cascade
);

create table entrada_saida (
  id             bigint not null default nextval('gen_entrada_saida_id'),
  descricao      d_descricao not null,
  valor          numeric(15,2) not null,
  tipo           integer not null,
  data_hora      timestamp default current_timestamp,
  excluido       boolean not null default false,
  user_del       d_descricao,
  data_hora_exc  timestamp,
  fk_temporada   d_fk not null,
  constraint pk_entrada_saida primary key (id),
  constraint ck_entrada_saida_tipo check (tipo = 1 or tipo = -1),
  constraint fk_entrada_saida_1 foreign key (fk_temporada)
    references temporadas (id_temporadas) on update cascade on delete cascade
);

comment on column entrada_saida.tipo is '1 = entrada, -1 = saida';

create table usuarios (
  id          bigint not null default nextval('gen_usuarios_id'),
  nome        d_descricao not null,
  pwd         varchar(255) not null,
  habilitado  boolean not null default true,
  constraint pk_usuarios primary key (id),
  constraint unq1_usuarios unique (nome)
);

create table configuracoes (
  id           integer not null default nextval('gen_configuracoes'),
  nome         d_descricao not null,
  tipo_campo   d_field_type,
  t_bigint     bigint,
  t_boolean    boolean,
  t_varchar    varchar(255),
  t_numeric    numeric(15,2),
  t_timestamp  timestamp,
  t_blob       bytea,
  constraint pk_configuracoes primary key (id)
);

-- Sequences pertencem às colunas (somem junto no drop da tabela)
alter sequence gen_temporadas        owned by temporadas.id_temporadas;
alter sequence gen_tipo_pagamento    owned by tipo_pagamento.id;
alter sequence gen_cliente           owned by cliente.id_cliente;
alter sequence gen_dependentes       owned by dependentes.id_dependentes;
alter sequence gen_mesa              owned by mesa.id_mesa;
alter sequence gen_produto           owned by produtos.id_rodutos;
alter sequence gen_pedido            owned by pedido.id_pedido;
alter sequence gen_caderneta_cliente owned by caderneta_cliente.id_caderneta;
alter sequence gen_mov_produto       owned by mov_produto.id_mov_produto;
alter sequence gen_entrada_saida_id  owned by entrada_saida.id;
alter sequence gen_usuarios_id       owned by usuarios.id;
alter sequence gen_configuracoes     owned by configuracoes.id;

-- ---------------------------------------------------------------------
-- Índices das FKs (o Firebird cria automaticamente; o PostgreSQL não)
-- ---------------------------------------------------------------------
create index fk_caderneta_cliente     on caderneta_cliente (fk_cliente);
create index fk_caderneta_dependente  on caderneta_cliente (fk_dependente);
create index fk_caderneta_pedido      on caderneta_cliente (fk_pedido);
create index fk_dependentes_clientes  on dependentes (fk_cliente);
create index fk_entrada_saida_1       on entrada_saida (fk_temporada);
create index fk_mov_produto_1         on mov_produto (tipo_pagamento);
create index fk_mov_produto_caderneta on mov_produto (fk_caderneta);
create index fk_pedido                on mov_produto (fk_pedido);
create index fk_produto               on mov_produto (fk_produto);
create index fk_pedido_1              on pedido (tp_pagamento);
create index fk_pedido_cliente        on pedido (fk_cliente);
create index fk_pedido_dependente     on pedido (fk_dependente);
create index fk_pedido_mesa           on pedido (fk_mesa);
create index fk_pedido_temp           on pedido (fk_temporada);
create index fk_produtos_temporada    on produtos (fk_temporada);

-- ---------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------

-- Só uma temporada ativa (TR_TEMPOR_ATIVO, AFTER INSERT OR UPDATE)
create or replace function tr_tempor_ativo() returns trigger
language plpgsql as $$
begin
  update temporadas t
     set ativo = false
   where t.ativo
     and t.id_temporadas <> new.id_temporadas;
  return null;
end $$;

create trigger tr_tempor_ativo
  after insert or update on temporadas
  for each row when (new.ativo)
  execute function tr_tempor_ativo();

-- Fecha o período da temporada anterior (TR_TEMPOR_DATA_FIM, AFTER INSERT).
-- O PostgreSQL dispara triggers do mesmo evento em ordem alfabética:
-- tr_tempor_ativo antes de tr_tempor_data_fim, como as POSITION 10/25 do FB.
create or replace function tr_tempor_data_fim() returns trigger
language plpgsql as $$
begin
  update temporadas t
     set periodo_final = new.periodo_inicial - 1
   where t.periodo_final is null
     and t.periodo_inicial < new.periodo_inicial - 1;
  return null;
end $$;

create trigger tr_tempor_data_fim
  after insert on temporadas
  for each row
  execute function tr_tempor_data_fim();

-- Preenche a temporada do lançamento (CADERNETA_CLIENTE_BIU0)
create or replace function caderneta_cliente_biu0() returns trigger
language plpgsql as $$
begin
  if new.fk_temporada is null then
    if new.fk_pedido is not null then
      select p.fk_temporada into new.fk_temporada
        from pedido p
       where p.id_pedido = new.fk_pedido;
    else
      select t.id_temporadas into new.fk_temporada
        from temporadas t
       where t.ativo;
    end if;
  end if;
  return new;
end $$;

create trigger caderneta_cliente_biu0
  before insert or update on caderneta_cliente
  for each row
  execute function caderneta_cliente_biu0();

-- Vincula os itens do pedido ao lançamento (CADERNETA_CLIENTE_AI0)
create or replace function caderneta_cliente_ai0() returns trigger
language plpgsql as $$
begin
  update mov_produto m
     set fk_caderneta = new.id_caderneta
   where m.fk_pedido = new.fk_pedido;
  return null;
end $$;

create trigger caderneta_cliente_ai0
  after insert on caderneta_cliente
  for each row when (new.fk_pedido is not null)
  execute function caderneta_cliente_ai0();

-- Geração de ID quando o INSERT manda NULL explícito (MOV_PRODUTO_BI0,
-- USUARIOS_BI, ENTRADA_SAIDA_BI). O DEFAULT cobre a coluna omitida; estes
-- triggers mantêm o comportamento do FB para NULL explícito.
create or replace function mov_produto_bi0() returns trigger
language plpgsql as $$
begin
  if new.id_mov_produto is null then
    new.id_mov_produto := nextval('gen_mov_produto');
  end if;
  return new;
end $$;

create trigger mov_produto_bi0
  before insert on mov_produto
  for each row
  execute function mov_produto_bi0();

create or replace function usuarios_bi() returns trigger
language plpgsql as $$
begin
  if new.id is null then
    new.id := nextval('gen_usuarios_id');
  end if;
  return new;
end $$;

create trigger usuarios_bi
  before insert on usuarios
  for each row
  execute function usuarios_bi();

create or replace function entrada_saida_bi() returns trigger
language plpgsql as $$
begin
  if new.id is null then
    new.id := nextval('gen_entrada_saida_id');
  end if;
  return new;
end $$;

create trigger entrada_saida_bi
  before insert on entrada_saida
  for each row
  execute function entrada_saida_bi();

-- ---------------------------------------------------------------------
-- Views
-- ---------------------------------------------------------------------
create or replace view mesa_pedido (
  id_mesa, codigo, descricao, ativa, id_pedido, fk_temporada, dthr_abertura,
  dthr_fexamento, fk_dependente, desconto, valor_desconto, pago,
  nome_dependente, anotar, nome, cod_cliente, id_cliente, tp_pagamento, total)
as
select
  m.id_mesa,
  m.codigo,
  m.descricao,
  m.ativa,
  k.id_pedido,
  k.fk_temporada,
  k.dthr_abertura,
  k.dthr_fexamento,
  k.fk_dependente,
  k.desconto,
  k.valor_desconto,
  k.pago,
  k.nome_dependente,
  k.anotar,
  c.nome,
  c.codigo,
  c.id_cliente,
  k.tp_pagamento,
  (select sum(v.valor_total)
     from mov_produto v
    where v.fk_pedido = k.id_pedido)
from mesa m
  full outer join (
    select p.*
      from pedido p
      left join temporadas t on t.id_temporadas = p.fk_temporada
     where t.ativo = true
       and p.dthr_fexamento is null
  ) k on k.fk_mesa = m.id_mesa
  left join cliente c on c.id_cliente = k.fk_cliente;

create or replace view saldo_cliente (
  id_caderneta, dthr_lancamento, fk_temporada, fk_cliente, fk_dependente,
  id_mov_produto, fks, quantidade, pagamento, valor_total, saldo, total_pedido)
as
select
  cc.id_caderneta,
  cc.dthr_lancamento,
  -- Corrigido em relação ao FB (que usava ped.fk_temporada): pagamentos diretos
  -- não têm pedido e ficavam fora do saldo acumulado. Agora a temporada e a
  -- ordem são as mesmas das queries do app (uFrmConta.dfm, udtmRelatorios.dfm).
  cc.fk_temporada,
  cc.fk_cliente,
  cc.fk_dependente,
  mv.id_mov_produto,
  -- no FB o coalesce(bigint, varchar) convertia sozinho; no PG precisa do cast
  cast(coalesce(mv.fk_produto::text, 'T' || mv.tipo_pagamento) as varchar(20)),
  mv.quantidade,
  mv.pagamento,
  mv.valor_total,
  -- pagamentos são gravados negativos, então a soma direta é o saldo
  sum(mv.valor_total) over (partition by cc.fk_temporada, cc.fk_cliente
                            order by cc.dthr_lancamento, mv.id_mov_produto),
  sum(mv.valor_total) over (partition by mv.fk_pedido order by mv.id_mov_produto)
from caderneta_cliente cc
  join mov_produto mv on cc.id_caderneta = mv.fk_caderneta;

-- ---------------------------------------------------------------------
-- Functions (ex-stored procedures)
-- ---------------------------------------------------------------------

-- Anota o pedido na caderneta do cliente (PR_FECHAR_ANOTAR)
create or replace function pr_fechar_anotar(
  in_pedido integer, in_cliente integer, in_dependente integer,
  in_desc_dependente varchar)
returns void language plpgsql as $$
begin
  if in_pedido is null or in_cliente is null or in_dependente is null
     or in_desc_dependente is null then
    raise exception 'pr_fechar_anotar: parâmetros obrigatórios não informados';
  end if;

  insert into caderneta_cliente (dthr_lancamento, fk_cliente, fk_dependente, fk_pedido)
  values (current_timestamp, in_cliente, in_dependente, in_pedido);

  update pedido
     set dthr_fexamento  = current_timestamp,
         anotar          = true,
         tp_pagamento    = 1,
         fk_dependente   = in_dependente,
         fk_cliente      = in_cliente,
         nome_dependente = in_desc_dependente
   where id_pedido = in_pedido;
end $$;

-- Fecha o pedido com pagamento no balcão (PR_FECHAR_PAGAR)
create or replace function pr_fechar_pagar(
  in_pedido integer, in_tp_pagamento integer, in_valor numeric)
returns void language plpgsql as $$
begin
  if in_pedido is null or in_tp_pagamento is null or in_valor is null then
    raise exception 'pr_fechar_pagar: parâmetros obrigatórios não informados';
  end if;

  insert into mov_produto (fk_pedido, quantidade, pagamento, valor_total, data_hora, tipo_pagamento)
  values (in_pedido, 1, true, in_valor * -1, current_timestamp, in_tp_pagamento);

  update pedido
     set dthr_fexamento = current_timestamp,
         anotar         = false,
         tp_pagamento   = in_tp_pagamento
   where id_pedido = in_pedido;
end $$;

-- Lançamento direto na caderneta, sem mesa (PR_LANCAR_CADERNETA_DIRETO)
create or replace function pr_lancar_caderneta_direto(
  in_dthr_lancamento timestamp, in_cliente integer, in_dependente integer,
  in_desc_dependente varchar, in_temporada integer, in_produto integer,
  in_quant numeric, in_valor_total numeric)
returns void language plpgsql as $$
declare
  v_id_pedido bigint;  -- %type herdaria o domínio d_id (NOT NULL) e falharia
begin
  insert into pedido (fk_temporada, dthr_abertura, dthr_fexamento, fk_mesa,
                      fk_dependente, fk_cliente, nome_dependente, anotar, tp_pagamento)
  values (in_temporada, in_dthr_lancamento, in_dthr_lancamento, null,
          in_dependente, in_cliente, in_desc_dependente, true, 1)
  returning id_pedido into v_id_pedido;

  insert into mov_produto (fk_pedido, fk_produto, quantidade, pagamento,
                           valor_total, fk_caderneta, data_hora)
  values (v_id_pedido, in_produto, in_quant, false,
          in_valor_total, null, in_dthr_lancamento);

  -- o trigger caderneta_cliente_ai0 vincula o mov_produto acima
  insert into caderneta_cliente (dthr_lancamento, fk_cliente, fk_dependente,
                                 fk_pedido, fk_temporada)
  values (in_dthr_lancamento, in_cliente, in_dependente, v_id_pedido, in_temporada);
end $$;

-- Pagamento direto na caderneta (PR_PAGAR_CADERNETA_DIRETO)
create or replace function pr_pagar_caderneta_direto(
  in_dthr_lancamento timestamp, in_cliente integer, in_tp_pagamento integer,
  in_temporada integer, in_valor_total numeric)
returns void language plpgsql as $$
declare
  v_id_caderneta bigint;  -- %type herdaria o domínio d_id (NOT NULL) e falharia
begin
  if in_tp_pagamento is null then
    raise exception 'pr_pagar_caderneta_direto: in_tp_pagamento obrigatório';
  end if;

  insert into caderneta_cliente (dthr_lancamento, fk_cliente, fk_dependente, fk_temporada)
  values (in_dthr_lancamento,
          in_cliente,
          -- FB: "first 1" sem order by; aqui fixado no menor id
          (select d.id_dependentes
             from dependentes d
            where d.fk_cliente = in_cliente
            order by d.id_dependentes
            limit 1),
          in_temporada)
  returning id_caderneta into v_id_caderneta;

  insert into mov_produto (fk_caderneta, quantidade, pagamento, valor_total,
                           data_hora, tipo_pagamento)
  values (v_id_caderneta, 1, true, in_valor_total * -1,
          in_dthr_lancamento, in_tp_pagamento);
end $$;

-- Vendas acumuladas por dia da temporada ativa (PR_VENDAS_ACOMULADO, selecionável)
create or replace function pr_vendas_acomulado()
returns table (dia_mov date, anterior numeric(18,2), vendas numeric(18,2),
               pagamentos numeric(18,2), areceber numeric(18,2),
               vendas_acom numeric(18,2))
language plpgsql stable as $$
declare
  r record;
  v_desc_acom numeric(18,2) := 0;
begin
  anterior    := 0;
  vendas_acom := 0;
  areceber    := 0;
  for r in
    select mv.dia_mov as dia,
           sum(case when mv.pagamento then 0 else mv.valor_total end) as venda_dia,
           sum(case when mv.pagamento and mv.tipo_pagamento <> 5
                    then mv.valor_total * -1 else 0 end) as pagtos,
           sum(case when mv.pagamento and mv.tipo_pagamento = 5
                    then mv.valor_total * -1 else 0 end) as descontos
      from mov_produto mv
     where not mv.excluido
       and mv.dia_mov between
             (select t.periodo_inicial from temporadas t where t.ativo)
         and (select coalesce(t.periodo_final, current_date) from temporadas t where t.ativo)
     group by mv.dia_mov
     order by mv.dia_mov
  loop
    dia_mov     := r.dia;
    pagamentos  := r.pagtos;
    vendas      := r.venda_dia - r.descontos;
    areceber    := areceber + vendas - pagamentos;
    v_desc_acom := v_desc_acom + r.descontos;
    vendas_acom := vendas_acom + vendas;
    return next;
    anterior    := vendas_acom;
  end loop;
end $$;

create or replace view vendas_acomulado (dia_mov, anterior, vendas, pagamentos, areceber, vendas_acom)
as
select * from pr_vendas_acomulado();
