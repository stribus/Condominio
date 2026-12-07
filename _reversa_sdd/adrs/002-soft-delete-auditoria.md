# ADR-002 — Soft Delete com Trilha de Auditoria

**Status:** Decidido
**Confiança:** 🟢 CONFIRMADO (commit 2018-12-09 + campos no banco)

---

## Contexto

O sistema precisa permitir que operadores corrijam lançamentos errados na caderneta e no caixa, mas também precisa manter rastreabilidade de quem fez o que e quando — especialmente em um contexto de clube onde há dinheiro e fianças envolvidos.

## Decisão

Usar **soft delete** nas tabelas `MOV_PRODUTO` e `ENTRADA_SAIDA`:
- `EXCLUIDO BOOLEAN DEFAULT FALSE` — flag de exclusão lógica
- `USER_DEL VARCHAR(150)` — nome do usuário que autorizou a exclusão
- `DATA_HORA_EXC TIMESTAMP` — momento da exclusão

A exclusão de lançamentos de caderneta (`MOV_PRODUTO`) requer re-autenticação de um usuário via `TfrmValidaUsuario.confirmaUsuario()`. O nome retornado é gravado em `USER_DEL`.

## Consequências

**Positivas:**
- Rastreabilidade completa de exclusões — relatório `frepRelExcluido` lista todos os itens excluídos com quem e quando
- Possibilidade de auditoria posterior — dado nunca é destruído fisicamente
- Proteção contra exclusões acidentais (requer re-login explícito)

**Negativas:**
- Todas as queries de leitura precisam filtrar `EXCLUIDO = false`
- O banco cresce indefinidamente — sem purge de registros excluídos
- Se um operador compartilhar credenciais, a trilha perde significado

## Alternativas consideradas

| Alternativa | Por que descartada |
|-------------|-------------------|
| Hard delete | Sem auditoria — descartado pelo risco de disputas financeiras |
| Log table separada | Mais complexa — soft delete inline é mais simples de manter |
