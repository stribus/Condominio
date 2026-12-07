# Inventário do Sistema — pCondominios

> Gerado pelo Scout em 2026-06-28  
> Confiança: 🟢 CONFIRMADO (extraído diretamente do código e arquivos de configuração)

---

## Visão Geral

| Campo | Valor |
|-------|-------|
| **Nome do projeto** | pCondominios |
| **Tipo** | Aplicação desktop Windows |
| **Domínio** | Gerenciamento de clube/condomínio de veraneio (bar, mesas, caderneta de sócios) |
| **Linguagem principal** | Object Pascal (Delphi 12 Athens / RAD Studio 12) |
| **Framework UI** | VCL (Visual Component Library) |
| **Banco de dados** | Firebird 3.0 Embedded (arquivo `DADOS.FDB`) |
| **DAL** | FireDAC (incluso no Delphi) |
| **Relatórios** | FastReport VCL Enterprise v2023.1.3 |
| **Controle de exceções** | madExcept 5.1.5 |
| **Controles UI extras** | JEDI VCL (JvDBGrid, JvPageControl, JvLoginForm, JvDateTimePicker) |
| **Executável** | `pcondominios.exe` (32 bits, Win32) |
| **CI/CD** | Nenhum |
| **Docker** | Nenhum |
| **Testes automatizados** | Nenhum encontrado |

---

## Estrutura de Pastas do Projeto

```
Condominio/
├── pcondominios.dpr          ← Projeto principal Delphi
├── pcondominios.dproj        ← Arquivo de projeto (.dproj)
├── pcondominios.mes          ← Configuração madExcept
├── PostBuild.bat             ← Script pós-build (copia artefatos Firebird)
├── config.ini                ← Config de conexão (ignorado em modo embedded)
├── DADOS.FDB                 ← Banco de dados Firebird (arquivo único)
├── Database.sql              ← Script DDL completo do banco
├── fbclient.dll              ← Firebird client 32 bits
├── zlib1.dll                 ← Compressão (requerido pelo Firebird)
├── firebird.conf             ← Configuração Firebird Embedded
├── databases.conf            ← Aliases de bancos
├── plugins.conf              ← Configuração de plugins
├── intl/                     ← Módulos de internacionalização (fbintl.dll)
├── plugins/                  ← Plugins Firebird (engine12.dll)
├── udf/                      ← User-Defined Functions SQL
├── ico/                      ← Ícones da aplicação
├── doc/                      ← Documentação
├── bin/                      ← Binários auxiliares
├── dbcrypt/                  ← Criptografia de banco (não utilizado ativamente)
├── Fb3_0_embeded/            ← Backup completo Firebird (não usado em produção)
├── TestEmbedded/             ← Projeto de teste de conexão embedded
├── Win32/                    ← Saída de compilação (Debug/Release)
└── backup dados/             ← Backups de banco de dados
```

---

## Arquivos-Fonte do Projeto

### Entry Point

| Arquivo | Tipo | Responsabilidade |
|---------|------|-----------------|
| `pcondominios.dpr` | Project File | Ponto de entrada. Cria `dtmcon`, `dtmRelatorios` e `frmMain` |

### DataModules (Infraestrutura)

| Arquivo | Classe | Responsabilidade |
|---------|--------|-----------------|
| `udtmCon.pas` | `Tdtmcon` | Conexão central FireDAC. Métodos utilitários `getNextCod`, `existsCod`, `genNextId` |
| `udtmRelatorios.pas` | `TdtmRelatorios` | Queries e `TfrxReport` para geração de relatórios FastReport |

### Forms de Cadastro (herdam de `TfrmCadBase`)

