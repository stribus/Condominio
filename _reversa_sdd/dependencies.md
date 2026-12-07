# Dependências — pCondominios

> Gerado pelo Scout em 2026-06-28  
> Fonte: `SETUP.md`, `pcondominios.dpr`, `ufrmMain.pas`, `udtmCon.pas`

---

## Dependências Principais

### Runtime / Framework

| Dependência | Versão | Tipo | Fonte |
|-------------|--------|------|-------|
| **Delphi / RAD Studio** | 12 Athens (v36.0) | IDE + Compilador | Ambiente dev |
| **VCL** (Visual Component Library) | incluso no Delphi 12 | Framework UI | Delphi |
| **FireDAC** | incluso no Delphi 12 | Data Access Layer | Delphi |
| **System RTL** | incluso no Delphi 12 | Runtime Library | Delphi |

### Banco de Dados

| Dependência | Versão | Tipo | Localização |
|-------------|--------|------|-------------|
| **Firebird Embedded** | 3.0.4 (32 bits) | SGBD embarcado | `fbclient.dll` (raiz do projeto) |
| **engine12.dll** | 3.0.x | Provider Firebird | `plugins/engine12.dll` |
| **fbintl.dll** | 3.0.x | Internacionalização | `intl/fbintl.dll` |
| **zlib1.dll** | — | Compressão (requerido pelo fbclient) | Raiz do projeto |

### Componentes de Terceiros

| Dependência | Versão | Tipo | Localização instalação |
|-------------|--------|------|----------------------|
| **madExcept** | 5.1.5 | Tratamento de exceções, crash reports | `C:\Program Files (x86)\madCollection\` |
| **madLinkDisAsm** | (incluso no madCollection) | Desmontador de código | idem |
| **madListHardware** | (incluso no madCollection) | Listagem de hardware | idem |
| **madListProcesses** | (incluso no madCollection) | Listagem de processos | idem |
| **madListModules** | (incluso no madCollection) | Listagem de módulos | idem |
| **FastReport VCL Enterprise** | v2023.1.3 | Motor de relatórios | `D:\Delphi\FastReport VCL Enterprise v2023.1.3 for Delphi 12 Athens\` |
| **JEDI VCL (JVCL)** | desconhecida | Componentes UI extras | Library Path do Delphi |

### Componentes JVCL utilizados (inferidos do código)

| Componente | Propósito |
|------------|-----------|
| `TJvPageControl` | Controle de abas na tela principal |
| `TJvDBGrid` | Grid de dados com ordenação por coluna |
| `TJvLoginForm` | Diálogo de login |
| `TJvDatePickerEdit` / `TJvDateTimePicker` | Seletor de data |
| `TJvToolEdit` | Campo de texto com botão |
| `TJvMaskEdit` / `TJvCheckedMaskEdit` | Campo com máscara |
| `TJvRadioGroup` | Grupo de rádio buttons |
| `TJvBaseDlg` | Diálogo base |

### Componentes FastReport utilizados

| Componente | Propósito |
|------------|-----------|
| `TfrxReport` | Engine de geração de relatórios |
| `TfrxDBDataset` | Dataset para relatórios |
| `TfrxExportPDF` | Exportação para PDF |
| `frxTee` | Integração com gráficos TeeChart |

---

## Runtime de Sistema (DLLs)

| DLL | Propósito | Localização |
|-----|-----------|-------------|
| `fbclient.dll` | Firebird Client (32 bits) | Raiz do executável |
| `zlib1.dll` | Compressão | Raiz do executável |
| `msvcp100.dll` | Visual C++ Runtime | Raiz do executável |
| `msvcr100.dll` | Visual C++ Runtime | Raiz do executável |
| `engine12.dll` | Provider Firebird Embedded | `plugins/` |
| `fbintl.dll` | Internacionalização Firebird | `intl/` |

---

## Configurações de Build

### Library Path requerido (Delphi IDE)

```
C:\Program Files (x86)\madCollection\madBasic\Delphi<Version>\
C:\Program Files (x86)\madCollection\madDisAsm\Delphi<Version>\
C:\Program Files (x86)\madCollection\madExcept\Delphi<Version>\
C:\Program Files (x86)\madCollection\madKernel\Delphi<Version>\
D:\Delphi\FastReport VCL Enterprise v2023.1.3 for Delphi 12 Athens\LibD29\
D:\Delphi\FastReport VCL Enterprise v2023.1.3 for Delphi 12 Athens\Source\
```

### Dependências de ambiente (não versionadas)

> ⚠️ Estas dependências **não estão no repositório** e devem ser instaladas manualmente no ambiente de desenvolvimento:
> - madCollection (madExcept) — instalação local
> - FastReport VCL Enterprise — instalação local
> - JEDI VCL — instalação local (opcional, se não incluído como source)

---

## Gerenciador de Pacotes

**Nenhum** — projeto Delphi tradicional sem gerenciador de pacotes (sem GetIt Package Manager declarado, sem Conan, sem vcpkg).  
Todas as dependências são gerenciadas manualmente via Library Path do Delphi IDE.

---

## Notas

- 🟡 **INFERIDO** — Versão do JVCL não encontrada explicitamente; inferida pela presença dos componentes `Jv*` nos arquivos `.pas` e `.dfm`
- 🟢 **CONFIRMADO** — Versões do Delphi, FastReport e madExcept extraídas de `SETUP.md`
- 🟢 **CONFIRMADO** — Versão do Firebird extraída de `SETUP.md` e estrutura de pastas do projeto
