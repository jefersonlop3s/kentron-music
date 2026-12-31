# Assinatura do instalador de Windows

**Hoje o instalador de Windows não é assinado.** O projeto não tem certificado de assinatura de código.
O Windows pode mostrar o aviso do SmartScreen (“O Windows protegeu o computador”) ao abrir o instalador:
[como instalar](instalar-no-windows.md). A versão assinada sem custo é a da
[Microsoft Store](runbooks/2026-12-31-microsoft-store.md), ainda não publicada.

Esta página cobre o instalador Windows do **Kentron Music Hub** (`KentronSetup.exe`, publicado como `Kentron-v<versão>-windows-x64-setup.exe` nas [Releases](https://github.com/jefersonlop3s/kentron-music/releases)), construído pelo GitHub Actions a partir do código público deste repositório (licença [Apache-2.0](../LICENSE)).

## Como conferir o que você baixou

Cada arquivo de uma Release sai com um `.sha256` ao lado. No PowerShell, o valor abaixo tem de ser igual ao do `.sha256`:

```powershell
Get-FileHash -Algorithm SHA256 .\Kentron-v<versão>-windows-x64-setup.exe
```

Baixe só das [Releases deste repositório](https://github.com/jefersonlop3s/kentron-music/releases).

## Como o release é construído

- Um release só sai de uma tag `vX.Y.Z[-pre]` existente e ancestral de `origin/main`, disparado manualmente por `workflow_dispatch` em `.github/workflows/release.yml` (ADR-0064).
- O instalador é compilado em runner GitHub-hosted `windows-latest` (`flutter build windows --release` + Inno Setup 6 pelo `apps/kentron_app/windows/installer/build.ps1`), com nome e versão do produto definidos em `kentron.iss`.
- O release nasce como rascunho; o mantenedor revisa e publica.
- O workflow sabe assinar por um serviço externo quando a variável `SIGNPATH_ENABLED` do repositório é `true`. Ela está desligada.

## Quem pode publicar

[@jefersonlop3s](https://github.com/jefersonlop3s) é o único mantenedor com permissão de escrita. Contribuições externas chegam por pull request e são revisadas antes do merge.

## Privacidade

**This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.**

O Kentron é local-first: não tem telemetria, anúncios, SDK de análise nem servidor do desenvolvedor. As únicas comunicações de rede são as que o usuário inicia — baixar os pesos de modelos de transcrição/separador quando pedir, abrir um link de áudio escolhido por ele no navegador e a sessão/banda na rede local entre aparelhos pareados — detalhadas no [termo de uso](legal/termo-de-uso.md) e no [dossiê das lojas](runbooks/2026-12-15-dossie-das-lojas-da-banda.md).

## Referências

- [ADR-0064](adr/0064-pipeline-de-release-manual-no-github-actions.md) — pipeline de release manual em runners GitHub-hosted.
- [ADR-0065](adr/0065-assinatura-windows-via-signpath-foundation.md) — assinatura no Windows.
