# Autenticação, Lacunas e Perguntas Abertas

> Unit: `autenticacao` | Arquivo: `ufrmValidaUsuario.pas`
> Lacunas que requerem decisão humana antes da reimplementação.
>
> ⏳ **STATUS [Revisor, 2026-06-29]:** Q-01 a Q-07 **ainda abertas** — são decisões de segurança da reimplementação, consolidadas em `_reversa_sdd/questions.md` (P-01 a P-06). Responda lá. Q-08 permanece 🟡 (acoplamento login/autorização).

---

## Q-01 — Algoritmo de hash de senhas 🔴

**Contexto:** o sistema atual armazena senhas como `MD5(senha)` sem salt. MD5 é considerado criptograficamente fraco para armazenamento de senhas — vulnerável a ataques de rainbow table e força bruta acelerada por GPU.

**Pergunta:** ao reimplementar, deve-se:

- (A) Manter MD5 sem salt — compatível com banco existente, sem necessidade de migração, aceita o risco dado o contexto desktop local
- (B) Migrar para bcrypt/Argon2 com salt — requer reset de senha de todos os usuários (hashes MD5 não podem ser convertidos, apenas substituídos)
- (C) Manter MD5 no curto prazo com campo `salt` adicionado para transição futura

**Impacto:** afeta `autenticacao/tasks.md` T-03 e `usuarios/tasks.md` (cadastro de novos usuários).

---

## Q-02 — Limite de tentativas de login 🔴

**Contexto:** o sistema atual não bloqueia após N falhas consecutivas — um atacante com acesso local pode tentar senhas indefinidamente.

**Pergunta:** implementar bloqueio por tentativas?

- (A) Não implementar — manter comportamento do legado (contexto desktop local, risco aceito)
- (B) Bloquear temporariamente após 5 falhas (ex.: 30 segundos de espera)
- (C) Bloquear permanentemente após 10 falhas (requer reset pelo admin)

**Impacto:** afeta `autenticacao/tasks.md` T-03 e possivelmente requer nova coluna `TENTATIVAS_FALHA` em `USUARIO`.

---

## Q-03 — Conceito de sessão pós-autenticação 🔴

**Contexto:** o sistema atual não mantém nenhum estado de "usuário logado" — cada operação sensível abre um novo modal de autenticação. O nome do usuário retornado por `confirmaUsuario` é uma variável local sem persistência.

**Pergunta:** o sistema reimplementado deve:

- (A) Manter o modelo stateless atual (uma verificação por operação, sem sessão)
- (B) Implementar sessão simples após login inicial (variável global com nome/papel do usuário logado)
- (C) Implementar token de sessão com expiração (mais complexo, adequado se o sistema evoluir para web/multi-usuário)

**Impacto:** define se será necessário um `AuthContext` global e muda a arquitetura de autorização de todos os módulos.

---

## Q-04 — Papéis de usuário (RBAC) 🔴

**Contexto:** o sistema atual não distingue papéis formalmente — qualquer usuário cadastrado pode autorizar exclusões na caderneta e acessar todas as funcionalidades. O único "controle de acesso" diferenciado é a senha hardcoded `'xcontrole1983'` para criar novos usuários (ver `usuarios/questions.md`).

**Pergunta:** ao reimplementar, deve-se:

- (A) Manter sem RBAC — qualquer usuário autenticado tem acesso total
- (B) Introduzir dois papéis simples: `operador` (acesso operacional) e `admin` (gestão de usuários, temporadas, relatórios)
- (C) Implementar RBAC completo com permissões granulares por funcionalidade

**Impacto:** muda a estrutura da tabela `USUARIO` e os pontos de verificação em todos os módulos.

---

## Q-05 — Log de autenticação 🔴

**Contexto:** não existe nenhum registro de quem acessou o sistema, quando, e se houve tentativas de acesso não-autorizadas.

**Pergunta:** implementar log de autenticação?

- (A) Não implementar — manter comportamento do legado
- (B) Registrar logins bem-sucedidos em tabela `LOG_ACESSO` (usuário, data/hora, IP se aplicável)
- (C) Registrar tanto sucessos quanto falhas (para detecção de ataques)

**Impacto:** se (B) ou (C), requer nova tabela no banco e INSERT em `autenticacao/tasks.md` T-04.

---

## Q-06 — Credenciais do banco hardcoded (SYSDBA/masterkey) 🔴

**Contexto:** embora seja um risco do módulo `conexao`, afeta diretamente a segurança do banco — qualquer pessoa com acesso ao executável (ou ao source) conhece as credenciais do Firebird.

**Pergunta:** externalizar credenciais para `config.ini` ou variável de ambiente?

- (A) Manter hardcoded — aceitável para embedded single-user em rede local fechada
- (B) Mover para `config.ini` (não versionado) — melhora sem adicionar complexidade
- (C) Usar variável de ambiente — mais seguro, mas incomum para apps desktop

**Impacto:** afeta `conexao/tasks.md` T-03; não afeta diretamente este módulo, mas é um risco relacionado.

---

## Q-07 — Senha de admin hardcoded (`'xcontrole1983'`) 🔴

**Contexto:** a senha para criar novos usuários está hardcoded em `ufrmCadUsuario.pas:89`. Qualquer pessoa com acesso ao source ou que inspecione o executável via decompilador pode criar usuários.

**Pergunta:**

- (A) Manter hardcoded — aceitável para o contexto operacional atual
- (B) Mover para configuração externa protegida
- (C) Substituir por autenticação de usuário admin cadastrado no banco

**Impacto:** afeta `usuarios/tasks.md` — design da tela de cadastro de usuários.

---

## Q-08 — Reutilização do modal de login como mecanismo de autorização 🟡

**Contexto:** o mesmo `TfrmValidaUsuario` é usado tanto para login inicial quanto para autorizar exclusões. Isso cria acoplamento implícito — qualquer mudança no fluxo de login (ex.: adicionar 2FA) afetará automaticamente o fluxo de autorização de exclusão.

**Pergunta:** ao reimplementar, separar os dois fluxos?

- (A) Manter unificado — simples, consistente com o legado
- (B) Separar em `LoginModal` (startup, com sessão) e `AuthorizeModal` (operações pontuais, mais leve)

**Impacto:** afeta a arquitetura de `autenticacao` e `caderneta`.

---

> **Como responder:** para cada questão, indique a opção escolhida (A/B/C) ou descreva uma abordagem customizada. As respostas alimentam diretamente as tarefas de implementação em `tasks.md`.
