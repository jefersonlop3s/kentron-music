# E-013 · OpenLyrics, Holyrics/OpenLP e OBS — interoperabilidade pós-V1

**Estado: pending — despriorizado; depois da V1.** Aberto em 2026-12-19 por decisão do dono ([ADR-0061](../adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)): *"Toda a parte de Olyrics + OBS precisaremos de um épico a parte ... despriorizar estes tópicos dos quais entram a parte após termos a v1 ... Antes destes, priorizaremos o R3 e épicos relacionados a eles."* Responsável: dono (prioridade e decisões de consumidor/loja) + sessão de engenharia. Repositórios: `app-music` (`crates/notation_bundle`, `crates/kentron_ffi`, `apps/kentron_app`; scripts de piloto em `scripts/`).

## Resultado e escopo

**Problema:** a interoperabilidade com mídia externa ficou distribuída entre a R1-B (export OpenLyrics/OpenLP e matriz de compatibilidade com Holyrics), a E-006 (pacote de exportação com OpenLyrics, túneis de mídia) e a R3 (integração OBS via `obs-websocket`), além do resíduo OBS da R1-D. O dono decidiu que **isto não entra na V1 produtiva** e precisa de um épico próprio, pending, para depois da V1.

**Resultado observável (quando o dono liberar após a V1):** exportação/intercâmbio OpenLyrics/OpenLP/Holyrics com compatibilidade medida por consumidor; pacote de exportação único; túneis de mídia; controle remoto/integração OBS; e os dependentes (família Projeção & FOH da E-004 F8.2) fechados com evidência.

**Inclusões (tudo pending, pós-V1):**
- matriz de compatibilidade OpenLyrics/OpenLP/Holyrics por consumidor e versão fixada (PENDING: R1-B matriz Holyrics; matriz de versões de Holyrics);
- contêiner único de exportação (`.zip`) com `.cho` transpostos, PDFs, OpenLyrics e `.ics` (F1.3 migrado da E-006; PENDING item do contêiner zip);
- túneis de mídia OpenLyrics/OpenLP/Holyrics/OBS (F4.3 migrado da E-006);
- integração OBS via `obs-websocket` (etapa R3.3 migrada do ROADMAP) e resíduo de transposição dentro do OBS da R1-D;
- projeção bilíngue das duas obras oficiais (empilhado/alternado, janela de tempo do operador), migrada da E-006 F4.2 em 2026-12-22 por decisão do dono; **sem tradução** — versão em outra língua é nova obra derivada;
- fechamento do dependente da prévia: família Projeção & FOH da E-004 F8.2.

**Exclusões (histórico já entregue — não reabrir):** exportador OpenLyrics 0.9 (`openlyrics::export`, entregue 2026-11-24), variante OpenLP, JSON Holyrics validado pelo dono (2026-12-10), projeção por URL (`?projecao=`) e Browser Source manual provado em `scripts/piloto-obs.sh` (R1-B/R1-D). Nenhum item de E-007–E-012 depende deste épico (auditoria de 2026-12-19). R3 sem OBS (Master Clock, cues, projeção/telão, FOH) não pertence a este épico e ganha prioridade antes dele; a projeção bilíngue entrou aqui em 2026-12-22 por decisão do dono (fica em insights/pós-V1).

## Origem e decisões

Decisão do dono em 2026-12-19 ([ADR-0061](../adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)). Decisão do dono em 2026-12-22: a **projeção bilíngue** (E-006 F4.2) é interessante, mas está em insights e não deve entrar agora na E-006; fica para depois, possivelmente como parte deste épico Holyrics/OBS. Decisões históricas relacionadas: [ADR-0002](../adr/0002-primeira-release-cifra-e-projecao.md) (escopo original da R1 com OpenLyrics/Holyrics e Browser Source do OBS), [ADR-0005](../adr/0005-escopo-da-r1.md), [ADR-0010](../adr/0010-piloto-automatizado-antes-do-uso-ao-vivo.md), [ADR-0015](../adr/0015-alvos-desktop-e-tela-de-palco-por-url.md), [ADR-0023](../adr/0023-inventario-de-telas-e-navegacao.md). A ADR-0061 não apaga estas: registra que o que restou de OpenLyrics/OBS não entra na V1 e é replanejado para depois.

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **P1 · Matriz de compatibilidade** | medir, por consumidor e versão fixada, importação/renderização/navegação/ressalvas em Holyrics (2.30.0+), OpenLP e outros; decidir adaptador só com versão medida | decisão/liberação do dono; VM e Holyrics rodando/API local | **pending — pós-V1** |
| **P2 · Pacote de exportação** | contêiner `.zip` único com `.cho` transpostos, PDFs, OpenLyrics e `.ics`; geração e manifesto | P1 para formatos externos; `notation_bundle` já existe | **pending — pós-V1** |
| **P3 · Túneis de mídia** | integração de saída para OpenLyrics/OpenLP/Holyrics/OBS sem acoplar o núcleo ao consumidor | P1; decisão de escopo do dono | **pending — pós-V1** |
| **P4 · OBS** | integração/controle remoto via `obs-websocket`; provar a transposição dentro do OBS (resíduo da R1-D) | E-006 F4.1 (projeção/telão) quando existir; VM Windows | **pending — pós-V1** |
| **P5 · Dependente da prévia** | família Projeção & FOH da E-004 F8.2 sai do mock quando o dado real existir | P3/P4 e E-006/R3 | **pending — pós-V1** |
| **P6 · Projeção bilíngue** | mostrar duas obras oficiais em duas línguas (empilhado/alternado) com a janela de tempo do operador, sem traduzir; migrado da E-006 F4.2 em 2026-12-22 | E-006 F4.1; `language`/`obra_original` (E-007 A2); decisão do dono | **pending — pós-V1** |

Dependências: [E-006](E-006-palco-conectado.md) F4.1 (projeção/telão) e F4.4 (FOH) para P4/P5; [E-004](E-004-previa-navegavel-das-telas.md) F8.2 é dependente; nenhum item de E-007–E-012 depende. **Não iniciar nenhuma fase antes da V1 sem decisão nova do dono.**

## Aceites

- **(a)** Cada consumidor só entra na matriz com a versão medida e a evidência do que abriu/não abriu; o que não for suportado é declarado, não presumido.
- **(b)** Pacote `.zip` exportado e reimportado com o mesmo conteúdo lógico (`.cho`, OpenLyrics, `.ics`, PDFs), sem perda silenciosa; falha é explícita.
- **(c)** OBS: controle remoto e transposição provados na VM Windows/OBS com teste que reprova no estado quebrado; sem `obs-websocket` fora do escopo, sem promessa de suporte a consumidor não medido.
- **(d)** Dependente E-004 F8.2 fecha a família Projeção & FOH só com a tela real; R3 não é bloqueada por esta frente.
- **(e)** Gates verdes (`cargo test`, `flutter analyze`/`flutter test`, `documentation.py check`, `verificar_refs.py`, `verificar_adr.py`) e regra de conteúdo de terceiro preservada.

## Encerramento

Fica **pending** até o dono liberar após a V1; quando executado, fecha por fase com registro em [CONCLUSION](../CONCLUSION.md) e CHANGELOG e links épico↔ADR mantidos. A mera passagem da V1 não abre o épico sozinha.
