# permissions.md — Matriz de Permissões

> Gerado pelo Detective em 2026-06-28
> 🟡 INFERIDO em grande parte — o sistema não possui RBAC formal

---

## Modelo de controle de acesso

O sistema **não possui RBAC (Role-Based Access Control) formal**. Não há tabela de papéis, não há campo de papel em USUARIOS. O controle de acesso é baseado em três camadas:

| Camada | Mecanismo | Força |
|--------|-----------|-------|
| **Autenticação de sessão** | Login por `TfrmValidaUsuario` (usuário + senha MD5) | Fraca — sem bloqueio por tentativas |
| **Senha administrativa** | Senha hardcoded `'xcontrole1983'` para criar usuários | Estática — não rotacionável pela UI |
| **Re-autenticação por ação** | `confirmaUsuario()` chamada antes de operações destrutivas | Qualquer usuário habilitado pode confirmar |

---

## Papéis identificados (implícitos)

| Papel | Como obtido | Observação |
|-------|-------------|------------|
| **Anônimo** | Sem login | Acesso bloqueado pelo splash de login |
| **Operador** | Qualquer `USUARIOS.HABILITADO = true` | Papel único — todos os operadores têm as mesmas permissões |
| **Administrador** | Conhece a senha `'xcontrole1983'` | Não é um papel persistido — é uma senha compartilhada |

---

## Matriz de permissões por funcionalidade

| Funcionalidade | Anônimo | Operador | Com senha admin |
|----------------|---------|----------|-----------------|
| Login no sistema | ❌ | ✅ | ✅ |
| Visualizar mesas | ❌ | ✅ | ✅ |
| Abrir pedido em mesa | ❌ | ✅ | ✅ |
| Adicionar produto ao pedido | ❌ | ✅ | ✅ |
| Pagamento parcial de itens | ❌ | ✅ | ✅ |
| Fechar conta (pagar) | ❌ | ✅ | ✅ |
| Fechar conta (anotar na caderneta) | ❌ | ✅ | ✅ |
| Lançamento direto na caderneta | ❌ | ✅ | ✅ |
| Visualizar caderneta de cliente | ❌ | ✅ | ✅ |
| Excluir lançamento da caderneta | ❌ | ✅ (re-autenticação) | ✅ |
| Pagar saldo da caderneta | ❌ | ✅ | ✅ |
| Cadastrar cliente | ❌ | ✅ | ✅ |
| Editar cliente | ❌ | ✅ | ✅ |
| Cadastrar produto | ❌ | ✅ | ✅ |
| Editar produto | ❌ | ✅ | ✅ |
| Cadastrar mesa | ❌ | ✅ | ✅ |
| Registrar entrada/saída | ❌ | ✅ | ✅ |
| Visualizar relatórios | ❌ | ✅ | ✅ |
| Cadastrar temporada | ❌ | ✅ | ✅ |
| Criar novo usuário | ❌ | ❌ | ✅ |
| Editar usuário | ❌ | ❌ | ❌ (não implementado) |
| Habilitar/desabilitar usuário | ❌ | ❌ | ❌ (só via banco) |

---

## Lacunas de segurança identificadas 🔴

| ID | Lacuna | Risco |
|----|--------|-------|
| R-01 | Senha hardcoded `'xcontrole1983'` no código-fonte | Alto — qualquer pessoa com acesso ao código pode criar usuários |
| R-02 | MD5 sem salt para senhas de operadores | Médio — vulnerável a rainbow tables (mitigado pelo ambiente local fechado) |
| R-03 | Sem bloqueio por tentativas de login | Médio — força bruta possível (mitigado pelo ambiente local) |
| R-04 | Re-autenticação de exclusão aceita qualquer operador | Baixo-médio — qualquer operador pode autorizar exclusão de qualquer outro |
| R-05 | HABILITADO não pode ser alterado pela UI | Operacional — não há como revogar acesso de usuário sem acesso direto ao banco |
| R-06 | Senha admin não rotacionável pela UI | Operacional — para mudar a senha admin é necessário recompilar ou editar banco |
| R-07 | Sem registro de auditoria de login/logout | Baixo — ações destrutivas têm `USER_DEL`, mas logins bem/malsucedidos não são auditados |
| R-08 | Credenciais Firebird hardcoded (SYSDBA/masterkey) | Baixo — irrelevante em embedded (sem rede), mas problemático em modo servidor |

---

## Observações de contexto

> O sistema opera em ambiente **desktop local** (Firebird Embedded, sem acesso remoto por rede). O modelo de segurança simplificado é apropriado para o contexto operacional — um pequeno clube de veraneio com equipe confiável. A ausência de RBAC formal não é uma falha de design para este escopo.
