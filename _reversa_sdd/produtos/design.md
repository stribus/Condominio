# Produtos, Design Técnico

> Unit: `produtos` | Arquivos: `ufrmCadProdutos.pas`, `ufrmPesqProduto.pas`
> Classes: `TfrmCadProduto` (herda de `TfrmCadBase`) · `TfrmPesqProduto`

## Interface

### `TfrmCadProduto` — CRUD de produtos

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmCadProduto.inserir` | `(Aowner: TComponent; AIdTemporada: Integer)` class | `Boolean` | Cria produto; `CODIGO` pré-calculado; `ID_RODUTOS` alocado após confirmar |
| `TfrmCadProduto.editar` | `(Aowner: TComponent; AId: Int64)` class | `Boolean` | Edita produto por `AId`; `ApplyUpdates` persiste |
| `TfrmCadProduto.verificaCampos` | `()` protected override | `Boolean` | Valida unicidade de código e nome; alerta sobre preço negativo |

### `TfrmPesqProduto` — seletor de produto

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmPesqProduto.pesquisa` | `()` | `string` | Abre modal, retorna `CODIGO.AsString` ou `''` se cancelado |

### Campos do form `TfrmCadProduto` (herdados + próprios)

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `FId` (herdado de `TfrmCadBase`) | `Int64` | `-1` na inserção; `AId` na edição |
| `fdqEdicao` (herdado) | `TFDQuery` | Query de edição — abre com parâmetro `FId` via `fdqEdicaoBeforeOpen` |
| `fdqEdicaoID_RODUTOS` | `TLargeintField` | Chave primária (typo histórico: "RODUTOS") |
| `fdqEdicaoCODIGO` | `TLargeintField` | Código de negócio por temporada |
| `fdqEdicaoFK_TEMPORADA` | `TLargeintField` | FK da temporada |
| `fdqEdicaoNOME` | `TStringField` | Nome do produto |
| `fdqEdicaoVALOR_UNI` | `TBCDField` | Preço unitário |

## Fluxo Principal — Inserção (`inserir`)

1. Cria instância de `TfrmCadProduto`; define `FId := -1` (`:78`)
2. `fdqEdicao.Open` → `fdqEdicao.Insert` — buffer novo em memória (`:79-80`)
3. Pré-preenche `CODIGO := dtmcon.getNextCod('PRODUTOS','codigo','fk_temporada=<id>')` (`:81-82`)
4. Define `FK_TEMPORADA := AIdTemporada` (`:83`)
5. `ShowModal` — usuário preenche `NOME` e `VALOR_UNI`; `btnOkClick` chama `verificaCampos`
6. Se `mrOk`: aloca `ID_RODUTOS := dtmcon.genNextId('gen_produto', 1)` (`:86`), `Post`, `ApplyUpdates(-1)` (`:87-88`)
7. Se `mrCancel`: `fdqEdicao.Cancel` (`:91`)
8. `fdqEdicao.Close`; `finally` libera form

## Fluxo Alternativo — Edição (`editar`)

1. Cria instância; define `FId := AId` (`:53`)
2. `fdqEdicao.Open` (query filtra por `FId` via `BeforeOpen`) → `fdqEdicao.Edit` (`:54-55`)
3. `ShowModal` — usuário edita campos; `btnOkClick` chama `verificaCampos`
4. Se `mrOk`: `Post`, `ApplyUpdates(-1)` (`:58-59`)
5. Se `mrCancel`: `fdqEdicao.Cancel` (`:62`)
6. `fdqEdicao.Close`; libera form

## Fluxo de Validação — `verificaCampos`

Função auxiliar interna `exists(AValId, AIdTemporada, ANomeCol, AValCol)`:
- Monta `SELECT FIRST 1 1 FROM produtos WHERE x.<col> = '<val>' AND id_rodutos <> <id> AND fk_temporada = <temp>` via `AppendFormat`
- Executa em `dtmcon.fdqCons`; retorna `not IsEmpty`

Sequência de validações (`ufrmCadProdutos.pas:127-165`):

1. `exists(..., 'codigo', CODIGO.AsString)` → se duplicado: `ShowMessage` + `Result := False`
2. `exists(..., 'nome', NOME.AsString)` → se duplicado: `ShowMessage` + `Result := False`
3. Se `VALOR_UNI.IsNull`: normaliza para `0`
4. Se `VALOR_UNI < 0`: `MessageBox` Sim/Não/Cancelar
   - `IDYES` (corrigir) → `Result := False`
   - `IDCANCEL` → `Result := False`
   - `IDNO` (manter negativo) → não altera `Result` → **aceita preço negativo**

