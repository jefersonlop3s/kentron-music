# Runbook — SignPath Foundation (assinatura Windows, E-014 P2)

> **2026-12-31:** o SignPath Foundation não aceitou o projeto nesta fase (ADR-0065, emenda 2).
> Este roteiro vale para uma nova inscrição; hoje o instalador sai sem assinatura.

**Objetivo:** obter certificado de assinatura gratuito para o instalador Windows no **SignPath Foundation** (projeto open source) e ativar a assinatura no workflow manual. A decisão está na [ADR-0065](../adr/0065-assinatura-windows-via-signpath-foundation.md); a política pública está em [`docs/code-signing-policy.md`](../code-signing-policy.md) e referenciada no [README](../../README.md#code-signing-policy) e nas notas de release.

**Custo:** zero para projetos aprovados. O certificado é emitido para a **SignPath Foundation**, então o Windows mostrará “SignPath Foundation” como publicador — não “Kentron”/pessoa física. A aprovação é discricionária e cada release exige aprovação manual de um approver antes de assinar.

## Passo a passo resumido (o que o dono faz)

1. **Gerar a release com os ícones novos:** disparar `release.yml` para a tag `v0.1.0-alpha.2` e plataformas `linux,windows,macos`; o workflow cria o rascunho com os instaladores (Windows ainda sem Authenticode).
2. **Publicar uma release pública:** abrir o rascunho `v0.1.0-alpha.2` no GitHub e clicar em **Publish release** (o SignPath exige uma release pública “Released”; rascunho não conta). O instalador Windows dessa release ainda estará sem assinatura — é o normal antes da aprovação.
3. **Aplicar no SignPath:** preencher <https://signpath.org/apply> com os dados da seção 1 (projeto, repositório, Apache-2.0, GitHub Actions, artefato `KentronSetup.exe`, URL da política `https://github.com/jefersonlop3s/kentron-music/blob/main/docs/code-signing-policy.md`, privacidade e papéis). Aguardar a análise/aprovação.
4. **Preparar o SignPath (após aprovação):** habilitar MFA, vincular o Trusted Build System GitHub.com/instalar o SignPath GitHub App, criar o projeto com slug `kentron-music`, colar a artifact configuration XML da seção 2, criar a signing policy `release-signing` com approver `@jefersonlop3s` e criar o CI user *Submitter* + API token.
5. **Cadastrar no GitHub (Settings → Secrets and variables → Actions):**
   - Variables: `SIGNPATH_ENABLED=false` (trocar para `true` só depois de tudo pronto), `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG=kentron-music`, `SIGNPATH_SIGNING_POLICY_SLUG=release-signing`;
   - Secret: `SIGNPATH_API_TOKEN` (token do CI user, cadastrado direto no GitHub; nunca em arquivo/log).
   Pelo `gh` (sem imprimir valores; os prompts leem do terminal/STDIN):
   ```bash
   gh variable set SIGNPATH_ENABLED --repo jefersonlop3s/kentron-music --body false
   gh variable set SIGNPATH_PROJECT_SLUG --repo jefersonlop3s/kentron-music --body kentron-music
   gh variable set SIGNPATH_SIGNING_POLICY_SLUG --repo jefersonlop3s/kentron-music --body release-signing
   gh variable set SIGNPATH_ORGANIZATION_ID --repo jefersonlop3s/kentron-music   # cole o GUID no prompt
   gh secret set SIGNPATH_API_TOKEN --repo jefersonlop3s/kentron-music           # cole o token no prompt
   ```
6. **Assinar e aprovar o primeiro build:** rodar `release.yml` de novo para `tag=v0.1.0-alpha.2` e `platforms=windows`; durante o job, abrir o link do pedido que aparece no resumo e clicar **Approve** (limite de espera 55 min). O workflow confere `Get-AuthenticodeSignature` = `Valid`, gera `.sha256` LF e substitui o asset `Kentron-v0.1.0-alpha.2-windows-x64-setup.exe` no rascunho/Release pela versão assinada.
7. **Conferir no Windows:** baixar o `.exe` do Release e rodar `Get-AuthenticodeSignature .\Kentron-v0.1.0-alpha.2-windows-x64-setup.exe | Format-List Status, SignerCertificate` — `Status` deve ser `Valid` e o certificado deve citar **SignPath Foundation**. SmartScreen pode levar tempo para ganhar reputação.

## Antes de aplicar (checklist do dono)

- [ ] O repositório é público e o projeto está sob licença OSI aprovada sem dual-licensing comercial (aqui: Apache-2.0).
- [x] Nenhum componente proprietário no app: os pesos de identidade são Apache-2.0 desde 2026-12-30 (ADR-0065, emenda 1).
- [ ] Existe uma **release pública** na forma que será assinada. O rascunho `v0.1.0-alpha.1` ainda não é público; a condição “Released” do SignPath pede uma release publicada. Decidir quando publicar o alpha (o dono aprova a publicação; o workflow só cria rascunho).
- [ ] O `main` está protegido contra force-push/deleção e o mantenedor tem MFA no GitHub.
- [ ] `docs/code-signing-policy.md` está publicado no `main`, com a frase obrigatória, papéis, processo e privacidade; README e notas de release apontam para ele (já feito no código).
- [ ] Os binários só são construídos em GitHub Actions (`windows-latest`, GitHub-hosted) a partir da tag; nenhum instalador local é enviado.

## 1. Aplicar no SignPath Foundation

Aplicar em <https://signpath.org/apply> (o dono preenche e envia; não envolve segredos). Respostas sugeridas:

| Campo | Resposta |
|---|---|
| Projeto | Kentron Music Hub |
| Repositório | `https://github.com/jefersonlop3s/kentron-music` |
| Homepage / download | `https://github.com/jefersonlop3s/kentron-music` e `https://github.com/jefersonlop3s/kentron-music/releases` |
| Licença | Apache-2.0 (OSI); dependências em `THIRD_PARTY_NOTICES.md`/`Cargo.lock`/`pubspec.lock` |
| Descrição | Aplicativo local-first em Rust/Flutter para bandas: cifras, setlist, agenda e palco conectado em LAN; o instalador Windows é construído no GitHub Actions. |
| Sistema de build | GitHub Actions, `.github/workflows/release.yml`, runners GitHub-hosted |
| Artefato a assinar | instalador Inno Setup x64 (`KentronSetup.exe` → `Kentron-v<versão>-windows-x64-setup.exe`) |
| Política de assinatura | `https://github.com/jefersonlop3s/kentron-music/blob/main/docs/code-signing-policy.md` |
| Privacidade | declaração em `docs/code-signing-policy.md#privacidade` (o app não envia dados ao desenvolvedor) |
| Papéis/equipe | `@jefersonlop3s` é committer, reviewer e approver |
| Maturidade | alpha inicial (`v0.1.0-alpha.1`), releases no GitHub |

### Formulário como estava em 2026-12-30

O formulário pede, em inglês: nome, repositório, homepage, download (opcional), privacidade, Wikipedia
(opcional), *tagline*, categoria, descrição, reputação, tipo de mantenedor, sistema de build, nome,
sobrenome, e-mail e como conheceu; há captcha e aceites.

| Campo | Valor |
|---|---|
| Project Name | `Kentron Music Hub` |
| Repository URL e Homepage URL | `https://github.com/jefersonlop3s/kentron-music` |
| Download URL | `https://github.com/jefersonlop3s/kentron-music#download` |
| Privacy Policy URL | `https://github.com/jefersonlop3s/kentron-music/blob/main/docs/legal/politica-de-privacidade.md` |
| Tagline | Local-first app for bands and worship teams: chord charts, setlists, scheduling and a connected stage over the local network. |
| Description | Kentron Music Hub is a local-first app, written in Rust and Flutter, for bands and church music teams. It manages songs and chord charts, transposes them, builds setlists and schedules, syncs devices on stage over the local network, and analyses recordings on the device (chords, tempo, instrument separation and lyrics transcription) without sending audio to a server. |
| Reputation | Early-stage project with a single maintainer. Public repository since November 2026, about 2,300 commits, alpha releases on GitHub since v0.1.0-alpha.1 and an Android build in Google Play internal testing. Automated test suite with more than 1,900 Flutter tests plus Rust tests. |
| Maintainer Type / Build System | pessoa individual / GitHub Actions |

## 2. Depois da aprovação: configurar o SignPath

1. Entrar em <https://app.signpath.io> (habilitar MFA), vincular o **Trusted Build System GitHub.com** e instalar o **SignPath GitHub App** no repositório quando solicitado (o connector verifica que o artefato saiu deste workflow).
2. Criar/confirmar o projeto com slug (ex.: `kentron-music`) e o repositório.
3. **Duas artifact configurations**, com estes slugs. O release assina primeiro os binários do projeto,
   monta o instalador com eles e assina o instalador: são **duas aprovações** por release.

   `binarios`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<artifact-configuration xmlns="http://signpath.io/artifact-configuration/v1">
  <parameters>
    <parameter name="version" required="true" />
  </parameters>
  <zip-file>
    <pe-file-set product-name="Kentron Music Hub" product-version="${version}">
      <include path="kentron_app.exe" />
      <include path="kentron_ffi.dll" />
      <for-each>
        <authenticode-sign />
      </for-each>
    </pe-file-set>
  </zip-file>
</artifact-configuration>
```

   `instalador`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<artifact-configuration xmlns="http://signpath.io/artifact-configuration/v1">
  <zip-file>
    <pe-file path="KentronSetup.exe">
      <authenticode-sign />
    </pe-file>
  </zip-file>
</artifact-configuration>
```

   O nome e a versão do produto vêm de `Runner.rc` (app), `crates/kentron_ffi/build.rs` (núcleo) e
   `kentron.iss` (instalador). As DLLs do Flutter e dos plugins ficam sem a nossa assinatura: o SignPath
   só assina o que o projeto mantém. O desinstalador (`unins000.exe`), que o Inno gera na instalação,
   também segue sem assinatura. A sintaxe foi conferida na documentação em 2026-12-31 e só o primeiro
   pedido real a comprova.

   Medido numa build em 2026-12-31: o app, o núcleo e o instalador declaram `Kentron Music Hub` e a
   versão sem o `+build`. O Inno Setup completa os textos do instalador com espaços, por isso a
   `instalador` não restringe nome nem versão.
4. **Signing policy:** slug `release-signing`, certificado do SignPath Foundation, approver `@jefersonlop3s`, limitado à `main`/tags `v*`; manter a proteção de branch.
5. **CI user:** criar usuário com papel *Submitter* no projeto e gerar o API token (copiar uma vez direto para o secret do GitHub; nunca para arquivo/log).

## 3. Configurar o repositório GitHub

Em **Settings → Secrets and variables → Actions**:

| Tipo | Nome | Valor |
|---|---|---|
| Variable | `SIGNPATH_ENABLED` | `false` até a aprovação; depois `true` |
| Variable | `SIGNPATH_ORGANIZATION_ID` | Organization ID do SignPath (GUID) |
| Variable | `SIGNPATH_PROJECT_SLUG` | slug do projeto no SignPath |
| Variable | `SIGNPATH_SIGNING_POLICY_SLUG` | `release-signing` |
| Secret | `SIGNPATH_API_TOKEN` | token do CI user (submissor) |

A variável `SIGNPATH_ENABLED` é a chave explícita: ausente/`false` mantém o instalador **sem assinatura** e as notas do rascunho dizem isso; `true` liga o caminho assinado e **falha alto** se faltar alguma variável/secret. Qualquer outro valor reprova no job de plano. O job de build recebe `actions: read` para o SignPath ler o artefato do próprio workflow; o token do GitHub é o `GITHUB_TOKEN` de curta duração.

## 4. Executar e aprovar

```bash
gh workflow run release.yml -f tag=v0.1.0-alpha.2 -f platforms=windows
```

1. O job `Windows` compila o instalador unsigned, envia `windows-installer-unsigned` (retenção 1 dia) e submete o pedido ao SignPath.
2. Abra o link do pedido que aparece no resumo do job (ou `app.signpath.io`) e clique **Approve** dentro do tempo limite de espera do action (55 min configurado).
3. O action devolve `KentronSetup.exe` assinado em `dist-signpath`; o workflow confere `Get-AuthenticodeSignature` (`Status == Valid`), renomeia para `Kentron-v<versão>-windows-x64-setup.exe`, gera `.sha256` em LF e publica no rascunho do Release.
4. Se a assinatura não ficar `Valid`, o job falha e nada assinado é publicado no Release.

## 5. Verificação e manutenção

```powershell
# no Windows, depois de baixar o instalador do rascunho/release:
Get-AuthenticodeSignature .\Kentron-v0.1.0-alpha.2-windows-x64-setup.exe | Format-List Status, SignerCertificate
```

- O status precisa ser `Valid`; o assunto deve citar **SignPath Foundation** (publicador do certificado).
- O anti-malware/SmartScreen pode levar tempo para construir reputação mesmo com OV; isso é esperado.
- Depois da primeira release assinada, atualizar o estado em `docs/code-signing-policy.md` e remover “pendente” do README/seção de download; rotacionar o token do CI user se houver suspeita.
- O artefato temporário do GitHub Actions expira em 1 dia; o instalador assinado que importa fica no Release (não usar `upload-artifact` como armazenamento de release).

## Alternativas e limites

- **Sem aprovação do SignPath**, o instalador direto continua sem Authenticode; certificados OV/EV e Azure Artifact Signing são pagos. A **Microsoft Store** (conta individual gratuita desde 2025, sujeita a verificação) re-assina pacotes MSIX da Store, mas não assina o instalador `.exe` baixado do GitHub; fica como canal alternativo futuro, não como substituto direto.
- O SignPath não assina macOS/iOS; a decisão do dono é manter essas releases sem assinatura por ora (bypass consciente no macOS; iOS mantido para quando houver conta Apple paga).
- Se o projeto deixar de ser open source/não comercial ou mudar de licença, a elegibilidade ao SignPath Foundation precisa ser reavaliada.