| Arquivo | Classe | Tela / Função |
|---------|--------|---------------|
| `ufrmCadPadrao.pas` | `TfrmCadBase` | Classe base CRUD — implementa `inserir`, `editar`, `verificaCampos` |
| `ufrmCadClientes.pas` | `TfrmCadClientes` | Cadastro de clientes/sócios |
| `ufrmCadDependentes.pas` | `TfrmCadDependente` | Cadastro de dependentes de clientes |
| `ufrmCadMesas.pas` | `TfrmCadMesas` | Cadastro de mesas físicas |
| `UfrmCadTemporada.pas` | `TfrmCadTemporada` | Cadastro de temporadas/períodos |
| `ufrmCadProdutos.pas` | `TfrmCadProduto` | Cadastro de produtos por temporada |
| `ufrmCadEntradasSaidas.pas` | `TfrmEntradasSaidas` | Cadastro de entradas/saídas financeiras |
| `ufrmCadUsuario.pas` | `TfrmCadUsuario` | Cadastro de usuários do sistema |

### Forms Operacionais

| Arquivo | Classe | Função |
|---------|--------|--------|
| `ufrmMain.pas` | `TfrmMain` | Form principal — abas Mesas, Clientes, Produtos, Entradas/Saídas |
| `ufrmTemporada.pas` | `TfrmTemporadas` | Gestão de temporadas (listagem, ativação) |
| `ufrmManutencaoMesa.pas` | `TfrmManutencaoMesa` | Abertura de mesa, adição de produtos, pedidos |
| `ufrmPagamento.pas` | `TfrmPagamento` | Processamento de pagamento de pedido |
| `uFrmConta.pas` | `TfrmConta` | Visualização de conta/caderneta do cliente |
| `ufrmAnotar.pas` | `TfrmAnotar` | Anotar pedido na caderneta do cliente |
| `ufrmPesqProduto.pas` | `TfrmPesqProduto` | Pesquisa de produtos (lookup) |
| `ufrmValidaUsuario.pas` | `TfrmValidaUsuario` | Login/autenticação de usuários |

### Units Utilitárias

| Arquivo | Função |
|---------|--------|
| `UGeral.pas` | Funções auxiliares: `tryFreeAndNil`, `sortColumn`, `varToCurrDef`, `RGBToColor` |
| `UConexao.pas` | Classe `TConexao` para leitura de `config.ini` (modo legado — ignorado em embedded) |

---

## Banco de Dados

**Arquivo:** `DADOS.FDB` (Firebird 3.0 Embedded)  
**Script DDL:** `Database.sql`  
**Análise detalhada:** a cargo do `reversa-data-master`

### Tabelas identificadas

| Tabela | Propósito |
|--------|-----------|
| `CLIENTE` | Sócios/clientes do clube |
| `DEPENDENTES` | Dependentes autorizados de clientes |
| `USUARIOS` | Usuários do sistema (autenticação) |
| `MESA` | Mesas físicas do estabelecimento |
| `TEMPORADAS` | Períodos/temporadas do clube |
| `PRODUTOS` | Catálogo de produtos por temporada |
| `PEDIDO` | Pedidos abertos por mesa ou cliente |
| `MOV_PRODUTO` | Itens/movimentações de pedido |
| `CADERNETA_CLIENTE` | Lançamentos de crédito/débito por cliente |
| `ENTRADA_SAIDA` | Entradas e saídas financeiras avulsas |
| `TIPO_PAGAMENTO` | Tipos de pagamento aceitos |
| `CONFIGURACOES` | Configurações do sistema (genérico chave-valor) |
| `IBE$LOG_TABLES` | Auditoria — tabelas afetadas |
| `IBE$LOG_FIELDS` | Auditoria — campos alterados |
| `IBE$LOG_BLOB_FIELDS` | Auditoria — campos BLOB alterados |
| `IBE$LOG_KEYS` | Auditoria — chaves dos registros |

### Views

| View | Propósito |
|------|-----------|
| `MESA_PEDIDO` | Mesas com pedidos abertos na temporada ativa |
| `SALDO_CLIENTE` | Saldo acumulado por cliente/dependente |
| `VENDAS_ACOMULADO` | Vendas acumuladas diárias |

### Stored Procedures