> Nota: as validações 1 e 2 são independentes — ambos avisos podem ser exibidos na mesma invocação antes de retornar `False`.

## Fluxo — Pesquisa (`TfrmPesqProduto.pesquisa`)

1. `fdqProdutos.Close; fdqProdutos.Open` — carrega lista de produtos (`:109-110`)
2. `ShowModal` — operador navega/digita no grid
3. Busca incremental via `dbgrdProdutoKeyPress`:
   - Acumula caracteres em `localiza`; Backspace remove o último; setas limpam `localiza`
   - A cada tecla: `fdqProdutos.Locate('descricao', localiza, [loCaseInsensitive, loPartialKey])` (`:79`)
   - `lbl1.Caption := localiza` — exibe o texto digitado
4. Enter ou duplo-clique → `ModalResult := mrOk`
5. Se `mrOk`: retorna `fdqProdutosCODIGO.AsString` (`:113`); senão: retorna `''`
6. `fdqProdutos.Close`

## Dependências

- `udtmCon` (`dtmcon`) — `getNextCod`, `genNextId`, `fdqCons` (query de verificação), `conexao` (FireDAC)
- `ufrmCadPadrao` (`TfrmCadBase`) — classe base com `fdqEdicao`, `FId`, `btnOkClick`, `verificaCampos`
- `UGeral` — `sortColumn`, `tryFreeAndNil`
- Tabela `PRODUTOS` — persistência; constraints UK_NOME_TEMPORADA e UK_PRODUTO_TEMPORADA (dupla barreira)
- Generator `gen_produto` (Firebird) — alocação de `ID_RODUTOS`

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| ID alocado após confirmação do modal, não antes | `genNextId` em `mrOk` (`:86`), não no `Create`; evita buracos de sequence em cancelamentos | 🟢 |
| Código gerado no `Create` (antes do modal) | `getNextCod` chamado antes de `ShowModal` (`:81`); risco de duplicidade em concorrência, mas sistema é mono-usuário | 🟢 |
| Unicidade validada em Delphi + constraint de banco (dupla barreira) | `verificaCampos` + UK no DDL | 🟢 |
| SQL de validação por interpolação (não parametrizado) | `AppendFormat` em `exists` (`:101-124`) | 🟢 |
| Pesquisa retorna `CODIGO` (código de negócio), não `ID_RODUTOS` | `fdqProdutosCODIGO.AsString` (`:113`) | 🟢 |
| `Locate` usa campo `descricao` (não `NOME`) | `ufrmPesqProduto.pas:79` — possível alias no DFM | 🔴 |

## Estado Interno

`TfrmCadProduto` herda `FId` de `TfrmCadBase` como único estado mutável entre criação e modal.

`TfrmPesqProduto` mantém campo privado `localiza: string` como acumulador de busca incremental; resetado ao clicar/navegar com mouse.

## Observabilidade

Sem log de aplicação. Alterações em `PRODUTOS` rastreáveis via triggers de auditoria `IBE$LOG_*` do Firebird (se ativas). 🟡 INFERIDO

## Riscos e Lacunas

- 🔴 Campo `descricao` em `fdqProdutos.Locate` (`ufrmPesqProduto.pas:79`): a tabela `PRODUTOS` tem coluna `NOME`, não `descricao`. O mapeamento é feito no `.dfm` (não lido) — pode ser alias de coluna na query ou campo calculado. Se `Locate` usar nome de campo inexistente, levanta exceção em runtime.
- 🟡 `getNextCod` pré-calcula o código **antes** do modal. Em ambiente multi-usuário (fora do escopo atual de desktop mono-usuário), dois usuários poderiam receber o mesmo código; a UK de banco atuaria como barreira final.
- 🟡 Preço negativo aceito silenciosamente quando usuário responde "Não" — ausência de `IDNO` no `case` é comportamento implícito que pode surpreender.
- 🟡 `tryFreeAndNil(cadProduto)` no `finally` cobre exceções, mas `editar` e `inserir` não retornam `Boolean` de forma rastreável (retorno declarado mas nunca atribuído explicitamente) — `Result` fica com valor padrão `False` do Delphi; chamadores na lista de produtos ignoram o retorno.
