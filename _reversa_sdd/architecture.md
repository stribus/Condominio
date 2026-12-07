# architecture.md — Visão Arquitetural

> Sistema: pCondominios — Gestão de Clube/Condomínio de Veraneio
> Gerado pelo Architect em 2026-06-28

---

## Visão Geral

**pCondominios** é uma aplicação **desktop monolítica** desenvolvida em **Delphi 12 Athens (VCL, Win32)**. Roda exclusivamente em Windows e acessa um banco **Firebird 3.0 Embedded** — arquivo único `DADOS.FDB` no diretório da aplicação. Não há servidor, não há rede, não há API externa.

### Stack tecnológica

| Camada | Tecnologia | Versão |
|--------|-----------|--------|
| Linguagem | Object Pascal | Delphi 12 Athens |
| UI Framework | VCL (Visual Component Library) | Embarcadero |
| UI Components | JVCL (JEDI) | ~4.x |
| Banco de dados | Firebird Embedded | 3.0 |
| Acesso a dados | FireDAC | Incluído no Delphi |
| Relatórios | FastReport VCL Enterprise | 2023.1.3 |
| Crash reporting | madExcept | 5.1.5 |
| Hashing | RTL (System.Hash) | MD5 |
| Target | Windows 32-bit | Win32 |

---

## Estrutura de Módulos

```
pCondominios
├── Entry Point          : pcondominios.dpr
├── DataModule Principal : udtmCon        (conexão + utilitários de dados)
├── DataModule Relatórios: udtmRelatorios  (datasets de relatórios FastReport)
├── Form Principal       : ufrmMain        (navegação/menu)
│
├── Autenticação
│   └── ufrmValidaUsuario, ufrmCadUsuario
│
├── Operação de Mesa
│   ├── ufrmManutencaoMesa    (pedido + itens + pagamento parcial)
│   └── ufrmCadMesas          (CRUD de mesas)
│
├── Pagamento
│   └── ufrmPagamento         (pagamento imediato / fechamento / anotação)
│
├── Caderneta
│   ├── uFrmConta             (extrato + pagamento de saldo)
│   └── ufrmAnotar            (lançamento direto sem mesa)
│
├── Cadastros
│   ├── ufrmCadClientes + ufrmCadDependentes
│   ├── ufrmCadProdutos + ufrmPesqProduto
│   ├── UfrmCadTemporada + ufrmTemporada
│   └── ufrmCadEntradasSaidas
│
└── Relatórios              : udtmRelatorios + 13 TfrxReport
```

---

## Padrões Arquiteturais

| Padrão | Onde aplicado | Confiança |
|--------|--------------|-----------|
| **Singleton DataModule** | `dtmcon` — global, criado em `DPR`, compartilhado por todos os forms | 🟢 |
| **Base Form (Template Method)** | `TfrmCadBase` com `inserir`, `editar`, `verificaCampos` abstract/virtual | 🟢 |
| **Lazy Initialization** | `getPedidoId()` cria PEDIDO só no primeiro produto | 🟢 |
| **Stored Procedure para atomicidade** | PR_FECHAR_PAGAR, PR_FECHAR_ANOTAR, PR_LANCAR_CADERNETA_DIRETO, PR_PAGAR_CADERNETA_DIRETO | 🟢 |
| **Soft Delete** | MOV_PRODUTO, ENTRADA_SAIDA — campos EXCLUIDO + USER_DEL + DATA_HORA_EXC | 🟢 |
| **Denormalização controlada** | NOME_DEPENDENTE em PEDIDO (snapshot histórico) | 🟢 |
| **Reconexão em AfterConstruction** | dtmRelatorios reconecta todos os FDQuery ao dtmcon.conexao | 🟢 |

---

## Dívidas Técnicas

| ID | Dívida | Severidade | Módulo |
|----|--------|-----------|--------|
| DT-01 | Senha admin hardcoded `'xcontrole1983'` | Alta | ufrmCadUsuario |
| DT-02 | MD5 sem salt para senhas de usuário | Alta | ufrmCadUsuario, ufrmValidaUsuario |
| DT-03 | `editar` de USUARIOS sempre retorna False | Média | ufrmCadUsuario |
| DT-04 | `editar` de ENTRADA_SAIDA sempre retorna False | Média | ufrmCadEntradasSaidas |
| DT-05 | Todos botões de ufrmTemporada são stubs vazios | Média | ufrmTemporada |
| DT-06 | `desativaOutrasTemporadas` é stub — depende de trigger | Baixa | UfrmCadTemporada |
| DT-07 | Typo no nome da coluna `ID_RODUTOS` (falta 'P') | Baixa | Tabela PRODUTOS |
| DT-08 | Sem cobertura de testes (0 arquivos de teste) | Alta | Todo o projeto |
| DT-09 | Sem CI/CD ou automação de build | Média | Infra |
| DT-10 | HABILITADO de USUARIO só alterável via banco | Média | ufrmCadUsuario |
| DT-11 | dtmRelatorios depende de inicialização em AfterConstruction (frágil) | Baixa | udtmRelatorios |
| DT-12 | getNextCod usa MAX+1 sem lock (ok para single-user embedded) | Baixa | udtmCon |
| DT-13 | Projeto dormiu 6 anos (2019→2025) — possíveis dependências desatualizadas | Média | Todo |
| DT-14 | UConexao.pas (TConexao) — código legado completamente comentado, não removido | Baixa | UConexao |

---

## Fluxo Principal do Sistema

```
[Startup]
  → dtmCon criado + conecta DADOS.FDB (embedded)
  → dtmRelatorios criado + reconecta queries ao dtmCon
  → frmMain mostrado
  → Loop de eventos VCL

[Operação típica]
  Operador → abre mesa → adiciona produtos → fecha conta (paga / anota)
  → relatório de caixa ao final do dia
```

---

## Integração com Sistemas Externos

**Nenhuma integração externa.** O sistema é completamente offline:
- Sem API REST/SOAP
- Sem e-mail ou notificações
- Sem sincronização em nuvem
- Sem autenticação externa (OAuth, LDAP, AD)
- FastReport gera PDF/impressão localmente

---

## Deployment

Distribuição por **cópia de pasta**:

```
pCondominios/
├── pcondominios.exe      ← executável principal
├── DADOS.FDB             ← banco de dados (Firebird 3 embedded)
├── fbclient.dll          ← runtime Firebird embedded
├── firebird.conf         ← configuração Firebird
├── firebird.msg          ← mensagens de erro Firebird
├── *.fr3                 ← templates FastReport (se externos)
└── Win32/Debug/config.ini  ← configuração de ambiente (paths)
```

Backup = cópia do arquivo `DADOS.FDB`.
