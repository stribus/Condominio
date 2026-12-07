# Clientes, Fluxos Detalhados

> Complementa `design.md`. Cobre os 2 fluxos principais: inserção de cliente e edição com gestão de dependentes.

---

## Fluxo 1 — Inserir Cliente

**Origem:** `ufrmCadClientes.pas:inserir`  
**Disparador:** usuário aciona "Novo Cliente" no menu principal

```
[Menu principal → Novo Cliente]
    │
    ▼
TfrmCadClientes.inserir(Aowner, AIdTemporada)
    │
    ├─ genNextId('gen_cliente') → FId (ID pré-alocado)                  🟢
    ├─ getNextCod('CLIENTE','CODIGO','') → CODIGO := MAX+1              🟢
    ├─ ATIVO := true                                                     🟢
    └─ PERMITIR_SALDO_NEGATIVO := true                                   🟢
    │
    ▼
[Form exibido — campos em branco com CODIGO pré-preenchido]
    │
    ├─ Usuário preenche: NOME (obrigatório), endereço, contato, obs.
    │
    ▼
btnOkClick → verificaCampos
    │
    ├─ NOME vazio?
    │     └─ ShowMessage('Informe o nome') → volta ao form
    │
    ├─ NOME duplicado?
    │     SELECT COUNT(*) FROM CLIENTE
    │     WHERE NOME = '<nome>' AND ID <> <FId>                         🟡 (interpolação)
    │     Count > 0 → ShowMessage('Nome já cadastrado') → volta ao form
    │
    ▼ (válido)
fdqCliente.Post
fdqCliente.ApplyUpdates(-1)                                             🟢
    │
    ▼
ModalResult := mrOk
    │
    ▼
[Cliente persistido — disponível para pedidos e caderneta]
```

---

## Fluxo 2 — Editar Cliente com Dependentes

**Origem:** `ufrmCadClientes.pas:editar`  
**Disparador:** usuário seleciona cliente existente e aciona edição

```
[Chamador passa AId do cliente]
    │
    ▼
TfrmCadClientes.editar(Aowner, AId)
    │
    ├─ fdqCliente.Open  → SELECT * FROM CLIENTE WHERE ID = :id          🟢
    └─ fdqDependente.Open → SELECT * FROM DEPENDENTE
                            WHERE FK_CLIENTE = :id                       🟢
    │
    ▼
[Form exibido com dados do cliente + grade de dependentes]
    │
    ├─ [A] Editar campo do cliente
    │       └─ Usuário altera NOME, endereço, contato, obs.
    │          (CODIGO e ID não editáveis)
    │
    ├─ [B] Adicionar dependente
    │       └─ btn_AddClick
    │            │
    │            ▼
    │          TfrmCadDependente.inserir(self, ID_cliente)
    │            ├─ NOME obrigatório
    │            ├─ PERMITIR_RETIRAR := true (padrão)                   🟢
    │            └─ ModalResult := mrOk
    │            │
    │            ▼
    │          Novo registro inserido em fdqDependente (buffer)
    │          Refresh da grade → dependente aparece na lista
    │
    ├─ [C] Editar dependente existente
    │       └─ btnAlterClick (dependente selecionado na grade)
    │            │
    │            ▼
    │          TfrmCadDependente.editar(self, ID_dependente)
    │            ├─ Carrega dados do dependente selecionado
    │            ├─ Usuário altera NOME e/ou PERMITIR_RETIRAR
    │            └─ ModalResult := mrOk
    │            │
    │            ▼
    │          Registro atualizado em fdqDependente (buffer)
    │
    ▼
[Usuário confirma o form principal]
    │
    ▼
verificaCampos (NOME do cliente)
    │
    ├─ Inválido → ShowMessage → form permanece aberto
    │
    ▼ (válido)
fdqCliente.ApplyUpdates(-1)      ← persiste cliente                     🟢
fdqDependente.ApplyUpdates(-1)   ← persiste dependentes                 🟢
    │                               ⚠️ sem transação explícita           🟡
    ▼
ModalResult := mrOk
    │
    ▼
[Cliente + dependentes persistidos]

CANCELAR:
    └─ ModalResult := mrCancel
       Nenhum ApplyUpdates executado
       Alterações em buffer descartadas
```

---

## Fluxo 3 — Cadastro de Dependente (Modal Inline)

**Origem:** `ufrmCadDependentes.pas:TfrmCadDependente`  
**Disparador:** chamado por `TfrmCadClientes` via `btn_AddClick` ou `btnAlterClick`

```
TfrmCadDependente.inserir(Aowner, AIdCliente)
    │
    ├─ FK_CLIENTE := AIdCliente (já pré-alocado)                        🟢
    ├─ PERMITIR_RETIRAR := true (default se nulo)                       🟢
    │
    ▼
[Modal exibido — campos em branco]
    │
    ├─ Usuário preenche NOME (obrigatório)
    ├─ Usuário define PERMITIR_RETIRAR (checkbox)
    │
    ▼
btnOkClick → verificaCampos
    ├─ NOME vazio → ShowMessage → modal permanece aberto
    │
    ▼ (válido)
ModalResult := mrOk
    │
    ▼
[Controle retorna a TfrmCadClientes]
[Persistência ocorre apenas quando TfrmCadClientes confirmar]            🟢
```

> **Nota importante:** `TfrmCadDependente` não persiste nada no banco diretamente.
> Todo `ApplyUpdates` é responsabilidade de `TfrmCadClientes`.
