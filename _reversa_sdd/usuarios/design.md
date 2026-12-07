# Usuários, Design Técnico

> Unit: `usuarios` | Arquivo: `ufrmCadUsuario.pas`

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmCadUsuario.inserir` | `(Aowner: TComponent): Boolean` (class function) | `True` se criado, `False` se cancelado | Ponto de entrada público para criação |
| `TfrmCadUsuario.editar` | `(Aowner: TComponent; AId: Integer): Boolean` (class function) | `False` sempre | **Stub não implementado** — retorna False imediatamente sem abrir form |
| `TfrmCadUsuario.verificaCampos` | `(): Boolean` | `True` se todos válidos | Chamado por `btnOkClick` via herança de `TfrmCadBase` |

**Campos do formulário:**

| Campo UI | Tipo | Descrição |
|----------|------|-----------|
| `fdqEdicaoNOME` | `TStringField` (DB-aware) | Nome do usuário — obrigatório; validado via `Trim(fdqEdicaoNOME.AsString)` |
| `edtPassword` | `TEdit` | Senha — campo protegido (`PasswordChar`) |
| `edtRePassword` | `TEdit` | Confirmação de senha — deve ser idêntica a `edtPassword` |
| `edtPasswordAdm` | `TEdit` | Senha de administrador — validada contra literal hardcoded `'xcontrole1983'` |

> **[Revisor]** Nomes de campo corrigidos a partir de `ufrmCadUsuario.pas:14-23`: a versão anterior citava `edtNome`/`edtConfirma`/`edtSenhaAdmin`, que não existem. O nome do usuário é um campo DB-aware (`fdqEdicaoNOME`), não um `TEdit` chamado `edtNome`.

## Fluxo Principal

1. `inserir` cria instância de `TfrmCadUsuario` com form em branco
2. Exibe via `ShowModal` — aguarda o usuário preencher os campos
3. Ao clicar OK → `btnOkClick` (herdado de `TfrmCadBase`) chama `verificaCampos` (ordem real do código, `ufrmCadUsuario.pas:69-97`):
   - `Trim(fdqEdicaoNOME.AsString) = ''` → aviso "Informe o Nome do Usuário" + exit
   - `Trim(edtPassword.Text) = ''` → aviso "Informe a Senha" + exit
   - `edtPassword.Text <> edtRePassword.Text` → aviso "Senha e Confirmação não conferem" + exit
   - `edtPasswordAdm.Text <> 'xcontrole1983'` → aviso "Senha de Administrador não confere" + exit
   - Se tudo válido → `fdqEdicaoPWD.AsString := THashMD5.GetHashString(edtPassword.Text)` e `Result := true` → `ModalResult := mrOk`
4. De volta em `inserir`, se `mrOk`: apenas `fdqEdicao.Post`. **Não há** `genNextId` nem `ApplyUpdates(-1)` explícito (correção [Revisor] — o ID vem do trigger `USUARIOS_BI`/`gen_usuarios_id`; `HABILITADO` vem do default do banco; o `Post` aplica direto na query live)
5. `inserir` está dentro de `try/except` — qualquer exceção (ex.: violação de `UNQ1_USUARIOS` por nome duplicado) exibe "Usuário já cadastrado"
6. Form liberado no `finally` (`tryFreeAndNil`). **Observação:** o `Result` de `inserir` nunca é atribuído explicitamente → retorna o default `False` do Delphi mesmo em sucesso

## Fluxos Alternativos

- **Nome vazio:** `verificaCampos` retorna `False`, exibe aviso, form permanece aberto
- **Senhas divergentes:** `verificaCampos` retorna `False`, exibe aviso, form permanece aberto
- **Senha admin incorreta:** `verificaCampos` retorna `False`, exibe aviso, form permanece aberto
- **Cancelamento:** `ModalResult = mrCancel` → `inserir` retorna `False`, nenhum registro criado
- **Chamada a `editar`:** retorna `False` imediatamente sem abrir qualquer form

## Dependências

- `udtmCon` (`dtmcon`) — para `genNextId('gen_usuarios', 1)` e acesso à `fdqEdicao`
- `TfrmCadBase` — classe pai; fornece `btnOkClick`, `btnCancelarClick` e padrão de `ModalResult`
- `System.Hash.THashMD5` — cálculo do hash MD5 da senha
- Tabela `USUARIO` — campos: `ID` (gerado por generator), `NOME`, `PWD`, `HABILITADO`

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Senha de admin hardcoded como literal string `'xcontrole1983'` | `ufrmCadUsuario.pas:89` | 🟢 |
| `editar` implementado como stub (retorna False) — edição desabilitada deliberadamente | `ufrmCadUsuario.pas` — método vazio com `Result := False` | 🟢 |
| ID gerado pelo trigger `USUARIOS_BI` (`gen_usuarios_id`) no banco — **não** pré-alocado em Delphi | `Database.sql:621-626`; `ufrmCadUsuario.pas:48-67` (sem `genNextId`) | 🟢 **(corrigido [Revisor])** |
| Hash MD5 sem salt — herança do design original de 2016 | Consistente com o módulo de autenticação | 🟢 |
| `HABILITADO = true` por padrão via DEFAULT do banco (form não toca no campo) | `Database.sql:216` (`HABILITADO BOOLEAN DEFAULT true`) | 🟢 **(corrigido [Revisor])** |
| Unicidade de `NOME` garantida por constraint + `except` que mostra "Usuário já cadastrado" | `Database.sql:218` (`UNQ1_USUARIOS`); `ufrmCadUsuario.pas:61-63` | 🟢 **(corrigido [Revisor])** |

## Estado Interno

O formulário não mantém estado entre chamadas. Cada invocação de `inserir` cria uma instância nova.

Durante execução:

| Campo | Tipo interno | Descrição |
|-------|-------------|-----------|
| `FId` | `Integer` | ID pré-alocado via `gen_usuarios`; atribuído após `mrOk` e antes do `Post` |
| `fdqEdicao` | `TFDQuery` | Query de escrita; herdada de `TfrmCadBase`; executada com `ApplyUpdates(-1)` |

## Observabilidade

- Nenhum log de criação de usuário 🟡
- Erros de banco (ex.: violação de constraint) propagam como exceção via `madExcept`
- Não há feedback visual de sucesso além do fechamento do modal

## Riscos e Lacunas

- 🔴 Senha `'xcontrole1983'` hardcoded — visível no source e potencialmente recuperável via inspeção do binário; qualquer pessoa com o executável pode criar usuários
- 🔴 `editar` não implementado — usuário com nome ou senha errados deve ser recriado; o registro incorreto permanece no banco (não há exclusão na UI)
- 🟢 **[Revisor — CORREÇÃO]** Nome de usuário **é único** — a constraint `UNQ1_USUARIOS UNIQUE (NOME)` impede duplicatas; o `INSERT` duplicado lança exceção, tratada com "Usuário já cadastrado". A afirmação anterior (dois usuários com mesmo nome) estava errada.
- 🟡 Não há como desabilitar um usuário pela UI — campo `HABILITADO` existe no banco mas não há interface para alterá-lo após a criação (só via banco)
