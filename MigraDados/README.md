# MigraDados

Console Win64 que copia os dados do `DADOS.FDB` (Firebird 3) para o PostgreSQL e valida o resultado (F2 do plano em `_reversa_sdd/migracao-postgres/plano.md`).

## O que faz

1. Lê o `.FDB` com Firebird 3 **embarcado x64**, numa transação snapshot somente leitura.
2. Confere que o banco PostgreSQL de destino está vazio.
3. Copia as 12 tabelas na ordem das FKs (`TFDBatchMove`), numa **transação única**: se algo falhar, faz rollback e o destino fica vazio. Durante a carga, só os triggers de usuário ficam desligados; FKs e CHECKs continuam valendo.
4. Ajusta cada sequence para `greatest(max(pk), valor do generator no FB)`.
5. Valida:
   - todas as tabelas **linha a linha, campo a campo** (FB × PG);
   - saldo por temporada/cliente (mesmo critério das telas), movimento por dia, entradas/saídas e `vendas_acomulado`;
   - textos com `?` nas colunas que estavam em WIN1250 (`cliente.obs`, `dependentes.obs`, `configuracoes.t_varchar`, `usuarios.pwd`), como aviso.

Retorno: `0` = migrado e idêntico; `1` = diferenças na validação; `2` = erro. O log é gravado em UTF-8 (`--log`).

## Uso

```
MigraDados --fdb=C:\caminho\DADOS.FDB --pg-banco=condominio
           [--fb-dir=<runtime Firebird x64>]   (padrão: C:\Program Files\Firebird\Firebird_3_0)
           [--pq-dir=<pasta da libpq x64>]     (padrão: C:\Program Files\PostgreSQL\17\bin)
           [--pg-servidor=127.0.0.1] [--pg-porta=5433]
           [--pg-usuario=postgres] [--pg-senha=...]
           [--log=MigraDados.log]
           [--so-validar]                      (não copia; só compara FB × PG)
```

O banco de destino precisa existir com o `Database.pg.sql` aplicado:

```
psql -U postgres -c "create database condominio encoding 'UTF8' locale_provider icu icu_locale 'pt-BR' locale 'C' template template0"
psql -U postgres -d condominio -v ON_ERROR_STOP=1 -f Database.pg.sql
```

O usuário do PG precisa ser dono das tabelas (para `alter table ... disable trigger user`).

## Build

```
pwsh -File MigraDados\build.ps1
```

Gera `MigraDados\Win64\MigraDados.exe` (pasta ignorada pelo git). Fontes em Windows-1252, sem BOM, CRLF.

## Runtime para levar ao cliente

Testado com estas pastas mínimas, sem Firebird nem PostgreSQL instalados no `PATH`.

**Firebird 3 x64 embarcado** (`--fb-dir`, ~19,5 MB), copiado de uma instalação Firebird 3.0.12 x64:

```
fbclient.dll  firebird.msg  icudt52.dll  icudt52l.dat  icuin52.dll  icuuc52.dll
msvcp100.dll  msvcr100.dll  zlib1.dll
plugins\engine12.dll
intl\fbintl.dll  intl\fbintl.conf
firebird.conf   (só: Providers = Engine12 / ServerMode = SuperClassic)
```

**libpq x64** (`--pq-dir`, ~7,9 MB), da pasta `bin` do PostgreSQL 17:

```
libpq.dll  libssl-3-x64.dll  libcrypto-3-x64.dll  libintl-9.dll  libiconv-2.dll  zlib1.dll
```

O `--fb-dir` deve ser uma pasta própria: o programa aponta a variável `FIREBIRD` para ela, então o Firebird que já existir no cliente não interfere.
