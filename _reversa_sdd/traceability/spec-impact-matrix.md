# Spec Impact Matrix — pCondominios

> Gerado pelo Architect em 2026-06-28
> Leitura: qual **componente fonte** (linha) impacta qual **componente destino** (coluna)
> ◉ = impacto direto | ○ = impacto indireto | — = sem impacto

---

## Matriz: Componentes × Componentes

| Componente \ Impacta → | dtmCon | Auth | Mesa Op | Pagamento | Caderneta | Cadastros | Relatórios | Banco (SP/Views) |
|------------------------|--------|------|---------|-----------|-----------|-----------|-----------|-----------------|
| **dtmCon** | — | ◉ | ◉ | ◉ | ◉ | ◉ | ◉ | ◉ |
| **Auth (ValidaUsuario)** | ○ | — | ○ | — | ◉ | — | — | ○ |
| **Mesa Op (ManutencaoMesa)** | ○ | — | — | ◉ | ○ | — | ○ | ◉ |
| **Pagamento (ufrmPagamento)** | ○ | — | ◉ | — | ◉ | — | — | ◉ |
| **Caderneta (uFrmConta)** | ○ | ○ | — | ○ | — | — | ◉ | ◉ |
| **Anotar (ufrmAnotar)** | ○ | — | — | — | ◉ | — | — | ◉ |
| **Cadastro Clientes** | ○ | — | ○ | — | ◉ | — | ○ | ○ |
| **Cadastro Produtos** | ○ | — | ◉ | — | ○ | — | ◉ | ○ |
| **Cadastro Mesas** | ○ | — | ◉ | — | — | — | ○ | ○ |
| **Cadastro Temporadas** | ○ | — | ◉ | ○ | ◉ | ◉ | ◉ | ◉ |
| **Entradas/Saídas** | ○ | — | — | — | — | — | ◉ | ○ |
| **Relatórios (dtmRelatorios)** | ◉ | — | — | — | — | — | — | ○ |

---

## Matriz: Features × Tabelas do banco

| Feature / Tabela → | TEMPORADAS | CLIENTE | DEPENDENTES | MESA | PRODUTOS | PEDIDO | MOV_PRODUTO | CADERNETA_CLIENTE | ENTRADA_SAIDA | TIPO_PAGAMENTO |
|---------------------|:----------:|:-------:|:-----------:|:----:|:--------:|:------:|:-----------:|:----------------:|:-------------:|:--------------:|
| **Login** | — | — | — | — | — | — | — | — | — | — |
| **Abertura de mesa** | ○ | — | — | ◉ | — | ◉ | — | — | — | — |
| **Adição de produto** | ○ | — | — | ○ | ◉ | ○ | ◉ | — | — | — |
| **Pagamento parcial** | — | — | — | — | — | ○ | ◉ | — | — | ◉ |
| **Fechar conta (pagar)** | — | — | ○ | — | — | ◉ | ◉ | — | — | ◉ |
| **Fechar conta (anotar)** | — | ◉ | ◉ | — | — | ◉ | ◉ | ◉ | — | — |
| **Lançamento direto** | ○ | ◉ | ◉ | — | ◉ | ◉ | ◉ | ◉ | — | — |
| **Caderneta (extrato)** | ○ | ◉ | ◉ | — | — | ○ | ◉ | ◉ | — | — |
| **Pagar saldo caderneta** | — | ◉ | ○ | — | — | — | ◉ | ◉ | — | ◉ |
| **Excluir lançamento** | — | — | — | — | — | — | ◉ | — | — | — |
| **Cad. Clientes** | — | ◉ | ◉ | — | — | — | — | — | — | — |
| **Cad. Produtos** | ◉ | — | — | — | ◉ | — | — | — | — | — |
| **Cad. Mesas** | — | — | — | ◉ | — | — | — | — | — | — |
| **Cad. Temporadas** | ◉ | — | — | — | — | — | — | — | — | — |
| **Entradas/Saídas** | ◉ | — | — | — | — | — | — | — | ◉ | — |
| **Relatórios** | ◉ | ◉ | ◉ | ◉ | ◉ | ◉ | ◉ | ◉ | ◉ | ◉ |

---

## Componentes de maior impacto

| Componente | Impacta | Observação |
|-----------|---------|-----------|
| **dtmCon** | Todos os módulos | Falha aqui para tudo — ponto único de falha |
| **TEMPORADAS** | Produtos, Pedidos, Caderneta, Relatórios | Alterar temporada ativa afeta toda a operação |
| **MOV_PRODUTO** | Pagamento, Caderneta, Relatórios | Tabela central de movimentação financeira |
| **Stored Procedures** | Fechamento, Caderneta | Lógica atômica crítica no banco |

---

## Análise de impacto de mudanças futuras

| Mudança planejada | Componentes impactados | Risco |
|------------------|----------------------|-------|
| Trocar MD5 por bcrypt | ufrmValidaUsuario, ufrmCadUsuario + migração de dados | Médio |
| Implementar edição de usuário | ufrmCadUsuario (DT-03) | Baixo |
| Implementar multi-usuário/rede | dtmCon, toda conexão FireDAC | Alto |
| Adicionar módulo de relatórios novos | dtmRelatorios, AfterConstruction | Baixo (mas requer atualização manual) |
| Alterar schema de MOV_PRODUTO | Mesa Op, Pagamento, Caderneta, Relatórios, SPs | Alto |
| Migrar para novo banco (ex.: PostgreSQL) | dtmCon, todas as SPs, DDL | Muito alto |
