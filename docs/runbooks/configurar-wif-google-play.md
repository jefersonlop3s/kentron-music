# Runbook — Workload Identity Federation (WIF) para a Google Play

**Estado (2026-12-22):** WIF configurado no projeto `kentron-music` (número `80278615253`) para o GitHub Actions, sem chave JSON de conta de serviço. A conta de serviço `kentron-play-publisher@kentron-music.iam.gserviceaccount.com` já aceita tokens OIDC do repositório `jefersonlop3s/kentron-music` na ref `refs/heads/main`.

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

## O que ainda é manual (Play Console)

O Google Play não tem API para convidar usuários; falta o dono, no **Play Console → Usuários e permissões**:

1. convidar `kentron-play-publisher@kentron-music.iam.gserviceaccount.com` com permissão de release (para começar: **Release manager** ou permissão no nível do app para gerenciar releases/testes);
2. se aparecer a etapa **API access**, vincular o projeto `kentron-music` do Google Cloud.

## Uso no workflow (P3, ainda não implementado)

O job de upload do `.aab` à Play deve declarar permissões mínimas e autenticar por OIDC/ADC, sem secret JSON:

```yaml
permissions:
  id-token: write
  contents: read
# ...
- uses: google-github-actions/auth@<sha> # fixar por SHA
  with:
    workload_identity_provider: ${{ vars.GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER }}
    service_account: ${{ vars.GOOGLE_PLAY_SERVICE_ACCOUNT }}
# o passo seguinte usa a credencial temporária via Application Default Credentials
```

O `androidpublisher` precisa do pacote `ANDROID_PACKAGE_NAME` (`com.kentron.kentron_app`) e do `.aab` assinado; o disparo deve continuar manual (`workflow_dispatch`), com aprovação do dono.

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
