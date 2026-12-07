# Análise de Código — pCondominios

> Gerado pelo Archaeologist em 2026-06-28  
> doc_level: completo | Linguagem: Object Pascal (Delphi 12 Athens)

---

## Sumário Executivo

Sistema desktop Windows de gerenciamento de clube/condomínio de veraneio. Arquitetura monolítica VCL com padrão DataModule centralizado. 12 módulos funcionais organizados em formulários Delphi. Banco de dados Firebird 3.0 Embedded com lógica de negócio distribuída entre código Pascal e stored procedures SQL.

**Entidades principais:** 12 tabelas, 3 views, **5 stored procedures**, **8 triggers de negócio** (+ triggers de auditoria `IBE$LOG_*`)  
**Módulos analisados:** 12 de 12  
**Complexidade geral:** média-baixa (sistema CRUD com fluxo de pedidos)

> ⚠️ **Correção [Revisor]:** a contagem original ("4 stored procedures") omitia `PR_VENDAS_ACOMULADO` (`Database.sql:463-520`) — são **5** SPs. Além disso, os **8 triggers de negócio** (ver Adendo em `data-dictionary.md`) não foram inventariados pelo Archaeologist e são essenciais para a reimplementação.

---

## Módulo 1 — conexao

**Arquivos:** `udtmCon.pas`, `UConexao.pas`  
**Classe principal:** `Tdtmcon` (DataModule singleton global `dtmcon`)

### Funções principais

| Função | Parâmetros | Retorno | Descrição |
|--------|------------|---------|-----------|
| `DataModuleCreate` | `Sender: TObject` | — | Inicialização: detecta ambiente (debug/prod), força modo embedded, conecta |
| `getNextCod` | `ATabela, ACampo: string; AWhere: string` | `Int64` | Retorna `MAX(campo)+1` para gerar próximo código sequencial |
| `existsCod` | `AValId, AValCod: Largeint; ATabela, ANomeId, ANomeCod: string` | `Boolean` | Verifica se código já existe em outra linha |
| `genNextId` | `AGenerator: string; Aincremento: Integer` | `Integer` | Executa `gen_id(generator, n)` no Firebird |

### Algoritmo de inicialização (DataModuleCreate)

