# Perguntas para Validação — pCondominios

> Consolidado pelo Revisor em 2026-06-29.
> Reúne todas as lacunas 🔴 que ainda dependem de decisão humana após a revisão cruzada das specs.
> Responda cada pergunta (preencha o campo **Resposta**) e me avise (`reversa` ou "respondi").

---

## Situação das perguntas por unidade

| Origem | Status |
|--------|--------|
| `pedidos/questions.md` (Q-01 a Q-04) | ✅ **Respondidas** pelo usuário — incorporadas às specs nesta revisão |
| `temporadas/questions.md` (Q-01, Q-02, Q-04) | ✅ **Respondidas** — incorporadas |
| `temporadas/questions.md` (Q-03, Q-05) | Q-05 ✅ resolvida pelo DDL; Q-03 ⏳ ver P-08 abaixo |
| `autenticacao/questions.md` (Q-01 a Q-07) | ⏳ **Abertas** — decisões de segurança da reimplementação (P-01 a P-07 abaixo) |

---

## P-01 — Algoritmo de hash de senha 🔴

**Contexto:** senhas em `MD5(senha)` sem salt (`ufrmCadUsuario.pas:94`, `ufrmValidaUsuario.pas`).
**Spec afetada:** [`autenticacao/tasks.md` T-03], [`usuarios/tasks.md` T-03]
**Pergunta:** manter MD5 (compatível, sem migração) ou migrar para bcrypt/Argon2 com salt (exige reset de todas as senhas)?
**Impacto:** define o algoritmo e se há script de migração de senhas.

**Resposta:** <!-- preencha aqui -->

---

## P-02 — Limite de tentativas de login 🔴

**Contexto:** não há bloqueio após N falhas (`ufrmValidaUsuario.pas`).
**Spec afetada:** [`autenticacao/tasks.md` T-03]
**Pergunta:** implementar bloqueio (ex.: após 5 falhas) ou manter sem limite (comportamento do legado)?
**Impacto:** pode exigir coluna `TENTATIVAS_FALHA` em `USUARIOS`.

**Resposta:** <!-- preencha aqui -->

---

## P-03 — Conceito de sessão pós-login 🔴

**Contexto:** o sistema é stateless — cada operação sensível reabre o modal de autenticação.
**Spec afetada:** [`autenticacao/requirements.md`], arquitetura de autorização
**Pergunta:** manter stateless, introduzir sessão simples (usuário logado em memória) ou token com expiração?
**Impacto:** define se haverá um `AuthContext` global.

**Resposta:** <!-- preencha aqui -->

---

## P-04 — Papéis de usuário (RBAC) 🔴

**Contexto:** não há RBAC formal — qualquer usuário habilitado tem acesso total; a única distinção é a senha admin hardcoded (`permissions.md`).
**Spec afetada:** [`permissions.md`], tabela `USUARIOS`
**Pergunta:** manter sem RBAC, introduzir 2 papéis (`operador`/`admin`) ou RBAC granular?
**Impacto:** muda a estrutura de `USUARIOS` e os pontos de verificação em todos os módulos.

**Resposta:** <!-- preencha aqui -->

---

## P-05 — Log/auditoria de autenticação 🔴

**Contexto:** não há registro de quem acessou nem de tentativas falhas.
**Spec afetada:** [`autenticacao/tasks.md`]
**Pergunta:** não registrar, registrar só sucessos, ou sucessos + falhas?
**Impacto:** pode exigir tabela `LOG_ACESSO`.

**Resposta:** <!-- preencha aqui -->

---

## P-06 — Credenciais do banco (SYSDBA/masterkey) e senha admin (`xcontrole1983`) 🔴

**Contexto:** credenciais Firebird hardcoded (`udtmCon.pas:113-114`) e senha de criação de usuário hardcoded (`ufrmCadUsuario.pas:89`).
**Spec afetada:** [`conexao/tasks.md`], [`usuarios/tasks.md`]
**Pergunta:** manter hardcoded (aceitável em embedded local), mover para `config.ini` não versionado, ou substituir a senha admin por autenticação de usuário admin cadastrado?
**Impacto:** afeta a inicialização da conexão e o gate de criação de usuários.

**Resposta:** <!-- preencha aqui -->

---

## P-07 — Generator usado para o ID de `MOV_PRODUTO` (possível bug) 🔴

**Contexto (achado da revisão):** `ufrmManutencaoMesa.pas:322` gera o ID com `dtmcon.genNextId('GEN_PRODUTO')` — o generator de **PRODUTOS** — enquanto as stored procedures e o trigger `MOV_PRODUTO_BI0` usam `gen_mov_produto`. Dois generators independentes alimentam a mesma chave primária.
**Spec afetada:** [`mesas/design.md`], [`pedidos/design.md`], [`data-dictionary.md`]
**Pergunta:** isso é intencional (os dois generators nunca se cruzam na prática) ou é um bug latente a corrigir na reimplementação (padronizar tudo em `gen_mov_produto`)?
**Impacto:** se for bug, a reimplementação deve usar um único generator para evitar colisão de PK.

**Resposta:** <!-- preencha aqui -->

---

## P-08 — `PERIODO_FINAL` e relatórios de fechamento 🟡→🔴

**Contexto:** o trigger `TR_TEMPOR_DATA_FIM` preenche o `PERIODO_FINAL` da temporada anterior ao criar uma nova, então só a temporada mais recente fica com `PERIODO_FINAL` nulo (resolve parcialmente `temporadas/questions.md` Q-03).
**Spec afetada:** [`temporadas/requirements.md`]
**Pergunta:** algum relatório de fechamento de temporada exige `PERIODO_FINAL` preenchido **na temporada ativa** (a única que pode estar nula)? Se sim, é preciso validação no form.
**Impacto:** define se `PERIODO_FINAL` deve ser obrigatório no cadastro/edição da temporada ativa.

**Resposta:** <!-- preencha aqui -->

---

> As lacunas que dependem de **arquivos ainda não lidos** (`.dfm` dos forms, `ufrmMain.pas`) — SQLs dos relatórios, mapeamento do combo de TIPO em entradas/saídas, campo `descricao` na pesquisa de produtos, agregação de `fdqTotais` na caderneta — estão listadas em `gaps.md`. Elas **não** dependem de decisão sua: serão resolvidas lendo esses arquivos numa próxima passada (ou na fase de reconstrução).
