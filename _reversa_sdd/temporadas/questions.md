# Temporadas, Lacunas e Questões Abertas

> Gerado pelo Writer em 2026-06-28.
> Estas questões devem ser respondidas antes da reimplementação das funcionalidades marcadas como 🔴.
>
> ✅ **STATUS [Revisor, 2026-06-29]:** Q-01, Q-02, Q-04 **respondidas pelo usuário** e incorporadas a `requirements.md`/`design.md`/`tasks.md`. Q-05 (DDL do trigger) **resolvida** — confirmado `TR_TEMPOR_ATIVO` (e descoberto `TR_TEMPOR_DATA_FIM`). Q-03 (`PERIODO_FINAL`) permanece parcialmente aberta → ver `_reversa_sdd/questions.md` P-08.

---
ufrmTemporada.pas interface ainda não completamente implementada. Algumas ações de botão estão stubadas com `begin end` e não possuem comportamento definido no legado.
---

## Q-01 — Comportamento esperado ao excluir temporada

**Severidade:** 🔴 Blocante para T-08
**Origem:** `ufrmTemporada.pas:btnExcluirClick` — stub vazio `begin end`

O botão "Excluir" na listagem de temporadas não tem implementação no legado.

**Questões:**
1. A exclusão deve ser um hard delete ou soft delete?
R. hard delete
2. O sistema deve bloquear exclusão de temporadas que possuem pedidos, produtos ou movimentos financeiros associados?
R. sim, deve bloquear
3. A temporada ativa pode ser excluída? Se sim, o que acontece com a temporada ativa do sistema?
R. não, a temporada ativa não pode ser excluída

**Impacto:** sem resposta, a reimplementação não pode incluir a ação de exclusão com comportamento correto.

---

## Q-02 — Botão "AtivaDesativa" na listagem

**Severidade:** 🔴 Blocante para T-08
**Origem:** `ufrmTemporada.pas:btnAtivaDesativaClick` — stub vazio `begin end`

O botão existe na interface mas não executa nenhuma ação.

**Questões:**
1. O botão deve permitir reativar uma temporada antiga (ex.: correção de erro)? sim, deve permitir reativar uma temporada antiga
2. Ao ativar uma temporada antiga, os produtos e pedidos da temporada atual são afetados? não, não são afetados
3. Ou o botão deve ser removido da interface (comportamento não desejado)? não, o botão não deve ser removido da interface,

---

## Q-03 — PERIODO_FINAL obrigatório ou opcional?

**Severidade:** 🟡 Relevante para validação
**Origem:** `UfrmCadTemporada.pas:verificaCampos` — apenas `COD_TEMP`, `DESCRICAO` e `PERIODO_INICIAL` validados

`PERIODO_FINAL` aceita nulo no banco e não é validado no form.

**Questões:**
1. Uma temporada sem data de encerramento é um estado válido e intencional (temporada "em aberto")?
2. Relatórios de fechamento de temporada exigem `PERIODO_FINAL` preenchido?

---

## Q-04 — Proteção contra edição de temporada encerrada

**Severidade:** 🟡 Relevante para integridade
**Origem:** `UfrmCadTemporada.pas:editar` — sem verificação de estado da temporada

Não há lógica que impeça a edição de datas ou descrição de uma temporada já encerrada e com histórico de pedidos.

**Questões:**
1. Temporadas com movimentos associados devem ser protegidas contra edição? sim
2. Se sim, quais campos devem ser bloqueados (todos, ou apenas datas)? data inicial e final devem ser bloqueados, descrição pode ser editada

---

## Q-05 — DDL do trigger BIU_TEMPORADAS

**Severidade:** 🟡 Necessário para validação
**Origem:** inferido do stub `desativaOutrasTemporadas` em `UfrmCadTemporada.pas`

O trigger foi mencionado em comentário no código mas não foi lido diretamente do `Database.sql`.

**Questões:**
1. O trigger está definido como `BEFORE INSERT OR UPDATE` ou `AFTER`?
2. A condição de disparo é apenas quando `ATIVO = true` ou em qualquer alteração na tabela?
3. O trigger usa `NEW.ID` ou `NEW.COD_TEMP` como chave de exclusão das outras temporadas?

```sql
CREATE TRIGGER TR_TEMPOR_ATIVO FOR TEMPORADAS AFTER INSERT OR UPDATE
AS
begin
  if (new.ativo) then
  begin
    update temporadas t
    set
      t.ativo = false
    where
      T.ativo
      and t.id_temporadas <> new.id_temporadas;
  end
end;
```

> Ação: ler `Database.sql` e confirmar o DDL exato do trigger antes da reimplementação.