| Procedure | Propósito |
|-----------|-----------|
| `PR_FECHAR_ANOTAR` | Fecha pedido e lança na caderneta do cliente |
| `PR_FECHAR_PAGAR` | Fecha pedido com pagamento imediato |
| `PR_LANCAR_CADERNETA_DIRETO` | Lança item diretamente na caderneta (sem mesa) |
| `PR_PAGAR_CADERNETA_DIRETO` | Paga saldo diretamente na caderneta |

---

## Módulos Funcionais (visão de domínio)

| Módulo | Arquivos | Descrição |
|--------|----------|-----------|
| **conexao** | `udtmCon.pas`, `UConexao.pas` | Conexão ao banco, utilitários de acesso a dados |
| **autenticacao** | `ufrmValidaUsuario.pas` | Login e controle de acesso |
| **usuarios** | `ufrmCadUsuario.pas` | Gestão de usuários do sistema |
| **temporadas** | `ufrmTemporada.pas`, `UfrmCadTemporada.pas` | Gestão de períodos/temporadas ativas |
| **clientes** | `ufrmCadClientes.pas`, `ufrmCadDependentes.pas` | Cadastro de sócios e dependentes |
| **mesas** | `ufrmCadMesas.pas`, `ufrmManutencaoMesa.pas` | Cadastro e operação de mesas |
| **pedidos** | `ufrmManutencaoMesa.pas`, `ufrmAnotar.pas` | Abertura, consumo e fechamento de pedidos |
| **pagamento** | `ufrmPagamento.pas` | Processamento de pagamentos |
| **caderneta** | `uFrmConta.pas` | Caderneta de crédito/débito de clientes |
| **produtos** | `ufrmCadProdutos.pas`, `ufrmPesqProduto.pas` | Catálogo de produtos por temporada |
| **entradas_saidas** | `ufrmCadEntradasSaidas.pas` | Lançamentos financeiros avulsos |
| **relatorios** | `udtmRelatorios.pas` | Geração de relatórios com FastReport |

---

## Contagem de Arquivos (projeto principal)

| Tipo | Extensão | Quantidade |
|------|----------|-----------|
| Fontes Pascal | `.pas` | ~24 |
| Formulários DFM | `.dfm` | ~18 |
| Banco de dados | `.FDB` | 1 |
| Script SQL | `.sql` | 1 (Database.sql) |
| Script de build | `.bat` | 1 (PostBuild.bat) |
| Configuração | `.ini`, `.conf` | ~6 |
| Documentação | `.md` | 2 (SETUP.md, README) |

---

## Integrações Externas

| Integração | Tipo | Versão |
|------------|------|--------|
| Firebird Embedded | Banco de dados | 3.0.4 (32 bits) |
| FastReport VCL | Motor de relatórios | v2023.1.3 Enterprise |
| madExcept | Tratamento de exceções | 5.1.5 |
| JEDI VCL | Componentes UI | Desconhecida (inferida) |
| FireDAC | Data Access Layer | Incluso no Delphi 12 |

---

## CI/CD e Build

| Item | Status |
|------|--------|
| CI/CD automatizado | Nenhum |
| Script de build | `PostBuild.bat` (copia DLLs do Firebird pós-compilação) |
| Compilador | `dcc32.exe` (32 bits) — DCC32 do Delphi |
| Build via MSBuild | Suportado via `pcondominios.dproj` |
| Testes automatizados | Nenhum encontrado |
| Projeto de teste | `TestEmbedded/` — apenas teste manual de conexão embedded |

---

## Notas de Ambiente

- **Delphi:** RAD Studio 12 Athens (v36.0)
- **Platform target:** Win32 (32 bits obrigatório — fbclient.dll é 32 bits)
- **Modo de conexão:** Firebird Embedded (sem servidor TCP — arquivo local)
- Credenciais fixas no código: `SYSDBA` / `masterkey` (padrão Firebird)
- O `config.ini` existe mas é **ignorado** em modo embedded — conexão forçada via código em `udtmCon.pas`
