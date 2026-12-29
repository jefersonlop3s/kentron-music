# ADR-0023 · Inventário de telas e navegação do app

- **Status:** **aceito pelo dono em 2026-12-01**, junto com os épicos [E-004](../epics/E-004-previa-navegavel-das-telas.md), [E-005](../epics/E-005-integracao-do-motor-no-app.md) e [E-006](../epics/E-006-palco-conectado.md). A **prévia em mock** das mesmas telas é executada sob a [ADR-0024](0024-previa-de-telas-em-mock.md).
- **Emenda 1 (decisão do dono, 2026-12-25):** duas respostas do [E-016](../epics/E-016-experiencia-de-uso.md). **(a) Navegação (§2):** *"De opção de exibição em ajustes. O usuário decide"*. No celular, a pessoa escolhe em Ajustes entre menu e barra inferior. Até ela escolher, vale o menu, que a revisão de 2026-12-11 ([E-004](../epics/E-004-previa-navegavel-das-telas.md)) já tinha posto no lugar das cinco abas do §2; em tela larga, a barra continua. **(b) Fonte da cifra (§5):** letra em IBM Plex Sans e acorde em JetBrains Mono, também no palco. O palco e mais oito arquivos do app pediam a fonte mono do sistema; corrigido em 2026-12-25 (E-016), com o teste `fontes_do_app_test.dart`. A resposta foi uma pergunta: *"Essa fonte de letra é universal para qualquer s.o., podemos redistribuir junto ou todos os s.o. já possuem hoje em dia? Se não houver, qual a substitui?"*. Conferido no mesmo dia: a fonte não está nas listas oficiais de [Windows 11](https://learn.microsoft.com/en-us/typography/fonts/windows_11_font_list), [Windows 10](https://learn.microsoft.com/en-us/typography/fonts/windows_10_font_list), [macOS e iOS](https://developer.apple.com/fonts/system-fonts/) e [Android](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/data/fonts/fonts.xml). As duas já vão no pacote do app, sob SIL OFL 1.1, que permite redistribuir com o programa ([avisos de terceiros](../../THIRD_PARTY_NOTICES.md) §3). A cifra fica igual em todo aparelho, sem substituta.
- **Repositórios/contratos afetados:** `apps/kentron_app` (navegação, telas, l10n), `crates/kentron_ffi` (contratos expostos que as telas consomem quando ligadas), `packages/core_l10n`.
- **Relação:** **substitui a [ADR-0020](0020-design-das-telas.md)** — substituição registrada em 2026-12-01 (a ADR-0020 fixou "seis telas + onboarding" e a barra "Biblioteca · Agenda · Uso"); mantém o que a ADR-0020 decidiu sobre o `HomeScreen` (vira estado de boas-vindas/vazio) e sobre a camada de design.

## Contexto

O dono produziu, em 2026-11-30, um **brief de frontend** (`brief - kentron/`, Google Stitch — 57 telas em HTML e 69 capturas) que redesenha o app por inteiro: onboarding, biblioteca com importador de áudio, estudo instrumental com stems, dicionário de acordes, banda P2P, agenda/setlists com transposição coletiva, palco ao vivo com regência por cues, workstation desktop, projeção & FOH e ajustes/diagnóstico. O brief é a fonte visual deste documento; a [ADR-0020](0020-design-das-telas.md) ficou **estreita demais** (6 telas e 3 abas) e o app atual (7 telas em `lib/src/stage/`) não tem rota para nada disso.

O que muda com o brief, medido contra a ADR-0020:

| Dimensão | ADR-0020 (nunca aceito) | Brief (2026-11-30) |
|---|---|---|
| Telas | 6 + onboarding | **11 famílias** (abaixo), dezenas de estados |
| Barra inferior | Biblioteca · Agenda · Uso | **Biblioteca · Estudo · Banda · Agenda · Palco** |
| Ajustes | não decidido | **Ajustes & Diagnóstico** (5 eixos i18n + telemetria do motor + onboarding) |
| Estudo | inexistente | Stems (Demucs/ONNX), time-stretch com pitch lock, tablatura/clave de fá/drum chart, grade DAW |
| Palco | leitor + projeção | **regência ao vivo** (cues [1]–[6], ACK P2P, failover, transferência de relé), workstation desktop e foco stand |
| FOH | projeção por URL | monitor de projeção + telemetria FOH (LUFS por linha, túneis de mídia, bilíngue) |

## Decisão

1. **O inventário de telas do produto passa a ser o do brief**, em 11 famílias:

   | # | Família | Telas/estados principais |
   |---|---|---|
   | 1 | **Onboarding** | boas-vindas (passo 1), importar repertório, criar agenda, declarar licença; escolha de notação |
   | 2 | **Biblioteca** | acervo ordenado, filtros avançados (drawer), lista filtrada 6/8, importador (áudio `.cho`/MusicXML/colar) |
   | 3 | **Importação de áudio (MIR)** | análise em etapas (Symphonia → compasso/BPM → harmonia → Demucs), concluído com stems |
   | 4 | **Estudo** | ensaio pessoal (mixer de stems, anotações), treino 0.8x, tablatura/partitura, modo baixo, modo bateria, grade DAW, "cozinha rítmica" |
   | 5 | **Dicionário de acordes** | braço, piano, afinações (E std/E♭/Drop D/DADGAD), pitch monitor, posições |
   | 6 | **Banda (P2P)** | topologia, nós/ACK, ingresso por QR, transmissão de tom, gestão de chave, failover |
   | 7 | **Agenda & Setlists** | agenda do mês, setlist montado, reordenar + transposição coletiva (+2 ST), export/nuvem, sync P2P |
   | 8 | **Palco ao vivo** | performance mobile: cue ativo, HUD de acorde, grade harmônica, banda em execução, cues rápidos, modo avião/cache |
   | 9 | **Workstation (desktop)** | split Maestro (40%) + Cifra/Partitura (60%), foco stand tela cheia (palco e MusicXML) |
   | 10 | **Projeção & FOH** | monitor de projeção, bilíngue/pt-BR+en, túneis Holyrics/OBS, controle FOH (LUFS por linha) |
   | 11 | **Ajustes & Diagnóstico** | 5 eixos i18n, telemetria MIR, limpar cache, reiniciar onboarding, sobre/versão |

2. **Navegação:** barra inferior de **5 abas** — `Biblioteca · Estudo · Banda · Agenda · Palco`. Leitor de cifra, dicionário, importação, workstation, foco stand, FOH e ajustes abrem **por cima** (rota com retorno explícito). O onboarding é fluxo fechado sem barra.

3. **Modos Estúdio × Palco:** estúdio (biblioteca, estudo, banda, agenda, ajustes) e palco (leitor, palco ao vivo, workstation, foco stand, projeção) — o mesmo eixo da ADR-0020, aplicado ao inventário maior.

4. **O `HomeScreen` continua existindo** como tela de exemplo/boas-vindas (a prova viva da ponte Rust↔Flutter, decisão que a ADR-0020 tomou e que esta mantém).

5. **A tipografia do design passa a ser a do brief** (pacote *Acoustic Precision*, no brief de frontend — fora do repositório): IBM Plex Sans/Serif + JetBrains Mono, com os tokens de cor do brief (`#87d6b5` primary, `#10694e` container, `#fabc4c` gold, superfícies `#101419`…`#31353d`). O `DESIGN.md` da raiz permanece como visão e princípios; divergência de token se resolve a favor do brief até revisão.

6. **A implementação de produto destas telas é trabalho das frentes**, não desta ADR: a [E-004](../epics/E-004-previa-navegavel-das-telas.md) entrega a **prévia em mock** (autorizada pela [ADR-0024](0024-previa-de-telas-em-mock.md)); a [E-005](../epics/E-005-integracao-do-motor-no-app.md) liga o motor (áudio, stems, letra); a [E-006](../epics/E-006-palco-conectado.md) liga o palco (cues, mesh, FOH). A l10n das telas (strings → ARB, 3 idiomas) é fase da E-004 antes de a tela virar produto.

## Consequências

- **Ganho:** o desenho do app deixa de ser adivinhação — onboarding, importador, estudo e palco têm contrato visual único e as frentes de integração têm alvo. A barra de 5 abas dá lugar ao "Estudo", que era a maior promessa do produto sem tela.
- **Custo:** a l10n cresce (dezenas de chaves novas × 3 idiomas); a matriz de estados (vazio/carregando/erro/sucesso) passa a valer para 11 famílias; duas telas do brief dependem de recursos ainda não construídos no motor exposto (FOH, mesh) — o estágio de cada uma está declarado nos épicos.
- **Risco assumido:** o brief antecipa telas de R2/R3 (mesh, FOH) antes de a rede existir; a mitigação é que essas telas entram **como prévia** e **falham alto** quando o backend não responde (a prévia é rotulada; o produto abstém — `band_mesh` não existe, então a tela de Banda só sai da prévia quando o crate existir).
- **Reversibilidade:** alta enquanto for prévia; a decisão de produto (esta ADR) é revisável pela E-004 com o ensaio do alpha (R1-C).
- **Validação:** aceite do dono registrado em 2026-12-01; resta a revisão do desenho na prévia (E-004, F8) antes do alpha.

## Referências e evolução

- Brief: `brief - kentron/stitch_pending_project_brief/` (57 `code.html` + 69 capturas + `<brief>/design.md` + especificação técnica) — fora do repositório; os contratos DTO relevantes estão resumidos na [E-004](../epics/E-004-previa-navegavel-das-telas.md).
- [ADR-0020](0020-design-das-telas.md) — decisão anterior (em revisão por esta).
- [ADR-0024](0024-previa-de-telas-em-mock.md) — a prévia que executa o inventário.
- [E-004](../epics/E-004-previa-navegavel-das-telas.md) · [E-005](../epics/E-005-integracao-do-motor-no-app.md) · [E-006](../epics/E-006-palco-conectado.md).
- [ADR-0015](0015-alvos-desktop-e-tela-de-palco-por-url.md) — desktop e a tela de palco por URL (workstation/foco stand).
- [ADR-0021](0021-estagios-de-entrega-build-alpha-release.md) — estágios de entrega.
- [ADR-0061](0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md) — o que restou de OpenLyrics/OBS vai para a [E-013](../epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md), pending, depois da V1 (decisão do dono de 2026-12-19); o já entregue permanece.
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — as respostas 1 e 6 do dono viraram a emenda 1 (menu ou barra, à escolha; fonte da cifra). Vínculo de 2026-12-25.
