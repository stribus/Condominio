# Clientes

## Visão Geral

Gerencia o cadastro de sócios do clube e seus dependentes autorizados. O cliente é o titular da caderneta de crédito/débito; seus dependentes podem consumir produtos em nome do titular, conforme permissões individuais.

## Responsabilidades

- Cadastrar novos sócios com código sequencial e ID pré-alocado
- Editar dados do sócio e gerir seus dependentes na mesma tela
- Validar unicidade de nome de cliente no sistema
- Controlar permissão de saldo negativo por cliente
- Cadastrar e editar dependentes vinculados ao titular

## Regras de Negócio

- `ID` do cliente é pré-alocado via `genNextId(fdqEdicao.UpdateOptions.GeneratorName, 1)` antes de abrir o form — necessário para que dependentes referenciem o `FK_CLIENTE` antes do commit 🟢 (mecanismo); o nome do generator vem do `.dfm`, presumivelmente `gen_cliente` 🟡 (`ufrmCadClientes.pas:180`)
- `CODIGO` = `MAX(CODIGO)+1` na tabela `CLIENTE` 🟢
- `ATIVO = true` e `PERMITIR_SALDO_NEGATIVO = true` por padrão na criação 🟢
- Nome do cliente é obrigatório e único em toda a tabela (sem escopo por temporada) 🟢
- A validação de unicidade usa SQL com string interpolation — sem bind parameters 🟡
- Dependentes são gerenciados inline no form do cliente (não em tela separada) 🟢
- `PERMITIR_RETIRAR = true` por padrão ao criar dependente 🟢
- Persistência do cliente e dos dependentes ocorre em sequência: `fdqCliente.ApplyUpdates` depois `fdqDependente.ApplyUpdates` 🟢
- Edição de usuário não existe (`editar` em `ufrmCadUsuario` é stub) — **mas edição de cliente existe** e é funcional 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Cadastrar cliente com nome único, código auto-gerado e ID pré-alocado | Must | Cliente aparece na listagem; `CODIGO` é sequencial; ID persiste corretamente |
| RF-02 | Validar nome obrigatório e único antes de persistir | Must | Form bloqueado com mensagem se nome vazio ou duplicado |
| RF-03 | Editar dados do cliente (nome, endereço, contato, observações) | Must | Alterações persistidas; `CODIGO` e `ID` não alteráveis |
| RF-04 | Adicionar dependentes ao cliente com permissão de retirada | Must | Dependente vinculado via `FK_CLIENTE`; `PERMITIR_RETIRAR=true` padrão |
| RF-05 | Editar dependente existente (nome, permissão de retirada) | Should | Alterações no dependente persistidas junto com o cliente |
| RF-06 | Controlar `PERMITIR_SALDO_NEGATIVO` por cliente | Should | Flag configurável; padrão `true` na criação |
| RF-07 | Persistir cliente e dependentes atomicamente | Must | Falha em qualquer ApplyUpdates não deixa estado inconsistente |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Integridade | ID pré-alocado garante FK válida entre cliente e dependentes antes do commit | `ufrmCadClientes.pas:inserir` → `genNextId('gen_cliente')` | 🟢 |
| Segurança | Query de unicidade usa string interpolation — superfície de SQL injection | `ufrmCadClientes.pas:verificaCampos` | 🟡 |

> Inferido a partir do código. Validar com equipe de operações.

## Critérios de Aceitação

```gherkin
Dado que nenhum cliente com nome "João Silva" existe
Quando o usuário cadastra cliente com nome "João Silva"
Então o cliente é gravado com ATIVO=true, PERMITIR_SALDO_NEGATIVO=true e CODIGO sequencial

Dado que já existe um cliente com nome "João Silva"
Quando o usuário tenta cadastrar outro cliente com o mesmo nome
Então o sistema exibe aviso de nome duplicado e não fecha o form

Dado que o usuário abre o form sem preencher o nome
Quando confirma
Então o sistema exibe aviso de campo obrigatório

Dado um cliente existente com 2 dependentes
Quando o usuário edita o nome do cliente e adiciona um terceiro dependente
Então cliente e todos os dependentes são persistidos na mesma operação

Dado um dependente com PERMITIR_RETIRAR=true
Quando o usuário desmarca a permissão e confirma
Então o dependente não pode mais ser usado como signatário em lançamentos de caderneta
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Cadastrar cliente | Must | Sem clientes não há caderneta nem pedidos anotados |
| Validar nome único | Must | Duplicidade causaria inconsistências em saldos e relatórios |
| Editar cliente + dependentes | Must | Correção de dados é operação rotineira |
| Controlar PERMITIR_SALDO_NEGATIVO | Should | Regra financeira importante mas com padrão seguro (true) |
| PERMITIR_RETIRAR no dependente | Should | Controle de acesso operacional por familiar |

> Prioridade inferida por frequência de chamada e posição na cadeia de dependências.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `ufrmCadClientes.pas` | `TfrmCadClientes.inserir`, `editar`, `verificaCampos`, `btn_AddClick`, `btnAlterClick` | 🟢 |
| `ufrmCadDependentes.pas` | `TfrmCadDependente.inserir`, `editar` | 🟢 |
| `udtmCon.pas` | `genNextId('gen_cliente')`, `getNextCod('CLIENTE','CODIGO','')` | 🟢 |
