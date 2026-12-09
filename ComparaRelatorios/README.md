# ComparaRelatorios

Console Win64 do F4 do plano de migração. Faz duas coisas:

1. **Compara dados**: roda cada `TFDQuery` de `SELECT` dos `.dfm` no Firebird, com o SQL da versão anterior ao F3 (commit `0fe78a2`), e no PostgreSQL, com o SQL atual. As duas bases têm os mesmos dados, porque o banco PG foi migrado do mesmo `.FDB` pelo `MigraDados`. As linhas são comparadas campo a campo.
2. **Gera os relatórios**: abre as queries do `udtmRelatorios` como o `ufrmMain` faz, para a temporada ativa, e exporta cada `TfrxReport` em PDF a partir do PostgreSQL. Erros de script ou de campo do FastReport aparecem sem abrir a tela.

## Cenários de parâmetros

Para cada temporada, o programa pega uma amostra (`--amostra`, padrão 10) de clientes com caderneta, pedidos, mesas e produtos. As datas de início e fim são as da temporada. O valor de cada parâmetro sai do nome dele (`ID_CLIENTE`, `DATAINI`, `ID_PEDIDO`...). Cada query roda em todos os cenários distintos para os parâmetros que usa, até `--max-cenarios`.

Na comparação:
- números usam 4 casas;
- textos são comparados sem espaços à direita, por causa do `CHAR` do Firebird;
- as linhas são comparadas como conjunto.

Quando o conjunto bate mas a ordem difere numa query com `ORDER BY`, sai um `[ORDEM]`. Isso costuma ser empate na chave de ordenação.

## Uso

```powershell
pwsh -File ComparaRelatorios\build.ps1
# banco PG novo, migrado do mesmo .FDB:
psql -U postgres -c "create database condominio_f4 encoding 'UTF8' locale_provider icu icu_locale 'pt-BR' locale 'C' template template0"
psql -U postgres -d condominio_f4 -v ON_ERROR_STOP=1 -f Database.pg.sql
MigraDados\Win64\MigraDados.exe --fdb=C:\copia\DADOS.FDB --pg-banco=condominio_f4 --pg-porta=5432 --fb-dir=<runtime FB x64>
pwsh -File ComparaRelatorios\compara.ps1 -Fdb C:\copia\DADOS.FDB -FbDir <runtime FB x64> [--amostra=40] [--max-cenarios=60]
```

O `compara.ps1` extrai os `.dfm` do commit de referência para uma pasta temporária e chama o `.exe`. A saída vai para `ComparaRelatorios\Win64\saida`: o `ComparaRelatorios.txt` e um PDF por relatório. O `.exe` grava um `config.ini` ao lado de si para o `udtmCon` do app. Sem `--pg-senha`, a libpq usa o `pgpass.conf`.

Para gerar só os PDFs: `ComparaRelatorios.exe --so-relatorios [--pg-banco=...]`.

Ficam de fora:
- o `frepConta` (`uFrmConta`) e o `frepRelMesa` (`ufrmManutencaoMesa`): ficam em forms, então o PDF não é gerado, mas as queries deles são comparadas;
- o `frepPagamentos_old`, que não é usado.

Código de saída: 0 = tudo igual e todos os PDFs gerados, 1 = diferenças ou erros, 2 = falha geral.
