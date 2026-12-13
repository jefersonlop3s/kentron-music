# Revisão nativa da l10n (pt-BR, en-US, es-419) — guia para o revisor

**Status:** preparado em 2026-12-13; a **leitura por falante nativo** fica com o
agente especializado (R1-D1). O que já está feito: paridade e variantes; o que
falta é **naturalidade e registro**.

## Escopo (medido)

| item | valor |
|---|---|
| mensagens | **591** por idioma (paridade exata) |
| placeholders divergentes | **0** |
| idênticas entre idiomas | **39** (nomes/técnicos — traduzir seria erro) |
| strings longas (>110 chars) | pt **9** · en **14** · es **12** |
| variantes não cobertas | **9** — corrigidas em 2026-12-13 (ver abaixo) |

Arquivos: `packages/core_l10n/lib/l10n/app_pt.arb`, `app_en.arb`, `app_es.arb`
+ as variantes `app_pt_PT.arb`, `app_es_ES.arb`. O **en** é a fonte; o **pt**
é pt-BR; o **es** é es-419.

## Terminologia (decidida — confirmar, não reinventar)

| conceito | pt | en | es |
|---|---|---|---|
| cifra | Cifra | Chord chart | Cifrado |
| tom | Tom | Key | Tono |
| palco | Palco | Stage | Escenario |
| ensaio | Ensaio | Rehearsal | Ensayo |
| compasso | Compasso | Measure | Compás |
| setlist | Setlist | Setlist | Setlist |
| violão | Violão (pt) / **Viola** (pt_PT) | Acoustic guitar | Guitarra acústica |
| guitarra | Guitarra | Electric guitar | Guitarra |

Regra do dono (F7.2): **na dúvida, o termo em inglês** também no espanhol —
`cue`, `stem`, `setlist`, `fader`, `grid`, `barre` **não** se traduzem às cegas.
`cifra → chord chart`; `setlist → setlist` (não `repertorio`).

## O que revisar (julgamento — o gate não faz)

1. **Registro.** O **pt** usa **"você"** (3 ocorrências; padrão brasileiro). O
   **es** usa **"puede"** (6, formal) e **um "tú"** — **inconsistente**. Decidir
   o registro do es-419 (o formal da igreja ou o informal) e alinhar as 7.
2. **Registro religioso.** `culto` (4), `louvor`/`ministro` (2), `igreja` (1).
   Confirmar o termo que a igreja brasileira/latina usa (não o dicionário).
3. **Termos de músico** (o jargão vence a tradução): `palheta`, `capo`,
   `barre`, `stems`, `mixer`, `headroom`, `failover`, `Master out`.
4. **Strings longas** (as 9/14/12 >110): sugerir versão curta para a UI, sem
   perder a instrução. Começar por `transcricaoWarning` (176/163/180) e
   `onboardingImportBody` (117 no es).
5. **Calques e falsos amigos** no pt/es (ex.: `realizar` × `realize`,
   `atual` × `actual`, `salvar` × `guardar`).
6. **Gênero/número** no pt/es (o app fala de "a obra", "o evento", "a cifra").

## Variantes (o que fechou em 2026-12-13)

O `check_arb` acusava **9** chaves cuja variante não sobrescrevia a forma da
base. Todas foram cobertas no `app_pt_PT.arb` / `app_es_ES.arb`:
`aderenciaLyrics` (utilizador), `backupExplicacao`, `linksLerDoArquivo`,
`linksNenhumNoArquivo`, `obraSugerirDoArquivo`, `stemsPresencaNota`
(ficheiro), `materialViolao` (Viola), `transcricaoDesktopOnly`,
`transcricaoSemWhisper` (ordenador). O gate agora diz **"5 arquivos ARB
consistentes"**.

## Processo

1. **Três revisores** (um por idioma) leem as 591 no arquivo, não na tela —
   o contexto de cada tela está no `l10n` do app.
2. Corrigem **direto no ARB** (a chave, não a tela); o `gen-l10n` regenera.
3. Rodam `python3 tools/check_arb.py` e `python3 tools/verificar_l10n.py`.
4. Assinam no rodapé (revisor + data) e o commit fecha o item do R1-D.
5. O **en** é a fonte: uma mudança de sentido no en exige a mesma no pt/es.

## Gates e onde está

- `tools/check_arb.py` — paridade, placeholders e variantes (verde).
- `tools/verificar_l10n.py` — toda string de UI nasce no ARB (escopado ao diff).
- [R1-D no ROADMAP](../../docs/ROADMAP.md) — o portão final da R1.
- [E-004 F7](../../docs/epics/E-004-previa-navegavel-das-telas.md) — a l10n
  da prévia; a estrutura está medida, falta o falante.
