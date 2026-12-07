# Entradas e Saídas, Design Técnico

> Unit: `entradas_saidas` | Arquivo: `ufrmCadEntradasSaidas.pas`
> Classe: `TfrmEntradasSaidas` (herda de `TfrmCadBase`)

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmEntradasSaidas.inserir` | `(Aowner: TComponent; AIdTemporada: Integer)` class | `Boolean` | Abre form modal; persiste via `ApplyUpdates()`; retorno não é atribuído explicitamente (padrão `False`) |
| `TfrmEntradasSaidas.editar` | `(Aowner: TComponent; AId: Int64)` class | `Boolean` | Stub — retorna `False` sem abrir interface |
| `TfrmEntradasSaidas.verificaCampos` | `()` protected override | `Boolean` | Valida TIPO → VALOR → DESCRICAO; primeiro erro exibe aviso e faz `exit` |
| `TfrmEntradasSaidas.dbcdtValorKeyPress` | `(Sender; var Key: Char)` | — | Converte `.` em `,`; delega ao `inherited` |

### Campos do form (herdados + próprios)

| Campo | Tipo Delphi | Coluna no banco | Observação |
|-------|-------------|-----------------|------------|
| `fdqEdicao` (herdado) | `TFDQuery` | — | Query de edição; abre em modo `Insert` |
| `fdqEdicaoID` | `TLargeintField` | `ID` | PK não-IDENTITY — geração não identificada no código |
| `fdqEdicaoDESCRICAO` | `TStringField` | `DESCRICAO` | Obrigatório |
| `fdqEdicaoVALOR` | `TFMTBCDField` | `VALOR` | Valor absoluto > 0; digitado via `TJvDBCalcEdit` |
| `fdqEdicaoTIPO` | `TIntegerField` | `TIPO` | 1 = entrada, -1 = saída; selecionado via `TJvDBComboBox` |
| `fdqEdicaoDATA_HORA` | `TSQLTimeStampField` | `DATA_HORA` | Default `current_timestamp` no banco; não atribuído em Delphi |
| `fdqEdicaoEXCLUIDO` | `TBooleanField` | `EXCLUIDO` | Default `false`; sem UI de exclusão |
| `fdqEdicaoUSER_DEL` | `TStringField` | `USER_DEL` | Auditoria futura; não preenchido na inserção |
| `fdqEdicaoDATA_HORA_EXC` | `TSQLTimeStampField` | `DATA_HORA_EXC` | Auditoria futura; não preenchido na inserção |
| `fdqEdicaoFK_TEMPORADA` | `TLargeintField` | `FK_TEMPORADA` | Preenchido com `AIdTemporada` antes do modal |
| `dbcdtValor` | `TJvDBCalcEdit` | — | Campo de edição numérica com converter `.` → `,` |
| `JvDBComboBox1` | `TJvDBComboBox` | — | Seletor de TIPO (entrada/saída) |

## Fluxo Principal — Inserção (`inserir`)

1. Cria instância via variável global `frmEntradasSaidas` (`:64`) — padrão diferente do local `cadForm` dos outros módulos
2. `fdqEdicao.Open` → `fdqEdicao.Insert` — buffer novo em memória (`:68-69`)
3. `fdqEdicaoFK_TEMPORADA.AsInteger := AIdTemporada` (`:70`) — temporada pré-injetada
4. `ShowModal` — usuário preenche `DESCRICAO`, `VALOR` (via `dbcdtValor`) e `TIPO` (via `JvDBComboBox1`); `btnOkClick` (herdado) chama `verificaCampos`
5. Se `mrOk`: `fdqEdicao.Post` → `fdqEdicao.ApplyUpdates()` (`:73-74`)
6. Se `mrCancel`: nenhuma chamada explícita a `Cancel` — buffer descartado ao destruir o form
7. `finally`: `tryFreeAndNil(frmEntradasSaidas)` (`:78`)

> **Nota:** `inserir` usa a variável global `frmEntradasSaidas` em vez de uma variável local. Sem chamada explícita a `fdqEdicao.Cancel` no ramo `mrCancel`.

## Fluxo de Validação — `verificaCampos` (`:82-101`)

Ordem de verificação: **TIPO → VALOR → DESCRICAO** (cada falha faz `exit`):

1. `TIPO ≠ 1 AND TIPO ≠ -1` → `ShowMessage('Informe se é uma entrada ou saída.')` → `exit`
2. `VALOR <= 0` → `ShowMessage('Informe o valor da movimentação.')` → `exit`
3. `Trim(DESCRICAO) = ''` → `ShowMessage('Informe a descrição.')` → `exit`
4. Se todas passam: `Result := True`

> **Nota:** a ordem difere do flowchart em `flowcharts/entradas_saidas.md` (que mostra DESCRICAO → VALOR → TIPO). A ordem real no código é TIPO → VALOR → DESCRICAO.

## Fluxo Alternativo — Edição (`editar`)

```pascal
class function TfrmEntradasSaidas.editar(...): Boolean;
begin
  Result := false;   // stub — sem corpo
