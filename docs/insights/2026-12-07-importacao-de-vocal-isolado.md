# Importar vocal isolado — hipótese registrada, não decisão (2026-12-07)

**Status:** insight. **Não é ADR e não muda o produto.** Se um dia virar demanda,
este é o ponto de partida; a decisão continua sendo a da
[ADR-0031](../adr/0031-separador-de-vocal-bs-roformer.md) — **sem licença, não
entra** — e o padrão de transcrição segue no mix.

## Por que este documento existe

O caminho desacoplado para usar um separador **sem embarcá-lo** é o app aceitar
um **vocal já separado**. Isso serve a qualquer ferramenta (MIMO, SCNet, Demucs,
UVR, ou um BS local do próprio dono) sem o produto distribuir peso nenhum. Foi
discutido em 2026-12-07 e o dono pediu para registrar **apenas como hipótese**,
para não comprometer a decisão de produto.

## O contrato que já existe (e por que “só o WAV” não passa hoje)

O app já importa **pacote de stems** (`importar_stems`, E-005). O contrato atual:

- os **seis WAV canônicos** (`drums`, `bass`, `other`, `vocals`, `guitar`,
  `piano`);
- `manifest.json` com `schema_version`, `hash_entrada`, `hash_modelo` e
  `separador`;
- a ponte **recusa** stem de outra gravação ou de outro modelo, porque o acorde
  sobre a sílaba depende de os stems serem daquele áudio.

Ou seja: hoje o usuário não digita hash, mas precisa de um pacote gerado no
host. Para “só voz”, o desenho natural é **não pedir manifesto ao usuário** — o
app gera.

## Contrato proposto para “vocal isolado” (se virar demanda)

**O usuário escolhe dois arquivos:** o **mix/projeto** que já está no app e o
**vocal** (WAV). O app faz o resto:

1. Confere que o mix é o do projeto (`hash_entrada`).
2. Lê do vocal: taxa, canais, duração, pico; reamostra para 44,1 kHz.
3. Compara a duração com o mix. Se a diferença passar da tolerância, **falha
   alto** e oferece **ajuste de deslocamento em ms** — nunca estica em silêncio.
4. Grava `vocal.json` ao lado do áudio:
   `schema_version: 1`, `hash_entrada`, `hash_vocal`, `offset_ms`, `taxa`,
   `canais`, `duracao`, `origem` (`importado`), e **opcionalmente**
   `modelo`/`versao`/`licenca` (proveniência para suporte, não para funcionar).
5. Registra no cache como um vocal importado, separado dos seis stems.

**Formatos:** WAV PCM (16/24/32f), 44,1/48 kHz, mono/estéreo; FLAC opcional.
**Direitos:** um checkbox “tenho os direitos deste áudio”; tudo local, nada é
enviado.

## O que o usuário precisa entender (3 regras + 1 opcional)

1. **Mesma gravação** — o vocal desta música, não outra versão/take.
2. **Alinhado ao mix** — começa e termina junto; se o separador cortou ou
   deslocou, o app oferece o ajuste.
3. **É o vocal** — não o instrumental/karaokê.
4. *(Opcional)* de onde veio: ferramenta/modelo/versão/licença.

Texto curto de UI, sem nomear ferramenta sem licença:

> “Escolha o vocal isolado **desta mesma gravação**. Ele precisa começar e
> terminar junto com o mix. WAV. Nada é enviado.”
> `[Ajustar deslocamento (ms)]` `[De onde veio? (opcional)]`

## O que o vocal importado desbloqueia — e o que não

- **Desbloqueia:** reprodução “só voz” e letra/transcrição a partir do vocal.
- **Não muda:** cifra e tom continuam no **mix**; o vocal é uma camada extra.
- **Não alimenta** o mixer de 6 stems a menos que os seis sejam importados.
- **Não sincroniza** outra gravação/outra performance.
- **Não é** acapella de estúdio: é o vocal estimado pelo separador.

## Por que isso mantém o produto limpo

- O app não distribui peso, não hospeda, não baixa, não nomeia modelo sem
  licença.
- O áudio é do usuário; a ferramenta que gerou o vocal é escolha dele.
- O mesmo caminho serve ao MIMO (MIT), ao SCNet (MIT), ao Demucs e a um BS
  local — sem acoplar nenhum.
- Se a demanda não aparecer, nada muda no produto: este documento é só o mapa.

## O que falta decidir (se virar demanda)

- Abrir **ADR própria** com o contrato acima (mix + vocal, `vocal.json` gerado
  pelo app, offset e validação).
- Definir a tolerância de duração e o comportamento quando o vocal tem outra
  taxa/canais.
- Decidir se o vocal importado aparece na Biblioteca como versão ou como
  camada do projeto.
- Testar o fluxo nos dois sentidos (vocal alinhado × vocal deslocado) e provar
  que a transcrição usa o vocal e a cifra continua no mix.
