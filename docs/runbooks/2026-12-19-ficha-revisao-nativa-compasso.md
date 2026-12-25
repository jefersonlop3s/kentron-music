# Ficha de revisão nativa — chaves de l10n do compasso (2026-12-19)

**Cobertura em 2026-12-25:** as 12 chaves desta ficha entraram no aceite assistido da E-011 C2 ([runbook](2026-12-25-revisao-assistida-l10n.md)); só `audioImportCompassoEscolhido` precisou de correção em es (`cifra` → `cifrado`). **Nenhum falante nativo revisou**; a coluna de revisão abaixo continua vazia e a pergunta de "clic/click" segue sem revisor nativo.

**Para quem revisa:** falante nativo de cada idioma. Marque cada linha como **ok** ou escreva a **correção**. Nada aqui muda o motor; são textos de tela do seletor de compasso (importação) e da seção Compasso em Ajustes.

**Como aplicar:** corrija o valor no `app_<idioma>.arb` (pt/en/es em `packages/core_l10n/lib/l10n/`), rode `flutter gen-l10n` em `packages/core_l10n`, depois `python3 tools/check_arb.py` e `python3 tools/verificar_l10n.py --tudo`. Marcar a revisão no PENDING (linha das traduções) só depois de preenchida.

`{nome}` e `{n}` são marcadores: não traduzir nem remover. `ajustesCompassoQuantas` é plural ICU (`=0`, `=1`, `other`) — a língua pode precisar de mais formas.

## `audioImportCompassoPergunta`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | O motor não separa estes compassos. Qual é o da música? |  |
| en-US | The engine can't tell these time signatures apart. Which one is it? |  |
| es-419 | El motor no distingue estos compases. ¿Cuál es el de la canción? |  |

## `audioImportCompassoEscolhido`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Compasso {nome}: a cifra será gerada com ele. |  |
| en-US | Time signature {nome}: the chart will be generated with it. |  |
| es-419 | Compás {nome}: la cifra se generará con él. |  |

## `audioImportCompassoOuvir`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Ouvir {nome} com o click |  |
| en-US | Hear {nome} with the click |  |
| es-419 | Escuchar {nome} con el clic |  |

## `audioImportCompassoParar`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Parar a prévia |  |
| en-US | Stop the preview |  |
| es-419 | Detener la vista previa |  |

## `audioImportCompassoOuvirFalhou`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Não deu para gerar a prévia |  |
| en-US | Couldn't build the preview |  |
| es-419 | No se pudo generar la vista previa |  |

## `ajustesCompassoTitulo`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Compasso |  |
| en-US | Time signature |  |
| es-419 | Compás |  |

## `ajustesCompassoRegistrar`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Guardar minhas escolhas de compasso |  |
| en-US | Keep my time-signature choices |  |
| es-419 | Guardar mis elecciones de compás |  |

## `ajustesCompassoRegistrarAjuda`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Quando o motor não decide e você escolhe, o aparelho anota o que o motor leu e o que você escolheu, para calibrar a análise. Fica só neste aparelho, sem nome nem caminho do áudio, e você pode apagar. |  |
| en-US | When the engine can't decide and you choose, this device notes what the engine read and what you chose, to calibrate the analysis. It stays on this device, without the file name, and you can delete it. |  |
| es-419 | Cuando el motor no decide y tú eliges, el dispositivo anota lo que el motor leyó y lo que elegiste, para calibrar el análisis. Se queda solo en este dispositivo, sin el nombre del archivo, y puedes borrarlo. |  |

## `ajustesCompassoQuantas`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | {n, plural, =0{Nenhuma escolha guardada} =1{1 escolha guardada} other{{n} escolhas guardadas}} |  |
| en-US | {n, plural, =0{No choices kept} =1{1 choice kept} other{{n} choices kept}} |  |
| es-419 | {n, plural, =0{Ninguna elección guardada} =1{1 elección guardada} other{{n} elecciones guardadas}} |  |

## `ajustesCompassoApagar`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Apagar o que foi guardado |  |
| en-US | Delete what was kept |  |
| es-419 | Borrar lo guardado |  |

## `ajustesCompassoApagado`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Escolhas apagadas. |  |
| en-US | Choices deleted. |  |
| es-419 | Elecciones borradas. |  |

## `ajustesCompassoFalhou`

| idioma | texto atual | revisão (ok / correção) |
|---|---|---|
| pt-BR | Não deu para gravar a opção |  |
| en-US | Couldn't save the option |  |
| es-419 | No se pudo guardar la opción |  |

## Pré-leitura de quem preparou a ficha (2026-12-19) — NÃO é revisão nativa

Nada acima foi revisado por falante nativo; a coluna "revisão" segue vazia e a linha do PENDING segue aberta. Isto é só o que a leitura do texto contra o comportamento do app já mostrou, para o revisor começar pelo que importa:

1. **Corrigido (fidelidade, não idioma):** `ajustesCompassoRegistrarAjuda` em en/es dizia só "sem o nome do arquivo"; o pt (e o comportamento do registro, que não grava nome nem caminho) diz "nome nem caminho". en/es agora dizem "file name or path" / "nombre ni la ruta del archivo". O revisor confere só se a frase soa natural.
2. **Perguntas ao revisor en-US:** `audioImportCompassoOuvir` usa "Hear … with the click": "Listen to … with the click" soaria melhor? E "chart" para a cifra é o termo que o músico usa?
3. **Perguntas ao revisor es-419:** `clic` (RAE) está certo ou o músico diz "click"? O pt mantém "click". Se a escolha for "click", vale alinhar es.
4. **Plural:** `ajustesCompassoQuantas` usa só `=0`, `=1` e `other`; para pt/en/es isso basta. O revisor só precisa dizer se alguma variante pede outra forma.

