# Temporadas, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmCadTemporada.inserir` | `(Aowner: TComponent): Boolean` | `Boolean` | Class function. Cria nova temporada. Retorna `true` se confirmado. |
| `TfrmCadTemporada.editar` | `(Aowner: TComponent; AId: Integer): Boolean` | `Boolean` | Class function. Edita temporada por ID. |
| `TfrmCadTemporada.verificaCampos` | `(): Boolean` | `Boolean` | Valida `COD_TEMP`, `DESCRICAO`, `PERIODO_INICIAL`. |
| `TfrmTemporadas` | (form de listagem) | — | Carrega grade de temporadas; botões de ação são stubs. |

## Fluxo Principal — Inserção

1. `inserir` é chamado pelo menu principal
2. Pré-preenche `COD_TEMP` = `dtmcon.getNextCod('TEMPORADAS', 'COD_TEMP', '')` 🟢
3. Pré-preenche `DESCRICAO` = `CurrentYear` (ano corrente como string) 🟢
4. `ATIVO` = `true` 🟢
5. Exibe form modal ao usuário
6. Usuário preenche `DESCRICAO`, `PERIODO_INICIAL` (e opcionalmente `PERIODO_FINAL`)
7. `btnOkClick` → chama `verificaCampos`
8. Se válido: `StartTransaction` → `fdqTemporada.Post` → `ApplyUpdates` → `Commit`
9. Em exceção: `Rollback`
10. Trigger `TR_TEMPOR_ATIVO` (`AFTER INSERT OR UPDATE`) executa `UPDATE temporadas SET ativo=false WHERE ativo AND id_temporadas <> new.id_temporadas` 🟢
11. Trigger `TR_TEMPOR_DATA_FIM` (`AFTER INSERT`) fecha a temporada anterior: `UPDATE temporadas SET periodo_final = new.periodo_inicial − 1 dia WHERE periodo_final IS NULL ...` 🟢 **(achado [Revisor])**

## Fluxo Principal — Edição

1. `editar` recebe `AId` da temporada selecionada
2. Abre `fdqTemporada` com `SELECT * FROM TEMPORADAS WHERE ID = :id`
3. Exibe form com dados existentes
4. Usuário modifica campos (não altera `COD_TEMP` nem `ATIVO` diretamente)
5. `btnOkClick` → `verificaCampos` → `fdqTemporada.ApplyUpdates(-1)`

## Fluxos Alternativos

- **Campos inválidos:** `verificaCampos` retorna `false` → exibe `ShowMessage` com campo faltante → form permanece aberto
- **Exceção na transação:** `Rollback` é executado; erro é propagado via `raise` 🟡
- **`ufrmTemporada` (listagem):** exibe grade via `fdqTemporadas` (SELECT * FROM TEMPORADAS ORDER BY COD_TEMP DESC); botões Incluir/Editar/Excluir têm corpo vazio `begin end` 🔴

## Dependências

- `udtmCon.TdtmCon` (`dtmcon`) — conexão, `getNextCod`, `fdtrans1` para transações
- `Database.sql:TR_TEMPOR_ATIVO` — trigger responsável por `ATIVO` único (lógica delegada ao banco)
- `TfrmCadBase` — herança implícita via padrão do projeto (formulários de cadastro)

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Lógica de unicidade de ativa movida para trigger de banco | `UfrmCadTemporada.pas:desativaOutrasTemporadas` é stub vazio com comentário `// transferido para trigger` | 🟢 |
| `COD_TEMP` gerado por `MAX+1` (não por generator Firebird) | `getNextCod('TEMPORADAS', 'COD_TEMP', '')` | 🟢 |
| Transação explícita apenas no `inserir`; `editar` usa `ApplyUpdates` direto | `UfrmCadTemporada.pas:btnOkClick` | 🟢 |
| `DESCRICAO` pré-preenchida com ano corrente como UX helper | `fdqTemporadaDESCRICAO.AsString := CurrentYear.ToString` | 🟡 |

## Estado Interno

`TfrmCadTemporada` não mantém estado entre chamadas. O form é instanciado, usado e destruído a cada chamada de `inserir`/`editar` (padrão modal VCL). O estado persiste apenas no banco via tabela `TEMPORADAS`.

## Observabilidade

Nenhum log estruturado. Erros de banco são propagados como exceções Delphi (VCL `ShowException`). 🟡

## Riscos e Lacunas

- 🔴 `ufrmTemporada.pas` — todos os botões de ação (Incluir, Editar, Excluir, AtivaDesativa) são stubs `begin end`. A listagem de temporadas não permite nenhuma ação além de visualizar.
- 🟡 Se o trigger `TR_TEMPOR_ATIVO` for removido ou desabilitado no banco, o sistema passa a permitir múltiplas temporadas ativas sem qualquer aviso em código.
- 🟢 `PERIODO_FINAL` não é validado no form, mas o trigger `TR_TEMPOR_DATA_FIM` o preenche automaticamente para a temporada anterior ao criar a próxima — só a temporada mais recente fica com `PERIODO_FINAL` nulo.
- 🟢 **[Revisor — decisão do usuário]** Não há proteção em código contra editar temporada encerrada, mas a reimplementação **deve** bloquear edição de `PERIODO_INICIAL`/`PERIODO_FINAL` em temporadas com movimentos (a `DESCRICAO` permanece editável). Ver `temporadas/requirements.md` → "Decisões do usuário".
