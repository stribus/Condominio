# VerificaSQL

Console Win64 que confere o SQL dos `.dfm` no PostgreSQL (F3 do plano de migração, item E1). Não grava nada no banco.

- `TFDQuery` com `SELECT`: abre no PG, com os parâmetros trocados por `NULL`, e compara a classe de cada campo persistente com a que o FireDAC cria. Usa as mesmas regras de mapeamento do app (`UMapeamentoPg.pas`, D8). Depois abre de novo com os campos persistentes do `.dfm`, como o app faz.
- `TFDUpdateSQL` e comandos sem `SELECT`: `EXPLAIN`, que valida o SQL sem executar.
- `TFDStoredProc`: `Prepare` e confere os parâmetros com o `ParamData` do `.dfm`.

O SQL montado nos `.pas` fica de fora.

## Uso

```powershell
pwsh -File VerificaSQL\build.ps1
VerificaSQL\Win64\VerificaSQL.exe [--pg-banco=condominio_mig] [--pg-porta=5432] [--filtro=ufrmPagamento]
```

Sem `--pg-senha`, a libpq usa o `%APPDATA%\postgresql\pgpass.conf`. O relatório sai em `VerificaSQL\Win64\VerificaSQL.txt`.

| Marca | Significado |
|---|---|
| `[OK]` | SQL válido e campos persistentes compatíveis |
| `[OK*]` | Abre, mas com divergência de tipo listada acima |
| `[ERRO]` | SQL inválido no PG, campo ausente ou parâmetro de função inexistente |
| `[ABRE]` | O SQL roda, mas a abertura com os campos do `.dfm` falha, como falharia no app |
| `[TIPO]` | Classe do campo no `.dfm` diferente da que o PG gera |
| `[AVISO]` | Tamanho de string diferente, componente sem SQL no `.dfm` |

Código de saída: 0 = sem erros, 1 = há `[ERRO]`/`[ABRE]`, 2 = falha geral.
