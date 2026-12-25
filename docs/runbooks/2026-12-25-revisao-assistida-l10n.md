# Revisão assistida da l10n (pt-BR, en-US, es-419) — E-011 C2

- **Data:** 2026-12-25
- **Decisão do responsável:** **aceite assistido** (E-011 C2), em 2026-12-25. Este
  é o precedente já aberto para o lote de 2026-12-13: a revisão é **leitura
  assistida de agente**, aceita pelo responsável, e **não** se declara revisão
  nativa. En-US e es-419 seguem **sem falante nativo declarado**.
- **Escopo:** as **610 chaves novas** em `app_pt.arb`, `app_en.arb` e
  `app_es.arb` desde o commit da revisão anterior (`3249ec4`). O arquivo en é a
  fonte; pt é pt-BR; es é es-419. As variantes `app_pt_PT.arb` e `app_es_ES.arb`
  não foram alteradas (o radar do `check_arb` aponta 18 avisos de variante não
  sobrescrita, como antes — não reprova o gate).

## Medido

| item | valor |
|---|---|
| chaves por idioma no momento da revisão | **1.088** (5 arquivos ARB consistentes) |
| chaves na revisão anterior (2026-12-13, `3249ec4`) | **591** |
| chaves novas desde então (revisadas aqui) | **610** |
| chaves removidas desde então | **113** |
| descrições de contexto (`@chave` em en) entre as 610 novas | **121** |
| correções em `app_es.arb` | **43 chaves** |
| correções em `app_pt.arb` | **2 chaves** |
| correções em `app_en.arb` | **0** (fonte) |

## O que foi mexido

### `app_es.arb` — 43 chaves

- **Terminologia decidida em 2026-12-13: cifra (cifrado) e não "cifra".**
  Em espanhol "cifra" é número; o termo do app é **cifrado**. As chaves novas
  voltaram a usar "cifra" em **31 chaves**; todas passaram a "cifrado" com
  concordância de artigo, gênero e pronome:
  `agendaCifraMissing`, `agendaCifraPresent`, `agendaColCifra`,
  `ajustesBandaTitulo`, `ajustesBandaAceitaAtualizacaoAjuda`,
  `audioImportCifraEmRevisao`, `audioImportCifraEmRevisaoMarcada`,
  `audioImportCompassoEscolhido`, `audioImportConfirmarCifra`,
  `audioImportEtapaCifra`, `audioImportResumoNaoExtraida`,
  `bandaCifrasAguardando`, `bandaCifrasRecebidas`, `bandaCifrasTitulo`,
  `bandaDecidirAtualizacao`, `bandaDecidirAvisoHistorico`,
  `bandaDecidirFaltamObras`, `bandaDecidirObrasDoEvento`,
  `bandaDecidirOutroCaminho`, `bandaDecidirUsadaNoHistorico`,
  `bandaEnviarEvento`, `bandaEventoEnviado`, `bandaEventoEnviadoParcial`,
  `bandaGruposCorpo`, `cifraEmRevisao`, `cifraSalvar`, `editorJsonDica`,
  `scoreShowBassChart`, `stemsExcluirMensagem`, `stemsGerenciarExcluirMensagem`,
  `stemsGerenciarExplicacao`.
- **Concordância com o sujeito "cifrado" (m.):** `audioImportResumoNaoSalva`
  "no guardada…" → "no guardado…".
- **"app" é feminina em espanhol (como nos 6 usos anteriores da base):**
  `agendaImportRefused`, `backupObrasRecusadas`, `backupObrasRecusadasDepois`
  ("el app" → "la app"; a frase de `backupObrasRecusadas` também deixou claro
  que as obras é que não serão restauradas).
- **Registro:** as instruções novas usam **tú**; duas escaparam para o formal
  ("Haga… si quiere", "Indique") e passaram a "Haz… si quieres", "Indica" em
  `linksGravarConfirmar` e `obraNovaVersaoIdiomaObrigatorio`.
- **Grade rítmica:** o termo da base era "cuadrícula"; as chaves novas usavam
  "rejilla". Alinhado em `audioImportGrade` ("cuadrícula expresiva"),
  `audioImportGradeWeak` ("cuadrícula débil") e `audioImportCompassoDiscorda`.
- **Disparo de cue:** `sessaoCueDialogo` "Lanzar cue" → "Disparar cue", como o
  restante do ARB usa "disparado"/"dispara".
- **Viradas/fills:** `studyNotesHint` dizia "cortes…" (sentido de cortes) para
  o que en chama "fills" e pt chama "viradas"; pela regra de jargão do músico
  ficou "fills…".
- **Memória sob pressão:** `separacaoInfoCorpo` "si la memoria está bajo
  presión" → "si hay presión de memoria".

### `app_pt.arb` — 2 chaves

- `fohTelemetryNoMeasurement` e `fohTelemetryLufsAbstain`: "LUFS abstém" →
  **"LUFS abstém-se"** ("abster" é pronominal; es já dizia "se abstiene").

### `app_en.arb`

- Nenhuma alteração: é a fonte e as 610 novas não apresentaram erro de inglês.

## O que ficou aberto (não é revisão nativa)

- Não há falante nativo de **en-US** nem de **es-419** registrado; qualquer
  aceite é o **aceite assistido** do responsável, nos termos da E-011 C2.
- `audioImportCompassoOuvir` mantém "Escuchar … con el clic" (a ficha de
  2026-12-19 pergunta se o músico hispano diz "click"; sem falante, ficou o
  padrão "clic").
- A ficha `docs/runbooks/2026-12-19-ficha-revisao-nativa-compasso.md` continua
  sem revisor nativo; as 12 chaves dela foram cobertas aqui, com a única
  correção de `audioImportCompassoEscolhido` citada acima.
- `check_arb`/`verificar_l10n` não certificam naturalidade: o gate prova
  paridade, placeholders, variantes e ausência de texto fora do ARB, não a
  leitura por humano.

## Provas executadas

- `flutter gen-l10n` em `packages/core_l10n` (rc 0; o `l10n.yaml` do pacote provê
  as opções).
- `python3 tools/check_arb.py` → `ok: 5 arquivos ARB consistentes` (18 avisos de
  variante, radar não bloqueante, inalterados).
- `python3 tools/verificar_l10n.py --tudo` → nenhuma string de interface fora do
  ARB.
- `flutter analyze` em `apps/kentron_app` → `No issues found!`.
- `flutter test` em `apps/kentron_app` → **1328 passam, 7 pulados, 0 falham**
  (os 7 pulados são os retratos de golden que só rodam com `RETRATO=true`).
- Conferência por script: 0 ocorrências de `cifra`/`cifras` isoladas nas 610
  chaves novas de es, 0 `el/El app`, 0 imperativos formais dos listados.

## Assinatura

| Revisor | Data | Escopo | Aceite do responsável |
|---|---|---|---|
| agente de revisão (leitura assistida) | 2026-12-25 | pt-BR, en-US, es-419 — 610 chaves novas | **aceite assistido** escolhido pelo responsável em 2026-12-25 (`E-011 C2`); não é revisão nativa |
