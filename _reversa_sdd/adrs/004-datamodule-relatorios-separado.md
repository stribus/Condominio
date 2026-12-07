# ADR-004 — DataModule de Relatórios Separado do Principal

**Status:** Decidido · Introduzido ~2018-12, corrigido em 2019-01-09
**Confiança:** 🟢 CONFIRMADO (commit "correcão bug relatorios apontando pra connection errado")

---

## Contexto

O commit de 2019-01-09 ("correcão bug relatorios apontando pra connection errado") e o último grande commit de 2025-12-23 revelam que o `dtmRelatorios` estava apontando para uma conexão diferente da usada pelo `dtmCon`. Em Firebird Embedded, isso causa erro de "file in use" porque o embedded não suporta múltiplas conexões ao mesmo arquivo.

## Decisão

Criar um `DataModule` separado (`udtmRelatorios`) para todos os FDQuery/FDStoredProc usados nos relatórios FastReport. Em `AfterConstruction`, reatribuir programaticamente a propriedade `Connection` de cada componente para `dtmcon.conexao`:

```pascal
procedure TdtmRelatorios.AfterConstruction;
begin
  inherited;
  fdqPagamentos.Connection := dtmcon.conexao;
  fdqProdGrpProd.Connection := dtmcon.conexao;
  // ... todos os demais
end;
```

## Consequências

**Positivas:**
- Separação de responsabilidades: DataModule principal gerencia transações operacionais; DataModule de relatórios gerencia queries de leitura
- Todos os componentes compartilham a mesma `TFDConnection` — garante acesso single-connection ao embedded
- FastReport pode ser configurado visualmente com os FDQuery como DataSets sem preocupação com conexão

**Negativas:**
- Acoplamento implícito: `dtmRelatorios` depende de `dtmcon` ter sido criado e conectado antes dele — sem inicialização explícita, seria null reference
- `AfterConstruction` é uma escolha não-óbvia — desenvolvedores novos podem estranhar por que as conexões são reatribuídas depois de criadas no Designer
- Se um FDQuery for adicionado ao DataModule de relatórios no futuro, precisa ser manualmente incluído em `AfterConstruction` e `fechaTodosDataSets`

## Alternativas consideradas

| Alternativa | Por que descartada |
|-------------|-------------------|
| Todos os FDQuery em um único DataModule | Tela de relatórios ficaria acoplada ao DataModule operacional |
| Criar conexão separada para relatórios | Impossível em Firebird Embedded — duas conexões ao mesmo arquivo causam erro |