🟢 CONFIRMADO — detecta se executável está em `Win32\Debug\` (modo projeto):
```
lRootPath = ExtractFilePath(exe) + '..\..'
Se fbclient.dll E DADOS.FDB existem em lRootPath → usa raiz (modo dev)
Senão → usa diretório do executável (modo produção)
```

Parâmetros de conexão fixados em código:
- `DriverID=FB` / `Protocol=Local` / `User_Name=SYSDBA` / `Password=masterkey`
- `CharacterSet=WIN1252`
- `fdpdl1.Embedded := True` — força modo embedded

🔴 LACUNA — credenciais hardcoded (SYSDBA/masterkey). Nenhum mecanismo de rotação.

### `getNextCod` — geração de código de negócio

```pascal
SELECT COALESCE(MAX(campo), 0) FROM tabela [WHERE ...]
// retorna resultado + 1
```

🟡 INFERIDO — não usa transação exclusiva. Em concorrência (improvável no embedded single-user) há gap possível. Aceitável para embedded single-user.

### `UConexao.TConexao` — classe legada

🟢 CONFIRMADO — completamente bypassed. Todo código de uso de `TConexao` está comentado em `udtmCon.pas`. A classe existe mas não é usada no fluxo atual.

---

## Módulo 2 — autenticacao

**Arquivo:** `ufrmValidaUsuario.pas`  
**Classe:** `TfrmValidaUsuario`

### Funções principais

| Função | Parâmetros | Retorno | Descrição |
|--------|------------|---------|-----------|
| `confirmaUsuario` (class) | `Aowner: TComponent` | `String` | Exibe modal de login; retorna nome do usuário ou `''` |
| `btnOkClick` | — | — | Valida senha MD5 contra banco |

### Algoritmo de autenticação

🟢 CONFIRMADO:
1. Valida: senha não vazia, usuário selecionado no combo
2. Computa `md5senha := THashMD5.GetHashString(edtPassword.Text)`
3. Compara `md5senha` com `fdqUsuarioPWD.AsString` (armazenado no banco)
4. Se iguais → `ModalResult := mrOk`
5. `confirmaUsuario` retorna `fdqUsuarioNOME.AsString` se mrOk, `''` caso contrário

🔴 LACUNA — MD5 é algoritmo de hash fraco (vulnerável a rainbow tables). Sem salt.  
🔴 LACUNA — Nenhum controle de tentativas de login (sem bloqueio por N falhas).  
🔴 LACUNA — Sem sessão ou token pós-login — o formulário é apenas uma verificação pontual (usado também para autorizar exclusões na caderneta).

---

## Módulo 3 — usuarios

**Arquivo:** `ufrmCadUsuario.pas`  
**Classe:** `TfrmCadUsuario` (herda de `TfrmCadBase`)

### Funções principais

| Função | Retorno | Descrição |
|--------|---------|-----------|
| `inserir` (class) | `Boolean` | Cadastra novo usuário |
| `editar` (class) | `Boolean` | **Stub — sempre retorna False. Edição desabilitada.** |
| `verificaCampos` | `Boolean` | Valida nome, senha, confirmação e senha admin |

### Regras de negócio

🟢 CONFIRMADO:
- Nome obrigatório
- Senha obrigatória e deve conferir com confirmação
- **Senha de administrador hardcoded:** `'xcontrole1983'` — exigida para criar usuário
- Senha armazenada como MD5: `THashMD5.GetHashString(edtPassword.Text)`

🔴 LACUNA — Senha de admin hardcoded no código-fonte. Risco de segurança se repositório for público.  
🔴 LACUNA — Não existe `editar` — usuário criado errado não pode ser corrigido.

---

## Módulo 4 — temporadas

**Arquivos:** `UfrmCadTemporada.pas`, `ufrmTemporada.pas`  
**Classes:** `TfrmCadTemporada`, `TfrmTemporadas`

### Funções principais

| Função | Descrição |
|--------|-----------|
| `inserir` (class) | Cria nova temporada com transação |
| `editar` (class) | Edita temporada existente |
| `verificaCampos` | Valida cod_temp, descricao, periodo_inicial |
| `desativaOutrasTemporadas` | **Stub vazio** — lógica movida para trigger do banco |

### Regras de negócio

🟢 CONFIRMADO:
- `COD_TEMP` = `MAX(cod_temp)+1` (via `getNextCod`)
- Descrição inicializada com `CurrentYear` (ano corrente)
- `ATIVO=true` ao criar
- Inserção dentro de transação explícita: `StartTransaction` → `Post/ApplyUpdates` → `Commit` (com Rollback em exceção)
- Desativação de outras temporadas: **movida para trigger do banco** (código comentado com nota `// transferido para trigger`)

🟡 INFERIDO — O trigger de desativação provavelmente desativa `ATIVO=false` em todas as outras temporadas ao inserir/ativar uma nova.

🔴 LACUNA — `TfrmTemporadas` (listagem de temporadas): todos os botões (Add, Edit, Del, AtivaDesativa) são stubs vazios `{}`. Funcionalidade de listagem aparentemente não implementada.

---

## Módulo 5 — clientes

**Arquivos:** `ufrmCadClientes.pas`, `ufrmCadDependentes.pas`  
**Classes:** `TfrmCadClientes`, `TfrmCadDependente`

### Funções principais

| Função | Descrição |
|--------|-----------|
| `inserir` (class) | Cadastra cliente + dependentes inline |
| `editar` (class) | Edita cliente + dependentes simultaneamente |
| `verificaCampos` | Valida nome único |
| `btn_AddClick` | Abre TfrmCadDependente para inserir dependente inline |
| `btnAlterClick` | Abre TfrmCadDependente para editar dependente selecionado |

### Regras de negócio

