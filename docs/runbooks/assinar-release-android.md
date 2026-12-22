# Runbook — assinar o release do Android

**Estado (2026-12-22):** a pipeline de release assina com a upload key real por GitHub Secrets (E-014 P2). O script `scripts/configurar-release.sh android` recriou os quatro secrets a partir de `~/.kentron/` (via STDIN, sem imprimir valores) e o dispatch `51184098776` (`platforms=android`) ficou verde: o rascunho `v0.1.0-alpha.1` recebeu `Kentron-v0.1.0-alpha.1-android.apk` (57 MB) e `Kentron-v0.1.0-alpha.1-android.aab` (51 MB) assinados, com `.sha256` conferidos e `apksigner`/`jarsigner` verdes no workflow.

## Onde estão as coisas (fora do repositório)

| Item | Caminho | Nota |
|---|---|---|
| Keystore de upload | `~/.kentron/kentron-upload.jks` | PKCS12, alias `kentron`, validade até **2054-04-09**, permissão `600` |
| Senha | `~/.kentron/keystore.pass` | arquivo `600`; **nunca** impressa em log, commit ou terminal compartilhado |
| SHA-1 | `B5:B4:4B:D5:16:B4:C0:0D:1D:0B:81:63:CE:58:F3:57:6F:01:C8:9A` | para restrição de chave de API e Firebase |
| SHA-256 | `51:90:1C:56:9A:1B:F4:F9:03:53:82:17:21:12:66:3A:44:FF:6C:7C:9D:6F:E9:71:B4:68:0F:EF:53:03:5D:5C` | idem |

Gerado em 2026-11-22 com `keytool -genkeypair` (RSA 2048, `-validity 10000`). **Faça backup** dos dois arquivos.

## Regras de não vazamento

- `.gitignore` cobre `*.jks`, `*.keystore`, `key.properties`, `.env`, `.env.*` (com exceção de `.env.example`) e `.envrc`.
- **`key.properties` não é usado neste projeto.** O Gradle lê o caminho do keystore e as senhas **de variáveis de ambiente**, nunca de arquivo versionado.
- O gate `gitleaks` roda no `.githooks/pre-push`; nunca cole senha, base64 do keystore ou `storeFile` em issue, chat, commit, log ou relatório.
- Antes de qualquer commit, as duas provas abaixo têm de vir **vazias**:

```bash
git ls-files | grep -E '(^|/)(\.env|.*\.jks|.*\.keystore|key\.properties)$'
git grep -I -E 'AIza[0-9A-Za-z_-]{35}'
```

## Secrets do repositório (automação)

O script `scripts/configurar-release.sh` valida e recria os quatro secrets a partir dos arquivos locais, sem imprimir valores e sem passar segredo em `argv`:

```bash
# confere arquivos, keytool, alias e round-trip base64 sem gravar nada
bash scripts/configurar-release.sh --dry-run android

# grava os quatro secrets via STDIN e garante ANDROID_PACKAGE_NAME=com.kentron.kentron_app
bash scripts/configurar-release.sh android
```

O script usa `~/.kentron/kentron-upload.jks`, `~/.kentron/keystore.pass` (e, por padrão, a mesma senha para a chave; sobrescreva com `KENTRON_ANDROID_KEY_PASSWORD_FILE`), valida o keystore e o alias `kentron` com `keytool` usando `-storepass:env`/`-keypass:env`, confere o round-trip base64 e só então chama `gh secret set ... --repo ...` lendo o valor do STDIN. O `--dry-run` valida os arquivos e o `keytool`, mas não grava.

Os nomes e conteúdos gravados são:

| Secret | Conteúdo |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64` do `.jks` em uma linha (sem quebras) |
| `ANDROID_KEYSTORE_PASSWORD` | senha do keystore (conteúdo de `keystore.pass`, sem CR/LF) |
| `ANDROID_KEY_ALIAS` | `kentron` |
| `ANDROID_KEY_PASSWORD` | senha da chave (em geral a mesma do keystore) |

Se os nomes usados na org forem outros, mapeie-os no `.github/workflows/release.yml` **sem** copiar valores para o repositório. Para a publicação futura na Google Play, a autenticação é por **Workload Identity Federation**, sem chave JSON: veja [configurar-wif-google-play.md](configurar-wif-google-play.md).

## O que o workflow faz

`.github/workflows/release.yml`, job `android` (`ubuntu-latest`, GitHub-hosted):

1. falha alto se algum dos quatro secrets estiver vazio;
2. instala JDK 21, NDK `28.2.13676358`, `platforms;android-36` e `build-tools;36.0.0`;
3. decodifica o base64 em `$RUNNER_TEMP/kentron-android-upload.jks` com `chmod 600` e `trap` para apagar no fim do job; exporta `KENTRON_ANDROID_KEYSTORE_FILE`, `KENTRON_ANDROID_KEYSTORE_PASSWORD`, `KENTRON_ANDROID_KEY_ALIAS` e `KENTRON_ANDROID_KEY_PASSWORD` (os secrets originais saem do ambiente antes do build);
4. roda `scripts/build-android-apk.sh` (`flutter build apk --release --target-platform android-arm64,android-x64`) e `scripts/build-android-appbundle.sh` (`flutter build appbundle --release`);
5. confere a assinatura com `apksigner verify` (APK) e `jarsigner -verify` (AAB);
6. publica no rascunho do Release `Kentron-v<versão>-android.apk`, `Kentron-v<versão>-android.aab` e os dois `.sha256`.

O Gradle (`apps/kentron_app/android/app/build.gradle.kts`) lê as variáveis; configuração parcial falha alto e um build de release sem nenhuma delas falha com mensagem explícita. Para um teste local do APK de release sem a chave real, use **explicitamente** `KENTRON_ANDROID_ALLOW_DEBUG_SIGNING=1 bash scripts/build-android-apk.sh` — isso nunca é usado pelo workflow de release e nunca serve para publicação.

## Play App Signing e publicação

- A chave acima é a **upload key**; a Google Play re-assina o app distribuído. Perder a upload key não é fatal (dá para pedir substituição), mas o SHA-1/SHA-256 da Play entra na restrição de chaves de API.
- Para publicar na Play: usar o `.aab`, configurar o app na Play Console (taxa única de cadastro, se a conta ainda não existir), preencher Data safety, classificação de conteúdo e Política de Privacidade (E-011/E-006 F5.15) e só então ligar o envio por conta de serviço. O workflow atual **não** envia nada à loja.

## Verificação depois do build

```bash
# no Mac, sem imprimir segredo:
gh release download v0.1.0-alpha.1 --pattern '*android*' --dir /tmp/kentron-android
(cd /tmp/kentron-android && shasum -a 256 -c *.sha256)
# num SDK Android:
apksigner verify --verbose /tmp/kentron-android/Kentron-v0.1.0-alpha.1-android.apk | head
```
