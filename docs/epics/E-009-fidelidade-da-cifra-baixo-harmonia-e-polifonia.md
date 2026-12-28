# E-009 · Fidelidade da cifra e da análise: baixo, harmonia, polifonia e notação

**Aberto em 2026-12-19** pela triagem do PENDING aprovada pelo dono. Responsável: dono (direção musical e decisões de escopo) + sessão de engenharia. Repositórios: `app-music` (`crates/mir_engine`, `crates/kentron_ffi`, `apps/kentron_app`).

## Resultado e escopo

**Problema:** o motor existe e chega à tela, mas a cifra ainda erra ou abstém onde o músico percebe: o baixo não tem leitura em **39,7%** dos trechos, a régua de energia é contaminada pelo bumbo, inversões (`E/G#`, `D/F#`, `B/D#`) não existem, a terça pode virar maior (`Am` → A), a tensão (`2`, `4`, `7M`) é lida como `sus4`/`maj7`/`5`, a cifra não carrega a duração e a articulação guardada não aparece na renderização. A polifonia/partitura tem resíduos de gabarito em performance real.

**Resultado observável:** cada melhoria medida em bancada/gabarito, sem regressão nas cifras de referência nem nos testes dourados; onde o motor não decide, continua abstendo em vez de inventar.

**Inclusões:** linha do baixo e módulo do baixista; régua de energia/discriminador de tonalidade; terça/inversões/tensões; duração e articulação na cifra; extensão por evidência/cores (F4 da ADR-0042); os 25,3% restantes de restrição por acorde; polifonia/partitura (gabarito em performance real/mix, calibração por nota, tablatura de solo, F0 em mixagem real).
**Exclusões:** reabrir a frente por compasso/grade congelada em 2026-12-19 ([ADR-0059](../adr/0059-sondagem-e-validacao-de-mudancas-de-compasso.md)); identidade de instrumento (E-002 congelado); calibrar limiar no escuro sem gabarito; novo modelo sem ADR/licença.

## Origem e decisões

Triagem de 2026-12-19: itens 5, 7, 12, 22, 67, 84, 139, 140, 141, 142, 144, 156, 157, 158, 159, 160 e 181 da lista do [PENDING](../PENDING.md). Decisão aceita em 2026-12-27: [ADR-0073](../adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md) (cifra revista pelas notas). Decisões existentes: [ADR-0014](../adr/0014-analise-harmonica-pos-extracao.md) (análise harmônica), [ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md) (nomenclatura), [ADR-0041](../adr/0041-transcricao-polifonica-basic-pitch-onnx.md) (pitch polifônico), [ADR-0042](../adr/0042-tempo-expressivo-e-repertorio-popular.md) (tempo expressivo/repertório popular). Aceita em 2026-12-28: [ADR-0075](../adr/0075-batidas-e-primeiro-tempo-por-rastreador-treinado.md) (batidas e primeiro tempo por rastreador treinado). O item 7 (`Bm7` → `G/B`) e a polifonia/tablatura dependem de separação/gabarito (E-002 congelado/material); as demais fases são locais e não dependem de rede.

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **H1 · Baixo** | aumentar a leitura do baixo nos trechos hoje abstidos (39,7%); régua de energia separando tonal de bumbo; módulo do baixista (linha, não acorde) | E-005/ponte (entregue); ADR-0014; amostra do repertório | aberto — `linha_baixo`/`LinhaDoBaixoPage` já existem; medido em 2026-12-21 que a tonalidade sozinha não separa no mix (31,6% da abstenção com tonalidade < 0,30 em 535 trechos) |
| **H2 · Harmonia e notação** | limiar da terça reconferido; `Am` × A maior; inversões; notação de tensão; duração na cifra; articulação na cifra renderizada; extensão por evidência/cores (F4 residual); restrição por acorde dos 25,3% | H1 para inversão/baixo; ADR-0030/0042 | em parte (2026-12-21): articulação na cifra renderizada, limiar da terça reconferido (42 músicas; 0,40), `Am` × A pela melodia e inversão na cifra entregues; restam tensão, duração, cores (F4 parcial já existe na camada avançada) e restrição por acorde |
| **H3 · Polifonia, partitura e tablatura** | gabarito de notas em performance real/mix; calibração por nota; F0 em mixagem real; tablatura de solo | ADR-0041, material/gabarito do dono; separação/timbre (E-002) para tablatura | aberto |

## Aceites

