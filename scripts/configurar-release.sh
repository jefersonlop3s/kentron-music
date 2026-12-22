#!/usr/bin/env bash
# Configura o que falta para assinar e publicar o release sem abrir consoles.
#
# Uso:
#   scripts/configurar-release.sh [--dry-run] android
#   scripts/configurar-release.sh [--dry-run] google-wif
#   scripts/configurar-release.sh status
#
# android:
#   Recria os quatro secrets Android no GitHub a partir dos arquivos locais
#   (~/.kentron/kentron-upload.jks e ~/.kentron/keystore.pass). Valida o
#   keystore e o alias com keytool antes de gravar; os valores vão por STDIN
#   para o gh e nunca aparecem no terminal, em argv ou em arquivo temporário.
# google-wif:
#   Ativa as APIs, cria/atualiza o pool e o provider OIDC do GitHub Actions
#   em Workload Identity Federation, autoriza a conta de serviço, grava as
#   variáveis do repositório e remove o secret JSON legado. Não cria chave
#   JSON de conta de serviço.
# status:
#   Mostra apenas nomes de secrets/variáveis e o estado do WIF (sem valores).
#
# Variáveis de ambiente opcionais:
#   KENTRON_REPO (padrão jefersonlop3s/kentron-music)
#   KENTRON_ANDROID_KEYSTORE (padrão ~/.kentron/kentron-upload.jks)
#   KENTRON_ANDROID_KEYSTORE_PASSWORD_FILE (padrão ~/.kentron/keystore.pass)
#   KENTRON_ANDROID_KEY_PASSWORD_FILE (padrão igual à senha do keystore)
#   KENTRON_ANDROID_KEY_ALIAS (padrão kentron)
#   KENTRON_ANDROID_PACKAGE_NAME (padrão com.kentron.kentron_app)
#   GCP_PROJECT (padrão kentron-music)
#   GOOGLE_PLAY_SERVICE_ACCOUNT (padrão kentron-play-publisher@kentron-music.iam.gserviceaccount.com)
#   WIF_POOL (padrão github-actions), WIF_PROVIDER (padrão github)
#   WIF_REF (padrão refs/heads/main)
set -euo pipefail

REPO="${KENTRON_REPO:-jefersonlop3s/kentron-music}"
GCP_PROJECT="${GCP_PROJECT:-kentron-music}"
SA_EMAIL="${GOOGLE_PLAY_SERVICE_ACCOUNT:-kentron-play-publisher@kentron-music.iam.gserviceaccount.com}"
WIF_POOL="${WIF_POOL:-github-actions}"
WIF_PROVIDER="${WIF_PROVIDER:-github}"
WIF_REF="${WIF_REF:-refs/heads/main}"
DRY_RUN=0
COMANDO=""

falhar() {
  printf 'erro: %s\n' "$*" >&2
  exit 1
}

exigir() {
  command -v "$1" >/dev/null 2>&1 || falhar "comando obrigatório não encontrado: $1"
}

uso() {
  cat <<'EOF'
Uso: scripts/configurar-release.sh [--dry-run] <comando>

Comandos:
  android     Recria os secrets Android no GitHub a partir de ~/.kentron/ (via STDIN).
  google-wif  Configura Workload Identity Federation no GCP e as variáveis do repositório.
  status      Mostra nomes de secrets/variáveis e o estado do WIF (nunca valores).

Opções:
  --dry-run   Valida e mostra os comandos sem gravar secrets, variáveis ou recursos no GCP.
  -h, --help  Mostra esta ajuda.

Repositório padrão: jefersonlop3s/kentron-music (sobrescreva com KENTRON_REPO).
EOF
}

executar() {
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '  [dry-run]'
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi
  "$@"
}

permissao_do_arquivo() {
  if stat -c '%a' "$1" >/dev/null 2>&1; then
    stat -c '%a' "$1"
  else
    stat -f '%Lp' "$1" 2>/dev/null || true
  fi
}