🟢 CONFIRMADO:
- ID pré-alocado via `genNextId` antes de abrir o form (necessário para dependentes referencialarem FK_CLIENTE)
- `CODIGO` = `MAX(codigo)+1` na tabela CLIENTE
- `ATIVO=true`, `PERMITIR_SALDO_NEGATIVO=true` por padrão ao criar
- Nome obrigatório e único (verificação por SQL dinâmico)
- Dependentes carregados inline no form do cliente (não em janela separada)
- Atualização: `fdqEdicao.ApplyUpdates(-1)` seguido de `fdqDependente.ApplyUpdates(-1)`

🟡 INFERIDO — SQL de validação de unicidade usa string interpolation (`format('...%s...', [nome])`). Sem parametrização — superfície de SQL injection (baixo risco em desktop single-user embedded).

### `TfrmCadDependente`
- `PERMITIR_RETIRAR`: defaults `true` se nulo
- Nome obrigatório
- `inserir` e `editar`: ambos apenas exibem o modal sem lógica de persistência própria (persistência feita pelo form pai `TfrmCadClientes`)

---

## Módulo 6 — mesas

**Arquivos:** `ufrmCadMesas.pas`, `ufrmManutencaoMesa.pas`  
**Classes:** `TfrmCadMesas`, `TfrmManutencaoMesa`

### Cadastro de Mesas (TfrmCadMesas)

| Função | Descrição |
|--------|-----------|
| `inserir` | Cria mesa com código auto-gerado e ATIVA=true |
| `editar` | Edita mesa existente |
| `verificaCampos` | Valida descricao obrigatória, código único |

### Manutenção de Mesa — Operação (TfrmManutencaoMesa)

| Função | Descrição |
|--------|-----------|
| `Editar` (class) | Abre mesa para operação: adicionar produtos, fechar |
| `getPedidoId` | Cria pedido lazy via gen_pedido se ainda não existe |
| `btnAdicionarClick` | Busca produto por código, calcula total, appends mov_produto |
| `btnExcluirClick` | Remove item do pedido (hard delete em memória) |
| `btnFecharClick` | Persiste pedido+movimentos em transação, abre tela de fechamento |
| `btnPagarClick` | Pagamento parcial de itens selecionados — insere mov_produto negativo |
| `btnMoveMesaClick` | Troca a mesa vinculada ao pedido |
| `dbgrdMovProdutoDblClick` | Toggle flag PARCIAL no item (seleção para pagamento parcial) |

### Algoritmos chave

**Adição de produto:**
```
edtProduto.Text = código do produto
edtQtd.Value = quantidade (default 1)
Atalho: 'x' ou '*' no campo produto → move texto para qtd
VALOR_TOTAL = quantidade * VALOR_UNI do produto
```

**Criação lazy de pedido (`getPedidoId`):**
```
Se fdqPedidoID_PEDIDO.IsNull:
  fdqPedido.Edit (se necessário)
  fdqPedidoID_PEDIDO := dtmcon.genNextId('gen_pedido')
Return fdqPedidoID_PEDIDO
```

**Pagamento parcial:**
```
Se totalMarcado <> 0: usa totalMarcado (itens com flag PARCIAL)
Senão: usa total geral do pedido
Insere MOV_PRODUTO com PAGAMENTO=true e VALOR_TOTAL = -1 * valorPago
```

**Fechamento de mesa (`btnFecharClick`):**
```
StartTransaction
  ApplyUpdates(pedido)
  ApplyUpdates(movimentos)
Commit
Se total > 0: chama TfrmPagamento.FecharConta → fecha/anota
```

🟢 CONFIRMADO — Itens "excluídos" durante operação da mesa: `fdqMovProduto.Delete` (hard delete antes de persistir). Diferente da exclusão na caderneta (soft delete com usuário/timestamp).

---

## Módulo 7 — pedidos

**Arquivos:** `ufrmManutencaoMesa.pas`, `ufrmAnotar.pas`  
**Classes:** `TfrmManutencaoMesa`, `TfrmAnotar`

### Ciclo de vida do pedido

🟢 CONFIRMADO:
```
ABERTO: DTHR_ABERTURA preenchida, DTHR_FEXAMENTO null
FECHADO PAGO: DTHR_FEXAMENTO preenchida, ANOTAR=false, TP_PAGAMENTO definido
FECHADO ANOTADO: DTHR_FEXAMENTO preenchida, ANOTAR=true, TP_PAGAMENTO=1
```

