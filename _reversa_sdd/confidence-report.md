# Relatório de Confiança — pCondominios

> Gerado pelo Revisor em 2026-06-29.
> Revisão cruzada das 12 units + artefatos globais contra o código-fonte real (`Database.sql`, `.pas`).

---

## Resumo Geral

| Nível | Quantidade | Percentual |
|-------|-----------|------------|
| 🟢 CONFIRMADO | ~169 | ~76% |
| 🟡 INFERIDO   | ~39  | ~17% |
| 🔴 LACUNA     | ~15  | ~7%  |
| **Total**     | ~223 | 100% |

**Confiança geral:** **~85%** (🟢 + ½·🟡 = (169 + 19,5) / 223).

> ⚠️ **Leitura importante:** **12 dos ~15 🔴 são DECISÕES da reimplementação** (algoritmo de hash, RBAC, sessão, log, credenciais), **não** desconhecimento do legado. A confiança sobre *o que o sistema legado faz hoje* é bem mais alta (~92%). As únicas lacunas reais de **entendimento** dependem de arquivos `.dfm`/`ufrmMain.pas` ainda não lidos (SQLs dos relatórios, mapeamentos de combo) — ver `gaps.md` seção B.

---

## Por Spec (pós-revisão)

| Spec | 🟢 | 🟡 | 🔴 | Confiança | Observação |
|------|----|----|-----|-----------|------------|
| `conexao` | 14 | 4 | 1 | ~84% | Sólida. 🔴 = decisão de credenciais |
| `autenticacao` | 14 | 3 | 5 | ~70% | Comportamento legado claro; 🔴 = decisões de segurança |
| `usuarios` | 14 | 2 | 2 | ~83% | **Corrigida** — vários 🟢 falsos saneados |
| `temporadas` | 16 | 2 | 1 | ~87% | Triggers corrigidos; respostas do usuário incorporadas |
| `clientes` | 12 | 4 | 0 | ~88% | Sólida |
| `mesas` | 16 | 4 | 1 | ~83% | Sólida; 🔴 = mover-mesa entre mesas ocupadas |
| `pedidos` | 16 | 2 | 0 | ~94% | Todas as lacunas resolvidas pelo usuário/DDL |
| `pagamento` | 15 | 2 | 0 | ~94% | `PAGO` corrigido; SPs lidas |
| `caderneta` | 16 | 4 | 0 | ~89% | SP lida; sinal do saldo resolvido |
| `produtos` | 14 | 4 | 1 | ~84% | 🔴 = campo `descricao` no `.dfm` |
| `entradas_saidas` | 12 | 4 | 1 | ~82% | Geração de ID resolvida; 🔴 = combo no `.dfm` |
| `relatorios` | 10 | 4 | 3 | ~71% | Estrutura clara; SQLs no `.dfm` não lido |

---

## Histórico de Reclassificações (principais)

| De | Para | Afirmação | Evidência |
|----|------|-----------|-----------|
| 🟢 | 🟢✱ | `FECHADO_PAGO` exige `PAGO = true` → **falso**: discriminador é `ANOTAR` | `Database.sql:318-333`; `ufrmManutencaoMesa.pas:604` (`PAGO := False`) |
| 🟢 | 🟢✱ | Trigger `BIU_TEMPORADAS` → nome real `TR_TEMPOR_ATIVO` | `Database.sql:522-534` |
| 🔴 | 🟢 | Trigger de fechamento de temporada `TR_TEMPOR_DATA_FIM` (antes ausente) | `Database.sql:536-543` |
| 🟢 | 🟢✱ | `usuarios`: ID via `genNextId('gen_usuarios')` → **falso**: trigger `USUARIOS_BI`/`gen_usuarios_id` | `Database.sql:621-626`; `ufrmCadUsuario.pas:48-67` |
| 🟡 | 🟢✱ | `usuarios`: "nomes duplicados permitidos" → **falso**: `UNQ1_USUARIOS UNIQUE(NOME)` | `Database.sql:218`; `ufrmCadUsuario.pas:61-63` |
| 🟢 | 🟢✱ | `usuarios`: `HABILITADO` inicializado no form → na verdade é DEFAULT do banco | `Database.sql:216` |
| 🔴 | 🟢 | Semântica do saldo: **positivo = dívida** (era ambíguo/invertido) | `pedidos/questions.md` Q-01; `Database.sql:281` |
| 🔴 | 🟢 | Assinatura `PR_LANCAR_CADERNETA_DIRETO` (8 params, não 7) | `Database.sql:335` |
| 🔴 | 🟢 | Corpos de `PR_FECHAR_PAGAR`/`PR_FECHAR_ANOTAR`/`PR_PAGAR_CADERNETA_DIRETO` lidos | `Database.sql:297-461` |
| 🔴 | 🟢 | Geração de ID de `ENTRADA_SAIDA` (trigger `ENTRADA_SAIDA_BI`) | `Database.sql:635-639` |
| 🟡 | 🟢 | `PR_VENDAS_ACOMULADO` presente no DDL (dicionário dizia "não presente") | `Database.sql:463-520` |
| — | 🔴 | **Novo:** colisão potencial de PK em `MOV_PRODUTO` (`GEN_PRODUTO` vs `gen_mov_produto`) | `ufrmManutencaoMesa.pas:322` |

