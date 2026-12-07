# Autenticação, Design Técnico

> Unit: `autenticacao` | Arquivo: `ufrmValidaUsuario.pas`

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `TfrmValidaUsuario.confirmaUsuario` | `(Aowner: TComponent): String` (class function) | Nome do usuário autenticado ou `''` | Ponto de entrada público; cria e destrói o form internamente |
| `TfrmValidaUsuario.btnOkClick` | `(Sender: TObject)` | — | Handler interno de validação; não chamado diretamente |

**Uso típico pelos chamadores:**

```pascal
// Startup da aplicação (ufrmMain.pas)
lUsuario := TfrmValidaUsuario.confirmaUsuario(Self);
if lUsuario = '' then Application.Terminate;

// Autorização de exclusão (uFrmConta.pas)
lUsuario := TfrmValidaUsuario.confirmaUsuario(Self);
if lUsuario <> '' then
  // prossegue com soft delete registrando lUsuario em USER_DEL
```

## Fluxo Principal

1. `confirmaUsuario` cria instância de `TfrmValidaUsuario` com `Aowner` como pai
2. Abre `fdqUsuario` — carrega todos os usuários habilitados do banco (SELECT com filtro de habilitados)
3. Exibe o form via `ShowModal` — bloqueia o chamador até resposta
4. Usuário seleciona nome no combo (`cbbUsuario`) e digita senha em `edtPassword`
5. Ao clicar OK → `btnOkClick` executa:
   - Valida campo senha não vazio → mensagem + exit se vazio
   - Valida usuário selecionado no combo → mensagem + exit se não selecionado
   - Calcula `md5senha := THashMD5.GetHashString(edtPassword.Text)`
   - Compara `md5senha` com `fdqUsuarioPWD.AsString` (campo PWD do registro selecionado)
   - Se iguais → `ModalResult := mrOk`
   - Se diferentes → exibe mensagem "Senha não confere" + exit (modal permanece aberto)
6. `confirmaUsuario` retorna `fdqUsuarioNOME.AsString` se `ModalResult = mrOk`, senão `''`
7. Form é destruído

## Fluxos Alternativos

- **Cancelamento:** usuário clica em Cancelar ou fecha a janela → `ModalResult = mrCancel` → retorna `''`
- **Senha incorreta (N tentativas):** modal permanece aberto indefinidamente — sem contador de falhas, sem bloqueio
- **Nenhum usuário cadastrado:** combo vazio — usuário não consegue fazer login (situação de erro de setup)

## Dependências

- `udtmCon` (`dtmcon.conexao`) — conexão FireDAC usada por `fdqUsuario` para carregar lista de usuários
- `System.Hash.THashMD5` — unit padrão Delphi para cálculo de MD5
- `uFrmConta.pas` — consumidor da autenticação para autorizar exclusão em caderneta
- `ufrmMain.pas` — consumidor no startup para autenticar acesso ao sistema

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Formulário stateless reutilizado como mecanismo de autorização pontual (não só login) | Chamado em dois contextos distintos: startup e exclusão de caderneta | 🟢 |
| Hash MD5 sem salt — decisão original de 2016, mantida sem refatoração | `THashMD5.GetHashString` sem concatenação de salt | 🟢 |
| `confirmaUsuario` como class function — padrão do projeto para abrir modais sem gerenciar instância externamente | Padrão repetido em `TfrmCadClientes`, `TfrmPagamento`, etc. | 🟢 |
| Ausência de sessão/token — cada verificação abre um novo modal | Nenhuma variável global de "usuário logado" para autorização | 🟡 |

## Estado Interno

O formulário não mantém estado entre chamadas. Cada invocação de `confirmaUsuario` cria uma instância nova e a destrói ao fechar.

Durante a execução do modal:

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `cbbUsuario` | `TComboBox` | Combo com nomes dos usuários; o item selecionado determina qual registro de banco comparar |
| `edtPassword` | `TEdit` | Campo de senha com `PasswordChar` ativo; texto nunca armazenado |
| `fdqUsuario` | `TFDQuery` | Query de leitura com campos `NOME` e `PWD` dos usuários habilitados |

## Observabilidade

- Nenhum log de tentativas de login (bem-sucedidas ou falhas) 🔴
- Nenhuma auditoria de quem se autenticou e quando 🔴
- Erros de banco ao abrir `fdqUsuario` propagam como exceção não tratada → capturada pelo `madExcept`

## Riscos e Lacunas

- 🔴 MD5 sem salt: qualquer hash armazenado no banco pode ser quebrado via rainbow tables pré-computadas. Migração recomendada: bcrypt ou Argon2 com salt por usuário
- 🔴 Sem limite de tentativas: ataque de força bruta local é possível (sem bloqueio após N falhas)
- 🔴 Sem log de autenticação: impossível auditar quem acessou o sistema e quando
- 🔴 Sem conceito de sessão: não há como revogar acesso de um usuário sem recriá-lo no banco
- 🟡 O mesmo mecanismo usado para login inicial e para autorização de exclusão — acoplamento implícito; mudança no fluxo de login afeta também a autorização de exclusão
- 🟡 Combo carregado a cada abertura do modal — sem cache; se o banco estiver lento, o modal trava