end;
```

Retorna `False` imediatamente. Nenhuma interface é aberta.

## Dependências

- `ufrmCadPadrao` (`TfrmCadBase`) — base com `fdqEdicao`, `btnOk`/`btnCancelar`, `btnOkClick` → `verificaCampos`
- `udtmCon` (`dtmcon`) — conexão FireDAC (herdada via `TfrmCadBase`)
- `UGeral` — `tryFreeAndNil`
- Tabela `ENTRADA_SAIDA` — persistência; default `EXCLUIDO=false`, `DATA_HORA=current_timestamp`
- `JvToolEdit`/`JvBaseEdits`/`JvDBControls` (JVCL) — `TJvDBCalcEdit` para campo de valor com conversão decimal

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Edição desabilitada (stub) — feature incompleta | `editar` retorna `False` (`:57-60`) | 🟢 |
| Sem transação explícita — delega ao `ApplyUpdates()` | Ausência de `StartTransaction`/`Commit` em `inserir`; outros módulos têm transação explícita | 🟢 |
| `ApplyUpdates()` sem parâmetro (vs. `-1` nos demais módulos) | `ufrmCadEntradasSaidas.pas:74` | 🟢 |
| `DATA_HORA` atribuída pelo banco (default), não pelo código | Ausência de atribuição de `fdqEdicaoDATA_HORA` antes do `Post` | 🟡 |
| Separador decimal `.` → `,` via `KeyPress` | `dbcdtValorKeyPress` (`:50-55`) | 🟢 |
| Campos de soft delete presentes no dataset mas sem UI | `fdqEdicaoEXCLUIDO`, `fdqEdicaoUSER_DEL`, `fdqEdicaoDATA_HORA_EXC` declarados (`:20-22`) | 🟢 |

## Estado Interno

`TfrmEntradasSaidas` não mantém estado protegido além dos campos herdados de `TfrmCadBase`. O form é criado e destruído em cada chamada a `inserir`.

## Observabilidade

Sem log de aplicação. Lançamentos rastreáveis via triggers de auditoria `IBE$LOG_*` do Firebird (se ativas). 🟡 INFERIDO

## Riscos e Lacunas

- 🟢 **[Revisor — RESOLVIDO]** `ID` em `ENTRADA_SAIDA` não é IDENTITY, mas o trigger `ENTRADA_SAIDA_BI` (`Database.sql:635-639`, `BEFORE INSERT`) preenche o `ID` com `gen_id(gen_ENTRADA_SAIDA_id, 1)` quando nulo. Por isso o código Delphi não atribui `fdqEdicaoID` e o `ApplyUpdates` funciona. A reimplementação deve replicar trigger + generator.
- 🟡 `ApplyUpdates()` sem parâmetro: em FireDAC, o comportamento padrão pode diferir de `ApplyUpdates(-1)` (usado nos outros módulos). Confirmar se para na primeira exceção (`MaxErrors=0`) ou continua.
- 🟡 Variável global `frmEntradasSaidas` usada diretamente (não variável local) — em cenário de chamada dupla simultânea ou re-entrância, a referência global poderia ser sobrescrita. No contexto mono-usuário/desktop atual, o risco é nulo.
- 🟡 Sem `fdqEdicao.Cancel` explícito no ramo `mrCancel` — o buffer sujo é descartado pelo destrutor do form. Não causa corrupção de dados, mas é inconsistente com o padrão dos outros módulos.
- 🟡 Ordem de validação no código (`TIPO → VALOR → DESCRICAO`) difere do flowchart documentado (`DESCRICAO → VALOR → TIPO`) — a spec correta é a do código.
