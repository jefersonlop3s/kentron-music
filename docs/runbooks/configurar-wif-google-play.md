# Runbook — Workload Identity Federation (WIF) para a Google Play

**Estado (2026-12-22):** WIF configurado no projeto `kentron-music` (número `80278615253`) para o GitHub Actions, sem chave JSON de conta de serviço. A conta de serviço `kentron-play-publisher@kentron-music.iam.gserviceaccount.com` já aceita tokens OIDC do repositório `jefersonlop3s/kentron-music` na ref `refs/heads/main` e foi convidada/ativada no Play Console com permissão de release no app. O workflow de envio do AAB está em [publicar-google-play.md](publicar-google-play.md).

| Item | Valor |
|---|---|
| Projeto GCP | `kentron-music` (`80278615253`) |
| Pool | `github-actions` (global) |
| Provider OIDC | `github` (global) |
| Issuer | `https://token.actions.githubusercontent.com` |
| Condição | `assertion.repository == 'jefersonlop3s/kentron-music' && assertion.ref == 'refs/heads/main'` |
| Provider (recurso) | `projects/80278615253/locations/global/workloadIdentityPools/github-actions/providers/github` |
| Conta de serviço | `kentron-play-publisher@kentron-music.iam.gserviceaccount.com` |
| Papel no GCP | `roles/iam.workloadIdentityUser` para o `principalSet` do repositório |
| APIs | `iamcredentials.googleapis.com`, `sts.googleapis.com`, `androidpublisher.googleapis.com` |
| Variáveis GitHub | `GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER`, `GOOGLE_PLAY_SERVICE_ACCOUNT` |

**Nada de chave JSON.** Não crie, baixe nem grave `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`: o secret legado foi removido (ou nunca existiu) e o fluxo usa credencial temporária emitida pelo GitHub OIDC. Chaves de usuário antigas na conta de serviço, se existirem, devem ser revogadas no console (o script avisa a quantidade, sem imprimir segredo).

## Automação (idempotente)

O script `scripts/configurar-release.sh` faz a configuração inteira; pode ser rodado de novo sem duplicar recursos:

```bash
# conferir o que será feito, sem gravar nada
bash scripts/configurar-release.sh --dry-run google-wif

# aplicar (APIs, pool, provider, IAM da conta de serviço, variáveis GitHub e remoção do secret JSON legado)
bash scripts/configurar-release.sh google-wif

# estado atual (só nomes de secrets/variáveis e o provider; nunca valores de secrets)
bash scripts/configurar-release.sh status
```

O script:

1. confere `gcloud` com conta ativa, `gh` autenticado, o projeto e a conta de serviço;
2. ativa `iamcredentials.googleapis.com`, `sts.googleapis.com` e `androidpublisher.googleapis.com`;
3. cria o pool `github-actions` se não existir e cria/atualiza o provider OIDC `github` com issuer, mapeamento (`google.subject`, `attribute.actor`, `attribute.repository`, `attribute.repository_owner`, `attribute.ref`) e condição do repositório/ref;
4. concede `roles/iam.workloadIdentityUser` ao `principalSet://iam.googleapis.com/projects/80278615253/locations/global/workloadIdentityPools/github-actions/attribute.repository/jefersonlop3s/kentron-music`;
5. grava as variáveis `GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER` e `GOOGLE_PLAY_SERVICE_ACCOUNT` no repositório;
6. remove o secret `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, se existir;
7. avisa se ainda houver chaves JSON de usuário na conta de serviço.

Sobrescreva o padrão só se o repositório/pool/provider mudarem: `KENTRON_REPO`, `GCP_PROJECT`, `GOOGLE_PLAY_SERVICE_ACCOUNT`, `WIF_POOL`, `WIF_PROVIDER`, `WIF_REF`.

## Play Console (manual, sem API)

O Google Play não tem API para convidar usuários. O dono já convidou `kentron-play-publisher@kentron-music.iam.gserviceaccount.com` e ele aparece **Ativo** em **Play Console → Usuários e permissões**. Para o app `Kentron Music Hub`, as permissões úteis são:

- **Ver informações do app (somente leitura)** — base;
- **Editar e excluir apps em rascunho** — enquanto o app nunca foi publicado;
- **Liberar apps para as faixas de teste** — alpha/teste interno;
- **Enviar para produção, excluir dispositivos e usar a Assinatura de apps do Google Play** — só se a mesma conta for publicar em produção;
- **Gerenciar faixas de teste e editar listas de testadores** — só se a automação for editar testadores.

Permissões herdadas da conta (ex.: Política/Links diretos) podem aparecer marcadas e travadas na tela do app; não são necessárias para o upload e não dão acesso a produção/financeiro.

## Uso no workflow (P3 implementado)

O job `publicar` de `.github/workflows/play-publish.yml` autentica por OIDC/WIF, sem secret JSON:

```yaml
permissions:
  contents: read
  id-token: write
# ...
- id: auth
  uses: google-github-actions/auth@9f7340860df7cdfaba9f643d21e26ff0024a5e77 # v3.1.0
  with:
    workload_identity_provider: ${{ vars.GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER }}
    service_account: ${{ vars.GOOGLE_PLAY_SERVICE_ACCOUNT }}
    token_format: access_token
    access_token_scopes: 'https://www.googleapis.com/auth/androidpublisher'
    create_credentials_file: false
```

O token vai para `GOOGLE_PLAY_ACCESS_TOKEN` apenas no ambiente do script `scripts/release/publicar_google_play.py`; o script não imprime o token. O disparo é manual (`workflow_dispatch`), com padrão `track=internal` e `release_status=draft`; `production` + `completed` exige `confirm=PUBLICAR`. O AAB vem do Release da tag e é conferido por `.sha256` e `jarsigner`. Detalhes e recuperação em [publicar-google-play.md](publicar-google-play.md).

## Verificação

```bash
gcloud iam workload-identity-pools providers describe github \
  --project kentron-music --location global --workload-identity-pool github-actions \
  --format='value(name,state)'
# esperado: provider ACTIVE

gcloud iam service-accounts get-iam-policy \
  kentron-play-publisher@kentron-music.iam.gserviceaccount.com \
  --project kentron-music --format='yaml(bindings)'
# esperado: roles/iam.workloadIdentityUser para o principalSet do repositório

gh variable list --repo jefersonlop3s/kentron-music
gh secret list --repo jefersonlop3s/kentron-music   # não deve conter GOOGLE_PLAY_SERVICE_ACCOUNT_JSON
```

Se a condição do provider precisar mudar (por exemplo, permitir tags), ajuste `WIF_REF` (e `KENTRON_REPO`, se o repositório mudar) e rode `google-wif` de novo: o provider é atualizado no lugar. Não crie chave JSON como atalho.
