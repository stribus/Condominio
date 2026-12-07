# Mesas

## Visão Geral

Gerencia as mesas físicas do clube em dois níveis: cadastro (criação e manutenção do registro da mesa) e operação (abertura, consumo de produtos, pagamento parcial e fechamento da comanda). É o módulo central do fluxo de atendimento do clube.

## Responsabilidades

- Cadastrar mesas com código sequencial, descrição e atributos visuais (posição, tamanho, imagem)
- Editar dados cadastrais de mesa existente
- Abrir uma mesa para operação vinculando-a à temporada ativa
- Adicionar produtos ao pedido da mesa via código de produto
- Processar pagamento parcial de itens selecionados sem fechar o pedido
- Fechar o pedido com pagamento imediato ou anotação na caderneta
- Mover pedido aberto entre mesas

## Regras de Negócio

- `CODIGO` da mesa = `MAX(CODIGO)+1` no cadastro 🟢
- `ATIVA = true` ao cadastrar mesa 🟢
- Pedido é criado lazily: o registro em banco só existe após o primeiro produto ser adicionado à comanda 🟢
- ID do pedido gerado via `genNextId('gen_pedido')` no momento da primeira adição de produto 🟢
- Produto identificado por código dentro da temporada ativa; código curto com separador `x` ou `*` serve de atalho para quantidade (`2x05` = 2 unidades do produto 05) 🟢
- `VALOR_TOTAL` do item = `quantidade × VALOR_UNI` do produto 🟢
- Pagamento parcial insere `MOV_PRODUTO` com `PAGAMENTO=true` e `VALOR_TOTAL = -1 × valorPago` 🟢
- Fechamento persiste pedido + movimentos em transação antes de chamar a tela de pagamento 🟢
- Se total do pedido = 0 ao fechar, nenhuma tela de pagamento é aberta 🟢
- Cancelar o fechamento reabre o pedido no modo edição (não descarta os itens) 🟢
- Exclusão de item antes do fechamento é hard delete em memória (`fdqMovProduto.Delete`) — sem soft delete 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Cadastrar mesa com descrição obrigatória e código auto-gerado | Must | Mesa aparece disponível para operação com `ATIVA=true` |
| RF-02 | Editar dados cadastrais de mesa (descrição, posição, tamanho, imagem) | Should | Alterações persistidas sem afetar pedidos em aberto |
| RF-03 | Abrir mesa para operação vinculando ao pedido aberto ou iniciando novo | Must | Form operacional exibe itens do pedido existente ou vazio |
| RF-04 | Adicionar produto ao pedido por código, com quantidade | Must | Item aparece na grade com `VALOR_TOTAL` calculado |
| RF-05 | Suportar atalho de quantidade via separador `x` ou `*` no campo código | Should | `2x05` resulta em qtd=2, código=05 automaticamente |
| RF-06 | Excluir item do pedido antes do fechamento | Must | Item removido da grade; sem rastro no banco (hard delete em memória) |
| RF-07 | Marcar itens para pagamento parcial (toggle) | Should | Itens marcados destacados visualmente; total parcial calculado |
| RF-08 | Processar pagamento parcial sem fechar pedido | Should | Registro de pagamento negativo inserido; pedido permanece aberto |
| RF-09 | Fechar pedido com pagamento ou anotação na caderneta | Must | Pedido marcado como fechado; forma de quitação registrada |
| RF-10 | Mover pedido entre mesas | Could | `FK_MESA` do pedido atualizada para a mesa destino |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Confiabilidade | Fechamento em transação explícita com rollback | `ufrmManutencaoMesa.pas:btnFecharClick` → `StartTransaction/Commit/Rollback` | 🟢 |
| Integridade | Pedido criado lazily — cancelamento antes do primeiro item não gera registro | `ufrmManutencaoMesa.pas:getPedidoId` | 🟢 |
| Usabilidade | Atalho de código+quantidade no mesmo campo via `x`/`*` | `ufrmManutencaoMesa.pas:edtProdutoKeyDown` | 🟢 |

> Inferido a partir do código. Validar com equipe de operações.

## Critérios de Aceitação

```gherkin
Dado que a temporada está ativa e a mesa está cadastrada
Quando o operador abre a mesa para operação
Então o form exibe a comanda vazia (pedido ainda não existe no banco)

Dado que a mesa está em operação
Quando o operador digita "2x05" e clica Adicionar
Então o produto de código "05" é adicionado com quantidade 2 e VALOR_TOTAL = 2 × VALOR_UNI

Dado que o produto "05" não existe na temporada ativa
Quando o operador tenta adicionar o código "05"
Então o sistema exibe aviso de produto não encontrado e não insere item

Dado que existem itens na comanda
Quando o operador marca 2 itens e clica Pagar (parcial)
Então é inserido um MOV_PRODUTO com PAGAMENTO=true e VALOR_TOTAL negativo; pedido permanece aberto

Dado que o pedido tem itens com saldo > 0
Quando o operador clica Fechar Conta
Então pedido e movimentos são persistidos em transação e a tela de pagamento/anotação é aberta

Dado que o pedido foi fechado com pagamento
Quando a operação é concluída
Então DTHR_FEXAMENTO é preenchida e a mesa fica disponível para novo pedido
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Adicionar produto ao pedido | Must | Funcionalidade central do atendimento |
| Fechar pedido (pagar/anotar) | Must | Sem fechamento, a mesa fica indefinidamente ocupada |
| Cadastrar mesa | Must | Pré-condição para qualquer operação |
| Excluir item antes do fechamento | Must | Correção de lançamento incorreto |
| Pagamento parcial | Should | Facilita split de conta; alternativa é fechar e reabrir |
| Atalho código+quantidade | Should | Ergonomia operacional; alternativa é preencher campos separados |
| Mover pedido de mesa | Could | Acionado raramente; workaround é fechar e reabrir em outra mesa |
| Editar cadastro de mesa | Could | Dados cadastrais raramente mudam |

> Prioridade inferida por frequência de chamada e posição na cadeia de dependências.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `ufrmCadMesas.pas` | `TfrmCadMesas.inserir`, `editar`, `verificaCampos` | 🟢 |
| `ufrmManutencaoMesa.pas` | `TfrmManutencaoMesa.Editar`, `getPedidoId`, `btnAdicionarClick`, `btnExcluirClick`, `btnFecharClick`, `btnPagarClick`, `btnMoveMesaClick`, `dbgrdMovProdutoDblClick` | 🟢 |
| `udtmCon.pas` | `genNextId('gen_pedido')`, `getNextCod` | 🟢 |
