# Revisão nativa da l10n (pt-BR, en-US, es-419) — guia para o revisor

**Status:** preparado em 2026-12-13. **A revisão linguística foi feita e
aceita pelo dono em 2026-12-13** (ver *Resultado da revisão* e *Assinatura*, no
fim): o item do R1-D está **fechado**. Sem leitura de falante nativo de en-US e
es-419 registrada. **Os 12 julgamentos não aplicados foram todos decididos pelo dono em
2026-12-13** (11 mudaram o texto, 1 — `afinacaoDadgad` — ficou como estava).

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

## Resultado da revisão (2026-12-13)

**Quem e como.** Um agente de revisão leu as **591** mensagens lado a lado
(en · pt · es) **no arquivo**, com a descrição de contexto (`@chave`) do en, e
corrigiu **direto no ARB**. **Isto não é leitura de falante nativo**: é a
leitura assistida que este guia prevê para o agente. O aceite do pt-BR é do dono
e foi dado (assinatura no fim); en-US e es-419 não têm falante declarado, então
nelas o fechamento do item é **aceite do dono sobre a leitura do agente**, não
leitura nativa.

**Medido.** **104 valores** alterados em **88 chaves** (en 6 · pt 27 · es 71);
**nenhuma chave criada ou removida** (591 por idioma, antes e depois) e
placeholders intactos. Quatro asserções de teste que citavam o texto antigo
foram atualizadas junto (`audio_import_page_test.dart`). Commit: `3249ec4`.

### Correções aplicadas (objetivas)

| Classe | O que mudou | Exemplos |
|---|---|---|
| Sentido que divergia do en | pt/es diziam "agenda anterior" onde o en diz "evento anterior" | `agendaRepeatPrevious`, `agendaRepeatFailed` |
| Registro do es-419 | **tuteo (tú)** no arquivo todo: o es misturava usted (onboarding e alguns avisos, 10 chaves) e tú (telas reais, maioria) | `onboardingPitch` "Configure su" → "Configura tu"; `stemsImportarDica` "Elija" → "Elige" |
| Termo decidido (tabela acima) | es "cifra" (em espanhol é número) → **cifrado** quando é a cifra (24 chaves); rótulos de campo "Tonalidade/tonalidad" → **Tom/tono** | `bibliotecaAdicionar`, `obraCampoTomPreferido`, `ordemTom` |
| Calque e falso amigo | pt "ingresso" (= ingresso de show) → "entrada"; es "No fue posible" → "No se pudo" (já era a forma majoritária); es "igualmente" → "de todos modos"; es "relocalizar" → "reubicar"; es "Objetivo binario" → "Destino binario"; es "favorito" → "predeterminado"; pt "derrubadas" → "descartadas" | `bandQrTitle`, `stemsOuvirMesmoAssim`, `settingsBinaryTarget`, `modeloWhisperDica`, `aderenciaDropped` |
| Gênero e número | pt "esta stem" / "Stems prontas" → "este stem" / "Stems prontos" (o resto do arquivo usa o masculino); pt "letra de terceiro" → "terceiros"; es "{titulo} importada" → "importado" (acompanha cifrado) | `stemsAvisoTeclado`, `audioImportStemsReady`, `bibliotecaImportarFeito` |
| Colisão de rótulos | pt e es traduziam `cueVamp` (en "Vamp") e `stageOpenSpontaneous` (en "Open spontaneous") pelo mesmo "Espontâneo"; `cueVamp` volta ao jargão **Vamp** | `cueVamp` |
| Consistência interna | "Ajustes" (e não "Configurações/configuración") para Settings; "ATF/GPIF" → **"ATEX/GPIF"** nos três idiomas (o formato se chama ATEX no código e nos docs); "micro-acorde" → "microacorde" (AO 1990); es "cache" → "caché" | `bandBroadcastSettings`, `onboardingMethodFilesDetail`, `audioImportMicro` |
| en-US | "Analysing/analyse/analyses" → "Analyzing/analyze/analyzes"; `cifraComGrade` "score" → "chord chart" (termo decidido) | `audioImportRunning`, `cifraComGrade` |
| Gramática de rótulo | "Breakdown teclado" → "de teclado"; "logo igreja" → "da igreja"; "Mute todos FX" → "Silenciar todos os FX"; "Quando o líder modular" → "mudar o tom" (modular é outra coisa) | `shortcutStageBreakdown`, `fohMuteFx`, `bandInstantKeyBody` |

### Julgamentos que NÃO apliquei (para o dono ou o falante decidir) — todos decididos em 2026-12-13

