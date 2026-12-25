# ADR-0044: Estudo guiado — o acorde que soa na cifra, diagramas, rolagem e contagem

**Status**: **Aceito pelo dono em 2026-12-18** ("Manda ver" à proposta da primeira fatia do Estudo guiado: acorde atual destacado, diagramas inline, seletor de afinação/capotraste, auto-rolagem da cifra por baixo do player e contagem para retomar o loop). Implementado na primeira fatia.
**Emenda 1 (decisão do dono, 2026-12-25):** duas respostas do [E-016](../epics/E-016-experiencia-de-uso.md). **(a) Player embaixo, no celular (§1):** *"Sim, só não podemos perder as opções de ouvir as stems"*. O player desce para o alcance do polegar. Condição do dono: havendo stems, o que está tocando fica sempre escrito acima da cifra, e um toque abre as sete opções (mix completa, bateria, baixo, voz, violão e guitarra, teclado, outros). A palhetada ([ADR-0046](0046-estudo-guiado-palhetada-e-afinacoes.md) §2) e os três seletores ([ADR-0047](0047-estudo-guiado-controles-compactos.md) §1) vão para os ajustes do Estudo, com as mesmas opções (E-016, F4.1). **(b) A cifra em uso manda no Estudo inteiro (§2 e §3):** *"salvar uma cifra também deve-se ser a exibida no modo estudo e nos acordes que são percorridos"*. Texto, faixa agora × depois e diagramas usam os acordes da cifra em uso; o relatório do motor dá o tempo de cada troca. Acorde que a análise achou e a cifra não escreve nunca aparece como se fosse da cifra. Sem cifra salva, vale o relatório, como antes (E-016, correção na Fase 0).

**Nota (2026-12-25, E-016 F0.1):** a cifra do Estudo quebra a linha e não rola mais de lado. Onde o §1 e o §4 falam em cifra horizontal, e o §2 em `chord_line.dart` e `Text.rich`, vale o componente `linha_da_cifra.dart`: cada acorde é um texto próprio, posto sobre a sílaba. As decisões do §2 (alinhar por sequência, abster-se e destacar só o acorde que soa) não mudam.

**Nota (2026-12-25, E-016, emenda 1b no app):** o casamento entre análise e cifra do §2 passa a aceitar o nome completo que o músico escreve (C7M, G/B e Am7 casam com C, G e Am) e a cifra em outro tom. Acorde trocado na cifra entra no tempo do que a análise achou. Passagem curta que a cifra não escreve mantém o acorde escrito antes dela; por isso o trecho sem par do §2 só se abstém quando dura mais que dois acordes comuns. Nesse caso, um solo ou uma repetição que a cifra não tem, a faixa mostra o acorde da gravação entre parênteses, com a explicação ao tocar. Os diagramas do §3 são os acordes distintos da cifra em uso, e só sem cifra vêm do relatório.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F3/F5), [ADR-0026](0026-afinador-por-corda.md) (dicionário de acordes e afinações), [ADR-0040](0040-versionamento-de-cifras-por-revisao.md) (a cifra vem da obra) e [ADR-0043](0043-historico-de-revisoes-do-evento.md) (histórico do evento, sem relação direta com a tela).

## Contexto

O `StudyPage` já tinha o que o músico pediu em 2026-12-02: a gravação como **único player** (velocidade que preserva o tom, loop A‑B, metrônomo), a faixa **agora × depois** lida de `TrechoAcorde` do motor (`acordes_no_tempo.dart`) e a cifra desenhada pela `CifraRenderizada`. O que faltava era o **estudo guiado** em cima disso:

- o player era só mais um bloco dentro de uma `ListView`: ao rolar a cifra, o transporte sumia para cima;
- a cifra e os acordes no tempo eram **duas leituras separadas**: a faixa dizia o acorde, mas a cifra não acendia nem acompanhava o tempo;
- o dicionário de acordes (`ChordDictionaryPage`/`dicionarioDeAcordes`) e o catálogo de afinações (`kAfinacoes`) existiam fora do Estudo, sem diagrama inline e sem capotraste;
- o play depois de uma busca ou de um loop não dava tempo de o músico se preparar.

O dono mostrou referências de estudo (não de layout — "o nosso player fica em cima") e aprovou a primeira fatia. A regra de domínio do projeto continua: **o motor decide, a tela não inventa**. Sem alinhamento entre o relatório de tempo e os acordes escritos na cifra, a tela não acende nem rola.

