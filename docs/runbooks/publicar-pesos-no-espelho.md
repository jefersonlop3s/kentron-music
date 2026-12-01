# Runbook — publicar os pesos do separador no espelho (`sp-assets`)

**Decisão:** [ADR-0027](../adr/0027-distribuicao-dos-pesos-do-separador.md) — o app baixa o peso no primeiro uso, de um **espelho próprio**, com SHA-256 conferido.
**Espelho:** `github.com/personal-digital-sovereignty/sp-assets` (público, sem código — só distribuição de artefato binário).
**Tag desta versão:** `demucs-htdemucs-6s-v1`.

## A regra que não se quebra

**O `.onnx` não entra no git.** São 136.428.532 bytes e o GitHub **recusa arquivo acima de 100 MB** por push. Ele vai como **asset de release** (limite de 2 GB por arquivo). O que é versionado no `sp-assets` é a **proveniência** (README + SHA256SUMS), nunca o blob — o mesmo padrão do `treesitter-grammars-v1`.

## Pré-condições

| item | como conferir |
|---|---|
| `gh` autenticado na conta que publica | `gh auth status` |
| peso local com o sha256 registrado | `scripts/publicar-pesos-no-espelho.sh` (ensaio) |
| `models/MANIFEST.toml` com o sha256 esperado | entrada `htdemucs_6s_onnx` |

Se o peso não está local, baixe da **origem registrada** (não do espelho, que ainda não existe):

```bash
scripts/baixar-pesos.sh --origem
```

## Publicar (ato do dono)

```bash
# 1) ensaio — confere sha256 + tamanho e mostra o que subiria
scripts/publicar-pesos-no-espelho.sh

# 2) publicar de verdade
scripts/publicar-pesos-no-espelho.sh --publicar
```

O script: confere o hash **antes**, cria a release com `THIRD_PARTY_NOTICES.md` e `SHA256SUMS`, sobe o `.onnx`, e **confere o `digest` que o GitHub reporta** depois. Qualquer divergência reprova. Ele **não sobrescreve** uma release existente — se precisar republicar, use `demucs-htdemucs-6s-v2` e atualize o MANIFEST.

**Resultado esperado:**

```
✓ asset publicado e conferido pelo digest do GitHub
  https://github.com/personal-digital-sovereignty/sp-assets/releases/download/demucs-htdemucs-6s-v1/htdemucs_6s_fp16weights.onnx
```

## Versionar a proveniência no `sp-assets`

O diretório de proveniência segue o padrão de lá (`treesitter-grammars/`). Conteúdo mínimo do `README.md` em `demucs-htdemucs-6s`:

```markdown
# htdemucs_6s (ONNX) — pesos do separador de fontes

Espelho de distribuição do Kentron Music Hub. O binário **não** está neste
repositório: vive no asset da release `demucs-htdemucs-6s-v1`.

- arquivo: `htdemucs_6s_fp16weights.onnx` — 136.428.532 bytes
- sha256: `7ce55792e2231c93fbf92de95f5fd5b3a5e6c89f7db690dfd693e8f1dce56869`
- origem: https://huggingface.co/StemSplitio/htdemucs-6s-onnx (export de
  `facebookresearch/demucs`, MIT)
- licença: MIT (Meta Platforms, Inc. and affiliates) — texto em
  `THIRD_PARTY_NOTICES.md` do release
- citação: Rouard, Massa e Défossez, *Hybrid Transformers for Music Source
  Separation*, ICASSP 2023
```

E o `SHA256SUMS` do diretório:

```
7ce55792e2231c93fbf92de95f5fd5b3a5e6c89f7db690dfd693e8f1dce56869  htdemucs_6s_fp16weights.onnx
```

```bash
git clone https://github.com/personal-digital-sovereignty/sp-assets && cd sp-assets
mkdir -p demucs-htdemucs-6s
# escreva o README e o SHA256SUMS acima
git add demucs-htdemucs-6s && git commit -m "docs(demucs): proveniência dos pesos htdemucs_6s" && git push
```

## Verificar por fora (o que o app verá)

Medido em 2026-12-01, no asset equivalente da release de gramáticas:

```bash
curl -sSL -o /dev/null -w '%{http_code} %{size_download}\n' \
  "https://github.com/personal-digital-sovereignty/sp-assets/releases/download/demucs-htdemucs-6s-v1/htdemucs_6s_fp16weights.onnx"
```

Comportamento esperado do GitHub, e o que isso impõe ao cliente:

| medido | consequência |
|---|---|
| `302` para `release-assets.githubusercontent.com` com **URL assinada e expirada (~1 h)** | o app **não pode** cachear a URL resolvida; toda tentativa recomeça pela URL estável do release |
| destino responde `accept-ranges: bytes` (`206` com `content-range`) | **retomar download é possível**, pedindo `Range` à URL estável (o GitHub emite assinatura nova) |
| `content-type: application/octet-stream`, `cache-control: no-cache` no 302 | nada de CDN intermediária; o progresso vem da resposta final |

## Se a origem sumir ou mudar

1. **Não** sobrescreva a tag. Publique `demucs-htdemucs-6s-v2` com o arquivo novo.
2. Atualize `weights_url` **e** `sha256` no `models/MANIFEST.toml` no mesmo commit — o teste de deriva (a construir com a tela) reprova se um mudar sem o outro.
3. Registre a troca no `CHANGELOG` e na ADR-0027 §Referências, com o motivo.

## Recuperação (o que fazer quando algo falha)

| sintoma | causa provável | ação |
|---|---|---|
| `✗ sha256 local diverge` | arquivo truncado ou outro export | apague, `scripts/baixar-pesos.sh --origem`, confira de novo |
| `✗ a release ... já existe` | tag repetida | usar `-v2` e atualizar o MANIFEST (nunca sobrescrever) |
| `✗ o asset publicado não confere` | upload interrompido | `gh release delete-asset` e subir de novo, ou apagar a release e refazer |
| download do app falha com 404 | release em rascunho ou repo privado | publicar a release (`draft=false`) e conferir a visibilidade pública |