| Chave | Observação |
|---|---|
| `materialMix` (3 idiomas) | "Mix de banda — o descritor é de material" é críptico para o usuário; o sentido é "só funciona com instrumento isolado". Muda o en (fonte), por isso não toquei. **Decidido pelo dono em 2026-12-13:** pt "Não identificado — é um mix de banda", en "Not identified — this is a band mix", es "No identificado — es una mezcla de banda" (diz o resultado, não a regra; sai o termo interno "descritor"). |
| `audioImportForaDoTom` | pt "fora do tom" pode soar "desafinado"; es "fuera del tono" soa "fora de propósito". Proposta: "fora da tonalidade" / "fuera de la tonalidad". **Decidido pelo dono em 2026-12-13:** os três vão para "tonalidade": pt "fora da tonalidade", es "fuera de la tonalidad" (en já era "outside the key"). Isto foge da tabela `tom/tono`, que vale para rótulos de campo; o pt do teste de tela foi atualizado. |
| `studyStemsGap` (3 idiomas) | "(GAP aberto)" é termo interno de processo exposto na tela. **Decidido pelo dono em 2026-12-13:** o parêntese vira "(limitação conhecida)" (en "(known limitation)", es "(limitación conocida)"); sai o termo interno GAP. |
| `ajustesModelosValor` | A tela Sobre diz que os modelos de IA são "Proprietários" (en "Proprietary"). `models/MANIFEST.toml` mede **9 entradas**: **7 com pesos MIT** (separadores `htdemucs_*` e os `whisper_*`) e **2 proprietárias** (`identidade_piano` e `identidade_material`, modelos próprios). O rótulo, como está, descreve só os dois próprios. É decisão de conteúdo (e do dono), não de tradução. **Decidido pelo dono em 2026-12-13** (o app embarca só os 2 modelos próprios; os 7 de terceiros são baixados da origem oficial no primeiro uso): o valor passa a **"Próprios e de terceiros"** (en "Own and third-party", es "Propios y de terceros"), sem gravar a licença no texto da tela. |
| `libraryColAlbum` | en "Album/Recording"; pt e es "CD/Gravação". **Decidido pelo dono em 2026-12-13:** alinhar à fonte: pt "Álbum/Gravação", es "Álbum/Grabación". |
| `agendaParticipantRoles`, `agendaScaleAjuda` | pt "papéis/papel" talvez deva ser "funções/função" (igreja); es "Roles". **Decidido pelo dono em 2026-12-13:** pt "Funções (teclado, voz…)" e "cada função"; es mantém "Roles" no rótulo e a ajuda passa a "cada rol" (fim da mistura papel/roles). |
| `notationCommon`, `settingsNotationCommon` | "Common" não foi traduzido em pt/es; Latino e Alemão foram. **Decidido pelo dono em 2026-12-13:** pt "Anglo-americano" e es "Anglosajón" nas duas chaves (o en continua "Common"). |
| `pecaHihat`, `pecaFloorTom`, `pecaCrash` | pt "Chimbal" (os docs dizem "chimbau"); es "Timbal de piso" (o músico diz "tom de piso"); "Prato"/"Platillo" são genéricos (en "Crash"). **Decidido pelo dono em 2026-12-13:** pt Crash "Prato de ataque"; es Crash "Platillo crash" e Floor tom "Tom de piso"; ficam pt "Chimbal" e "Surdo" e es "Charles". |
| `dicionarioBarre` | es "cejilla" também significa capo; a regra do dono é manter "barre" na dúvida. **Decidido pelo dono em 2026-12-13:** es "barré en el traste {casa}" (pt "pestana" e en "barre" não mudam). |
| `afinacaoDadgad` | "DADGAD / open": "open" ficou em inglês nos três. **Decidido pelo dono em 2026-12-13:** manter "DADGAD / open" nos três (nome de afinação fica em inglês, como "Drop D"). |
| `audioImportAttached` | pt "Anexada à versão" (feminino): o que se anexa, o áudio ou a gravação? **Decidido pelo dono em 2026-12-13:** pt "Gravação anexada à versão" e es "Grabación anexada a la versión" (en não muda); o teste de tela acompanhou. |
| `estudoRelocalizando`, `obraRelocalizar` | pt "Relocalizar" é calque de "relocate" (es já foi para "reubicar"). **Decidido pelo dono em 2026-12-13:** o verbo vira o do backup. pt "Religar gravação…", "Religando a gravação…", "Não foi possível religar a gravação" e o aviso do backup "religue o áudio"; es "Reenlazar grabación…", "Reenlazando la grabación…", "No se pudo reenlazar la grabación" e "reenlaza el audio". Dois testes de tela acompanharam. |

### Não alterado de propósito

- **Strings longas** (`transcricaoWarning` 176/163/180 e `onboardingImportBody`):
  é o texto do aviso do termo §7.6; encurtar muda o aviso e exige o dono.
- **Fixtures** de `preview/mock_data.dart` com texto do ARB antigo (ex.: "Criar ou
  ingressar em banda"): fixture não se traduz (F7.1), mas agora diverge do ARB.
- **Variantes** `app_pt_PT.arb` e `app_es_ES.arb`: nenhuma chave sobrescrita foi
  tocada; o gate segue em "5 arquivos ARB consistentes".

### Validação (executada em 2026-12-13)

- `python3 tools/check_arb.py` → `ok: 5 arquivos ARB consistentes`.
- `python3 tools/verificar_l10n.py --tudo` → nenhuma string de interface fora do ARB; `--autoteste` ✅.
- `flutter gen-l10n` (packages/core_l10n) → rc 0.
- `flutter analyze` (apps/kentron_app) → `No issues found!`.
- `flutter test` (apps/kentron_app, com o `libkentron_ffi` compilado): 329 passam, 5 pulados (os cinco retratos de `test/goldens/`, que só rodam com `RETRATO=true` e não foram regerados) e 0 falham. Na primeira rodada, sem o cdylib compilado, houve 1 falha de ambiente em `cifra_com_letra_test` ("cdylib ausente"); com `cargo build -p kentron_ffi` ela some.
- **Limite:** a revisão linguística é leitura, não prova — nenhum teste certifica
  naturalidade. O que foi provado é que o texto novo chega à tela (os testes de
  widget leem o texto renderizado) e que a paridade se mantém.

### Assinatura

| Revisor | Data | Escopo | Aceite do dono |
|---|---|---|---|
| agente de revisão (leitura assistida) | 2026-12-13 | pt, en, es — 591 mensagens | **aceito** (dono, 2026-12-13: "Confirmo a revisão") |

O aceite fechou o item do R1-D e a F7.3 da E-004. Os 12 julgamentos da tabela
acima **não eram decididos por ele**; o dono os decidiu depois, no mesmo dia, um a
um (a coluna de observação de cada linha registra o que foi escolhido).
