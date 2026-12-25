# Windows — smoke do instalador `v0.1.0-alpha.2` na VM

- **Data:** 2026-12-25
- **Escopo:** E-010 W1 — provar o instalador Windows do rascunho `v0.1.0-alpha.2` na VM `windows11` (Windows 10.0.28000).
- **Pacote:** `Kentron-v0.1.0-alpha.2-windows-x64-setup.exe` (Inno Setup x64, **sem Authenticode**; a assinatura é a P2/E-014, via SignPath, pendente do dono).
- **Hash conferido:** sha256 `a46bac81d9a61eba8462bd140298784a26d4071b009c9836c81b1ec891c0629c` (igual ao `.sha256` do rascunho).

## Procedimento reproduzível

1. Baixar o ativo do rascunho no Mac (o shell do agente não alcança a LAN; use o Terminal.app via `osascript` para `scp`/`ssh`):

   ```bash
   gh release download v0.1.0-alpha.2 \
     --pattern 'Kentron-v0.1.0-alpha.2-windows-x64-setup.exe*' \
     --dir /tmp/win-smoke
   shasum -a 256 /tmp/win-smoke/Kentron-v0.1.0-alpha.2-windows-x64-setup.exe
   ```

2. Copiar para a VM e rodar o script do repositório:

   ```bash
   scp /tmp/win-smoke/Kentron-v0.1.0-alpha.2-windows-x64-setup.exe \
     windows11:C:/Users/Jeferson/Downloads/kentron-alpha2-smoke.exe
   scp apps/kentron_app/windows/installer/smoke-instalador.ps1 \
     windows11:C:/Users/Jeferson/Downloads/smoke-instalador.ps1
   ssh windows11 "powershell -NoProfile -ExecutionPolicy Bypass -File C:/Users/Jeferson/Downloads/smoke-instalador.ps1 \
     -Instalador C:/Users/Jeferson/Downloads/kentron-alpha2-smoke.exe -VersaoEsperada 0.1.0-alpha.2"
   ```

3. Remover os arquivos temporários da VM (`Downloads\kentron-alpha2-smoke.exe` e `Downloads\smoke-instalador.ps1`).

O script `apps/kentron_app/windows/installer/smoke-instalador.ps1` faz: hash do instalador → instalação silenciosa (`/VERYSILENT /SUPPRESSMSGBOXES /NORESTART`) → localiza `kentron_app.exe` em `%LOCALAPPDATA%\Programs\Kentron Music Hub` → confere `ProductVersion`/`FileVersion` → abre o processo e exige que continue vivo por 8 s → encerra → desinstala silenciosamente → confere que o executável sumiu. O `finally` limpa processo/desinstalação mesmo se uma checagem falhar.

## Saída medida (2026-12-25)

```text
SMOKE_SHA256=a46bac81d9a61eba8462bd140298784a26d4071b009c9836c81b1ec891c0629c
SMOKE_INSTALL_EXIT=0
SMOKE_APP=C:\Users\Jeferson\AppData\Local\Programs\Kentron Music Hub\kentron_app.exe
SMOKE_VERSION=0.1.0-alpha.2+2|0.1.0-alpha.2+2
SMOKE_ALIVE=1 pid=5248 title=
SMOKE_UNINSTALL_EXIT=0
SMOKE_LEFTOVER=0
SMOKE_DONE=1
```

## Limites declarados

- **Sem Authenticode:** o SmartScreen pode avisar; a assinatura é a P2/E-014 (SignPath), pendente do dono.
- **Sem sessão gráfica:** via SSH o processo não tem janela no desktop (`title=` vazio); a conferência visual/RDP continua do dono. O teste prova instalação, versão, processo vivo, encerramento e desinstalação limpa.
- **Condição da E-010:** W1 foi medido sem emenda formal à ADR-0015; a formalização continua com o dono. W2 (FS virtual/OPFS no web) e W3 (presença web) dependem das decisões do dono (ADR-0018/ADR-0055).