### TfrmAnotar — lançamento direto na caderneta

| Função | Descrição |
|--------|-----------|
| `anotar` (class) | Abre form para lançar produto diretamente na caderneta do cliente |
| `btnOkClick` | Valida e executa SP PR_LANCAR_CADERNETA_DIRETO |

**Regras de negócio (btnOkClick):**
1. Produto por código (lookup igual ao da mesa)
2. Dependente autorizado obrigatório (PERMITIR_RETIRAR)
3. Validação de saldo: `(saldo_atual + total_novo) > 0` → bloqueia se cliente não permite negativo
4. Data/hora informadas manualmente (diferente do pedido de mesa que usa timestamp automático)
5. Executa `PR_LANCAR_CADERNETA_DIRETO` via `TFDStoredProc`

**Semântica do saldo:**
🟢 CONFIRMADO **(corrigido [Revisor])** — Saldo é **positivo quando o cliente deve** (dívida) e negativo quando tem crédito. Consumo entra em `MOV_PRODUTO` com `VALOR_TOTAL > 0`; pagamentos com `VALOR_TOTAL < 0`. A view `SALDO_CLIENTE` faz `SUM(valor_total)` (`Database.sql:281`). Logo `Total` (produto a lançar) é positivo e a guarda `(saldo + Total) > 0` bloqueia corretamente quando o cliente sem permissão de saldo negativo não tem crédito que cubra o lançamento. *(A inferência original — "saldo negativo = dívida" — estava invertida; confirmado pelo usuário em `pedidos/questions.md` Q-01.)*

---

## Módulo 8 — pagamento

**Arquivo:** `ufrmPagamento.pas`  
**Classe:** `TfrmPagamento`

### Interface pública (class functions)

| Função | Modo | Descrição |
|--------|------|-----------|
| `pagar(AValorTotal, out OValorPago, out OTipoPag)` | Parcial | Abre tela de pagamento; retorna tipo e valor. NÃO persiste. |
| `FecharConta(AIdPedido)` | Completo | Abre tela modal completa com opção pagar/anotar |

### Fluxo de fechamento (FecharConta)

```
Abre tela em tsModoFechamento (escolha: Pagar ou Anotar)
  → Pagar: abre tsPagamento
    → Valida tipo selecionado, valor >= 0, valor >= total
    → Calcula e exibe troco se valorPago > total
    → Executa SP PR_FECHAR_PAGAR(in_pedido, in_tp_pagamento, in_valor)
  → Anotar: abre tsAnotar
    → Valida dependente selecionado
    → Verifica saldo (se cliente não permite negativo)
    → Executa SP PR_FECHAR_ANOTAR(in_pedido, in_cliente, in_dependente, in_desc_dependente)
```

### Tipos de pagamento (filtros SQL)

- **FecharConta**: exclui `DESCRICAO = 'ANOTAR'`
- **pagar (parcial)**: inclui `DESCRICAO = 'DESCONTO'` (para aplicar desconto como forma de pagamento)

🟢 CONFIRMADO — Troco: `troco = (edtTotal.Value - edtPago.Value) * (-1)` — apenas informativo, não armazenado.

---

## Módulo 9 — caderneta

**Arquivo:** `uFrmConta.pas`  
**Classe:** `TfrmConta`

### Funções principais

| Função | Descrição |
|--------|-----------|
| `Editar` (class) | Abre caderneta de um cliente em uma temporada |
| `refreshConta` | Fecha e reabre fdqCaderneta e fdqTotais, posiciona no último registro |
| `btn_excluirClick` | Soft delete com autenticação |
| `btn_incluirClick` | Lançamento direto via TfrmAnotar |
| `btn_pagarClick` | Pagamento via TfrmPagamento.pagar + SP PR_PAGAR_CADERNETA_DIRETO |
| `btn_relatorioClick` | Imprime extrato via FastReport |

### Exclusão de lançamento (soft delete)

