# Clientes, Tarefas de Implementação

## Pré-requisitos

- [ ] Tabela `CLIENTE` criada com colunas `ID`, `CODIGO`, `NOME`, `ATIVO`, `PERMITIR_SALDO_NEGATIVO` e campos opcionais (endereço, contato, observações)
- [ ] Tabela `DEPENDENTE` criada com colunas `ID`, `FK_CLIENTE`, `NOME`, `PERMITIR_RETIRAR`
- [ ] Generator `gen_cliente` configurado no Firebird
- [ ] `dtmcon` (módulo `conexao`) disponível e conectado

## Tarefas

- [ ] T-01 — Implementar pré-alocação de ID via `genNextId('gen_cliente')` antes de abrir o form de inserção
  - Origem no legado: `ufrmCadClientes.pas:inserir` → `dtmcon.genNextId('gen_cliente')`
  - Critério de pronto: ID do cliente está disponível antes do modal abrir; dependentes já podem referenciar `FK_CLIENTE` durante a sessão de edição
  - Confiança: 🟢

- [ ] T-02 — Implementar geração de `CODIGO` via `MAX(CODIGO)+1`
  - Origem no legado: `ufrmCadClientes.pas:inserir` → `dtmcon.getNextCod('CLIENTE', 'CODIGO', '')`
  - Critério de pronto: campo `CODIGO` pré-preenchido sequencialmente ao abrir o form
  - Confiança: 🟢

- [ ] T-03 — Definir `ATIVO=true` e `PERMITIR_SALDO_NEGATIVO=true` como padrões na criação
  - Origem no legado: `ufrmCadClientes.pas:inserir`
  - Critério de pronto: cliente criado sem intervenção do usuário nestes campos já possui os valores padrão
  - Confiança: 🟢

- [ ] T-04 — Implementar `verificaCampos`: nome obrigatório e único
  - Origem no legado: `ufrmCadClientes.pas:verificaCampos`
  - Critério de pronto: (a) form bloqueado com mensagem se `NOME` vazio; (b) form bloqueado com mensagem se `NOME` já existe em outro registro
  - Confiança: 🟢

- [ ] T-05 — Implementar persistência do cliente via `ApplyUpdates`
  - Origem no legado: `ufrmCadClientes.pas:btnOkClick` → `fdqCliente.ApplyUpdates(-1)`
  - Critério de pronto: cliente persistido no banco ao confirmar o form
  - Confiança: 🟢

- [ ] T-06 — Implementar carregamento de cliente + dependentes no form de edição
  - Origem no legado: `ufrmCadClientes.pas:editar` → `fdqCliente` + `fdqDependente` por `FK_CLIENTE`
  - Critério de pronto: form de edição exibe dados do cliente e grid com todos os seus dependentes
  - Confiança: 🟢

- [ ] T-07 — Implementar adição de dependente inline via `TfrmCadDependente.inserir`
  - Origem no legado: `ufrmCadClientes.pas:btn_AddClick` → `TfrmCadDependente.inserir(self, ID_cliente)`
  - Critério de pronto: novo dependente aparece na grade após confirmar o modal; `PERMITIR_RETIRAR=true` padrão
  - Confiança: 🟢

- [ ] T-08 — Implementar edição de dependente inline via `TfrmCadDependente.editar`
  - Origem no legado: `ufrmCadClientes.pas:btnAlterClick` → `TfrmCadDependente.editar(self, ID_dep)`
  - Critério de pronto: alterações no dependente refletidas na grade; persistência feita pelo form pai
  - Confiança: 🟢

- [ ] T-09 — Implementar persistência sequencial cliente + dependentes na confirmação do form de edição
  - Origem no legado: `ufrmCadClientes.pas:btnOkClick` → `fdqCliente.ApplyUpdates(-1)` + `fdqDependente.ApplyUpdates(-1)`
  - Critério de pronto: ambos persistidos ao confirmar; cancelar descarta todas as alterações
  - Confiança: 🟢

- [ ] T-10 — Substituir SQL de validação de unicidade por query parametrizada (melhoria de segurança)
  - Origem no legado: `ufrmCadClientes.pas:verificaCampos` — usa `format('...%s...', [nome])`
  - Critério de pronto: query usa bind parameters (`:nome`, `:id`) em vez de interpolação de string
  - Confiança: 🟡 (melhoria — não altera comportamento funcional)

## Tarefas de Teste

- [ ] TT-01 — Criar cliente: verificar `CODIGO` sequencial, `ATIVO=true`, `PERMITIR_SALDO_NEGATIVO=true`
- [ ] TT-02 — Tentar criar cliente com nome vazio: validar bloqueio com mensagem
- [ ] TT-03 — Tentar criar cliente com nome duplicado: validar bloqueio com mensagem
- [ ] TT-04 — Criar cliente com dependentes: verificar `FK_CLIENTE` correto em todos os dependentes
- [ ] TT-05 — Editar cliente e adicionar dependente: confirmar persistência simultânea de ambos
- [ ] TT-06 — Cancelar edição com alterações pendentes: confirmar que nenhuma mudança é persistida
- [ ] TT-07 — Editar dependente: alterar `PERMITIR_RETIRAR` e confirmar persistência

## Tarefas de Migração de Dados

- [ ] TM-01 — Verificar e criar generator `gen_cliente` no banco-alvo antes da primeira inserção
- [ ] TM-02 — Confirmar constraint de unicidade de `NOME` na tabela `CLIENTE` (ou garantir via `verificaCampos`)

## Ordem Sugerida

1. T-01, T-02, T-03 (pré-condições do form de inserção)
2. T-04, T-05 (validação e persistência do cliente)
3. T-06 (carregamento para edição)
4. T-07, T-08 (dependentes inline — dependem de T-06)
5. T-09 (persistência final — depende de T-07 e T-08)
6. T-10 (melhoria de segurança — independente, pode ser feita em qualquer ponto)

## Lacunas Pendentes (🔴)

- Dois `ApplyUpdates` sequenciais sem transação explícita no fluxo de edição: se o `fdqDependente.ApplyUpdates` falhar após o `fdqCliente.ApplyUpdates` ter sucesso, o banco ficará em estado inconsistente. Avaliar se deve ser envolvido em transação explícita na reimplementação.
