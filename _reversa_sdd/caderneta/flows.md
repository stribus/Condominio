# Caderneta, Fluxos

> Unit: `caderneta` | Arquivo: `uFrmConta.pas` | Classe: `TfrmConta`

## Fluxo 1 — Incluir Lançamento Direto (`btn_incluirClick`)

Lança um produto diretamente na caderneta (fora da operação de mesa), via `TfrmAnotar`.

```mermaid
flowchart TD
    A([btn_incluirClick]) --> B[StartTransaction]
    B --> C["TfrmAnotar.anotar(Self, FIdCliente, FIdTemporada)"]
    C --> D[refreshConta]
    D --> E{Exceção?}
    E -- Não --> F[Commit]
    E -- Sim --> G[Rollback se transação ativa]
    F --> H([Extrato atualizado])
    G --> H
```

> 🟢 CONFIRMADO — Toda a inclusão roda dentro de uma transação explícita; `refreshConta` ocorre **antes** do `Commit`, dentro do `try`. As validações de produto, dependente autorizado e saldo são responsabilidade de `TfrmAnotar.anotar` (ver unit `pedidos`).

---

## Fluxo 2 — Excluir Lançamento (Soft Delete com Autenticação) (`btn_excluirClick`)

Exclui logicamente um lançamento de **consumo**, exigindo re-autenticação e gravando trilha de auditoria.

```mermaid
flowchart TD
    A([btn_excluirClick]) --> B{fdqCaderneta vazia?}
    B -- Sim --> Z[refreshConta]
    B -- Não --> C["usuario := TfrmValidaUsuario.confirmaUsuario(self)"]
    C --> D{"usuario <> '' E ID_MOV_PRODUTO > 0 ?"}
    D -- Não --> Z
    D -- Sim --> E["Monta UPDATE mov_produto SET excluido=true,\nuser_del='<usuario>', data_hora_exc=current_timestamp\nWHERE id_mov_produto=<id>"]
    E --> F[StartTransaction]
    F --> G[conexao.ExecSQL]
    G --> H{Exceção?}
    H -- Não --> I[Commit]
    H -- Sim --> J[Rollback se transação ativa]
    I --> Z
    J --> Z
    Z --> K([Extrato atualizado])
```

> 🟢 CONFIRMADO (RN-05) — A exclusão só prossegue com usuário autenticado **e** `ID_MOV_PRODUTO > 0`. Lançamentos de pagamento de caderneta (`ID_MOV_PRODUTO = 0`) não são excluíveis por este caminho.

> 🟢 CONFIRMADO (ADR-002) — É soft delete: o registro permanece com `EXCLUIDO=true` e a trilha `USER_DEL` + `DATA_HORA_EXC`. O relatório `frepRelExcluido` audita esses itens.

> 🟡 INFERIDO — O comando é montado por interpolação de string (`AppendFormat`), não parametrizado. `usuario` é um nome de usuário cadastrado e o id é inteiro, o que limita a superfície de injeção.

---

## Fluxo 3 — Pagar Saldo da Caderneta (`btn_pagarClick`)

Quita (total ou parcialmente) o saldo do cliente, persistindo via stored procedure.

```mermaid
flowchart TD
    A([btn_pagarClick]) --> B["valortotal := fdqTotaisSALDO (saldo atual)"]
    B --> C["TfrmPagamento.pagar(Self, valortotal, valorPago, tipoPag)"]
    C --> D{Result = True?}
    D -- Não --> Z[refreshConta]
    D -- Sim --> E{valorPago > 0?}
    E -- Não --> Z
    E -- Sim --> F[StartTransaction]
    F --> G["Preenche params fdspPagar:\nIN_DTHR_LANCAMENTO=Now, IN_CLIENTE, IN_TP_PAGAMENTO,\nIN_TEMPORADA, IN_VALOR_TOTAL=valorPago"]
    G --> H[Prepare + ExecProc → PR_PAGAR_CADERNETA_DIRETO]
    H --> I{Exceção?}
    I -- Não --> J[Commit]
    I -- Sim --> K[Rollback se transação ativa]
    J --> Z
    K --> Z
    Z --> L([Extrato e totais atualizados])
```

> 🟢 CONFIRMADO — O valor proposto ao operador é o saldo atual (`fdqTotaisSALDO`). A persistência só ocorre se o diálogo for confirmado (`Result=True`) **e** `valorPago > 0`.

> 🟡 INFERIDO — `PR_PAGAR_CADERNETA_DIRETO` insere em `CADERNETA_CLIENTE` (associando ao primeiro dependente do cliente) e em `MOV_PRODUTO` com `PAGAMENTO=true` e `VALOR_TOTAL = -valorPago` (ADR-005). O corpo da SP não foi lido; a regra de seleção de dependente e o sinal precisam de validação.

> 🔴 LACUNA — A convenção de sinal do saldo (`fdqTotaisSALDO`) é ambígua entre o glossário e a análise de `pedidos`. Como o saldo é o valor proposto de pagamento, isso afeta diretamente este fluxo. Ver `pedidos/questions.md` Q-01.

---

## Fluxo 4 — Imprimir Extrato (`btn_relatorioClick`)

```mermaid
flowchart TD
    A([btn_relatorioClick]) --> B[refreshConta]
    B --> C[fdqCaderneta.First]
    C --> D["frepConta.ShowReport(true)"]
    D --> E([Extrato impresso/visualizado])
```

> 🟢 CONFIRMADO — Diferente das operações de leitura corrente (que posicionam em `Last`), a impressão posiciona o extrato em `First` antes de gerar o relatório FastReport, garantindo que o relatório percorra os lançamentos do início.
