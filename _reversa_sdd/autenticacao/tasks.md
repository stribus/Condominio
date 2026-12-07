# Autenticação, Tarefas de Implementação

> Unit: `autenticacao` | Arquivo: `ufrmValidaUsuario.pas`

## Pré-requisitos

- [ ] Unit `conexao` implementada e `dtmcon` disponível como singleton
- [ ] Tabela `USUARIOS` (plural) com campos `NOME`, `PWD` (hash MD5) e `HABILITADO` populada no banco
- [ ] Biblioteca de hash MD5 disponível no stack de destino

## Tarefas

- [ ] T-01 — Implementar carregamento de usuários habilitados
  - Origem no legado: `ufrmValidaUsuario.pas` — `fdqUsuario.Open` no `FormCreate` ou equivalente
  - Lógica: executar `SELECT NOME, PWD FROM USUARIOS WHERE HABILITADO = TRUE` (ou equivalente) e popular combo/lista de seleção
  - Critério de pronto: combo exibe apenas usuários habilitados; usuários desabilitados não aparecem
  - Confiança: 🟢

- [ ] T-02 — Implementar validação de campos obrigatórios no botão OK
  - Origem no legado: `ufrmValidaUsuario.pas` — início de `btnOkClick`
  - Lógica: bloquear se senha vazia (mensagem "Informe a Senha"); bloquear se nenhum usuário selecionado (mensagem "Informe o usuario"); modal permanece aberto em ambos os casos
  - Critério de pronto: clicar OK sem preencher qualquer campo obrigatório exibe mensagem específica e não fecha o modal
  - Confiança: 🟢

- [ ] T-03 — Implementar comparação de senha via MD5
  - Origem no legado: `ufrmValidaUsuario.pas` — `THashMD5.GetHashString(edtPassword.Text)` comparado com `fdqUsuarioPWD.AsString`
  - Lógica: calcular `MD5(senha_digitada)` e comparar com o hash armazenado no banco para o usuário selecionado; igualdade → autenticação bem-sucedida; diferença → mensagem "Senha não confere" e modal permanece aberto
  - Critério de pronto: senha correta fecha modal com sucesso; senha incorreta exibe mensagem sem fechar; sem limite de tentativas
  - Confiança: 🟢

- [ ] T-04 — Implementar `confirmaUsuario` como ponto de entrada público
  - Origem no legado: `ufrmValidaUsuario.pas` — class function `confirmaUsuario(Aowner)`
  - Lógica: criar instância do form, exibir como modal, retornar nome do usuário se `mrOk`, retornar `''` se cancelado ou fechado; destruir instância ao sair
  - Critério de pronto: chamadores recebem nome do usuário em caso de sucesso e `''` em caso de cancelamento; form não vaza memória
  - Confiança: 🟢

- [ ] T-05 — Integrar autenticação ao startup da aplicação
  - Origem no legado: `ufrmMain.pas` — chamada a `confirmaUsuario` antes de exibir a janela principal
  - Lógica: se `confirmaUsuario()` retornar `''`, encerrar a aplicação; se retornar nome, prosseguir e exibir janela principal
  - Critério de pronto: aplicação encerra ao cancelar login; prossegue normalmente ao autenticar com sucesso
  - Confiança: 🟢

- [ ] T-06 — Integrar autenticação à exclusão de lançamentos na caderneta
  - Origem no legado: `uFrmConta.pas` — `btn_excluirClick` chama `confirmaUsuario` antes do soft delete
  - Lógica: se `confirmaUsuario()` retornar nome não vazio, prosseguir com exclusão registrando o nome em `USER_DEL`; se retornar `''`, cancelar operação silenciosamente
  - Critério de pronto: exclusão só ocorre após autenticação bem-sucedida; `USER_DEL` registra o nome retornado
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01 — Happy path: selecionar usuário válido, digitar senha correta → `confirmaUsuario` retorna nome
- [ ] TT-02 — Senha incorreta: verificar que modal permanece aberto e exibe mensagem correta
- [ ] TT-03 — Campo vazio: clicar OK sem senha → mensagem específica, modal aberto
- [ ] TT-04 — Sem usuário selecionado: clicar OK sem selecionar → mensagem específica, modal aberto
- [ ] TT-05 — Cancelamento: fechar ou cancelar modal → `confirmaUsuario` retorna `''`
- [ ] TT-06 — Múltiplas tentativas: falhar 5 vezes consecutivas → sistema não bloqueia (comportamento esperado do legado)
- [ ] TT-07 — Integração com caderneta: exclusão sem autenticação bem-sucedida não executa soft delete

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01 — Se migrar para hash mais seguro (bcrypt/Argon2): criar script de migração que força reset de senha para todos os usuários (hashes MD5 existentes não podem ser convertidos, apenas substituídos)

## Ordem Sugerida

1. T-01 — carregamento de usuários (depende de `conexao`)
2. T-02, T-03 — validação e hash (podem ser implementados em paralelo)
3. T-04 — ponto de entrada público (depende de T-01, T-02, T-03)
4. T-05, T-06 — integrações nos chamadores (dependem de T-04)
5. TT-01 a TT-07 — testes após T-04

## Lacunas Pendentes (🔴)

- **Algoritmo de hash:** manter MD5 (compatível com banco atual, sem migration) ou migrar para bcrypt/Argon2 (requer reset de senhas de todos os usuários)? Decisão deve ser tomada antes de implementar T-03
- **Limite de tentativas:** implementar bloqueio após N falhas ou manter comportamento do legado (sem limite)? Requer decisão de produto
- **Log de autenticação:** registrar tentativas de login (sucesso e falha) em tabela de auditoria? Requer nova tabela no banco
