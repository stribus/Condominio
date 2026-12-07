# Temporadas, Fluxos Detalhados

> Complementa `design.md`. Cobre os 3 fluxos distintos do módulo: inserção, edição e listagem (stub).

---

## Fluxo 1 — Criar Temporada

**Origem:** `UfrmCadTemporada.pas:inserir`  
**Disparador:** usuário aciona "Nova Temporada" no menu principal

```
[Menu principal]
    │
    ▼
TfrmCadTemporada.inserir(Aowner)
    │
    ├─ getNextCod('TEMPORADAS','COD_TEMP','') → COD_TEMP := MAX+1       🟢
    ├─ DESCRICAO := CurrentYear.ToString                                  🟢
    ├─ ATIVO := true                                                      🟢
    │
    ▼
[Form exibido ao usuário]
    │
    ├─ Usuário preenche DESCRICAO, PERIODO_INICIAL, (PERIODO_FINAL opt.)
    │
    ▼
btnOkClick
    │
    ▼
verificaCampos
    ├─ COD_TEMP vazio?      → ShowMessage → volta ao form
    ├─ DESCRICAO vazio?     → ShowMessage → volta ao form
    └─ PERIODO_INICIAL vazio? → ShowMessage → volta ao form
    │
    ▼ (campos válidos)
StartTransaction (fdtrans1)                                               🟢
    │
    ├─ fdqTemporada.Post
    ├─ fdqTemporada.ApplyUpdates(-1)
    │
    ▼
Commit
    │
    └─ [Banco executa trigger BIU_TEMPORADAS]                            🟡
           UPDATE TEMPORADAS SET ATIVO=false WHERE ID <> novo_id
    │
    ▼
ModalResult := mrOk
    │
    ▼
[Temporada criada — única ativa no sistema]

EXCEÇÃO:
    └─ Rollback (se fdtrans1.Active)
       raise → tratamento VCL padrão
```

---

## Fluxo 2 — Editar Temporada

**Origem:** `UfrmCadTemporada.pas:editar`  
**Disparador:** usuário seleciona temporada existente e aciona edição (menu ou botão)

```
[Chamador passa AId da temporada]
    │
    ▼
TfrmCadTemporada.editar(Aowner, AId)
    │
    ├─ fdqTemporada.Open (SELECT * FROM TEMPORADAS WHERE ID = :id)
    │
    ▼
[Form exibido com dados carregados]
    │
    ├─ Usuário edita DESCRICAO / PERIODO_INICIAL / PERIODO_FINAL
    │   (COD_TEMP e ATIVO não editáveis diretamente)
    │
    ▼
btnOkClick → verificaCampos
    │
    ├─ Inválido → ShowMessage → volta ao form
    │
    ▼ (válido)
fdqTemporada.ApplyUpdates(-1)                                            🟢
    │
    ▼
ModalResult := mrOk
    │
    ▼
[Temporada atualizada — ATIVO não alterado]
```

---

## Fluxo 3 — Listagem de Temporadas (Parcialmente Implementado)

**Origem:** `ufrmTemporada.pas:TfrmTemporadas`  
**Disparador:** usuário acessa tela de listagem de temporadas

```
[Menu principal → Temporadas]
    │
    ▼
TfrmTemporadas (form abre)
    │
    ├─ fdqTemporadas.Open
    │   SELECT * FROM TEMPORADAS ORDER BY COD_TEMP DESC               🟢 (exibição)
    │
    ▼
[Grade carregada com todas as temporadas]
    │
    ├─ Botão Incluir  → begin end  (STUB — sem implementação)         🔴
    ├─ Botão Editar   → begin end  (STUB — sem implementação)         🔴
    ├─ Botão Excluir  → begin end  (STUB — sem implementação)         🔴
    ├─ Botão AtivaDesativa → begin end (STUB)                         🔴
    └─ Botão Sair     → Close                                         🟢
```

> **Nota:** A listagem exibe dados corretamente mas nenhuma ação é executável a partir dela.
> Para criar/editar temporadas, o fluxo deve ser invocado diretamente (Fluxos 1 e 2 acima).

---

## Fluxo Implícito — Trigger de Banco (BIU_TEMPORADAS)

**Origem:** `Database.sql` (trigger inferido — não lido diretamente)  
**Disparador:** qualquer `INSERT` ou `UPDATE` em `TEMPORADAS` com `ATIVO = true`

```
[INSERT ou UPDATE em TEMPORADAS com ATIVO=true]
    │
    ▼
Trigger BIU_TEMPORADAS (BEFORE INSERT OR UPDATE)                      🟡
    │
    └─ UPDATE TEMPORADAS
         SET ATIVO = false
         WHERE ID <> NEW.ID
    │
    ▼
[Banco garante unicidade de temporada ativa]
```

> 🟡 INFERIDO — estrutura do trigger deduzida do stub `desativaOutrasTemporadas` comentado
> com nota `// transferido para trigger`. O DDL exato deve ser verificado em `Database.sql`.
