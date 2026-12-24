# Runbook — publicar o AAB na Google Play

**Estado (2026-12-22):** `.github/workflows/play-publish.yml` implementado e validado no run `51196023580` (rascunho `versionCode 1` na faixa `internal` do pacote `com.kentron.kentron_app`; os runs `51194842995`/`51195451041` falharam antes porque já havia um rascunho `versionCode 1`, e o script passou a substituir rascunho por rascunho com segurança). O envio é **manual** (`workflow_dispatch`), roda em `ubuntu-latest` e autentica por **Workload Identity Federation** (token OIDC de curta duração), sem chave JSON. O AAB é o asset assinado do Release da tag, conferido por `.sha256` e `jarsigner` antes de sair do GitHub.

**Estado (2026-12-24):** o envio de `v0.1.0-alpha.2` foi executado no run `51488610379` (verde): AAB `versionCode 2` conferido por `.sha256`/`jarsigner`, autenticado por WIF sem chave JSON e liberado na faixa `internal` com `release_status=completed`. A release anterior (`v0.1.0-alpha.1`, `versionCode 1`) foi o rascunho de validação do run `51196023580`.

## Pré-requisitos (uma vez)

- WIF configurado no projeto `kentron-music` (`bash scripts/configurar-release.sh google-wif`); variáveis `GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER`, `GOOGLE_PLAY_SERVICE_ACCOUNT` e `ANDROID_PACKAGE_NAME` (`com.kentron.kentron_app`) presentes — ver [configurar-wif-google-play.md](configurar-wif-google-play.md).
- Conta de serviço `kentron-play-publisher@kentron-music.iam.gserviceaccount.com` convidada e **Ativa** no Play Console, com permissões de app **Ver informações do app**, **Editar e excluir apps em rascunho** e **Liberar apps para as faixas de teste** (e a de produção se for publicar em produção). As permissões de conta herdadas (Política/Links diretos) não bloqueiam o upload.
- Release da tag com `Kentron-<tag>-android.aab` e `Kentron-<tag>-android.aab.sha256` (o rascunho atual já tem; funciona com Release em rascunho ou publicado).
- App `Kentron Music Hub` criado no Play Console com o pacote `com.kentron.kentron_app`.

## Disparar

> **Novidades:** a descrição do Release e o input `notes` da Play seguem a skill `release-com-novidades` — carregue o `CHANGELOG.md` desde a release anterior no corpo do Release (rascunho) e entregue/use o resumo de até 500 caracteres por idioma no campo "Novidades".

```bash
# padrão seguro: cria release em RASCUNHO (draft) na faixa de teste interno
gh workflow run play-publish.yml --repo jefersonlop3s/kentron-music --ref main \
  -f tag=v0.1.0-alpha.1 \
  -f track=internal \
  -f release_status=draft \
  -f notes="Kentron Music Hub 0.1.0-alpha.1"
```

| Input | Valores | Observação |
|---|---|---|
| `tag` | `vX.Y.Z[-pre]` | precisa existir, ser ancestral de `origin/main` e bater com a versão dos três manifestos |
| `track` | `internal`, `alpha`, `beta`, `production` | padrão `internal` |
| `release_status` | `draft`, `completed` | padrão `draft` (rascunho para revisar no Play Console); `completed` libera na faixa |
| `notes` | texto opcional | padrão `Kentron Music Hub <tag>`; máximo 500 caracteres; idioma `pt-BR` |
| `confirm` | `PUBLICAR` | obrigatório **somente** para `track=production` + `release_status=completed` |

Acompanhar:

```bash
gh run list --repo jefersonlop3s/kentron-music --workflow=play-publish.yml --limit 3
gh run watch <run-id> --repo jefersonlop3s/kentron-music
```

O resumo do run mostra tag, versão, faixa e status. Se o status for `draft`, a release aparece no **Play Console → Kentron Music Hub → Testar e lançar → faixa** para o dono revisar e liberar; nada é enviado aos testadores até a liberação no console.

## O que o workflow faz

1. **`preparar`** (`contents: write` só neste job, porque baixar asset de Release em rascunho exige escrita no conteúdo): valida a tag/versão, baixa o AAB e o `.sha256` do Release, confere `sha256sum -c`, verifica a assinatura com `jarsigner` exigindo a saída `jar verified.` (não basta o código de saída) e guarda o AAB/checksum como artifact temporário `play-aab` (retenção 1 dia).
2. **`publicar`** (`contents: read`, `id-token: write`): confere as variáveis, o provider WIF, o e-mail da conta de serviço, o `applicationId` do Gradle e a proteção de produção; baixa o artifact e confere o checksum de novo; autentica com `google-github-actions/auth` fixado por SHA (`token_format: access_token`, escopo `https://www.googleapis.com/auth/androidpublisher`, sem arquivo de credencial); executa `scripts/release/publicar_google_play.py` com o token apenas em `GOOGLE_PLAY_ACCESS_TOKEN`.
3. O script cria um **edit**, envia o `.aab` (`uploadType=media`), lê a faixa, monta a lista de releases, atualiza a faixa, valida e commita. Em qualquer erro tenta `DELETE` do edit para não deixar edição aberta.

### Regras de montagem da faixa

- `draft` substitui o rascunho anterior da faixa e preserva as releases ativas (`completed`/`inProgress`/`halted`).
- `completed` substitui a release ativa (`completed`/`inProgress`/`halted`) e preserva rascunhos existentes.
- O novo `versionCode` precisa ser **maior** que todos os já existentes na faixa; duplicado ou regressivo é recusado antes do `PUT`/commit.
- O script nunca imprime o token; o `jarsigner`/`sha256sum`/API não recebem segredo em `argv`.

## Verificação e recuperação

- **Falhou antes do commit:** o edit é descartado; corrija a causa e dispare de novo. Erros comuns: `HTTP 403` (conta sem permissão na faixa/app, ou convite ainda propagando), `HTTP 404` (pacote não existe no Play Console), `Only releases with status draft may be created on draft app` (app nunca publicado: use `draft` e faça a primeira liberação pelo Play Console), `versionCode` já usado (gere build novo com `+build` maior).
- **Rascunho criado:** revise no Play Console e libere manualmente; para descartar, remova o rascunho no console.
- **Nada de chave JSON:** não crie `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`; o token é emitido por WIF a cada run e expira.
- **Limites:** App Store/TestFlight e F-Droid/Flatpak continuam fora; declarações de conteúdo/privacidade e a primeira liberação de produção seguem manuais no Play Console; contas pessoais novas podem exigir teste fechado antes de liberar produção.