configurar_android() {
  exigir gh
  exigir base64
  exigir keytool
  exigir tr

  local keystore="${KENTRON_ANDROID_KEYSTORE:-$HOME/.kentron/kentron-upload.jks}"
  local pass_file="${KENTRON_ANDROID_KEYSTORE_PASSWORD_FILE:-$HOME/.kentron/keystore.pass}"
  local key_pass_file="${KENTRON_ANDROID_KEY_PASSWORD_FILE:-$pass_file}"
  local alias="${KENTRON_ANDROID_KEY_ALIAS:-kentron}"

  [ -s "$keystore" ] || falhar "keystore não encontrado ou vazio: $keystore"
  [ -s "$pass_file" ] || falhar "arquivo de senha do keystore não encontrado ou vazio: $pass_file"
  [ -s "$key_pass_file" ] || falhar "arquivo de senha da chave não encontrado ou vazio: $key_pass_file"
  [ -n "$alias" ] || falhar "alias vazio"

  if [ "$(tr -d '\r\n' < "$pass_file" | wc -c | tr -d ' ')" -eq 0 ]; then
    falhar "arquivo de senha do keystore só tem quebras de linha: $pass_file"
  fi
  if [ "$(tr -d '\r\n' < "$key_pass_file" | wc -c | tr -d ' ')" -eq 0 ]; then
    falhar "arquivo de senha da chave só tem quebras de linha: $key_pass_file"
  fi

  local arquivo modo
  for arquivo in "$keystore" "$pass_file" "$key_pass_file"; do
    modo="$(permissao_do_arquivo "$arquivo")"
    if [ -n "$modo" ] && [ "$modo" != "600" ] && [ "$modo" != "400" ]; then
      printf 'aviso: %s está com permissão %s (recomendado 600)\n' "$arquivo" "$modo" >&2
    fi
  done

  gh auth status >/dev/null 2>&1 || falhar "gh não está autenticado; rode gh auth login"

  printf '→ validando keystore e alias com keytool (senha por variável de ambiente)...\n'
  if ! KENTRON_STOREPASS_VALIDACAO="$(tr -d '\r\n' < "$pass_file")" \
       keytool -list -keystore "$keystore" -storepass:env KENTRON_STOREPASS_VALIDACAO \
         -alias "$alias" >/dev/null 2>&1; then
    falhar "não foi possível abrir $keystore com a senha de $pass_file e o alias '$alias'"
  fi
  if ! KENTRON_STOREPASS_VALIDACAO="$(tr -d '\r\n' < "$pass_file")" \
       KENTRON_KEYPASS_VALIDACAO="$(tr -d '\r\n' < "$key_pass_file")" \
       keytool -certreq -keystore "$keystore" -storepass:env KENTRON_STOREPASS_VALIDACAO \
         -alias "$alias" -keypass:env KENTRON_KEYPASS_VALIDACAO >/dev/null 2>&1; then
    falhar "a senha da chave em $key_pass_file não abriu o alias '$alias'"
  fi
  # shellcheck disable=SC2094 # só leitura: compara a decodificação com o próprio arquivo
  if ! base64 < "$keystore" | tr -d '\r\n' | base64 -d | cmp -s - "$keystore"; then
    falhar "o keystore não passou no round-trip base64: $keystore"
  fi

  local package_name="${KENTRON_ANDROID_PACKAGE_NAME:-com.kentron.kentron_app}"
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '  [dry-run] gravaria via STDIN (sem imprimir valores):\n'
    printf '    - ANDROID_KEYSTORE_BASE64 <- base64 de %s\n' "$keystore"
    printf '    - ANDROID_KEYSTORE_PASSWORD <- conteúdo de %s\n' "$pass_file"
    printf '    - ANDROID_KEY_ALIAS <- %s\n' "$alias"
    printf '    - ANDROID_KEY_PASSWORD <- conteúdo de %s\n' "$key_pass_file"
    printf '    - variável ANDROID_PACKAGE_NAME=%s\n' "$package_name"
    return 0
  fi

  printf '→ gravando ANDROID_KEYSTORE_BASE64...\n'
  base64 < "$keystore" | tr -d '\r\n' | gh secret set ANDROID_KEYSTORE_BASE64 --repo "$REPO"
  printf '→ gravando ANDROID_KEYSTORE_PASSWORD...\n'
  tr -d '\r\n' < "$pass_file" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo "$REPO"
  printf '→ gravando ANDROID_KEY_ALIAS...\n'
  printf '%s' "$alias" | gh secret set ANDROID_KEY_ALIAS --repo "$REPO"
  printf '→ gravando ANDROID_KEY_PASSWORD...\n'
  tr -d '\r\n' < "$key_pass_file" | gh secret set ANDROID_KEY_PASSWORD --repo "$REPO"

  local nomes nome
  nomes="$(gh secret list --repo "$REPO" --json name --jq '.[].name')"
  for nome in ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD; do
    printf '%s\n' "$nomes" | grep -qx "$nome" \
      || falhar "secret $nome não aparece no repositório depois de gravar"
  done

  printf '→ garantindo variável ANDROID_PACKAGE_NAME=%s...\n' "$package_name"
  gh variable set ANDROID_PACKAGE_NAME --repo "$REPO" --body "$package_name"

  printf '✓ secrets Android configurados em %s (valores nunca impressos).\n' "$REPO"
  printf '  próximo passo: gh workflow run release.yml --repo %s --ref main -f tag=v0.1.0-alpha.1 -f platforms=android\n' "$REPO"
}

