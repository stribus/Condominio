# Produtos, Tarefas de Implementação

> Unit: `produtos` | Arquivos: `ufrmCadProdutos.pas`, `ufrmPesqProduto.pas`

## Pré-requisitos

- [ ] Unit `conexao` implementada (`dtmcon.getNextCod`, `dtmcon.genNextId`, `dtmcon.fdqCons`)
- [ ] Unit `temporadas` implementada (FK_TEMPORADA deve existir antes de criar produtos)
- [ ] Tabela `PRODUTOS` criada com constraints: PK, UK_NOME_TEMPORADA(FK_TEMPORADA, NOME), UK_PRODUTO_TEMPORADA(CODIGO, FK_TEMPORADA), NOT NULL em CODIGO/FK_TEMPORADA/NOME/VALOR_UNI
- [ ] Generator `gen_produto` criado no banco Firebird
- [ ] `TfrmCadBase` (ufrmCadPadrao) disponível — base herdada por `TfrmCadProduto`

## Tarefas

- [ ] T-01 — Implementar `inserir` (criação de produto)
  - Origem no legado: `ufrmCadProdutos.pas:70-97`
  - Critério de pronto: cria form com `FId=-1`; abre `fdqEdicao.Insert`; pré-preenche `CODIGO=getNextCod('PRODUTOS','codigo','fk_temporada=<id>')` e `FK_TEMPORADA`; ao confirmar, aloca `ID_RODUTOS=genNextId('gen_produto',1)`, `Post`, `ApplyUpdates(-1)`; ao cancelar, `Cancel`; libera form no `finally`
  - Confiança: 🟢

- [ ] T-02 — Implementar `editar` (edição de produto)
  - Origem no legado: `ufrmCadProdutos.pas:45-68`
  - Critério de pronto: abre `fdqEdicao` filtrado por `AId` em modo `Edit`; ao confirmar, `Post`/`ApplyUpdates(-1)`; ao cancelar, `Cancel`; libera form no `finally`
  - Confiança: 🟢

- [ ] T-03 — Implementar `verificaCampos` (validações de unicidade e preço)
  - Origem no legado: `ufrmCadProdutos.pas:99-165`
  - Critério de pronto:
    - Código duplicado na temporada → `ShowMessage` + `Result=False`
    - Nome duplicado na temporada → `ShowMessage` + `Result=False`
    - `VALOR_UNI` nulo → normaliza para 0
    - `VALOR_UNI < 0` → diálogo Sim/Não/Cancelar; "Sim" ou "Cancelar" → `Result=False`; "Não" → aceita
  - Confiança: 🟢

- [ ] T-04 — Implementar função interna `exists` (verificação de unicidade por SQL)
  - Origem no legado: `ufrmCadProdutos.pas:100-125`
  - Critério de pronto: monta `SELECT FIRST 1 1 FROM produtos WHERE <col>='<val>' AND id_rodutos<><id> AND fk_temporada=<temp>`; executa em `dtmcon.fdqCons`; retorna `not IsEmpty`; libera `TStringBuilder` no `finally`
  - Confiança: 🟢

- [ ] T-05 — Implementar `TfrmPesqProduto.pesquisa` (seletor modal)
  - Origem no legado: `ufrmPesqProduto.pas:107-116`
  - Critério de pronto: abre `fdqProdutos`; `ShowModal`; se `mrOk` retorna `fdqProdutosCODIGO.AsString`; senão retorna `''`; fecha `fdqProdutos`
  - Confiança: 🟢

- [ ] T-06 — Implementar busca incremental por teclado (`dbgrdProdutoKeyPress`)
  - Origem no legado: `ufrmPesqProduto.pas:71-80`
  - Critério de pronto: acumula teclas em `localiza`; Backspace remove último caractere; `Locate('descricao', localiza, [loCaseInsensitive, loPartialKey])` a cada tecla; Enter → `mrOk`; `lbl1.Caption` exibe texto digitado
  - Confiança: 🟢

- [ ] T-07 — Implementar limpeza de `localiza` na navegação (`dbgrdProdutoKeyDown`, `dbgrdProdutoMouseUp`, `dbgrdProdutoEndDock`)
  - Origem no legado: `ufrmPesqProduto.pas:65-85`
  - Critério de pronto: setas (key 38/29/40), clique com mouse e fim de drag limpam `localiza` para não interferir na próxima busca
  - Confiança: 🟢

- [ ] T-08 — Implementar ordenação por coluna (`dbgrdProdutoTitleClick`)
  - Origem no legado: `ufrmPesqProduto.pas:93-96`
  - Critério de pronto: clique no cabeçalho chama `sortColumn(fdqProdutos, Column)` e reordena o dataset
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01 — Inserir produto único: código e nome únicos na temporada → produto salvo com ID via generator
- [ ] TT-02 — Inserir com código duplicado: aviso exibido, `ApplyUpdates` não chamado
- [ ] TT-03 — Inserir com nome duplicado: aviso exibido, `ApplyUpdates` não chamado
- [ ] TT-04 — Inserir com VALOR_UNI nulo: campo normalizado para 0 antes de persistir
- [ ] TT-05 — Inserir com VALOR_UNI negativo + "Sim" (corrigir): form permanece aberto
- [ ] TT-06 — Inserir com VALOR_UNI negativo + "Não" (aceitar): produto salvo com preço negativo
- [ ] TT-07 — Editar produto: alterar nome/preço e confirmar → `ApplyUpdates` chamado; cancelar → sem alteração
- [ ] TT-08 — Pesquisa: digitação incremental navega para produto correspondente; Enter retorna CODIGO
- [ ] TT-09 — Pesquisa cancelada: retorna `''` sem persistência
- [ ] TT-10 — Ordenação: clique em coluna reordena grid da pesquisa

## Ordem Sugerida

1. T-04 (`exists`) antes de T-03 — é dependência interna
2. T-03 (`verificaCampos`) antes de T-01/T-02 — chamado por `btnOkClick` de `TfrmCadBase`
3. T-01 (inserir) → T-02 (editar) — após base CRUD pronta
4. T-05 a T-08 (pesquisa) são independentes do CRUD; podem ser desenvolvidos em paralelo
5. Testes TT-01 a TT-10 após constraints e generator validados em banco real

## Lacunas Pendentes (🔴)

- Campo `descricao` usado em `Locate` (`ufrmPesqProduto.pas:79`): confirmar alias ou nome de campo calculado no `.dfm` de `ufrmPesqProduto` antes de implementar T-06 — se mapeamento incorreto, `Locate` levanta exceção em runtime
- Nome do generator: código usa `'gen_produto'` (`:86`); `data-dictionary.md` lista `GEN_PRODUTO` em maiúsculas; confirmar nome exato em `Database.sql` (Firebird é case-insensitive para generators, mas confirmar para evitar surpresa)
