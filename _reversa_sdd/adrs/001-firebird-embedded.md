# ADR-001 — Uso de Firebird Embedded (modo local, sem servidor TCP)

**Status:** Decidido · Revisado em 2025-12-23
**Confiança:** 🟢 CONFIRMADO (evidência em commits e código)

---

## Contexto

O pCondominios precisava de um banco de dados persistente para um sistema desktop VCL. A necessidade era simplicidade de implantação — sem instalação de servidor, sem configuração de porta, sem administração de instância Firebird separada.

O histórico de commits revela uma iteração na decisão:
- **2016-10**: Conexão via `connectiondefs` e `FDManager` (possivelmente modo servidor local)
- **2018-10-21**: Commit `disable embeded` — embedded temporariamente desativado, provavelmente tentativa de modo servidor TCP
- **2025-12-23**: Commit `Ajustes para usar o banco embarcado` — retorno definitivo ao embedded com inclusão de `fbclient.dll`, `firebird.conf`, `firebird.msg`, `fbtrace.conf`, configuração de `Protocol=Local` no código

## Decisão

Usar Firebird 3.0 em modo **embedded** (`Protocol = Local`). O arquivo `DADOS.FDB` fica na raiz do projeto. A DLL `fbclient.dll` é distribuída junto com o executável.

## Consequências

**Positivas:**
- Zero configuração na máquina do usuário — basta copiar a pasta e executar
- Sem processo de servidor separado — o banco abre dentro do processo Delphi
- Backup = copiar o arquivo `.FDB`

**Negativas:**
- Apenas uma instância do executável pode abrir o banco simultaneamente — sem multi-usuário real
- `udtmRelatorios` precisa reconectar programaticamente todos os FDQuery ao `dtmcon.conexao` em `AfterConstruction` (workaround obrigatório — o Designer do Delphi não preserva referências cruzadas entre DataModules em modo embedded)
- Detecção de ambiente em `udtmCon.DataModuleCreate` depende de busca por `fbclient.dll` nos diretórios pai — frágil se estrutura de pastas mudar

## Alternativas consideradas

| Alternativa | Por que descartada |
|-------------|-------------------|
| Firebird modo servidor TCP local | Tentado em 2018-10, revertido — aumenta complexidade de deployment |
| SQLite via FireDAC | Não considerado — sistema já iniciou com Firebird |
| Banco em nuvem | Fora do escopo — sistema é offline por design |
