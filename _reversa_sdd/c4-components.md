# C4 — Nível 3: Componentes

> Gerado pelo Architect em 2026-06-28
> Detalhamento do container "Aplicação Delphi VCL"

```mermaid
C4Component
    title pCondominios — Componentes Internos da Aplicação

    Container_Boundary(app, "Aplicação Delphi VCL") {

        Component(main, "frmMain", "VCL TForm", "Form principal. Menu de navegação central. Ponto de entrada para todas as operações.")

        Component(dtmcon, "dtmCon (DataModule)", "TDataModule", "Singleton global. Gerencia a conexão Firebird Embedded. Provê getNextCod, genNextId, existsCod.")

        Component(auth, "Autenticação\nufrmValidaUsuario / ufrmCadUsuario", "VCL Forms", "Login MD5, criação de usuário com senha admin. Re-autenticação para operações destrutivas.")

        Component(mesa_op, "Operação de Mesa\nufrmManutencaoMesa", "VCL Form", "Abertura de comanda, adição de produtos, pagamento parcial, fechamento. Módulo mais complexo.")

        Component(pagamento, "Pagamento\nufrmPagamento", "VCL Form", "Modal de pagamento (parcial e completo). Retorna valor+tipo ao chamador ou executa SP de fechamento.")

        Component(caderneta, "Caderneta\nuFrmConta / ufrmAnotar", "VCL Forms", "Extrato de sócio, lançamento direto, pagamento de saldo, exclusão auditada.")

        Component(cadastros, "Cadastros\nClientes/Produtos/Mesas/Temporadas/EntradasSaidas", "VCL Forms", "CRUD de entidades mestres. Herdam de TfrmCadBase (padrão inserir/editar/verificaCampos).")

        Component(relatorios, "Relatórios\ndtmRelatorios + FastReport", "TDataModule + TfrxReport", "13 relatórios financeiros. Datasets reconectados ao dtmCon em AfterConstruction.")

        Component(db_layer, "FireDAC", "TFDConnection / TFDQuery / TFDStoredProc", "Acesso ao Firebird Embedded. Gerenciamento de transações, ApplyUpdates, execução de SPs.")
    }

    ContainerDb(db, "DADOS.FDB", "Firebird 3.0 Embedded", "")

    Rel(main, auth, "Abre modal de login")
    Rel(main, mesa_op, "Abre tela de mesa")
    Rel(main, caderneta, "Abre caderneta do sócio")
    Rel(main, cadastros, "Abre telas de cadastro")
    Rel(main, relatorios, "Gera relatório")
    Rel(mesa_op, pagamento, "Delega pagamento")
    Rel(caderneta, auth, "Re-autentica para exclusão")
    Rel(caderneta, pagamento, "Delega pagamento de saldo")
    Rel(caderneta, relatorios, "Imprime extrato")
    Rel(mesa_op, db_layer, "CRUD + SPs")
    Rel(pagamento, db_layer, "Executa PR_FECHAR_*")
    Rel(caderneta, db_layer, "Executa PR_*_CADERNETA_*")
    Rel(cadastros, db_layer, "CRUD")
    Rel(relatorios, db_layer, "Queries de leitura")
    Rel(auth, db_layer, "SELECT USUARIOS")
    Rel(db_layer, db, "FireDAC Embedded Protocol")
    Rel(dtmcon, db_layer, "Provê TFDConnection")
```

## Hierarquia de dependência entre componentes

```
dtmCon (base — todos dependem)
├── frmMain
│   ├── Autenticação (ufrmValidaUsuario, ufrmCadUsuario)
│   ├── Mesa Op (ufrmManutencaoMesa)
│   │   └── Pagamento (ufrmPagamento)
│   ├── Caderneta (uFrmConta, ufrmAnotar)
│   │   ├── Autenticação (re-auth para exclusão)
│   │   └── Pagamento (pagar saldo)
│   ├── Cadastros (clientes, produtos, mesas, temporadas, entradas/saídas)
│   └── Relatórios (dtmRelatorios)
└── dtmRelatorios (depende de dtmCon.conexao)
```

## Componente mais crítico: ufrmManutencaoMesa

Este componente concentra a maior densidade de lógica de negócio:
- Gerencia ciclo de vida de pedido (lazy creation, itens, pagamento parcial, fechamento)
- Coordena com `ufrmPagamento` para seleção de tipo de pagamento
- Executa transação com múltiplos `ApplyUpdates`
- Contém o único algoritmo de UI não-trivial (split por 'x'/'*' para entrada rápida de produto)
