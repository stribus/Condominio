# Entradas e Saídas, Tarefas de Implementação

> Unit: `entradas_saidas` | Arquivo: `ufrmCadEntradasSaidas.pas`

## Pré-requisitos

- [ ] Unit `conexao` implementada (FireDAC disponível via `TfrmCadBase`)
- [ ] Unit `temporadas` implementada (o chamador deve passar `AIdTemporada` válido)
- [ ] Tabela `ENTRADA_SAIDA` criada com: `ID` (PK, gerado por trigger `ENTRADA_SAIDA_BI`/`gen_ENTRADA_SAIDA_id`), `DESCRICAO` NOT NULL, `VALOR` NUMERIC NOT NULL, `TIPO` INTEGER NOT NULL, `DATA_HORA` TIMESTAMP DEFAULT CURRENT_TIMESTAMP, `EXCLUIDO` BOOLEAN DEFAULT FALSE, `USER_DEL` VARCHAR(150), `DATA_HORA_EXC` TIMESTAMP, `FK_TEMPORADA` BIGINT NOT NULL FK → TEMPORADAS
- [ ] `TfrmCadBase` (ufrmCadPadrao) disponível — base herdada
- [ ] Trigger `ENTRADA_SAIDA_BI` + generator `gen_ENTRADA_SAIDA_id` criados no banco ✅ (confirmado em `Database.sql:635-639`)

## Tarefas

- [ ] T-01 — Implementar `inserir` (abertura do form e persistência)
  - Origem no legado: `ufrmCadEntradasSaidas.pas:62-80`
  - Critério de pronto: cria form, `fdqEdicao.Insert`, preenche `FK_TEMPORADA`, `ShowModal`; ao confirmar, `Post` + `ApplyUpdates()`; libera form no `finally`
  - Confiança: 🟢

- [ ] T-02 — Implementar `verificaCampos` (validações de TIPO, VALOR e DESCRICAO)
  - Origem no legado: `ufrmCadEntradasSaidas.pas:82-101`
  - Critério de pronto (ordem obrigatória — TIPO → VALOR → DESCRICAO):
    - `TIPO ≠ 1 AND TIPO ≠ -1` → aviso + `exit` + `Result=False`
    - `VALOR <= 0` → aviso + `exit` + `Result=False`
    - `Trim(DESCRICAO) = ''` → aviso + `exit` + `Result=False`
    - Todos válidos → `Result=True`
  - Confiança: 🟢

- [ ] T-03 — Implementar `dbcdtValorKeyPress` (converter separador decimal)
  - Origem no legado: `ufrmCadEntradasSaidas.pas:50-55`
  - Critério de pronto: tecla `.` substituída por `,`; `inherited` chamado
  - Confiança: 🟢

- [ ] T-04 — Implementar `editar` (stub)
  - Origem no legado: `ufrmCadEntradasSaidas.pas:57-60`
  - Critério de pronto: retorna `False` sem abrir interface; sem efeito colateral
  - Confiança: 🟢

- [ ] T-05 — Configurar `TJvDBComboBox` para TIPO (entrada/saída)
  - Origem no legado: `ufrmCadEntradasSaidas.pas:26` (`JvDBComboBox1`); campos definidos no `.dfm` (não lido)
  - Critério de pronto: combobox vinculado a `fdqEdicaoTIPO`; exibe "Entrada" e "Saída" como opções; valores 1 e -1 respectivamente
  - Confiança: 🟡 (mapeamento de valores no DFM não confirmado)

## Tarefas de Teste

- [ ] TT-01 — Inserção válida: TIPO=1, VALOR=100, DESCRICAO="Teste" → registro criado com FK_TEMPORADA correto
- [ ] TT-02 — Inserção com TIPO inválido: aviso exibido; nenhum registro criado
- [ ] TT-03 — Inserção com VALOR=0: aviso exibido; nenhum registro criado
- [ ] TT-04 — Inserção com VALOR negativo: aviso "Informe o valor"; nenhum registro criado
- [ ] TT-05 — Inserção com DESCRICAO vazia: aviso exibido; nenhum registro criado
- [ ] TT-06 — Cancelar inserção: nenhum registro criado; sem exceção
- [ ] TT-07 — Converter decimal: digitação de `.` no campo valor resulta em `,`
- [ ] TT-08 — `editar(owner, id)`: retorna `False`; nenhuma interface aberta

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01 — Confirmar mecanismo de geração de `ID` (trigger Firebird?) e replicar na nova implementação; sem isso, inserção falhará com violação de PK ou `ID=0` duplicado

## Ordem Sugerida

1. T-04 (`editar` stub) — trivial, confirmar comportamento
2. T-03 (`KeyPress`) — isolado, sem dependências
3. T-02 (`verificaCampos`) antes de T-01 — chamado por `btnOkClick` herdado
4. T-01 (`inserir`) após T-05 (combobox configurado) e mecanismo de ID resolvido (TM-01)
5. Testes apenas após TM-01 resolvido em banco real

## Lacunas Pendentes (🔴)

- ✅ **Geração de `ID`** — **resolvido [Revisor]:** trigger `ENTRADA_SAIDA_BI` (`Database.sql:635-639`) preenche `ID` via `gen_ENTRADA_SAIDA_id`. Replicar trigger + generator na reimplementação.
- 🔴 **Mapeamento do `TJvDBComboBox1`**: valores exatos vinculados a `TIPO=1` e `TIPO=-1` estão no `.dfm` não lido. Confirmar antes de T-05 e TT-01. *(permanece — depende do `.dfm`)*
- 🟡 **`ApplyUpdates()` vs `ApplyUpdates(-1)`**: confirmar comportamento de erro do FireDAC para a assinatura sem parâmetro usada nesta unit.