🟢 CONFIRMADO:
```
1. TfrmValidaUsuario.confirmaUsuario(self) → retorna nome ou ''
2. Se nome <> '' E ID_MOV_PRODUTO > 0:
   UPDATE mov_produto SET
     excluido = true,
     user_del = '<usuario>',
     data_hora_exc = current_timestamp
   WHERE id_mov_produto = <id>
3. refreshConta()
```

Autenticação por nome de usuário — qualquer usuário cadastrado pode autorizar exclusão.

### Dados exibidos (view SALDO_CLIENTE)

- Lista de movimentos com saldo acumulado
- Totais: `VALOR_GASTO`, `VALOR_PAGO`, `SALDO`
- Campo `SIGNATARIO` (nome do dependente/responsável pelo lançamento)

---

## Módulo 10 — produtos

**Arquivo:** `ufrmCadProdutos.pas`  
**Classe:** `TfrmCadProduto` (herda de `TfrmCadBase`)

### Regras de negócio

🟢 CONFIRMADO:
- Produto é sempre vinculado a uma temporada (`FK_TEMPORADA`)
- Código gerado como `MAX(codigo)+1 WHERE fk_temporada = X` — sequência por temporada
- ID gerado APÓS confirmação do modal via `genNextId('gen_produto', 1)` — antes do Post
- Unicidade verificada por dois eixos: código (por temporada) e nome (por temporada)
- Preço negativo: aviso ao usuário com opção de corrigir (não bloqueia se usuário aceitar)

### Validação de unicidade

```pascal
// Verifica por código
SELECT FIRST 1 1 FROM produtos x
WHERE x.codigo = '<valor>' AND x.id_rodutos <> <id> AND x.fk_temporada = <temp>

// Verifica por nome
SELECT FIRST 1 1 FROM produtos x
WHERE x.nome = '<valor>' AND x.id_rodutos <> <id> AND x.fk_temporada = <temp>
```

🟡 INFERIDO — Mesma superfície de string interpolation sem parametrização.

---

## Módulo 11 — entradas_saidas

**Arquivo:** `ufrmCadEntradasSaidas.pas`  
**Classe:** `TfrmEntradasSaidas` (herda de `TfrmCadBase`)

### Regras de negócio

🟢 CONFIRMADO:
- Apenas inserção (`editar` retorna `False` — edição desabilitada)
- `TIPO`: 1 = entrada, -1 = saída (convenção de sinal)
- `VALOR` deve ser > 0 (o sinal é controlado por TIPO)
- `DESCRICAO` obrigatória
- Sempre vinculada à temporada ativa via `AIdTemporada`

---

## Módulo 12 — relatorios

**Arquivo:** `udtmRelatorios.pas`  
**Classe:** `TdtmRelatorios` (DataModule)

### Arquitetura

🟢 CONFIRMADO — DataModule conecta todos os `TFDQuery` e `TFDStoredProc` à `dtmcon.conexao` em `AfterConstruction` (iteração por `ComponentCount`). Necessário porque DFMs podem referenciar `ConnectionName` vazia.

### Relatórios disponíveis

| Relatório | Dataset | Conteúdo |
|-----------|---------|----------|
| `frepPagamentos` | `fdqRelPagamentos` | Pagamentos por tipo e dia |
| `frepProdutosGrpProd` | `fdqProdutosVendidos` | Produtos vendidos agrupados por produto |
| `frepProdutosGrpDia` | `fdqProdutosVendidos` | Produtos vendidos agrupados por dia |
| `frepExtratoCaderno` | `fdqExtratoCliente` | Extrato detalhado de um cliente |
| `frepExtratoDiarioCaderno` | `fdqExtratoDiario` | Extrato diário acumulado |
| `frepPagtoTipo` | `fdqPagamentosTipo` | Pagamentos separados balcão/caderno por tipo |
| `frepIOS` | `fdqIOS` | Entradas/Saídas e caixa acumulado |
| `frepVendaTipos` | `fdqVendaTipos` | Vendas por canal (balcão vs. caderneta) |
| `frepRelPedidos` | `fdqRelPedidos` | Detalhe de pedidos |
| `frepDebitosAcom` | `fdqDebitosAcom` | Débitos acumulados por cliente |
| `frepSaldo` | `fdqSaldo` | Saldo por cliente |
| `frepRelExcluido` | `fdqRelExluido` | Auditoria de itens excluídos |
| `frepPagamentos_old` | `fdqRelPagamentos_old` | Relatório legado de pagamentos (obsoleto) |

