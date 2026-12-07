# Entradas e Saídas

> Unit: `entradas_saidas` | Arquivo: `ufrmCadEntradasSaidas.pas`
> Classe: `TfrmEntradasSaidas` (herda de `TfrmCadBase`)

## Visão Geral

Registra lançamentos financeiros avulsos do clube — receitas e despesas não vinculadas a pedidos de mesa ou caderneta de sócio. Cada lançamento declara uma descrição, um valor absoluto e um tipo (1 = entrada, -1 = saída), escopado à temporada ativa. Edição está intencionalmente desabilitada (stub que retorna `False`); exclusão tem campos preparados no banco mas sem interface implementada.

## Responsabilidades

- Inserir lançamento financeiro avulso com tipo, valor absoluto, descrição e temporada
- Validar que tipo (1 ou -1), valor (> 0) e descrição estão presentes antes de persistir
- Vincular o lançamento à temporada informada pelo chamador
- Normalizar separador decimal `.` → `,` no campo de valor (locale brasileiro)

## Regras de Negócio

- `TIPO` deve ser exatamente `1` (entrada) ou `-1` (saída) — qualquer outro valor é rejeitado 🟢 CONFIRMADO (`ufrmCadEntradasSaidas.pas:85-89`)
- `VALOR` deve ser positivo (> 0) — o sinal é representado por `TIPO`, não pelo valor em si 🟢 CONFIRMADO (`ufrmCadEntradasSaidas.pas:90-94`)
- `DESCRICAO` é obrigatória e não pode ser vazia ou só espaços 🟢 CONFIRMADO (`ufrmCadEntradasSaidas.pas:95-99`)
- A validação percorre TIPO → VALOR → DESCRICAO nessa ordem; cada falha exibe aviso e interrompe com `exit`, mas **não acumula** múltiplos avisos 🟢 CONFIRMADO (`ufrmCadEntradasSaidas.pas:83-100`)
- `DATA_HORA` é atribuída pelo banco (`current_timestamp` como default) — não definida pelo código Delphi 🟡 INFERIDO (campo não atribuído explicitamente; default no DDL: `data-dictionary.md`)
- `EXCLUIDO = false` é o padrão no banco; não há botão de exclusão na tela 🟢 CONFIRMADO (ADR-002; `state-machines.md` — estado EXCLUIDO sem transição de UI)
- Edição de lançamentos existentes não está implementada — `editar` retorna `False` imediatamente 🟢 CONFIRMADO (`ufrmCadEntradasSaidas.pas:57-60`)
- `FK_TEMPORADA` é preenchida pelo chamador antes do modal ser exibido 🟢 CONFIRMADO (`ufrmCadEntradasSaidas.pas:70`)
- `ID` da tabela `ENTRADA_SAIDA` não é IDENTITY, mas é gerado pelo trigger `ENTRADA_SAIDA_BI` (`Database.sql:635-639`, `BEFORE INSERT`): `if (new.id is null) then new.id = gen_id(gen_ENTRADA_SAIDA_id, 1)` 🟢 CONFIRMADO **(resolvido [Revisor] — antes 🔴 LACUNA)**

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Inserir lançamento financeiro avulso com tipo, valor e descrição | Must | Ao confirmar, `ENTRADA_SAIDA` recebe `DESCRICAO`, `VALOR`, `TIPO`, `FK_TEMPORADA`; `DATA_HORA` pelo banco |
| RF-02 | Validar que `TIPO` é 1 ou -1 antes de persistir | Must | `TIPO` com outro valor → aviso "Informe se é entrada ou saída" e bloqueio |
| RF-03 | Validar que `VALOR` é positivo (> 0) | Must | `VALOR = 0` ou negativo → aviso "Informe o valor da movimentação" e bloqueio |
| RF-04 | Validar que `DESCRICAO` não está vazia | Must | Campo vazio ou só espaços → aviso "Informe a descrição" e bloqueio |
| RF-05 | Vincular lançamento à temporada ativa | Must | `FK_TEMPORADA` preenchida com `AIdTemporada` antes de exibir o form |
| RF-06 | Converter separador decimal `.` para `,` no campo valor | Should | Digitação de `.` no campo valor é substituída por `,` (locale brasileiro) |
| RF-07 | Bloquear edição de lançamentos existentes | Won't | `editar` retorna `False` sem abrir interface |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Integridade | `ApplyUpdates()` persiste o lançamento; sem transação explícita — FireDAC usa auto-commit por padrão | `ufrmCadEntradasSaidas.pas:74` (`ApplyUpdates()` sem parâmetro) | 🟡 |
| Auditabilidade | Campos `EXCLUIDO`/`USER_DEL`/`DATA_HORA_EXC` presentes no schema para futura exclusão auditada | `ufrmCadEntradasSaidas.pas:20-22`; ADR-002 | 🟢 |

> Inferido a partir do código. Validar com equipe de operações.

## Critérios de Aceitação

```gherkin
# RF-01 a RF-05 — Inserção válida
Dado a temporada ativa com ID=10
Quando o operador abre "Inserir" e informa TIPO=1, VALOR=150,00, DESCRICAO="Aluguel espaço"
Então um registro é inserido em ENTRADA_SAIDA com FK_TEMPORADA=10, TIPO=1, VALOR=150,00

# RF-02 — TIPO inválido
Dado o form de inserção aberto
Quando o operador não seleciona tipo e clica OK
Então o sistema exibe "Informe se é uma entrada ou saída" e o form permanece aberto

# RF-03 — VALOR zero ou negativo
Dado o form de inserção aberto
Quando o operador informa VALOR=0 e clica OK
Então o sistema exibe "Informe o valor da movimentação" e o form permanece aberto

# RF-04 — DESCRICAO vazia
Dado o form de inserção aberto com TIPO=1 e VALOR=50,00
Quando o operador deixa DESCRICAO vazia e clica OK
Então o sistema exibe "Informe a descrição" e o form permanece aberto

# RF-07 — Edição bloqueada
Quando o chamador invoca editar(owner, idLancamento)
Então o método retorna False imediatamente sem abrir interface
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Inserir lançamento (RF-01) | Must | Única operação de escrita implementada |
| Validar tipo, valor, descrição (RF-02/03/04) | Must | Sem validação, o banco rejeitaria NOT NULL ou a lógica financeira seria quebrada |
| Vincular à temporada (RF-05) | Must | Relatório `frepIOS` agrupa entradas/saídas por temporada |
| Converter separador decimal (RF-06) | Should | Usabilidade — sem isso, digitação de `.` gera erro de conversão |
| Bloquear edição (RF-07) | Won't | Decisão arquitetural explícita — edição não está no escopo atual |

> Prioridade inferida por frequência de chamada e posição na cadeia de dependências.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `ufrmCadEntradasSaidas.pas` | `TfrmEntradasSaidas.inserir` (class function) | 🟢 |
| `ufrmCadEntradasSaidas.pas` | `TfrmEntradasSaidas.editar` (class function — stub) | 🟢 |
| `ufrmCadEntradasSaidas.pas` | `TfrmEntradasSaidas.verificaCampos` | 🟢 |
| `ufrmCadEntradasSaidas.pas` | `TfrmEntradasSaidas.dbcdtValorKeyPress` | 🟢 |
| `Database.sql` | Trigger `ENTRADA_SAIDA_BI` (635-639) — geração de `ID` via `gen_ENTRADA_SAIDA_id` | 🟢 *(lido na revisão)* |
