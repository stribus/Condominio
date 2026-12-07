# Temporadas, Tarefas de Implementação

## Pré-requisitos

- [ ] Tabela `TEMPORADAS` criada com colunas `ID`, `COD_TEMP`, `DESCRICAO`, `PERIODO_INICIAL`, `PERIODO_FINAL`, `ATIVO`
- [ ] Trigger `TR_TEMPOR_ATIVO` presente no banco (garante unicidade de `ATIVO=true`)
- [ ] `dtmcon` (módulo `conexao`) disponível e conectado
- [ ] Generator/sequence para `ID` da tabela `TEMPORADAS` configurado

## Tarefas

- [ ] T-01 — Implementar geração automática de `COD_TEMP` via `MAX(cod_temp)+1`
  - Origem no legado: `UfrmCadTemporada.pas` → `inserir` → `dtmcon.getNextCod('TEMPORADAS', 'COD_TEMP', '')`
  - Critério de pronto: ao abrir o form de inserção, `COD_TEMP` exibe o próximo valor disponível
  - Confiança: 🟢

- [ ] T-02 — Implementar pré-preenchimento de `DESCRICAO` com ano corrente
  - Origem no legado: `UfrmCadTemporada.pas` → `fdqTemporadaDESCRICAO.AsString := CurrentYear.ToString`
  - Critério de pronto: campo `DESCRICAO` exibe o ano do sistema ao abrir o form
  - Confiança: 🟢

- [ ] T-03 — Implementar `verificaCampos`: validar `COD_TEMP`, `DESCRICAO` e `PERIODO_INICIAL` obrigatórios
  - Origem no legado: `UfrmCadTemporada.pas:verificaCampos`
  - Critério de pronto: confirmação bloqueada com mensagem ao usuário se qualquer campo obrigatório estiver vazio
  - Confiança: 🟢

- [ ] T-04 — Implementar inserção dentro de transação explícita com rollback em exceção
  - Origem no legado: `UfrmCadTemporada.pas:btnOkClick` → `StartTransaction → Post → ApplyUpdates → Commit / Rollback`
  - Critério de pronto: falha de banco reverte a temporada; nenhum registro parcial fica no banco
  - Confiança: 🟢

- [ ] T-05 — Implementar/validar os dois triggers de `TEMPORADAS` (DDL confirmado em `Database.sql`)
  - Origem no legado: `Database.sql:522-543`; `UfrmCadTemporada.pas:desativaOutrasTemporadas` (stub vazio)
  - DDL confirmado:
    - `TR_TEMPOR_ATIVO` (`AFTER INSERT OR UPDATE`): se `new.ativo`, `UPDATE temporadas SET ativo=false WHERE ativo AND id_temporadas <> new.id_temporadas`
    - `TR_TEMPOR_DATA_FIM` (`AFTER INSERT`): `UPDATE temporadas SET periodo_final = dateadd(day,-1,new.periodo_inicial) WHERE periodo_final IS NULL AND periodo_inicial < dateadd(day,-1,new.periodo_inicial)`
  - Critério de pronto: criar segunda temporada ativa desativa a anterior **e** fecha o `PERIODO_FINAL` dela
  - Confiança: 🟢 *(DDL lido na revisão)*

- [ ] T-06 — Implementar edição de temporada existente (descrição e datas)
  - Origem no legado: `UfrmCadTemporada.pas:editar` → `SELECT * FROM TEMPORADAS WHERE ID = :id` → `ApplyUpdates(-1)`
  - Critério de pronto: alterações em `DESCRICAO`, `PERIODO_INICIAL`, `PERIODO_FINAL` persistidas sem afetar `ATIVO`
  - Confiança: 🟢

- [ ] T-07 — Implementar listagem de temporadas com grade de dados
  - Origem no legado: `ufrmTemporada.pas:TfrmTemporadas` → `fdqTemporadas` carregado no form
  - Critério de pronto: grade exibe todas as temporadas ordenadas por `COD_TEMP DESC`, com indicação visual de qual está ativa
  - Confiança: 🟢 (exibição); 🔴 (ações — stubs a implementar)

- [ ] T-08 — Implementar botões de ação na listagem (Incluir, Editar, Excluir, AtivaDesativa) — stubs no legado
  - Origem no legado: `ufrmTemporada.pas` — `btnIncluirClick`, `btnEditarClick`, `btnExcluirClick`, `btnAtivaDesativaClick` são `begin end`
  - Comportamento esperado **definido pelo usuário** (ver `temporadas/questions.md` Q-01/Q-02):
    - **Incluir/Editar:** invocam T-01 / T-06. Edição de temporada com movimentos: bloquear `PERIODO_INICIAL`/`PERIODO_FINAL`, permitir `DESCRICAO` (Q-04).
    - **Excluir:** **hard delete**; **bloquear** se houver pedidos/produtos/movimentos associados; **proibir** excluir a temporada ativa (Q-01).
    - **AtivaDesativa:** permite reativar temporada antiga sem afetar produtos/pedidos da anterior; botão mantido na UI (Q-02).
  - Confiança: 🟢 *(requisitos validados pelo usuário; implementação nova — não existia no legado)*

## Tarefas de Teste

- [ ] TT-01 — Criar temporada: verificar `COD_TEMP` sequencial, `ATIVO=true`, demais temporadas desativadas
- [ ] TT-02 — Tentar criar sem `DESCRICAO`: validar bloqueio com mensagem
- [ ] TT-03 — Criar segunda temporada: confirmar que a anterior fica com `ATIVO=false`
- [ ] TT-04 — Editar descrição de temporada: confirmar persistência sem alterar `ATIVO`
- [ ] TT-05 — Verificar rollback: simular falha de banco e confirmar ausência de registro parcial

## Tarefas de Migração de Dados

- [ ] TM-01 — Verificar DDL do trigger `TR_TEMPOR_ATIVO` em `Database.sql` e garantir presença no banco-alvo antes do primeiro uso

## Ordem Sugerida

1. T-01, T-02 (pré-condições do form de inserção)
2. T-03, T-04 (validação e persistência)
3. T-05 (trigger — pode ser feito em paralelo com T-04 se o banco já tiver o trigger)
4. T-06 (edição, depende da estrutura estabelecida em T-04)
5. T-07, T-08 (listagem — depende de T-01 e T-06)

## Lacunas Pendentes (🔴)

- Comportamento esperado ao clicar Excluir na listagem: hard delete? soft delete? bloquear se houver pedidos associados? Não implementado no legado — decisão necessária antes de T-08.
- Botão "AtivaDesativa" na listagem também é stub — semanticamente permitiria ativar uma temporada antiga; confirmar se deve ser implementado ou removido.
