# C4 — Nível 2: Containers

> Gerado pelo Architect em 2026-06-28

```mermaid
C4Container
    title pCondominios — Diagrama de Containers

    Person(operador, "Operador / Administrador", "Usuário do sistema")

    System_Boundary(pcondominios, "pCondominios") {
        Container(app, "Aplicação Delphi VCL", "Delphi 12 Athens, Win32", "Monolito desktop. Toda a lógica de negócio, UI, acesso a dados e relatórios residem aqui.")
        ContainerDb(db, "DADOS.FDB", "Firebird 3.0 Embedded", "Banco de dados relacional single-file. Armazena todas as entidades operacionais e financeiras.")
    }

    System_Ext(fastreport, "FastReport VCL", "FastReport Enterprise 2023", "Engine de relatórios embutido na aplicação. Não é processo separado.")
    System_Ext(madexcept, "madExcept", "madExcept 5.1.5", "Biblioteca de crash reporting embutida. Captura stack traces em produção.")
    System_Ext(impressora, "Impressora", "GDI Print", "Destino físico dos relatórios")

    Rel(operador, app, "Usa", "VCL Forms / mouse + teclado")
    Rel(app, db, "Lê e escreve", "FireDAC / Firebird Embedded Protocol (in-process)")
    Rel(app, fastreport, "Gera relatórios via", "FastReport API (embutido)")
    Rel(fastreport, impressora, "Imprime ou exporta PDF para", "GDI / PDF")
    Rel(app, madexcept, "Reporta exceções via", "madExcept hook (embutido)")
```

## Containers em detalhe

| Container | Tipo | Responsabilidade |
|-----------|------|-----------------|
| **Aplicação Delphi VCL** | Executável Win32 | UI, lógica de negócio, acesso a dados, orquestração de relatórios |
| **DADOS.FDB** | Arquivo Firebird | Persistência de dados, views, stored procedures, triggers, generators |
| **FastReport VCL** | Biblioteca embutida | Renderização e impressão de relatórios — não é processo separado |
| **madExcept** | Biblioteca embutida | Captura de exceções não tratadas — não é processo separado |

> Todos os "containers" externos (FastReport, madExcept) são na verdade bibliotecas compiladas dentro do `.exe`. O sistema é um **único executável**.