### Tipos de pagamento (dados do fdqPagamentosTipo)

Separados por canal: `CHEQUE_BALCAO`, `DINHEIRO_BALCAO`, `CREDITO_BALCAO`, `DEBITO_BALCAO`, `CHEQUE_CADERNO`, `DINHEIRO_CADERNO`, `CREDITO_CADERNO`, `DEBITO_CADERNO`

---

## Padrões Arquiteturais Transversais

### Padrão CRUD (TfrmCadBase)

Todos os formulários de cadastro herdam de `TfrmCadBase`:
- `fdqEdicao: TFDQuery` — query de edição
- `btnOk` / `btnCancelar` — botões padrão
- `verificaCampos: Boolean` — abstract, implementado em cada subclasse
- `btnOkClick` → `if verificaCampos then ModalResult := mrOk`
- `fdqEdicaoBeforeOpen` → injeta `FId` como parâmetro

Padrão de persistência:
```pascal
fdqEdicao.Post;            // atualiza buffer local
fdqEdicao.ApplyUpdates(-1); // persiste no banco (sem limite de erros)
```

### Geração de IDs

Dois mecanismos usados em paralelo:
1. `GENERATED BY DEFAULT AS IDENTITY` (SQL DDL) — tabelas com identity
2. `gen_id(generator, n)` via `dtmcon.genNextId` — para casos onde o ID precisa ser conhecido antes do INSERT

### Soft Delete

Apenas `MOV_PRODUTO` implementa soft delete:
- `EXCLUIDO: BOOLEAN DEFAULT false`
- `USER_DEL: VARCHAR(150)` — usuário que deletou
- `DATA_HORA_EXC: TIMESTAMP` — quando foi deletado
- Requer autenticação de usuário cadastrado para autorizar

`ENTRADA_SAIDA` também tem campos `EXCLUIDO`, `USER_DEL`, `DATA_HORA_EXC`, mas a UI de exclusão não está implementada (`editar` = stub).

### Transações explícitas

Padrão utilizado:
```pascal
if not dtmcon.fdtrans1.Active then
  dtmcon.fdtrans1.StartTransaction;
try
  // operações
  dtmcon.fdtrans1.Commit;
except
  if dtmcon.fdtrans1.Active then
    dtmcon.fdtrans1.Rollback;
end;
```

Transações aninhadas: alguns formulários verificam `InTransaction` antes de iniciar (evita nested transactions incompatíveis com Firebird).

---

## Riscos e Lacunas Identificados

| # | Severidade | Tipo | Descrição |
|---|-----------|------|-----------|
| R-01 | 🔴 Alta | Segurança | Senha de admin hardcoded: `'xcontrole1983'` em `ufrmCadUsuario.pas:89` |
| R-02 | 🔴 Alta | Segurança | MD5 sem salt para armazenar senhas — vulnerável a rainbow tables |
| R-03 | 🟡 Média | Segurança | Credenciais SYSDBA/masterkey hardcoded em `udtmCon.pas:113-114` |
| R-04 | 🟡 Média | Funcionalidade | Edição de usuários desabilitada — usuário incorreto não pode ser corrigido |
| R-05 | 🟡 Média | Funcionalidade | `ufrmTemporada.pas` (listagem de temporadas) — todos os botões são stubs vazios |
| R-06 | 🟡 Média | SQL | String interpolation em queries de validação (sem bind parameters) |
| R-07 | 🟢 Baixa | Manutenção | `UConexao.TConexao` — classe não utilizada, código legacy |
| R-08 | 🟢 Baixa | Manutenção | `frepPagamentos_old` — relatório marcado como obsoleto ainda presente |
