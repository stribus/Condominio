# Temporadas

## Visão Geral

Gerencia os períodos de operação do clube (temporadas). Cada temporada delimita o escopo de produtos, pedidos e movimentações financeiras. Apenas uma temporada pode estar ativa por vez — a ativação de uma nova desativa automaticamente as demais via trigger de banco.

## Responsabilidades

- Criar temporadas com código sequencial e período de vigência
- Editar dados de temporada existente (descrição, datas)
- Garantir unicidade de temporada ativa (delegado ao banco via trigger)
- Listar temporadas cadastradas (funcionalidade parcialmente implementada)

## Regras de Negócio

- `COD_TEMP` é gerado como `MAX(cod_temp)+1` no momento da criação 🟢
- `DESCRICAO` é inicializada com o ano corrente (`CurrentYear`) como sugestão 🟢
- `ATIVO = true` na criação — a nova temporada já nasce ativa 🟢
- A desativação das demais temporadas é feita pelo trigger de banco `TR_TEMPOR_ATIVO` (`Database.sql:522-534`), não por código Delphi — o método `desativaOutrasTemporadas` é stub vazio 🟢 **(Correção [Revisor]: nome corrigido de `BIU_TEMPORADAS` — inexistente — para `TR_TEMPOR_ATIVO`)**
- Ao criar uma nova temporada, o trigger `TR_TEMPOR_DATA_FIM` (`Database.sql:536-543`) preenche automaticamente o `PERIODO_FINAL` da temporada anterior ainda em aberto com `nova.PERIODO_INICIAL − 1 dia` 🟢 **(achado [Revisor] — não documentado antes)**
- Inserção ocorre dentro de transação explícita (`StartTransaction → Commit/Rollback`) 🟢
- `PERIODO_INICIAL` é obrigatório; `PERIODO_FINAL` é opcional no DDL — mas, na prática, só fica nulo para a temporada mais recente (as anteriores são fechadas pelo trigger `TR_TEMPOR_DATA_FIM`) 🟢
- A tela de listagem (`ufrmTemporada`) carrega a grade mas todos os botões de ação (Incluir, Editar, Excluir, AtivaDesativa) são stubs sem implementação 🔴 — comportamento desejado **respondido pelo usuário** (ver bloco "Decisões do usuário" abaixo)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Criar nova temporada com código auto-gerado, descrição e período inicial | Must | Temporada aparece na listagem com `ATIVO=true`; demais ficam com `ATIVO=false` |
| RF-02 | Editar descrição e datas de temporada existente | Must | Dados alterados persistidos; `ATIVO` não alterado pelo usuário |
| RF-03 | Garantir apenas uma temporada ativa por vez | Must | Ativação de nova temporada desativa as anteriores automaticamente |
| RF-04 | Validar campos obrigatórios antes de persistir | Must | Form não fecha sem `COD_TEMP`, `DESCRICAO` e `PERIODO_INICIAL` preenchidos |
| RF-05 | Listar todas as temporadas cadastradas | Should | Grade exibe temporadas com indicação de qual está ativa |
| RF-06 | Ações de incluir/editar/excluir acessíveis a partir da listagem | Should | Botões funcionais na tela `ufrmTemporada` — atualmente stubs 🔴 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Confiabilidade | Inserção dentro de transação com rollback em exceção | `UfrmCadTemporada.pas:btnOkClick` | 🟢 |
| Integridade | Unicidade de temporada ativa garantida por trigger de banco | `Database.sql:TR_TEMPOR_ATIVO` (522-534) | 🟢 |
| Integridade | Fechamento automático da temporada anterior ao criar nova | `Database.sql:TR_TEMPOR_DATA_FIM` (536-543) | 🟢 |

## Decisões do usuário (validadas na revisão)

> Respostas fornecidas em `temporadas/questions.md`, incorporadas aqui pelo Revisor.

- **Exclusão de temporada (Q-01):** deve ser **hard delete**; o sistema **deve bloquear** a exclusão de temporadas que possuam pedidos, produtos ou movimentos associados; a **temporada ativa não pode ser excluída**. 🟢
- **Botão AtivaDesativa (Q-02):** **deve permitir reativar** uma temporada antiga; ao reativar, produtos e pedidos da temporada anterior **não são afetados**; o botão **não deve ser removido** da interface. 🟢
- **Proteção de temporada encerrada (Q-04):** temporadas com movimentos associados **devem ser protegidas** contra edição — `PERIODO_INICIAL` e `PERIODO_FINAL` ficam **bloqueados**, mas a `DESCRICAO` pode ser editada. 🟢
- **`PERIODO_FINAL` (Q-03):** permanece em aberto para validação — ver `_reversa_sdd/questions.md`. 🟡

## Critérios de Aceitação

```gherkin
Dado que nenhuma temporada existe
Quando o usuário cria uma temporada com descrição "Verão 2026" e período inicial "01/01/2026"
Então a temporada é gravada com ATIVO=true e COD_TEMP=1

Dado que existe uma temporada ativa com COD_TEMP=1
Quando o usuário cria uma segunda temporada
Então a nova temporada fica com ATIVO=true e a anterior com ATIVO=false

Dado que o usuário abre o form de criação
Quando confirma sem preencher DESCRICAO
Então o sistema exibe aviso e não fecha o form

Dado uma temporada existente
Quando o usuário edita a descrição e confirma
Então a descrição é atualizada sem alterar ATIVO nem outros campos
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criar temporada | Must | Sem temporada ativa, pedidos e produtos não podem ser cadastrados |
| Editar temporada | Must | Correção de descrição e datas de vigência |
| Unicidade de ativa | Must | Invariante de sistema — quebra integridade de relatórios |
| Listar temporadas | Should | Necessário para gestão, mas atualmente via grid direto |
| Ações de listagem (Incluir/Editar/Excluir via `ufrmTemporada`) | Could | Stubs — fluxo alternativo é acessar os forms diretamente |

> Prioridade inferida por frequência de chamada e posição na cadeia de dependências.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `UfrmCadTemporada.pas` | `TfrmCadTemporada.inserir`, `editar`, `verificaCampos` | 🟢 |
| `ufrmTemporada.pas` | `TfrmTemporadas` (listagem — botões são stubs) | 🔴 |
| `udtmCon.pas` | `getNextCod`, `genNextId` (geração de COD_TEMP) | 🟢 |
| `Database.sql` | `TR_TEMPOR_ATIVO` (unicidade de ativa) + `TR_TEMPOR_DATA_FIM` (fecha anterior) | 🟢 |
