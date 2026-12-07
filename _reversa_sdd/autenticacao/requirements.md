# Autenticação

> Unit: `autenticacao` | Granularidade: feature | doc_level: completo
> Arquivo do legado: `ufrmValidaUsuario.pas`

## Visão Geral

Módulo responsável pela verificação de identidade do usuário do sistema. Exibido como modal de login no startup da aplicação e reutilizado como mecanismo de autorização pontual (ex.: autorizar exclusão de lançamentos na caderneta). Retorna o nome do usuário autenticado ou string vazia se cancelado.

## Responsabilidades

- Exibir formulário modal de login com lista de usuários habilitados e campo de senha
- Validar senha digitada contra o hash MD5 armazenado no banco
- Retornar o nome do usuário autenticado ao chamador (ou string vazia em caso de cancelamento)
- Servir como mecanismo de autorização pontual em operações sensíveis (exclusão de caderneta)

## Regras de Negócio

- Apenas usuários com registro ativo no banco são listados no combo de seleção 🟢
- A senha é obrigatória — campo vazio bloqueia a confirmação com mensagem 🟢
- A seleção de um usuário no combo é obrigatória 🟢
- Comparação de senha: `MD5(senha_digitada) == pwd_armazenado_no_banco` 🟢
- Se a autenticação falhar, o modal permanece aberto — não há limite de tentativas 🔴
- Cancelar o modal retorna string vazia (`''`) — o chamador decide como reagir 🟢
- O formulário é stateless — não mantém sessão; cada operação que requer autenticação abre um novo modal 🟢
- A autenticação bem-sucedida não gera token, cookie ou registro de sessão — é uma verificação pontual 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Carregar e exibir lista de usuários habilitados no combo | Must | Combo preenchido com nomes de usuários do banco ao abrir o modal |
| RF-02 | Bloquear confirmação se senha estiver vazia | Must | Clicar OK com senha vazia exibe mensagem e mantém modal aberto |
| RF-03 | Bloquear confirmação se nenhum usuário estiver selecionado | Must | Clicar OK sem selecionar usuário exibe mensagem e mantém modal aberto |
| RF-04 | Calcular MD5 da senha digitada e comparar com hash armazenado | Must | Senha correta fecha modal com `mrOk`; senha incorreta exibe mensagem e mantém aberto |
| RF-05 | Retornar nome do usuário autenticado ao chamador | Must | `confirmaUsuario()` retorna `fdqUsuarioNOME.AsString` quando `mrOk` |
| RF-06 | Retornar string vazia quando modal é cancelado | Must | `confirmaUsuario()` retorna `''` quando `ModalResult <> mrOk` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Hash MD5 sem salt — vulnerável a rainbow tables | `ufrmValidaUsuario.pas` — `THashMD5.GetHashString(edtPassword.Text)` | 🟢 |
| Segurança | Sem limite de tentativas de login — sem bloqueio por falhas consecutivas | `ufrmValidaUsuario.pas` — ausência de contador de falhas | 🟢 |
| Segurança | Sem sessão pós-autenticação — verificação pontual sem estado persistido | Arquitetura do sistema — sem tabela de sessões ou token | 🟢 |
| Usabilidade | Modal síncrono — bloqueia o fluxo pai até resposta do usuário | `ShowModal` em `confirmaUsuario` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado que existem usuários cadastrados no banco
Quando o modal de autenticação é aberto
Então a lista de usuários é exibida no combo
  E o campo de senha está vazio e focado

Dado que o modal está aberto
Quando o usuário clica em OK sem preencher a senha
Então uma mensagem "Informe a Senha" é exibida
  E o modal permanece aberto

Dado que o modal está aberto
Quando o usuário clica em OK sem selecionar um usuário
Então uma mensagem "Informe o usuario" é exibida
  E o modal permanece aberto

Dado que o usuário selecionou um usuário e digitou a senha correta
Quando clica em OK
Então o modal fecha com resultado mrOk
  E confirmaUsuario() retorna o nome do usuário selecionado

Dado que o usuário selecionou um usuário e digitou uma senha incorreta
Quando clica em OK
Então uma mensagem "Senha não confere" é exibida
  E o modal permanece aberto (sem limite de tentativas)

Dado que o modal está aberto
Quando o usuário clica em Cancelar ou fecha a janela
Então confirmaUsuario() retorna string vazia ('')
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Validação de credenciais (MD5 vs. banco) | Must | Caminho crítico — sem isso ninguém acessa o sistema |
| Listagem de usuários habilitados | Must | Necessário para o fluxo de seleção de usuário |
| Retorno do nome autenticado | Must | Usado pelo módulo de caderneta para registrar `USER_DEL` na auditoria de exclusão |
| Bloqueio de campo vazio | Must | Prevenção de tentativa de login sem credenciais |
| Limite de tentativas | Won't | Não implementado no legado — decisão consciente para ambiente desktop local |
| Sessão pós-login / token | Won't | Fora do escopo do módulo no sistema atual |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `ufrmValidaUsuario.pas` | `TfrmValidaUsuario.confirmaUsuario` (class function) | 🟢 |
| `ufrmValidaUsuario.pas` | `TfrmValidaUsuario.btnOkClick` | 🟢 |
| `ufrmValidaUsuario.pas` | `fdqUsuario` (query de usuários habilitados) | 🟢 |
