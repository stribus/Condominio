# Conexão, Fluxos Detalhados

> Unit: `conexao` | Arquivo: `udtmCon.pas`

---

## Fluxo 1 — Inicialização da Conexão (`DataModuleCreate`)

**Gatilho:** criação do DataModule `dtmcon` pelo runtime Delphi (antes de qualquer formulário)

```
[Início: DataModuleCreate]
  │
  ├─ Calcula lBasePath = ExtractFilePath(Application.ExeName)
  ├─ Calcula lRootPath = lBasePath + '..\..'
  │
  ├─ FileExists(lRootPath + '\fbclient.dll')
  │   AND FileExists(lRootPath + '\DADOS.FDB')?
  │   ├─ SIM → lRaiz = lRootPath   (modo desenvolvimento)
  │   └─ NÃO → lRaiz = lBasePath  (modo produção)
  │
  ├─ fdpdl1.Embedded := True
  ├─ fdpdl1.VendorLib := lRaiz + '\fbclient.dll'
  │
  ├─ conexao.Params.Clear
  ├─ conexao.Params.Add('DriverID=FB')
  ├─ conexao.Params.Add('Database=' + lRaiz + '\DADOS.FDB')
  ├─ conexao.Params.Add('User_Name=SYSDBA')
  ├─ conexao.Params.Add('Password=masterkey')
  ├─ conexao.Params.Add('CharacterSet=WIN1252')
  ├─ conexao.Params.Add('Protocol=Local')
  │
  ├─ conexao.Connected := True
  │   ├─ SUCESSO → [Conexão estabelecida; sistema continua]
  │   └─ FALHA   → raise Exception('Erro ao conectar.\nDLL: ' + fdpdl1.VendorLib + '\n' + E.Message)
  │
[Fim]
```

**Pós-condição:** `dtmcon.conexao.Connected = True` — todos os demais módulos podem abrir queries.

---

## Fluxo 2 — Geração de Próximo Código de Negócio (`getNextCod`)

**Gatilho:** chamado por formulários de cadastro para gerar o próximo código sequencial visível ao usuário (ex.: `CODIGO` de cliente, `COD_TEMP` de temporada)

**Assinatura:** `getNextCod(ATabela, ACampo: string; AWhere: string): Int64`

```
[Início: getNextCod(ATabela, ACampo, AWhere)]
  │
  ├─ Monta SQL:
  │    Se AWhere = '' →
  │      'SELECT COALESCE(MAX(<ACampo>), 0) FROM <ATabela>'
  │    Se AWhere ≠ '' →
  │      'SELECT COALESCE(MAX(<ACampo>), 0) FROM <ATabela> WHERE <AWhere>'
  │
  ├─ conexao.ExecSQLScalar(SQL) → lMax (Int64)
  │
  ├─ Result := lMax + 1
  │
[Fim: retorna próximo código]
```

**Exemplo de uso real (temporadas):**
```pascal
COD_TEMP := dtmcon.getNextCod('TEMPORADA', 'COD_TEMP', '');
// Tabela vazia → retorna 1; com registros → retorna MAX + 1
```

**Atenção:** não usa transação exclusiva — dois processos simultâneos (impossível em embedded single-user) poderiam obter o mesmo valor. 🟡

---

## Fluxo 3 — Geração de ID via Generator Firebird (`genNextId`)

**Gatilho:** chamado quando o ID precisa ser conhecido **antes** do INSERT (ex.: para configurar FK em dependentes antes de persistir o pai)

**Assinatura:** `genNextId(AGenerator: string; Aincremento: Integer): Integer`

```
[Início: genNextId(AGenerator, Aincremento)]
  │
  ├─ SQL: 'SELECT gen_id(<AGenerator>, <Aincremento>) FROM rdb$database'
  │
  ├─ conexao.ExecSQLScalar(SQL) → ID gerado pelo Firebird
  │   (geração atômica no servidor — garantia de unicidade)
  │
[Fim: retorna ID único]
```

**Generators utilizados no sistema:**

| Generator | Usado por |
|-----------|-----------|
| `gen_pedido` | `getPedidoId` em `ufrmManutencaoMesa.pas` |
| `gen_produto` | `ufrmCadProdutos.pas` — antes do INSERT do produto |
| `GEN_CLIENTE` | `ufrmCadClientes.pas` — pré-alocado para FK de dependentes |

**Diferença em relação a `getNextCod`:**

| | `getNextCod` | `genNextId` |
|--|-------------|-------------|
| Mecanismo | `MAX(campo)+1` em SQL | `gen_id()` no Firebird |
| Unicidade | Fraca (sem lock) | Forte (atômica no banco) |
| ID conhecido antes do INSERT | Não recomendado | Sim — propósito principal |
| Visível ao usuário | Sim (código de negócio) | Não (chave técnica) |

---

## Fluxo 4 — Verificação de Unicidade de Código (`existsCod`)

**Gatilho:** chamado por formulários de cadastro antes de persistir para garantir que o código não está duplicado

**Assinatura:** `existsCod(AValId, AValCod: Largeint; ATabela, ANomeId, ANomeCod: string): Boolean`

```
[Início: existsCod(AValId, AValCod, ATabela, ANomeId, ANomeCod)]
  │
  ├─ SQL:
  │    'SELECT FIRST 1 1 FROM <ATabela>
  │     WHERE <ANomeCod> = <AValCod>
  │     AND <ANomeId> <> <AValId>'
  │
  ├─ conexao.ExecSQLScalar(SQL) → resultado
  │   ├─ resultado <> NULL → já existe duplicata
  │   │     Result := True
  │   └─ resultado = NULL → código é único
  │         Result := False
  │
[Fim: True = duplicado, False = único]
```

**Exemplo de uso real (mesas):**
```pascal
if dtmcon.existsCod(FId, edtCodigo.Value, 'MESA', 'ID_MESA', 'CODIGO') then
  ShowMessage('Código já cadastrado.');
```

**Nota:** `AValId` deve ser o ID do próprio registro em edição — assim o registro não "compete" consigo mesmo na verificação de unicidade. Para inserções novas, `AValId` geralmente é passado como `0` ou `-1`.
