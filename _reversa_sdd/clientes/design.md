# Clientes, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmCadClientes.inserir` | `(Aowner: TComponent; AIdTemporada: Integer): Boolean` | `Boolean` | Class function. Cria novo cliente. `AIdTemporada` usado para escopo de contexto. |
| `TfrmCadClientes.editar` | `(Aowner: TComponent; AId: Integer): Boolean` | `Boolean` | Class function. Edita cliente + dependentes por ID. |
| `TfrmCadClientes.verificaCampos` | `(): Boolean` | `Boolean` | Valida nome obrigatório e único. |
| `TfrmCadDependente.inserir` | `(Aowner: TComponent; AIdCliente: Integer): Boolean` | `Boolean` | Class function. Abre modal de novo dependente; persistência feita pelo form pai. |
| `TfrmCadDependente.editar` | `(Aowner: TComponent; AId: Integer): Boolean` | `Boolean` | Class function. Abre modal de edição; persistência feita pelo form pai. |

## Fluxo Principal — Inserção de Cliente

1. `inserir` pré-aloca `ID` via `dtmcon.genNextId('gen_cliente')` — antes de abrir o form 🟢
2. Pré-preenche `CODIGO` = `dtmcon.getNextCod('CLIENTE', 'CODIGO', '')` 🟢
3. Define `ATIVO = true`, `PERMITIR_SALDO_NEGATIVO = true` 🟢
4. Exibe form modal
5. Usuário preenche `NOME`, campos opcionais (endereço, contato, observações)
6. `btnOkClick` → `verificaCampos`:
   - Se `NOME` vazio → `ShowMessage` → form permanece aberto
   - Se `NOME` duplicado (query SQL) → `ShowMessage` → form permanece aberto
7. Válido: `fdqCliente.Post` → `fdqCliente.ApplyUpdates(-1)` 🟢
8. `ModalResult := mrOk`

## Fluxo Principal — Edição de Cliente + Dependentes

1. `editar` abre `fdqCliente` com `SELECT * FROM CLIENTE WHERE ID = :id`
2. Abre `fdqDependente` com `SELECT * FROM DEPENDENTE WHERE FK_CLIENTE = :id`
3. Exibe form com dados do cliente + grid de dependentes
4. Usuário pode:
   - Editar campos do cliente diretamente
   - Clicar **Adicionar dependente** → `TfrmCadDependente.inserir(self, ID_cliente)` (modal inline)
   - Clicar **Editar dependente** → `TfrmCadDependente.editar(self, ID_dependente)` (modal inline)
5. Confirmação:
   - `fdqCliente.ApplyUpdates(-1)` 🟢
   - `fdqDependente.ApplyUpdates(-1)` 🟢
6. `ModalResult := mrOk`

## Fluxos Alternativos

- **Nome vazio:** `verificaCampos` retorna `false` → `ShowMessage('Informe o nome')` → form não fecha
- **Nome duplicado:** query retorna `count > 0` → `ShowMessage('Nome já cadastrado')` → form não fecha
- **Cancelar:** `ModalResult := mrCancel` → nenhum `ApplyUpdates` executado → mudanças descartadas
- **Dependente sem nome:** `TfrmCadDependente.verificaCampos` valida nome obrigatório antes do modal fechar

## Dependências

- `udtmCon.TdtmCon` (`dtmcon`) — `genNextId('gen_cliente')`, `getNextCod`, conexão FireDAC
- `ufrmCadDependentes.TfrmCadDependente` — form modal de cadastro/edição de dependente
- Tabelas: `CLIENTE` (PK: `ID`, gerado por `gen_cliente`), `DEPENDENTE` (FK: `FK_CLIENTE`)

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| ID pré-alocado via generator antes de abrir o form | `FId := dtmcon.genNextId(fdqEdicao.UpdateOptions.GeneratorName, 1)` em `inserir` (`ufrmCadClientes.pas:180`) — o nome do generator vem da propriedade `UpdateOptions.GeneratorName` do dataset (configurada no `.dfm`), **não** é o literal `'gen_cliente'` 🟡 *(nome real do generator a confirmar no `.dfm`)* | 🟢 (mecanismo) / 🟡 (nome) |
| Persistência do dependente delegada ao form pai | `TfrmCadDependente` não chama `ApplyUpdates`; quem persiste é `TfrmCadClientes` | 🟢 |
| Validação de unicidade via SQL com string interpolation | `format('...WHERE NOME=''%s'' AND ID<>%d', [nome, id])` | 🟡 |
| `PERMITIR_RETIRAR` padrão `true` quando nulo no banco | `if fdqDependentePERMITIR_RETIRAR.IsNull then ... := True` | 🟢 |
| Dois `ApplyUpdates` sequenciais sem transação explícita no `editar` | `fdqCliente.ApplyUpdates(-1)` seguido de `fdqDependente.ApplyUpdates(-1)` | 🟡 |

## Estado Interno

- `FId: Integer` — ID pré-alocado do cliente, injetado no `fdqEdicaoBeforeOpen` via parâmetro
- `fdqCliente` — buffer do registro do cliente em edição
- `fdqDependente` — buffer da lista de dependentes do cliente (filtrável por `FK_CLIENTE`)

## Observabilidade

Nenhum log estruturado. Erros de banco propagados como exceções VCL. Duplicidade de nome sinalizada via `ShowMessage` ao usuário. 🟡

## Riscos e Lacunas

- 🟡 Dois `ApplyUpdates` sequenciais sem transação explícita no fluxo de edição: se o segundo falhar, o cliente já foi persistido mas os dependentes não — estado inconsistente possível
- 🟡 SQL de validação de unicidade usa interpolação de string (`format`) em vez de bind parameters — superfície teórica de SQL injection (risco baixo em desktop embedded single-user)
- 🟡 `AIdTemporada` recebido em `inserir` mas não há evidência de uso direto no cadastro do cliente — possível parâmetro legado ou preparação para escopo futuro
- 🔴 Não há `editar` para `ufrmCadUsuario` (usuários do sistema) — mas **há** edição para clientes (`TfrmCadClientes.editar` é funcional); não confundir os dois módulos
