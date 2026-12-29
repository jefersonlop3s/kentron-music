---
name: release-com-novidades
description: Como gerar uma release do Kentron Music Hub com todas as novidades do CHANGELOG na descrição do Release e entregar o resumo curto para o campo "Novidades" da Google Play. Carregar sempre que o dono pedir para gerar, lançar ou publicar uma release, preparar build release draft, tag/versão, enviar à Google Play, ou pedir as novidades/notas da versão — mesmo que ele não diga "novidades".
---

# Release com novidades

Caso de origem (2026-12-24): depois da `v0.1.0-alpha.2`, o dono pediu *"sempre que eu solicitar para gerar uma release, carregue todas as novidades no changelog e na descrição da release... Também me forneça um breve resumo para adicionar as novidades na Google play"*. O workflow `release.yml` gera notas genéricas (versão, commit, artefatos, limites) e o `play-publish.yml` só usa o input `notes` (padrão curto); sem este passo as novidades não aparecem no rascunho nem na loja.

## Regra

Sempre que uma release for gerada/preparada (GitHub Release draft, tag, envio à Google Play) ou o dono pedir as notas da versão:

1. **Descrição do Release (GitHub):** carregue **todas as novidades** do `CHANGELOG.md` desde a release anterior, preservando os metadados técnicos do workflow (versão, commit/tag, plataformas, artefatos + `.sha256`, limites de assinatura e aviso de rascunho).
2. **Google Play (campo "Novidades"):** entregue um resumo breve, voltado ao usuário, em português (pt-BR), com **até 500 caracteres**. Se o dono pedir (ou houver loja em outro idioma), entregue também en-US/es-419; cada idioma tem o próprio limite de 500. Use esse texto no input `notes` do `play-publish.yml` quando houver publicação; se a release já foi enviada, entregue o texto pronto para colar no Play Console.

Isso vale mesmo quando a release ficar em rascunho ou o envio à loja depender do dono.

## Passo a passo

### 1. Fixe a versão e o intervalo

```bash
python3 tools/verificar_versao.py          # manifestos/Ajustes na versão corrente (ex.: 0.1.0-alpha.2)
git describe --tags --abbrev=0            # tag anterior
git rev-parse "v<anterior>^{commit}"
```

Liste as seções do CHANGELOG que nasceram depois da release anterior. A forma mais confiável é comparar com o `CHANGELOG.md` da tag anterior (não só olhar o topo; uma tag realinhada pode ter sido movida):

```bash
python3 - <<'PY'
import re, subprocess
prev = subprocess.check_output(["git", "show", "v0.1.0-alpha.1:CHANGELOG.md"], text=True)
antigas = set(re.findall(r"^## .+$", prev, re.M))
for i, linha in enumerate(open("CHANGELOG.md").read().splitlines(), 1):
    if linha.startswith("## ") and linha not in antigas:
        print(f"{i}: {linha}")
PY
```

Inclua todas as seções `[feat]`, `[fix]` e `[release]` do intervalo; inclua `[chore]`, `[docs]` e `[test]` quando mudarem algo que o usuário/instalador vê (ícones, Política de Privacidade, loja, build). Não esconda correção pequena: "todas as novidades" é o pedido literal.

### 2. Descrição do Release no GitHub

Pegue o corpo atual gerado pelo workflow e acrescente `## Novidades` sem apagar o restante:

```bash
gh release view <tag> --repo jefersonlop3s/kentron-music --json body --jq .body > "$TMP/release-body.md"
# editar o arquivo e inserir "## Novidades" (normalmente antes de "## Artefatos")
gh release edit <tag> --repo jefersonlop3s/kentron-music --notes-file "$TMP/release-body.md"
gh release view <tag> --repo jefersonlop3s/kentron-music --json body --jq .body | sed -n '/## Novidades/,/## Artefatos/p'
```

Formato esperado:

```markdown
# Kentron Music Hub vX.Y.Z

- **Versão:** ...
- **Commit da tag:** ...
- **Plataformas solicitadas:** ...

## Novidades

- **Título curto da entrega:** o que mudou para quem usa o app (do CHANGELOG).
- **...**

## Artefatos
...
**Code signing policy:** ...
> **Rascunho:** ...
```

- Preserve os metadados técnicos já gerados (commit/tag, plataformas, lista de artefatos, assinatura/limites, rascunho).
- Traduza os títulos do CHANGELOG para linguagem de novidade do usuário sem inventar nada; não inclua segredos, hashes internos nem detalhes de auditoria.
- Se o workflow ainda não criou o rascunho, edite assim que ele existir; `gh release edit` não publica um rascunho.

### 3. Resumo para a Google Play

O texto mora em `store/google-play/novidades/<versão>.pt-BR.txt`, escrito junto com a subida de versão. O `play-publish.yml` o envia quando o input `notes` vem vazio; `scripts/release/novidades.py` (no `ci-local.sh` e no workflow) reprova arquivo ausente, vazio ou acima de 500 caracteres. Use `notes` só para trocar o texto de um envio específico.

Escreva um texto curto com os highlights que o usuário entende, sem markdown de título, com `•` ou linhas simples. Conte os caracteres antes de entregar/usar:

```bash
python3 - <<'PY'
texto = """..."""
print(len(texto))
PY
```

- Limite: **500 caracteres por idioma** (`play-publish.yml` valida `notes` > 500 e também rejeita). Prefira o pt-BR; entregue en-US/es-419 se pedido.
- Use o texto no dispatch `gh workflow run play-publish.yml ... -f notes="<resumo>"`; se o envio já ocorreu, deixe o texto no chat para o dono colar no Play Console (faixa → Liberar/Editar notas) e diga isso explicitamente.
- No resumo, foque em benefícios (agenda com hora/corte, comunidade/formações, `.ics`/calendário, backup, stems, palco) e não em infraestrutura.

### 4. Checklist antes de responder

- [ ] `tools/verificar_versao.py` verde e tag/versão coerentes.
- [ ] Descrição do Release contém `## Novidades` com todas as seções de novidade do intervalo.
- [ ] Metadados originais do workflow preservados.
- [ ] Resumo Play em pt-BR com ≤ 500 caracteres (e outros idiomas se pedidos), pronto para o campo "Novidades".
- [ ] Nenhum segredo/valor sensível em notas, commit ou chat.
- [ ] Push/dispatch/publicação só quando o dono pedir explicitamente; registrar run IDs/track/status e entregar o resumo no chat.