configurar_google_wif() {
  exigir gcloud
  exigir gh

  gcloud auth list --filter=status:ACTIVE --format='value(account)' 2>/dev/null | grep -q . \
    || falhar "gcloud sem conta ativa; rode gcloud auth login"
  gh auth status >/dev/null 2>&1 || falhar "gh não está autenticado; rode gh auth login"

  local project_number
  project_number="$(gcloud projects describe "$GCP_PROJECT" --format='value(projectNumber)' 2>/dev/null || true)"
  [ -n "$project_number" ] \
    || falhar "projeto GCP '$GCP_PROJECT' não encontrado ou sem permissão para descrevê-lo"
  if ! gcloud iam service-accounts describe "$SA_EMAIL" --project "$GCP_PROJECT" >/dev/null 2>&1; then
    falhar "conta de serviço não encontrada no projeto $GCP_PROJECT: $SA_EMAIL"
  fi

  local provider_resource="projects/${project_number}/locations/global/workloadIdentityPools/${WIF_POOL}/providers/${WIF_PROVIDER}"
  local principal_set="principalSet://iam.googleapis.com/projects/${project_number}/locations/global/workloadIdentityPools/${WIF_POOL}/attribute.repository/${REPO}"
  local issuer="https://token.actions.githubusercontent.com"
  local mapping="google.subject=assertion.sub,attribute.actor=assertion.actor,attribute.repository=assertion.repository,attribute.repository_owner=assertion.repository_owner,attribute.ref=assertion.ref"
  local condition="assertion.repository == '${REPO}' && assertion.ref == '${WIF_REF}'"

  printf '→ ativando APIs no projeto %s...\n' "$GCP_PROJECT"
  executar gcloud services enable \
    iamcredentials.googleapis.com sts.googleapis.com androidpublisher.googleapis.com \
    --project "$GCP_PROJECT"

  if gcloud iam workload-identity-pools describe "$WIF_POOL" --project "$GCP_PROJECT" --location global >/dev/null 2>&1; then
    printf '  pool %s já existe\n' "$WIF_POOL"
  else
    printf '→ criando pool %s...\n' "$WIF_POOL"
    executar gcloud iam workload-identity-pools create "$WIF_POOL" \
      --project "$GCP_PROJECT" --location global --display-name "GitHub Actions"
  fi

  if gcloud iam workload-identity-pools providers describe "$WIF_PROVIDER" \
       --project "$GCP_PROJECT" --location global --workload-identity-pool "$WIF_POOL" >/dev/null 2>&1; then
    printf '→ atualizando provider OIDC %s (issuer, mapeamento e condição)...\n' "$WIF_PROVIDER"
    executar gcloud iam workload-identity-pools providers update-oidc "$WIF_PROVIDER" \
      --project "$GCP_PROJECT" --location global --workload-identity-pool "$WIF_POOL" \
      --display-name "GitHub Actions OIDC" --issuer-uri "$issuer" \
      --attribute-mapping "$mapping" --attribute-condition "$condition"
  else
    printf '→ criando provider OIDC %s...\n' "$WIF_PROVIDER"
    executar gcloud iam workload-identity-pools providers create-oidc "$WIF_PROVIDER" \
      --project "$GCP_PROJECT" --location global --workload-identity-pool "$WIF_POOL" \
      --display-name "GitHub Actions OIDC" --issuer-uri "$issuer" \
      --attribute-mapping "$mapping" --attribute-condition "$condition"
  fi

  printf '→ autorizando a conta de serviço a aceitar tokens de %s (%s)...\n' "$REPO" "$WIF_REF"
  executar gcloud iam service-accounts add-iam-policy-binding "$SA_EMAIL" \
    --project "$GCP_PROJECT" --role="roles/iam.workloadIdentityUser" \
    --member="$principal_set"

  printf '→ gravando variáveis no repositório GitHub...\n'
  executar gh variable set GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER --repo "$REPO" --body "$provider_resource"
  executar gh variable set GOOGLE_PLAY_SERVICE_ACCOUNT --repo "$REPO" --body "$SA_EMAIL"

  if gh secret list --repo "$REPO" --json name --jq '.[].name' 2>/dev/null \
       | grep -qx 'GOOGLE_PLAY_SERVICE_ACCOUNT_JSON'; then
    printf '→ removendo secret legado GOOGLE_PLAY_SERVICE_ACCOUNT_JSON (WIF não usa chave JSON)...\n'
    executar gh secret delete GOOGLE_PLAY_SERVICE_ACCOUNT_JSON --repo "$REPO"
  else
    printf '  secret legado GOOGLE_PLAY_SERVICE_ACCOUNT_JSON ausente (ok)\n'
  fi

  local chaves
  chaves="$(gcloud iam service-accounts keys list --iam-account "$SA_EMAIL" \
    --project "$GCP_PROJECT" --managed-by=user --format='value(name)' 2>/dev/null \
    | grep -c . || true)"
  if [ "${chaves:-0}" -gt 0 ]; then
    printf 'aviso: %s chave(s) JSON de usuário ainda existem em %s; revogue no console (não usamos chave JSON).\n' \
      "$chaves" "$SA_EMAIL" >&2
  fi

  if [ "$DRY_RUN" -eq 1 ]; then
    printf '\n✓ validação concluída em dry-run (nada foi gravado).\n'
  else
    printf '\n✓ WIF configurado.\n'
  fi
  printf '  provider: %s\n' "$provider_resource"
  printf '  service account: %s\n' "$SA_EMAIL"
  printf '  variáveis: GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER, GOOGLE_PLAY_SERVICE_ACCOUNT\n'
  printf '\nFalta só no Play Console (não tem API):\n'
  printf '  1. Usuários e permissões → convidar %s com permissão de release.\n' "$SA_EMAIL"
  printf '  2. Se aparecer "API access", vincular o projeto %s.\n' "$GCP_PROJECT"
}

