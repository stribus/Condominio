# Usuários

> Unit: `usuarios` | Granularidade: feature | doc_level: completo
> Arquivo do legado: `ufrmCadUsuario.pas`

## Visão Geral

Módulo de cadastro de usuários do sistema. Permite criar novos usuários com nome e senha, protegido por uma senha de administrador hardcoded. A edição de usuários existentes não está implementada — usuários incorretos precisam ser recriados.

## Responsabilidades

- Exibir formulário modal para cadastro de novo usuário do sistema
- Validar campos obrigatórios (nome, senha, confirmação de senha, senha de admin)
- Armazenar senha como hash MD5 no banco de dados
- Gerar ID via generator do Firebird antes do INSERT

## Regras de Negócio

- Nome do usuário é obrigatório (`Trim(fdqEdicaoNOME.AsString) = ''` bloqueia) 🟢 (`ufrmCadUsuario.pas:74-78`)
- Senha é obrigatória (`Trim(edtPassword.Text) = ''` bloqueia) e deve ser confirmada — `edtPassword.Text = edtRePassword.Text` 🟢 (`ufrmCadUsuario.pas:79-88`)
- A criação de usuário exige a senha de administrador `'xcontrole1983'` — hardcoded, campo `edtPasswordAdm` 🟢 (`ufrmCadUsuario.pas:89`)
- Senha armazenada como `MD5(senha)` sem salt — atribuída em `verificaCampos`, não em `inserir` 🟢 (`ufrmCadUsuario.pas:94-95`)
- Novo usuário nasce com `HABILITADO = true` — **por DEFAULT do banco** (`HABILITADO BOOLEAN DEFAULT true`), não por atribuição no form (o form sequer declara o campo `HABILITADO`) 🟢 **(Correção [Revisor])**
- **Nome de usuário é ÚNICO** — garantido pela constraint `UNQ1_USUARIOS UNIQUE (NOME)` (`Database.sql:218`); ao tentar duplicar, o `INSERT` falha e `inserir` captura a exceção exibindo "Usuário já cadastrado" (`ufrmCadUsuario.pas:61-63`) 🟢 **(Correção [Revisor] — versão anterior afirmava, erradamente, que nomes duplicados eram permitidos)**
- O `ID` **não** é gerado por `genNextId` no código Delphi — `inserir` faz apenas `Insert` + `Post`. O `ID` é preenchido pelo trigger `USUARIOS_BI` (`Database.sql:621-626`, `BEFORE INSERT`) via `gen_id(gen_usuarios_id, 1)` 🟢 **(Correção [Revisor] — a afirmação anterior `genNextId('gen_usuarios')` não existe no código; o generator real é `gen_usuarios_id`)**
- Edição de usuário existente não está disponível (`editar` retorna `False` imediatamente) 🟢 (`ufrmCadUsuario.pas:43-46`)
- Não existe funcionalidade de exclusão de usuário na UI 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|------------|-------------------|
| RF-01 | Exibir formulário modal para cadastro de novo usuário | Must | Form abre em branco com campos nome, senha, confirmação e senha admin |
| RF-02 | Validar que nome está preenchido | Must | Clicar OK sem nome exibe aviso e mantém form aberto |
| RF-03 | Validar que senha e confirmação são idênticas | Must | Senhas divergentes exibem aviso e mantêm form aberto |
| RF-04 | Validar senha de administrador (`'xcontrole1983'`) | Must | Senha admin incorreta exibe aviso e mantém form aberto |
| RF-05 | Garantir ID único no INSERT via trigger de banco (`USUARIOS_BI` → `gen_usuarios_id`) | Must | Cada usuário criado recebe ID único e crescente sem o código Delphi atribuir o ID |
| RF-06 | Armazenar senha como MD5 no campo `PWD` | Must | Banco contém `MD5(senha_digitada)`, nunca a senha em texto puro |
| RF-07 | Criar usuário com `HABILITADO = true` por padrão | Must | Novo usuário aparece imediatamente na lista de login |
| RF-08 | Retornar `True` se cadastro bem-sucedido, `False` se cancelado | Should | Chamador recebe feedback do resultado da operação |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Senha de admin hardcoded — exposta no source e potencialmente no binário | `ufrmCadUsuario.pas:89` — literal `'xcontrole1983'` | 🟢 |
| Segurança | Hash MD5 sem salt — risco de rainbow table | `THashMD5.GetHashString(edtPassword.Text)` | 🟢 |
| Funcionalidade | Edição de usuários desabilitada — sem correção de dados cadastrais | `editar` retorna `False` imediatamente | 🟢 |

## Critérios de Aceitação

```gherkin
Dado que o formulário de cadastro de usuário está aberto
Quando o usuário clica em OK sem preencher o nome
Então uma mensagem de aviso é exibida
  E o formulário permanece aberto

Dado que o formulário está aberto com nome preenchido
Quando o usuário digita senhas diferentes nos campos senha e confirmação
Então uma mensagem "senhas não conferem" é exibida
  E o formulário permanece aberto

Dado que nome e senhas estão corretos
Quando o usuário digita uma senha de admin incorreta
Então uma mensagem de aviso é exibida
  E o formulário permanece aberto

Dado que todos os campos estão corretos (nome, senha, confirmação, senha admin = 'xcontrole1983')
Quando o usuário clica em OK
Então um novo registro é inserido em USUARIOS com NOME, PWD=MD5(senha) e HABILITADO=true (default do banco)
  E o ID é gerado pelo trigger USUARIOS_BI (gen_usuarios_id)
  E o formulário fecha

Dado que o formulário está aberto
Quando o usuário clica em Cancelar
Então nenhum registro é criado e a função retorna False
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Cadastro de novo usuário com validação completa | Must | Único meio de criar acesso ao sistema |
| Proteção por senha de admin | Must | Controle de acesso operacional para criação de usuários |
| Hash MD5 da senha | Must | Requerido para compatibilidade com o módulo de autenticação |
| Usuário habilitado por padrão | Must | Sem isso o usuário criado não aparece no login |
| Edição de usuário existente | Won't | Não implementado no legado — fora do escopo atual |
| Exclusão de usuário | Won't | Não implementado — desabilitar via campo `HABILITADO` é o workaround implícito |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `ufrmCadUsuario.pas` | `TfrmCadUsuario.inserir` (class function) | 🟢 |
| `ufrmCadUsuario.pas` | `TfrmCadUsuario.editar` (stub — retorna False) | 🟢 |
| `ufrmCadUsuario.pas` | `TfrmCadUsuario.verificaCampos` | 🟢 |