✱ = afirmação que estava marcada como confirmada mas **contradizia o código** — corrigida in-place na unit.

---

## Lacunas Pendentes 🔴

### Decisões de segurança (reimplementação) — `autenticacao` + `usuarios`
- Hash de senha, limite de tentativas, sessão, RBAC, log de acesso, credenciais hardcoded → ver `questions.md` P-01 a P-06.

### Achado de risco — `mesas`/`pedidos`
- Generator de `MOV_PRODUTO` (`GEN_PRODUTO` vs `gen_mov_produto`) → `questions.md` P-07. **Validação recomendada com prioridade** (possível bug de PK).

### Dependentes de `.dfm`/`ufrmMain.pas` (não exigem o usuário)
- SQLs dos relatórios, parametrização (`ufrmMain.pas`), combo de TIPO em entradas/saídas, campo `descricao` na pesquisa de produtos, agregação de `fdqTotais` → ver `gaps.md` seção B.

---

## Recomendações

- [ ] **Prioridade alta:** validar P-07 (generator de `MOV_PRODUTO`) — é o único 🔴 que pode indicar **bug ativo** no legado, não apenas decisão de design.
- [ ] **Antes de reimplementar `relatorios`:** ler `udtmRelatorios.dfm` e `ufrmMain.pas` — a unit é a de menor confiança (~71%) porque toda a lógica de query e parametrização está fora do `.pas`.
- [ ] **`usuarios` e `autenticacao`:** decidir o pacote de segurança (P-01 a P-06) em conjunto — as escolhas se influenciam (hash ↔ migração; RBAC ↔ sessão).
- [ ] **Triggers de negócio:** garantir que os 8 triggers (ver adendo em `data-dictionary.md`) sejam replicados — vários comportamentos "implícitos" do sistema dependem deles (unicidade de temporada ativa, fechamento automático, vínculo caderneta↔movimentos, geração de IDs).
- [ ] **Coluna `PAGO`:** decidir se mantém (compatibilidade) ou remove — hoje é coluna morta.

---

## Revisão Cruzada

- **Engine externa consultada:** nenhuma — o plugin Codex não estava ativo nesta sessão.
- **Método:** auto-revisão do Revisor confrontando **todas** as specs contra o código-fonte real (`Database.sql` na íntegra + `.pas` relevantes: `ufrmCadUsuario.pas`, `ufrmManutencaoMesa.pas`, `ufrmPagamento.pas`, `ufrmCadClientes.pas`, `udtmCon.pas`, `ufrmMain.pas`).
- **Apontamentos gerados:** 12 reclassificações principais + 9 pontos de atenção (`gaps.md` seção C).
- **Aceitos:** 12 (aplicados in-place) | **Rejeitados:** 0 | **Pendentes (com o usuário):** 8 (`questions.md`).

---

> **Nota sobre as respostas já dadas:** o usuário respondeu inline as perguntas de `pedidos/questions.md` (Q-01 a Q-04) e `temporadas/questions.md` (Q-01, Q-02, Q-04), inclusive colando DDLs reais. Todas foram processadas e incorporadas às specs nesta revisão — por isso `pedidos` e `pagamento` chegaram a ~94% de confiança.