## Decisão

### 1. O player fica fixo; o miolo do estudo rola embaixo

`StudyPage` passa a ser uma `Column`: no topo, **fixo**, o `_Transporte` (pulso/compasso, barra, play/pausa, andamento, clique, loop A‑B, contagem) e, quando há acordes, a faixa **agora × depois**. Abaixo, um `SingleChildScrollView` com o seletor de estudo, os diagramas, a cifra e o aviso de limite de stems. A rolagem automática atua **só** nessa área vertical; a cifra horizontal continua dona do próprio `SingleChildScrollView`.

### 2. Acorde ativo: alinhamento por sequência, com abstenção

- `estudo_guiado.dart` achata as marcas de acorde da cifra na ordem de leitura (`seção → linha → acorde`) e alinha os `TrechoAcorde` do motor a essas marcas em **marcha monotônica** (cada trecho procura a próxima marca igual; o que não casa fica `null`). Repetição, intro fora da cifra e extensão divergente não viram palpite.
- `CifraRenderizada` ganhou parâmetros opcionais `indiceAtivo` e `chavesDeLinha`. Sem índice ativo, o texto renderizado é o mesmo de antes (o teste de `find.text` continua valendo); com índice, a linha do acorde ativo usa `Text.rich` e pinta **só a faixa daquele acorde** com `primaryContainer`/`onPrimaryContainer` em negrito.
- `chord_line.dart` ganhou `montarLinhaDeAcordes`, que devolve o texto e a faixa `[inicio, fim)` de cada marca **depois do empurrão** (a regra que evita `Asus2Em`); `chordLine` continua sendo o atalho para o texto.
- O diagrama do acorde ativo recebe destaque visual (`Key('estudo-diagrama-ativo')`).

### 3. Diagramas inline, afinação e capotraste

- `EstudoGuiado` (novo `estudo_guiado.dart`) usa `dicionarioDeAcordes` pela injeção `desenhar` do `StudyPage` (default `desenharDicionario`; os testes injetam um dublê). O motor continua sendo quem decide posição e **abstenção**: sem posição, o cartão mostra `dicionarioAbstain(motivo)`.
- Os acordes dos diagramas são os **distintos do relatório** (`acordesDistintos`), na ordem de primeira aparição. Sem acordes no relatório, o bloco não aparece (não há o que afirmar).
- O **seletor de afinação** usa `kAfinacoes` (E standard, E♭, Drop D, DADGAD): trocar recarrega pelo motor com as cordas soltas em Hz da afinação escolhida, como o dicionário da F5.2.
- O **seletor de capotraste** (sem capotraste ou casa 1–7) **só afeta os diagramas**: a forma enviada ao motor é `transporAcorde(acorde, -capo)` (o baixo `C/E` vira `Bb/D` com capo em 2) e o cartão mostra `forma Bb`. A gravação e o player **não mudam de tom**; a tela diz isso (`studyCapoShapeNote`). O resultado do motor é descartado se o pedido ficou velho (troca rápida de seletor não pinta a forma anterior).
- O nome exibido nos cartões respeita o sistema de notação do Ajustes (`nomeDoAcorde`), como o resto da cifra.

### 4. Rolagem até a linha do acorde ativo

- O `StudyPage` guarda uma `GlobalKey` por linha da cifra. Quando a posição do player muda e o acorde ativo cai em outra linha, ele agenda (pós‑frame) uma rolagem vertical suave até essa linha, com margem de 72 px, limitada a `min/maxScrollExtent`.
- O miolo usa `SingleChildScrollView` + `Column` (e não `ListView` preguiçoso) de propósito: as linhas distantes já têm contexto para a rolagem alcançar qualquer uma delas.
- Linha não alinhada não rola; a cifra horizontal não é mexida pela rolagem automática.

### 5. Contagem de um compasso antes de retomar

- `batidasDaContagem(time)` usa o numerador de `cifra.time` (`4/4` → 4, `3/4` → 3, `6/8` → 6); sem compasso legível usa **4 pulsos** só para a chamada (a tela continua sem afirmar compasso — o `time` mostrado continua sendo só o conhecido).
- O intervalo é `60 / bpmEfetivo` (o BPM pedido, que já manda na velocidade), com o mesmo `Timer` para todos os tiques; a contagem mostra o número (`estudo-contagem`) no cabeçalho fixo.
- Dispara quando o músico tenta tocar **depois de buscar** na barra ou **com um loop A‑B válido** (marcar o loop ou retomar com ele); o play a partir do zero, sem marcação, continua imediato.
- O clique audível só toca se o metrônomo estiver ligado (e usa o mesmo `CliquePlayer` já preparado); sem clique, a contagem é só visual. Tocar play de novo durante a contagem cancela. O `PlayerEngine` não mudou: a contagem é da tela, antes de chamar `tocar()`.