mostrar_status() {
  exigir gh

  printf 'Repositório: %s\n\n' "$REPO"
  printf 'Secrets (nomes; valores nunca são exibidos):\n'
  gh secret list --repo "$REPO" --json name,updatedAt \
    --jq '.[] | "  - \(.name) (atualizado \(.updatedAt))"' | sort
  printf '\nVariáveis (não são segredo):\n'
  gh variable list --repo "$REPO" --json name,value \
    --jq '.[] | "  - \(.name)=\(.value)" + (if .value == .name then "  (atenção: valor placeholder igual ao nome)" else "" end)' | sort

  if command -v gcloud >/dev/null 2>&1 \
       && gcloud auth list --filter=status:ACTIVE --format='value(account)' 2>/dev/null | grep -q .; then
    local wif
    wif="$(gcloud iam workload-identity-pools providers describe "$WIF_PROVIDER" \
      --project "$GCP_PROJECT" --location global --workload-identity-pool "$WIF_POOL" \
      --format='value(name,state)' 2>/dev/null || true)"
    printf '\nWIF no projeto %s:\n' "$GCP_PROJECT"
    if [ -n "$wif" ]; then
      printf '  provider: %s\n' "$wif"
    else
      printf '  provider %s/%s ainda não existe (ou sem permissão)\n' "$WIF_POOL" "$WIF_PROVIDER"
    fi
  else
    printf '\nWIF: gcloud sem conta ativa; pulei a consulta ao GCP.\n'
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      ;;
    -h|--help)
      uso
      exit 0
      ;;
    android|google-wif|status)
      [ -z "$COMANDO" ] || { uso >&2; exit 2; }
      COMANDO="$1"
      ;;
    *)
      printf 'erro: argumento desconhecido: %s\n' "$1" >&2
      uso >&2
      exit 2
      ;;
  esac
  shift
done

[ -n "$COMANDO" ] || { uso >&2; exit 2; }

case "$COMANDO" in
  android)
    configurar_android
    ;;
  google-wif)
    configurar_google_wif
    ;;
  status)
    mostrar_status
    ;;
esac
