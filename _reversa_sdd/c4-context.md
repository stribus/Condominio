# C4 — Nível 1: Contexto

> Gerado pelo Architect em 2026-06-28

```mermaid
C4Context
    title pCondominios — Diagrama de Contexto

    Person(operador, "Operador", "Atendente do bar/restaurante do clube. Registra consumo, fecha contas e imprime relatórios.")
    Person(administrador, "Administrador", "Responsável pelo clube. Cria usuários, gerencia temporadas, consulta relatórios financeiros.")

    System(pcondominios, "pCondominios", "Sistema de gestão do clube de veraneio. Controla mesas, pedidos, caderneta de sócios e caixa.")

    System_Ext(impressora, "Impressora Local", "Impressora conectada ao computador. Recebe relatórios gerados pelo FastReport.")
    System_Ext(windows, "Windows OS", "Sistema operacional hospedeiro. Fornece filesystem, UI nativa e gerenciamento de processo.")

    Rel(operador, pcondominios, "Usa", "VCL Forms (UI desktop)")
    Rel(administrador, pcondominios, "Administra e consulta", "VCL Forms (UI desktop)")
    Rel(pcondominios, impressora, "Envia relatórios para", "FastReport → GDI Print")
    Rel(pcondominios, windows, "Roda em", "Win32 API")
```

## Notas de contexto

- **Sem usuário externo** — o sistema não tem interface web nem API pública
- **Sem integração externa** — 100% offline, sem chamadas a serviços de terceiros
- **Single-machine** — banco embedded, uma instância por vez
- **Dois perfis de uso**: operador (uso intenso durante o dia) e administrador (configuração e relatórios)