## Consequências

**Ganhos**

- O músico lê a cifra **no tempo da gravação**: o acorde ativo acende e a linha acompanha, com o player sempre visível.
- O diagrama do acorde que soa está à mão, na afinação escolhida e na forma do capotraste; a posição continua vindo do motor (abstenção preservada).
- Há tempo de preparação antes de retomar uma marcação ou um loop, sem mudar o motor de áudio nem o formato da cifra.
- A tela continua iterável: sem alinhamento, sem acordes no relatório ou sem BPM, ela apenas não faz o que depende do dado ausente (não inventa).

**Custos e limites declarados**

- O alinhamento compara o **nome** do acorde (texto aparado) em marcha monotônica; cifra com grafia/transposição diferente do relatório do motor (ex.: cifra em forma de capotraste contra análise concert) não casa e fica sem destaque/rolagem — o capotraste do estudo é de **diagrama**, não transposição da cifra nem do áudio.
- O capotraste não muda a gravação (o `PlayerEngine` não tem pitch‑shift; o time‑stretch preserva o tom); a forma relativa ao capotraste é só o desenho do braço.
- A rolagem automática segue o acorde alinhado, não uma grade de compassos; se a linha já é a ativa, não há rolagem.
- A contagem tem um compasso e 4 pulsos quando o compasso não é conhecido; o loop automático do `just_audio` não avisa a tela a cada volta, então a contagem vale no play/retomada com loop, não em cada repetição automática dentro do mesmo play.
- O bloco de diagramas mostra os acordes distintos do relatório (rolagem horizontal); não isola "acordes da seção" nem guarda a afinidade de afinação/capotraste entre sessões.
- Sem alinhamento de acordes no relatório, os diagramas não aparecem (mesmo que a cifra tenha acordes escritos) — a tela não afirma acorde que o motor não decidiu.

## Validação exigida (e feita)

- **Unitários:** `estudo_guiado_test.dart` (achatamento/linhas, alinhamento monotônico com abstenção, distintos, transposição de capotraste inclusive baixo, `batidasDaContagem`); `acordes_no_tempo_test.dart` (índice do trecho ativo).
- **Widget:** `study_page_test.dart` novos — diagramas carregados e recarregados por afinação/capotraste (com `desenhar` dublê e verificação de Hz/chord da forma), acorde ativo destacado na cifra e rolagem até a linha, contagem de um compasso com clique antes de retomar o loop; `cifra_renderizada_test.dart` (faixa ativa em `Text.rich` e chave de linha).
- **Provas negativas (mutação):** desligar a transposição do capotraste reprova o teste de diagramas; remover a chamada de rolagem reprova o de auto‑rolagem; desligar a condição de contagem reprova o de count‑in. Restaurados, os três passam.
- **Plataforma:** `integration_test/estudo_guiado_plataforma_test.dart` roda com a **ponte Rust real** (`dicionarioDeAcordes`) em **Android 16 (API 36, emulador `kentron`)** e **iOS 27.2 (simulador iPhone 18 Pro)**, com capturas `estudo-guiado-01-diagramas`, `estudo-guiado-02-acorde-ativo` e `estudo-guiado-03-capotraste`; os dois aparelhos virtuais foram encerrados (`scripts/encerrar-dispositivos.sh`).
- **Suíte/gates:** `flutter analyze` limpo; suíte Flutter **900 verdes (5 pulados)**; `scripts/ci-local.sh` completo verde (inclui Rust, licenças Dart, ARBs/l10n, docs e APK debug arm64).

## Referências

- [E-005 · Integração do motor no app](../epics/E-005-integracao-do-motor-no-app.md)
- [ADR-0026](0026-afinador-por-corda.md) · [ADR-0040](0040-versionamento-de-cifras-por-revisao.md) · [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md) (teclado e ocultar os desenhos)
- [Insight da execução](../insights/2026-12-18-estudo-guiado-primeira-fatia.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — as respostas 7 e 8 do dono viraram a emenda 1 (a cifra salva manda no Estudo; player embaixo). Vínculo de 2026-12-25.
