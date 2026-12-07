# Autenticação, Fluxos Detalhados

> Unit: `autenticacao` | Arquivo: `ufrmValidaUsuario.pas`

---

## Fluxo 1 — Login no Startup da Aplicação

**Gatilho:** inicialização de `ufrmMain` — primeiro formulário visível ao usuário

```
[Início: Application.Run → ufrmMain.FormCreate]
  │
  ├─ TfrmValidaUsuario.confirmaUsuario(Self)
  │   │
  │   ├─ Cria instância de TfrmValidaUsuario
  │   ├─ fdqUsuario.Open → carrega usuários habilitados
  │   ├─ ShowModal → aguarda interação
  │   │
  │   │   [Usuário interage com o modal]
  │   │   ├─ Seleciona nome no combo
  │   │   ├─ Digita senha
  │   │   └─ Clica OK → btnOkClick (ver Fluxo 2)
  │   │
  │   ├─ ModalResult = mrOk?
  │   │   ├─ SIM → Result = fdqUsuarioNOME.AsString
  │   │   └─ NÃO → Result = ''
  │   │
  │   └─ Form destruído
  │
  ├─ lUsuario = ''?
  │   ├─ SIM → Application.Terminate (encerra aplicação)
  │   └─ NÃO → prossegue; lUsuario disponível para contexto da sessão
  │
[Fim: janela principal exibida]
```

**Pós-condição:** usuário autenticado — nome disponível como variável local no chamador; sem persistência global de sessão.

---

## Fluxo 2 — Validação de Credenciais (`btnOkClick`)

**Gatilho:** usuário clica em OK no modal de autenticação

```
[Início: btnOkClick]
  │
  ├─ edtPassword.Text = ''?
  │   ├─ SIM → ShowMessage('Informe a Senha') → Exit (modal permanece aberto)
  │   └─ NÃO → continua
  │
  ├─ Usuário selecionado no combo?
  │   ├─ NÃO → ShowMessage('Informe o usuario') → Exit (modal permanece aberto)
  │   └─ SIM → continua
  │
  ├─ md5senha := THashMD5.GetHashString(edtPassword.Text)
  │   (hash MD5 da senha digitada, sem salt)
  │
  ├─ md5senha = fdqUsuarioPWD.AsString?
  │   ├─ NÃO → ShowMessage('Senha não confere') → Exit (modal permanece aberto)
  │   └─ SIM → ModalResult := mrOk → modal fecha
  │
[Fim: controle retorna para confirmaUsuario]
```

**Nota de segurança:** sem contador de falhas — o loop de tentativas é controlado apenas pelo usuário humano (fechar o modal ou digitar a senha correta).

---

## Fluxo 3 — Autorização Pontual (Exclusão na Caderneta)

**Gatilho:** usuário clica em "Excluir" em `uFrmConta` (caderneta de cliente)

**Contexto:** o mesmo `TfrmValidaUsuario` é reutilizado como mecanismo de autorização — não apenas como login inicial.

```
[Início: TfrmConta.btn_excluirClick]
  │
  ├─ Registro selecionado tem ID_MOV_PRODUTO > 0?
  │   └─ NÃO → operação cancelada silenciosamente
  │
  ├─ TfrmValidaUsuario.confirmaUsuario(Self)
  │   └─ (mesmo fluxo 1 — cria modal, aguarda, retorna nome ou '')
  │
  ├─ lUsuario = ''?
  │   ├─ SIM → cancelado → nenhuma ação
  │   └─ NÃO → prossegue com soft delete:
  │       UPDATE mov_produto SET
  │         excluido = true,
  │         user_del = '<lUsuario>',
  │         data_hora_exc = CURRENT_TIMESTAMP
  │       WHERE id_mov_produto = <id_selecionado>
  │
  ├─ refreshConta() — recarrega a lista de lançamentos
  │
[Fim: lançamento marcado como excluído; lista atualizada]
```

**Distinção importante:** qualquer usuário cadastrado (não apenas um "administrador") pode autorizar a exclusão — o sistema não diferencia papéis no fluxo de autorização. 🟡

---

## Comparação entre os dois contextos de uso

| Aspecto | Login (startup) | Autorização (caderneta) |
|---------|----------------|------------------------|
| Quem chama | `ufrmMain` | `uFrmConta` |
| Consequência de `''` | Encerra aplicação | Cancela exclusão silenciosamente |
| Consequência de nome retornado | Exibe janela principal | Registra nome em `USER_DEL` |
| Usuário que pode autorizar | Qualquer usuário habilitado | Qualquer usuário habilitado |
| Frequência | Uma vez por sessão | A cada exclusão de lançamento |
