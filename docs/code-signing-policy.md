# Code signing policy

**Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by [SignPath Foundation](https://signpath.org/).**

Esta política cobre o instalador Windows do **Kentron Music Hub** (`KentronSetup.exe`, publicado como `Kentron-v<versão>-windows-x64-setup.exe` nas [Releases](https://github.com/jefersonlop3s/kentron-music/releases)) construído pelo GitHub Actions a partir do código-fonte público deste repositório (licença [Apache-2.0](../LICENSE)).

**Estado:** aprovação no SignPath Foundation pendente. Enquanto a variável `SIGNPATH_ENABLED` do repositório não estiver como `true` e o pedido não for aprovado, o instalador Windows é publicado sem Authenticode e o próprio workflow declara isso nas notas do rascunho. A partir da primeira release assinada, o instalador publicado passa a ser o artefato assinado devolvido pelo SignPath.

## Papéis e membros

| Papel | Quem |
|---|---|
| **Committers and reviewers** | [@jefersonlop3s](https://github.com/jefersonlop3s) — único mantenedor com permissão de escrita; contribuições externas chegam por pull request e são revisadas antes do merge. |
| **Approvers** | [@jefersonlop3s](https://github.com/jefersonlop3s) — aprova manualmente cada signing request no SignPath antes de o executável ser assinado; nenhum release é assinado automaticamente. |

A conta do mantenedor deve manter autenticação de dois fatores (MFA) no GitHub e no SignPath. A chave privada da assinatura permanece no HSM do SignPath; nenhum segredo de assinatura é armazenado neste repositório.

## Como o release é construído e assinado

- Um release só sai de uma tag `vX.Y.Z[-pre]` existente e ancestral de `origin/main`, disparado manualmente por `workflow_dispatch` em `.github/workflows/release.yml` (ADR-0064).
- O instalador Windows é compilado em runner GitHub-hosted `windows-latest` (`flutter build windows --release` + Inno Setup 6 pelo `apps/kentron_app/windows/installer/build.ps1`), com nome e versão do produto definidos em `kentron.iss`.
- O instalador **sem assinatura** é enviado como artefato temporário do GitHub Actions (retenção de 1 dia) e submetido ao SignPath pelo `signpath/github-action-submit-signing-request` (fixado por SHA).
- O SignPath devolve o executável assinado; o workflow confere a assinatura com `Get-AuthenticodeSignature` (status precisa ser `Valid`) e só então o publica no rascunho do Release com o `.sha256` correspondente. Nenhum binário compilado localmente é enviado para assinatura.
- O SignPath exige aprovação manual de um approver em cada signing request; o job aguarda essa aprovação e falha alto se a configuração (`SIGNPATH_API_TOKEN`, `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG`, `SIGNPATH_SIGNING_POLICY_SLUG`) estiver incompleta.

## Privacidade

**This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.**

O Kentron é local-first: não tem telemetria, anúncios, SDK de análise nem servidor do desenvolvedor. As únicas comunicações de rede são as que o usuário inicia — baixar os pesos de modelos de transcrição/separador quando pedir, abrir um link de áudio escolhido por ele no navegador e a sessão/banda na rede local entre aparelhos pareados — detalhadas no [termo de uso](../docs/legal/termo-de-uso.md) e no [dossiê das lojas](runbooks/2026-12-15-dossie-das-lojas-da-banda.md).

## Referências

- [ADR-0064](adr/0064-pipeline-de-release-manual-no-github-actions.md) — pipeline de release manual em runners GitHub-hosted.
- [ADR-0065](adr/0065-assinatura-windows-via-signpath-foundation.md) — decisão de usar o SignPath Foundation no Windows.
- [E-014 — R5 · Rede Global e Lojas](epics/E-014-rede-global-e-lojas.md) — fase P2 de assinatura.
- [Runbook do SignPath](runbooks/2026-12-22-signpath-windows.md) — aplicação, configuração e aprovação.
