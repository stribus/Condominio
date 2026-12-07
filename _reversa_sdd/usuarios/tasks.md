# Usuários, Tarefas de Implementação

> Unit: `usuarios` | Arquivo: `ufrmCadUsuario.pas`

## Pré-requisitos

- [ ] Unit `conexao` implementada (`dtmcon` disponível)
- [ ] Tabela `USUARIOS` (plural) criada com campos `ID`, `NOME`, `PWD`, `HABILITADO`, constraint `UNQ1_USUARIOS UNIQUE (NOME)`
- [ ] Generator `gen_usuarios_id` + trigger `USUARIOS_BI` (`BEFORE INSERT`) criados no banco — responsáveis pela geração do `ID`
- [ ] Decisão tomada sobre algoritmo de hash (ver `autenticacao/questions.md` Q-01)

## Tarefas

- [ ] T-01 — Implementar formulário modal de cadastro de usuário
  - Origem no legado: `ufrmCadUsuario.pas` — `TfrmCadUsuario` herdando de `TfrmCadBase`
  - Campos: nome (`edtNome`), senha (`edtPassword`, protegido), confirmação (`edtConfirma`, protegido), senha admin (`edtSenhaAdmin`, protegido)
  - Critério de pronto: form abre em branco, campos de senha ocultam o texto digitado
  - Confiança: 🟢

- [ ] T-02 — Implementar `verificaCampos` com todas as validações
  - Origem no legado: `ufrmCadUsuario.pas` — método `verificaCampos`
  - Validações em ordem:
    1. `edtNome` não vazio → aviso e retorna `False`
    2. `edtPassword.Text = edtConfirma.Text` → aviso se divergem e retorna `False`
    3. `edtSenhaAdmin.Text = 'xcontrole1983'` → aviso se incorreta e retorna `False`
  - Critério de pronto: cada validação falha independentemente com mensagem específica; form permanece aberto em todos os casos de falha
  - Confiança: 🟢

- [ ] T-03 — Implementar persistência do novo usuário após validação
  - Origem no legado: `ufrmCadUsuario.pas:48-67` (`inserir`) + `:94-95` (`verificaCampos`)
  - Lógica real (corrigida [Revisor]):
    1. `PWD` é atribuído em `verificaCampos`: `fdqEdicaoPWD.AsString := THashMD5.GetHashString(edtPassword.Text)`
    2. `inserir` faz apenas `fdqEdicao.Post` no ramo `mrOk` — **sem** `genNextId` e **sem** `ApplyUpdates(-1)` explícito
    3. O `ID` é gerado pelo trigger `USUARIOS_BI` (`gen_usuarios_id`); `HABILITADO=true` vem do DEFAULT do banco
  - Critério de pronto: registro inserido com `PWD` como hash (nunca texto puro); `ID` único via trigger; `HABILITADO=true`; nome duplicado → exceção tratada com "Usuário já cadastrado"
  - Confiança: 🟢

- [ ] T-04 — Implementar `inserir` como class function pública
  - Origem no legado: `ufrmCadUsuario.pas` — `class function inserir(Aowner): Boolean`
  - Lógica: criar form, exibir modal, executar T-03 se `mrOk`, retornar `True`; retornar `False` se cancelado; destruir form ao sair
  - Critério de pronto: retorna `True` com usuário criado no banco; retorna `False` sem side effects se cancelado
  - Confiança: 🟢

- [ ] T-05 — Implementar `editar` como stub que retorna False
  - Origem no legado: `ufrmCadUsuario.pas` — `class function editar` retorna `False` imediatamente
  - Critério de pronto: chamar `editar` não abre nenhum form e retorna `False`
  - Nota: manter o stub para compatibilidade com chamadores que testam o retorno
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01 — Happy path: preencher todos os campos corretamente incluindo senha admin → verificar registro no banco com PWD como hash MD5
- [ ] TT-02 — Nome vazio: clicar OK sem nome → aviso, form aberto, nenhum registro no banco
- [ ] TT-03 — Senhas divergentes: senha ≠ confirmação → aviso, form aberto
- [ ] TT-04 — Senha admin incorreta: qualquer valor ≠ `'xcontrole1983'` → aviso, form aberto
- [ ] TT-05 — Cancelamento: fechar ou cancelar → retorna `False`, nenhum registro criado
- [ ] TT-06 — IDs únicos: criar dois usuários consecutivamente → verificar IDs distintos e crescentes
- [ ] TT-07 — Campo `HABILITADO`: verificar que novo usuário aparece na lista de login imediatamente após criação

## Ordem Sugerida

1. T-01 — form (base para os demais)
2. T-02 — validações (necessário antes de T-03)
3. T-03, T-05 — persistência e stub (podem ser em paralelo após T-02)
4. T-04 — orquestração pública (depende de T-01, T-02, T-03)
5. TT-01 a TT-07 — após T-04

## Lacunas Pendentes (🔴)

- **Senha admin hardcoded:** antes de implementar T-02, decidir se `'xcontrole1983'` será mantida ou substituída (ver `autenticacao/questions.md` Q-07)
- **Algoritmo de hash:** antes de implementar T-03, confirmar se será MD5 (compatível com autenticação existente) ou hash mais seguro (ver `autenticacao/questions.md` Q-01)
- ~~**Nomes duplicados**~~ — **resolvido [Revisor]:** o banco JÁ garante unicidade via `UNQ1_USUARIOS UNIQUE (NOME)`; o legado trata a violação com a mensagem "Usuário já cadastrado". Não é lacuna.
- **Desabilitar usuário:** não há UI para `HABILITADO = false` — se necessário, requer nova funcionalidade além do escopo do legado