- **(a)** Cada fase entrega número em bancada/gabarito antes/depois, sem regressão nas cifras de referência (`Tudo é Teu`, `Hillsong ao vivo`, estúdio) nem nas fixtures douradas.
- **(b)** Onde o sinal não separa, o motor continua abstendo e o limite fica registrado; nenhum limiar é ajustado sem conjunto de validação.
- **(c)** A cifra mostra duração/articulação sem inventar acorde; o baixo tem cobertura medida e o módulo do baixista respeita o compasso da grade vigente.
- **(d)** Testes Rust/Flutter verdes, `flutter analyze` limpo e gates documentais verdes.

## Entregas

- **2026-12-27 · partitura da banda pelos stems ([ADR-0074](../adr/0074-partitura-da-banda-pelos-stems.md), proposta):** voz, guitarra, solo, arranjo, harmonia, baixo e bateria em MusicXML, com introdução, instrumental e final marcados e o solo disputado entre os stems; no app, o botão "Gerar partitura da banda". Falta o dono conferir as notas nas músicas dele.
- **2026-12-27 · H2 — cifra revista pelas notas ([ADR-0073](../adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md)):** um acorde por compasso, pelas notas (stems ou mixagem) e pelo baixo, com a cor do detector; acerto médio de 58 para 71 sem separar e 79 com stems, nas quatro músicas em que os pesos foram ajustados. Falta conferir fora delas e pela tela do app.
- **2026-12-21 · H2 (em parte) — limiar da terça reconferido:** `scripts/medir-mir-terca.py` em 42 músicas (MP3 raiz + GabaritoBennett + EstudoMetro; 5.646 trechos): o croma promove terça em 2% (102), a melodia em 213 e `ausente` é 27%; dos 102 promovidos pelo croma, 82 sem confirmação da melodia, 14 fora do tom e 44 colados ao limiar (razão < 0,45). Suspeita quantificada, sem verdade rotulada — o limiar segue **0,40** e `terca_razao` continua exposto; a amostra não é recursiva nem cobre o `Repertorio` de 263.
- **2026-12-21 · H2 (em parte) — articulação na cifra renderizada:** `ChordMark.articulacao` (`"push"`, `"acento"`, `"let_ring"`) na ponte (`detail`, leitura/transposição/MusicXML); `chordLine`/`montarLinhaDeAcordes` escrevem `^C`/`>C`/`C<>` e `CifraRenderizada`/Modo Palco propagam (editor, Estudo, importação e leitor); transposição preserva. Testes Rust (`read_song_expoe_a_articulacao_e_a_transposicao_preserva`) e Dart (`chordLine`, widget); auditoria `docs/audit/2026-12-21-articulacao-na-cifra.pdf` (0 achados). O restante de H2 (limiar da terça, `Am` × A, tensão, duração na cifra, cores e restrição por acorde) segue aberto.

- **2026-12-21 · H2 — `Am` × A maior pela melodia:** `chords::com_a_melodia` agora resolve a terça já decidida pelo croma quando a melodia canta o lado oposto com a fração mínima medida (`Maior ↔ Menor`, `Sete ↔ MenorSete`, `Nona ↔ MenorNona`); sem terça na melodia, o modo do croma fica. Testes sintéticos (A maior + melodia C natural → `Am`, origem `melodia`; A menor + C# → `A`; prova negativa sem terça).
- **2026-12-21 · H2 — inversão na cifra:** `aplicar_inversoes` leva `com_baixo`/`com_baixo_com` a `ChordSegment::acorde`/`acorde_avancado` quando o baixo é firme, com a grafia do tom; a cifra, o `para_chordpro`, a ponte e a transposição mostram `C/E`, `D/F#`, `A/C#`. Testes `a_inversao_firme_entra_no_nome_do_acorde_da_cifra` e `nome_do_acorde_no_tom`/`transpor_nome` com barra. Medido em 3 faixas locais: `Agnus Dei` 205 trechos (17 com barra no acorde), `Ousado Amor` 227 (34), `Another Bites the Dust` 103 (1); nos 12 clipes de `~/Music/kentron-inversoes`, 25/48 trechos com barra.
- **2026-12-21 · H1 — medição da abstenção:** `tools/bench/medir_abstencao_baixo.py` em 3 faixas (535 trechos): 364 firmes (68,0%), 171 abstidos (32,0%); 169 (31,6%) com energia >= 0,18 e tonalidade < 0,30, 2 com tonalidade >= 0,30, 0 sem grave. A tonalidade do mix fica ~0,22–0,28 mesmo com baixo real: o corte de 0,30 não prova bumbo e a régua de tonalidade sozinha não separa. `linha_baixo`/`LinhaDoBaixoPage` já existem; faltam ataques/grade própria na banda do baixo e o compasso. H1 segue aberto.

## Encerramento

Fecha quando H1–H3 estiverem entregues ou explicitamente adiados pelo dono; registros em [CONCLUSION](../CONCLUSION.md) e CHANGELOG.
