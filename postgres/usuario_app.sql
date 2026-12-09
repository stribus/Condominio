-- Usuário com que o pCondominios conecta (não usar o postgres no app).
-- Rodar como superusuário, conectado ao banco do sistema:
--   psql -h 127.0.0.1 -U postgres -d condominio -v senha=... -f postgres/usuario_app.sql
-- Pode rodar de novo: atualiza a senha e refaz os grants.

\if :{?senha}
\else
  \echo 'Informe a senha: -v senha=...'
  \quit
\endif

select format('create role condominio_app login password %L', :'senha')
 where not exists (select from pg_roles where rolname = 'condominio_app') \gexec
select format('alter role condominio_app login password %L', :'senha') \gexec

select format('grant connect, temporary on database %I to condominio_app', current_database()) \gexec
grant usage on schema public to condominio_app;
grant select, insert, update, delete on all tables in schema public to condominio_app;
grant usage, select, update on all sequences in schema public to condominio_app;
grant execute on all functions in schema public to condominio_app;

-- objetos criados depois pelo postgres (migrações) já nascem com acesso
alter default privileges for role postgres in schema public
  grant select, insert, update, delete on tables to condominio_app;
alter default privileges for role postgres in schema public
  grant usage, select, update on sequences to condominio_app;
alter default privileges for role postgres in schema public
  grant execute on functions to condominio_app;
