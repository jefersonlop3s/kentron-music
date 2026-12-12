# Como o Windows foi construído na VM (2026-12-11)

O dono usa macOS; o alvo **Windows** foi construído na **VM Windows 11** da LAN
(`192.168.6.240`, Proxmox), via SSH a partir do Terminal do dono (o shell do
agente não alcança a LAN).

## O que a VM tinha e o que foi instalado

| item | estado |
|---|---|
| Rust | **1.99.1 MSVC** + rustup (já existia); o projeto pina **1.97.1** (instalado) |
| VS Build Tools | **instalado** por `winget` (workload **VCTools**), ~5 GB |
| Flutter | **3.50.1** baixado com `curl` (29 MB/s; o `Invoke-WebRequest` estava a 160 KB/s) e extraído em `C:\src\flutter` |
| git, curl, tar | já existiam (Windows 11) |

## As duas pedras no caminho

1. **`native_toolchain_rust` exige o alvo hospedeiro na lista** do
   `rust-toolchain.toml`; sem `x86_64-pc-windows-msvc` o build falha com
   `RustValidationException`. Corrigido na raiz e no crate (o gate
   `verificar_toolchain.py` continua verde).
2. **A sessão SSH é Session 0** (sem desktop): o app **constrói e o processo fica
   vivo**, mas a janela não é visível para inspeção; a validação visual é pelo
   RDP/console do dono. Os testes de integração **funcionam** na mesma sessão.

## O build

```
# na VM, em C:\kentron\apps\kentron_app
flutter build windows --debug     # 149 s
flutter build windows --release   # 559 s
```

Artefatos: `build\windows\x64\runner\{Debug,Release}\kentron_app.exe` +
`kentron_ffi.dll` (28,5 MB) + plugins (`just_audio_windows`, `share_plus`,
`url_launcher_windows`, `file_selector_windows`).

**Pacote:** `C:\kentron-build\kentron-windows-release.zip` (23,5 MB), copiado
para o Mac em `~/Downloads/kentron-windows-release.zip`.

## Testes rodados **na VM (Windows)**

- `integration_test/sessao_plataforma_test.dart` → **2/2** (controles da sessão +
  diálogo de rede).
- `integration_test/smoke_plataforma_test.dart` → **1/1** com o **app real e o
  FFI**; a navegação foi **barra inferior** (`SMOKE navegação: barra`), como o
  desenho pede em tela larga.
- O executável release ficou **vivo** após 6 s (o processo carrega a DLL e abre;
  sem desktop na sessão SSH).

## O que falta para uma "release Windows"

- **Assinatura** (Authenticode) e um **instalador** (MSIX/Inno) — decisão de
  release (ADR-0015/0010), não de build.
- **Validação visual/RDP** do dono (janela, fontes, áudio `just_audio_windows`).
- **Duas máquinas no app**: o app Windows já é um segundo nó; falta o teste de
  sessão ao vivo com o app nas duas pontas (Mac × VM).


## Instalador (2026-12-12)

`windows/installer/kentron.iss` + `windows/installer/build.ps1` empacotam o build
release num **Inno Setup 6** (`winget install JRSoftware.InnoSetup`). O script
roda `flutter build windows --release` e o `ISCC` com `/DAppVersion`.

**Medido na VM:** `KentronSetup-0.0.0.exe` de **17,8 MB**; instalação silenciosa
em `C:\kentron-test` → `kentron_app.exe` presente e **vivo**; desinstalação
silenciosa removeu o exe. Cópia em `~/Downloads/KentronSetup-0.0.0.exe`.

**Sem assinatura:** o SmartScreen avisa; a assinatura Authenticode é do dono.
O instalador é por usuário (`PrivilegesRequired=lowest`), com atalho no menu
Iniciar e opção de área de trabalho.
