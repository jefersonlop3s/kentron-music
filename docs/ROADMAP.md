# Roadmap · Kentron Music Hub

Este documento detalha a trajetória de evolução do Kentron, dividida em seis releases verticais. Cada release é liberada por um **Spike de Validação (S)** e validada por uma **Matriz de Testes** rigorosa.

**As releases são o mapa do produto — não a fila de execução.** Onde cada frente mora no produto e onde o trabalho **anda** são coisas distintas: a fila é definida pelos **épicos** ([`docs/epics/`](epics/README.md)), e o replanejamento de 2026-11-30/12-01 a fixou — a lacuna medida *"motor forte, produto raso"* passou **à frente** da sequência nominal `R2 → R3 → R4`. A ordem vigente está em **Ordem de execução vigente**, abaixo.

## 🗺️ Visão Geral do Fluxo
`R0 (Fundação) ➔ R1 (Cifra/Projeção) ➔ R2 (Banda Conectada) ➔ R3 (Palco ao Vivo) ➔ R4 (Motor MIR) ➔ R5 (Rede Global)`

## 🧭 Ordem de execução vigente

Fonte da verdade: os épicos em [`docs/epics/`](epics/README.md). **O mapa de releases acima diz onde cada frente mora no produto; esta lista diz o que vem antes.** Ela não reescreve o escopo de nenhuma release nem o da ADR-0002 — define só a **sequência**.

| Ordem | Épico | Por que nesta posição | Release |
|---|---|---|---|
| **1º** | [E-005 — Integração do motor no app](epics/E-005-integracao-do-motor-no-app.md) | A maior lacuna medida (*"motor forte, produto raso"*): o motor existe por CLI (24 módulos) e não chega à tela. **Sem bloqueio externo** — é o que transforma a base em produto. | R4 |
| **2º** | [E-004 — Prévia navegável das telas](epics/E-004-previa-navegavel-das-telas.md) | F1–F7 entregues (**F7 — l10n, o portão para qualquer tela virar produto — fechou em 2026-12-13** com o aceite do dono); F8.1 (revisão do dono) fechada e **F8.2 (remoção) aberta** — o Ajustes já perdeu o que o app real tem (2026-12-13); banda, palco, workstation e FOH dependem da E-006. É o alvo visual das integrações e sai tela a tela com E-005/E-006. | R1 |
| **3º** | [E-001 — Registro do evento e alinhamento métrico](epics/E-001-registro-do-evento-e-alinhamento-metrico.md) | Em andamento (F1/F2/F2b/F2c entregues em `mir_engine`); alimenta a letra na cifra de E-005 e a etapa 5 da R4. | R4 |
| **4º** | [E-006 — Palco conectado](epics/E-006-palco-conectado.md) | Endereça R2/R3. **ADR-0022 e ADR-0035 aceitas em 2026-12-11**; a **sessão LAN existe** (líder → seguidores, ACK, em Dart) e o **pareamento por QR/sessão cifrada** foi entregue em 2026-12-14/15; falta Master Clock, cues, FOH e a regência de palco (crates `stage_clock` e `band_mesh` ainda a criar; o failover do condutor da sessão já está em F5.17), e o spike S4 só barra Matrix/Push. **O alpha da banda é uma fatia desta frente** — [E-006 · F5](epics/E-006-palco-conectado.md). | R2 · R3 |
| **5º** | [E-003 — Design das telas](epics/E-003-design-das-telas.md) | Absorvido no escopo de telas por E-004 (a ADR-0020 foi substituída pela ADR-0023); encerra junto com a F7. | R1 |
| **6º** | [E-002 — Identidade de instrumento](epics/E-002-identidade-de-instrumento.md) | **Material das cordas existente é suficiente** (notas de nylon extraídas das fontes em 2026-12-18 — 2.076 notas/D2–E5 — e bloco de resíduo/ataque medido sem ganho de grupo); **validação nos arquivos originais feita em 2026-12-18:** o retreino dos cortes não transfere (nylon 4/30; 80,00%) e o OOF direto nos originais fica em 92,14%/93,57% (50/55); um candidato ONNX treinado no pipeline do arquivo inteiro foi validado no formato do app (público OOF 136/140 × 134/140 do atual, mas 5 falsos `nylon` no detalhe em aço e externo 6/15 × 7/15) e **não foi adotado** — modelos do app inalterados; iteração de calibração do detalhe aço×nylon (2026-12-18) não achou regra OOF robusta melhor (GB p25 teve 1–4 FP em aço em partições repetidas); limiar 0,45 mantido; extração de 1.919 notas de aço do lote local (2026-12-19) e treino com cortes/onsets originais não resolveu a separação (limiar 0,45 e assets mantidos); **assunto de calibração/detalhe aço×nylon encerrado pelo dono em 2026-12-19 sem alterações — nylon e aço são violão na taxonomia pública**; a ADR-0019 está aceita (direção + emendas de 2026-12-06/12/12) e o descritor de material v2 foi integrado ao app (97,83% OOF), com os limites medidos de DI/violão/guitarra. | R4 |

**Ressalva de leitura:** a ordem é de **início de execução**; frentes longas (E-005, E-006) caminham em paralelo com frentes curtas (E-004 F7). As dependências que a sustentam estão declaradas em cada épico e reconfirmadas nas seções R2/R3/R4 abaixo.

### Frentes abertas na triagem de 2026-12-19 (encaixe nos slots livres)

A triagem do PENDING marcou **96 itens** encerrados/congelados (188 → 92 abertos), declarou a **E-003 encerrada** e a **E-002 congelada**, e abriu seis frentes que ocupam os slots ociosos sem mudar o escopo das releases nem a fila dos épicos atuais:

| Slot livre | Frente nova | Complexidade | Dependência / gate |
|---|---|---|---|
| 1º (E-005 entregue; 8 resíduos) | [E-007 — Acervo, direitos e identidade de obras](epics/E-007-acervo-direitos-e-identidade-de-obras.md) | L | ADR-0013/0058; **B1 entregue em 2026-12-26** (link→identidade + playlist local); Fase A depende de decisão de direitos/fichas do dono; Fase B local |
| 2º (E-004 só F8.2, aguardando E-006/R3) | [E-009 — Fidelidade da cifra e da análise](epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md) | L | E-005/ADR-0014/0030/0041/0042; H3 depende de material/gabarito |
| 3º (E-001 aguarda timestamp/gabarito) | [E-008 — Transcrição de letra cantada (ASR)](epics/E-008-transcricao-de-letra-cantada-asr.md) | L | E-001/E-005 F4.3; decisão de modelo/licença (E-011 fechado em 2026-12-25; termo dispensado: só contato) |
| 4º (E-006 em decisões/provas físicas) | [E-011 — Prontidão de entrega](epics/E-011-prontidao-de-entrega-conformidade-e-registro.md) | S | **fechado em 2026-12-25** — C1/C4 fechados; C2 por aceite assistido; C3 dispensado (só e-mail de contato); [E-012](epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) fase offline em paralelo |
| 5º (E-003 encerrado) | [E-012 — Banda: membros, funções, liderança e compartilhamento de agenda](epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) | L | ADR-0038 (**nove pontos respondidos em 2026-12-27**); rede só depois de E-006; **B2 entregue em 2026-12-21**, B1 quase completa (escala, tabela de funções, função principal e Palco pela função em 2026-12-27; falta a recusa) |
| 6º (E-002 congelado) | [E-010 — Plataformas: Windows e resíduo web](epics/E-010-plataformas-windows-e-residuo-web.md) | M | ADR-0015/0018/0055 — condicionado ao dono; não destrava o alpha |

O **R2+** (ADR-0022 + S4/S1/S6) permanece parqueado até depois do R1-D — o **S2** saiu do estacionamento em 2026-12-20 por ser o portão da R3, que a ADR-0061 colocou à frente; os itens congelados da frente de compasso/grade só voltam com gatilho e protocolo da ADR-0059. Detalhe da distribuição por item no [PENDING](PENDING.md).

### OpenLyrics + OBS depois da V1 e prioridade da R3 (decisão do dono, 2026-12-19 — [ADR-0061](adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md))

- **E-013** ([OpenLyrics, Holyrics/OpenLP e OBS — pós-V1](epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md)) fica **pending, depois da V1**: matrizes de compatibilidade, contêiner de exportação, túneis de mídia e integração OBS (`obs-websocket`) saem da fila da V1; os 3 itens vivos que estavam em E-006 passaram para E-013.
- **Replanejados para depois da V1:** E-006 F1.3 e F4.3 (migrados para E-013), R3.3/OBS (migrada), resíduo OBS da R1-D (migrado), família Projeção & FOH da E-004 F8.2 (dependente). **E-007–E-012** auditados: nenhum depende de OpenLyrics/OBS.
- **Prioridade antes deles:** **R3 (Palco ao Vivo)** e fases/épicos relacionados — E-006 F3 (Master Clock/cues) e F4.1/F4.4 (projeção/telão e FOH), sem antecipar F3/F4 para o alpha da banda; F4.2 (projeção bilíngue) foi migrada para a E-013 em 2026-12-22 por decisão do dono.

### Experiência de uso (E-016), aberta em 2026-12-25

O [E-016](epics/E-016-experiencia-de-uso.md) leva ao app o plano da [auditoria de UX](audits/2026-12-24-auditoria-de-ux.md): 55 entregas em seis fases, sem mudar o escopo de nenhuma release. **Iniciado em 2026-12-25 por decisão do dono** (*"Já crie e inicie este épico"*). A Fase 0 (entregue em 2026-12-25) vem antes do ensaio assistido do alpha ([ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md)), porque ela limpa dois dos seis passos do roteiro e melhora outros dois. A Fase 1 (Palco), entregue em 2026-12-25, também veio antes do ensaio, por decisão do dono (*"Sim, e prossiga com a próxima fase"*). A Fase 2 (Achar e preparar) foi entregue no mesmo dia, a pedido dele, e a Fase 3 (Entrar e não perder) em 2026-12-26, com a F3.1 antecipada por ele. As Fases 4 (Estudar e importar) e 5 (Acabamento) foram entregues também em 2026-12-26. Falta conferir tudo com a banda, no ensaio.

---

## 🎯 Alpha da banda: o caminho de ponta a ponta

**Requisito do dono (2026-12-13):** um alpha que **sustente a banda inteira com as cifras do evento** e seja **funcional de ponta a ponta**. *Alpha*, no sentido da [ADR-0021](adr/0021-estagios-de-entrega-build-alpha-release.md): pacote instalável `0.1.0-alpha.N` para testadores nomeados — **não é release**. O pedido **amplia** o R1-C da [ADR-0009](adr/0009-portao-inicial-da-r1-alpha-antes-do-piloto.md) (ensaio assistido de um leitor) para a **banda inteira em rede local**, o que puxa para dentro do alpha a **sessão LAN** que a [ADR-0035](adr/0035-sessao-ao-vivo-na-lan.md) pôs na R2. A emenda formal do portão (ADR-0009/0021) **aguarda o aceite do dono**; até lá este mapa é a fonte. As subtarefas e as medidas estão em [E-006 · F5](epics/E-006-palco-conectado.md).

**Requisito adicional do dono (2026-12-13) — pareamento seguro:** a banda se conecta por **Wi-Fi e Bluetooth** a partir de um **host que mostra o QR**; o QR é **por banda e temporário**; quem escaneia entra **com a aprovação do líder**; quem entrou fica **permanente** até sair ou ser removido; tudo **criptografado**, "para não termos problemas com dados e com as lojas". Desenho na [ADR-0037](adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (**aceita pelo dono em 2026-12-14**, com as recomendações P1–P8): ela revisa a decisão 6 da ADR-0035 (que dispensava criptografia no v1) e refina o ingresso por QR da ADR-0022.

**Decisão do dono (2026-12-14) — tudo o que precisamos será entregue na V1 produtiva; alpha é alpha, produção é produção.** Duas correções do dono sobre o que eu tinha escrito: **(1)** a V1 produtiva é diferente de qualquer versão alpha; **(2)** **"V2" não é a versão seguinte à V1 produtiva** (eu tinha suposto isso e o dono **não confirma**), e o que é necessário **entra na V1 produtiva**. O vocabulário é só o da [ADR-0021](adr/0021-estagios-de-entrega-build-alpha-release.md): **alpha** (`0.1.0-alpha.N`, testadores nomeados) e **V1 produtiva** (a release pública `1.0.0`). **Não há "V2" definida**, e o termo não é destino de escopo. A diretriz anterior ("o quanto mais pudermos entregar, melhor, por estabilidade e por funções") vale **para a V1 produtiva**. **Erro meu corrigido:** eu tinha lido "V2" como a R2 mais o que o alpha puxa, e escrevi "v1" e "v1.1" nas ADRs 0037 e 0038 querendo dizer "o alpha" e "depois do alpha"; os textos foram corrigidos e **nada aceito "para o alpha" vale por padrão como decisão da V1 produtiva**. **Já decidido junto:** P3 e P8 da ADR-0037 (separar host, condutor e autoridade; sucessão do host) **sobem e vêm antes das telas** ([emenda 2](adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), **aceita**); a função do músico e a liderança plural ([ADR-0038](adr/0038-funcao-do-musico-perfil-evento-e-lider.md), aceita em 2026-12-15; os nove pontos que faltavam, respondidos em 2026-12-27) entram no mesmo bloco. **Candidatos, hoje "fora do alpha"** (aguardam o dono): failover automático (F2.3); Master Clock e cues, inclusive por função (F3); payload de cifras na LAN (F2.4); modo avião e cache (F2.5); FOH e telemetria (F4.4); Matrix, contas e chat. **O que for necessário entra na V1 produtiva (alpha é alpha); quais destes itens são necessários segue sendo decisão do dono**; o ROADMAP **não foi reordenado**. **O risco é de escopo, não de técnica:** o que entra tem de entrar **fatia a fatia**, cada uma com testes negativos, mutações e auditoria, como as fatias A e B, para que mais funções não custem estabilidade.

| # | Passo da banda | Hoje (medido em 2026-12-13) | O que falta | Subtarefa |
|---|---|---|---|---|
| 1 | Instalar o app em cada aparelho | ⚠️ Android: APK por script (sideload). iOS: sem caminho registrado. Desktop: depois da release da R1 (ADR-0015) | o dono diz quais aparelhos a banda tem; pacote por plataforma | F5.8 |
| 2 | Ter a cifra certa do evento em cada aparelho | 🟡 **o dono decidiu a função "enviar à banda" e aceitou a ADR-0039** (2026-12-15): feita e provada com dois aparelhos em loopback (caixa da âncora, aplicador que não sobrescreve, sincronizador, ações na leitura e no editor da agenda, **oferta ao salvar uma cifra nova**, cartão na tela Banda, **decisão do músico sobre a cifra retida**); a [ADR-0039](adr/0039-enviar-a-cifra-a-banda.md) está **aceita**; falta provar em aparelho físico; o Backup e o Restaurar não mudam; em 2026-12-17 fecharam a cota por autor e a limpeza ao remover o músico (N-17/N-19) e a oferta da cifra gerada já existe no código | "manter a minha" do evento em disco fechado pela ADR-0043 (histórico em `setlists/<id>.revs`); caixa da âncora persistida em disco em 2026-12-18 (`<biblioteca>/.banda_caixa.json`; web sem FS segue só em memória) | F5.1 |
| 3 | Montar o evento: ordem, tom, papéis | ✅ editor da agenda, "repetir último evento", `.ics` | — | E-006 F1 |
| 4 | Abrir o evento no Modo Palco **no tom do evento** | ✅ a obra abre no tom que o evento declarou (2026-12-15, commit `df7c8f3`, 9 de 9 mutações pegas) | — | F5.2 |
| 5 | **Parear:** o host mostra o QR, cada músico escaneia e o líder aprova | 🟡 **existe no app, falta aparelho físico e Bluetooth** (fatia E, 2026-12-14): QR, leitor com câmera ou texto colado, cofre do sistema, cifra por par, aprovação do líder e a leitura seguindo a banda cifrada; provado em simulador iOS, emulador Android, macOS e VM Windows; **sem Bluetooth** e sem a câmera lendo em aparelho real | ADR-0037 (**aceita**): QR por banda e temporário, aprovação do líder, membro permanente até sair ou ser removido, sessão cifrada; spikes S7 (Bluetooth) e S8 (cripto e rede) | F5.11–F5.15 |
| 6 | Entrar na mesma sessão | 🟡 **a leitura entra pela banda cifrada** (fatia E, 2026-12-14): o broadcast em claro deixou de ser o caminho do app, e o seguidor agora **só segue a sessão em que entrou** (a da primeira mensagem que ouve; outra só a substitui quando ela calou), commit `fc978bd`; as chaves de rede do iOS e as permissões do macOS Release estão nos binários montados; **falta provar em aparelho físico** | permissões; escolher a sala por descoberta fica fora do alpha | F5.3, F5.4, F5.12 |
| 7 | Todos na mesma música | ✅ por id, e o ACK só vale para quem tem a obra: o seguidor avisa a falta e o líder vê quantos estão sem a música (2026-12-15, commit `f7fbddc`); com o envio à banda (linha 2) a música passa a poder chegar | — | F5.3 (c) |
| 8 | Trocar o líder se o aparelho cair | ✅ **o líder novo assume** (2026-12-15, commit `fc978bd`): a sessão nova recomeça o `seq` e o seguidor a segue quando a antiga calou por `tempoSemSync` (3 s); antes ele a ignorava até o `seq` passar o do antigo. **Custo:** o líder novo espera até esse tempo para ser seguido. **Falta provar** no ensaio com a banda | sessão nova reinicia o `seq`; troca manual funcionando | F5.3 (a) e (b) |
| 9 | A projeção acompanha | ❌ a projeção não lê a sessão; segue manual (R1-B, provada no OBS) | decidir se entra | F5.6 |
| 10 | Provar com a banda numa LAN real | 🟡 **o app nas duas pontas foi medido no Mac × VM Windows 11** (2026-12-14; unicast em 83 mudanças/rodada: p95 30,2–40,1 ms com o Mac liderando e 101,6–104,9 ms com a VM; broadcast pior com a VM). **Em 2026-12-19, com o app nas duas pontas em Wi-Fi real (Android físico líder × macOS seguidor, mesma /24, unicast):** mudanças p95 22,3 ms, RTT p95 22,9 ms, 5/5 periódicos confirmados. **Falta** dois celulares físicos (D2), Wi-Fi com isolamento de clientes e o iPhone físico (decisão do dono: iOS só simulador) | dois ou mais aparelhos rodando o app | F5.7 |
| 11 | Ensaio do alpha (R1-C) | ❌ não executado | roteiro com critérios medíveis e execução | F5.9 |
| 12 | Primeira abertura (biblioteca vazia) | 🟡 onboarding de 3 telas **entregue em 2026-12-18** (`OnboardingPage`), trocado em 2026-12-26 por uma pergunta sobre o que a pessoa veio fazer (E-016 F3.1); importador do repertório (313 músicas, export `.xlsx`) **entregue em 2026-12-19** (`adcfd4d`; 313 linhas → 304 novas/9 repetidas/0 inválidas) | decisão do dono sobre o que mais entra (Restaurar × importador); primeira abertura real | F5.10 |

### Decisões do dono que destravam o alpha

| Decisão | Opções | Recomendação |
|---|---|---|
| **D1 · Como a cifra do evento chega ao aparelho de cada músico** (F5.1) — **o dono respondeu em 2026-12-15 com uma função "enviar à banda" (variante da B), **aceita** na [ADR-0039](adr/0039-enviar-a-cifra-a-banda.md) (2026-12-15), sem tirar o Backup e o Restaurar**; as três opções abaixo são a história da decisão | **A.** Backup → Restaurar com "este evento e as músicas dele": offline, sem protocolo novo; o arquivo sai do aparelho do dono e a ADR-0034 continua valendo (dado do próprio usuário, sem "compartilhar") · **B.** o líder serve as cifras do evento aos seguidores na LAN: exige emenda à ADR-0035 §3 e à ADR-0034 e faz o app **distribuir** conteúdo (rever a ADR-0012) · **C.** acervo comum da banda por Matrix: exige homeserver, internet e o spike S4 (ADR-0022) | **A** para o alpha: é o único caminho que não cria protocolo nem muda a postura de licença; B só depois de medir A em ensaio |
| **D2 · Que aparelhos entram** (F5.8) — **RESPONDIDA em 2026-12-24 ([ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md))** | só Android · Android + iOS · + notebooks | **Aparelhos listados:** Redmi 9T, Redmi Note 10s, Redmi Note 11, iPhone 8, Moto Edge 50 Neo, notebook Lenovo (Ryzen 5 5500/20 GB, Windows 11 Pro ou 10, não é do dono), MacBook Air M5 e M1 (do dono). **Testers:** Redmi Note 14, Blackview Tab 16, Samsung M55. Pacote Android arm64 e macOS existem; **iPhone 8** listado, mas caminho de distribuição iOS físico segue sem definição (ADR-0070, "O que fica aberto"). |
| **D3 · O que o alpha exige da sessão** (F5.5, F5.6) — **RESPONDIDA em 2026-12-24 ([ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md))** | música + tom · + seção · + projeção | **Cifra + tom** obrigatórios no alpha; **projeção Holyrics/OBS fora do alpha** (ADR-0061/E-013 pós-V1); **Master Clock/cues (F3) e FOH (F4.4)** podem ser adiantados se possível, **mas não são obrigatórios para a V1**; seção (F5.5) e projeção seguindo líder (F5.6) ficam para depois. |
| **D5 · Pareamento seguro** (F5.11–F5.15) — **decidida em 2026-12-14** | aceitar a [ADR-0037](adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) como está · aceitar com mudanças nos pontos P1–P8 · rejeitar | **aceita como está**, com as recomendações P1–P8 |
| **D4 · O portão** (F5.9) — **ACEITA em 2026-12-24 ([ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md))** | ensaio assistido com a banda inteira numa LAN real, com os números que o dono já escreveu (ACK < 2 ms; seguidor aplica em < 200 ms) | **Portão aceito**: ensaio assistido com a banda em LAN real, a realizar **em breve** (sem data marcada). Critério inicial ACK < 2 ms e seguidor < 200 ms; o dono considera **2 ms difícil** na rede, aceita **até ~270 ms** para o ACK e espera média de **7–35 ms** em LAN (experiência, não medição atual). Registrar o medido no ensaio e fechar o teto. |

**Ordem executada e estado (2026-12-17):** **D1 decidida** (ADR-0039 aceita em 2026-12-15; "enviar à banda" entregue e provada em loopback) e **D5 decidida** (ADR-0037 aceita em 2026-12-14, fatias A–E entregues; QR, cofre, aprovação e leitura cifrada). **Spikes:** a metade do S8 sem aparelho está feita (2026-12-14, `snow`/`chacha20poly1305`, [insight](insights/2026-12-14-spike-s8-cripto-e-rede.md)); o S7 (Bluetooth) e a rede do S8 entre celulares dependem de D2; a compatibilidade de workspace e pisos foi medida em 2026-12-14. **Feitas:** F5.2 (tom do evento no leitor), F5.3 a/b/c (sessão, líder novo e ACK), F5.11–F5.15 (app de pareamento/leitura cifrada), F5.1 em loopback. **Faltam:** D2 (aparelhos físicos), D4 (portão), F5.1 residual (a caixa passou a persistir em disco em 2026-12-18; N-17/N-19 fechados em 2026-12-17; evento em histórico fechado pela ADR-0043 em 2026-12-18; prova física aberta), F5.7 (LAN real com dois aparelhos), F5.8 (pacote por plataforma), F5.9 (ensaio do alpha) e F5.10 (onboarding entregue em 2026-12-18; importador do export `.xlsx` entregue em 2026-12-19 — `adcfd4d`; resta a decisão do dono sobre o que mais entra na primeira abertura). **Atualização 2026-12-24 ([ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md)):** D2 (aparelhos/testers), D3 (cifra+tom; projeção fora; Master Clock/cues/FOH desejáveis, não obrigatórios na V1) e D4 (portão = ensaio em LAN real, aceito, em breve) respondidas; QR por câmera validado pelo dono (Mac × Moto Edge); Bluetooth fora do alpha (Wi‑Fi no pareamento); líder presente = líder/administração da formação local (detalhes depois); F5.10 fechada (Onboarding + Importar repertório/Restaurar backup). Segundo aparelho Android: dono vai ver com familiares; iPhone 8 listado, mas distribuição iOS físico em aberto.

**Fora do alpha (proposto):** Master Clock e cues, failover automático, FOH, Matrix, contas e chat. A **ordem de execução vigente (acima) não muda**: o alpha da banda é uma fatia da E-006, não um sétimo épico.

---

## 🏁 R0 · Fundação e Guardas (publicado na `main`)
**Objetivo:** Estabelecer a infraestrutura de engenharia e a identidade do produto.
- [x] Nome definido: **Kentron Music Hub**.
- [x] Licença: Apache-2.0, com aviso explícito de uso "como está".
- [x] Sovereign Harness: guardrails e git hooks ativos.
- [x] Impeccable UI: [DESIGN.md](../DESIGN.md) e vocabulário visual definidos.
- [x] Infra: Cargo Workspace, Melos, scaffold Flutter e CI com ações fixadas por SHA.
- [x] Pipeline local `scripts/ci-local.sh` como portão principal (ADR-0004); Actions como rede de segurança em PRs e semanal.
- [x] Core: `notation_bundle` (`chord_naming`) com testes dourados.
- [x] Validação Flutter local (`flutter analyze`/`flutter test`) com Flutter 3.50.1.
- [x] Integração real do `core_l10n` no app: delegates, locales suportados e a saudação da tela inicial vindos do ARB. Provado em teste com en/pt/es e com o fallback regional `pt_PT` → `pt`.
- [x] Ponte Rust ↔ Flutter: o crate adaptador `kentron_ffi` (único `cdylib`) expõe `parse_song` ao Dart, com bindings gerados e provados por teste de Flutter. Falta o app abrir em dispositivo — depende dos diretórios de plataforma.
- [x] Alvo **web** do app: scaffold, wasm da ponte compilado e `scripts/servir-web.py` com COOP/COEP — build e serviço verificados. Falta a tela consumir a ponte (prova no navegador) e os diretórios `android/`/`ios/`.
- [x] Pipeline local validado de ponta a ponta (Rust, licenças, ARBs e Flutter).
- [x] CI remoto mantido como rede de segurança: sem gatilho em `push` para `main`; `pull_request`, `workflow_dispatch` e `schedule` semanal.
- [x] App migrado para `material_ui` 1.11.1.

---

## 🎸 R1 · Cifra, Palco Local e Projeção (parcialmente integrado à `main`)
**Objetivo:** Resolver a dor imediata de leitura e projeção de cifras offline.
**Portão de Entrada:** o spike S5 dimensiona MusicXML/ATEX (R1.1) e **não** bloqueia o alpha nem o piloto (ADR-0005 rejeitada).

### R1-0 · Fundação técnica (entregue)
- [x] Ponte Rust ↔ Flutter por FFI (ADR-0007): `crates/kentron_ffi` expõe `parse_song` ao Dart, provada por teste de Flutter que carrega o cdylib.
- [x] Alvos Android, iOS e Web gerados; iOS e Android buildam e rodam com o núcleo respondendo; o alvo web foi provado no navegador.
- [x] Empacotamento do Rust por Native Assets (ADR-0008): build hooks no lugar do cargokit, sem CocoaPods e sem o aviso de SPM.
- [x] Tela inicial consumindo o núcleo: `HomeScreen` chama `parse_song` e mostra o tom e os acordes.

### R1-A · Cifra local utilizável
- [x] Parser ChordPro e modelo canônico com testes dourados.
- [x] Fixtures de parser para acordes invertidos, `6/9` e acidentes duplos — **acharam 3 defeitos** (barra lida como baixo, raiz de um acidente só, classe sem acidente duplo), corrigidos. Ver [fixtures](insights/2026-12-10-fixtures-de-acordes.md).
- [x] Biblioteca local, setlists e Song Bundle versionado com exportação/restauração. Modelo em memória (`bundle`) e persistência (`bundle_store`, ADR-0006) entregues: diretório com `meta.json` + `song.cho`, índice da biblioteca, setlists, `schema_version` com migração e exportação por cópia. Falta empacotar `score.musicxml`/`tabs/*.atex` e o contêiner único (v1.1).
- [x] Transposição e renderização nos quatro sistemas (29 testes, incluindo acordes invertidos, `6/9` e acidentes duplos).
- [x] Testes de propriedade e regressão ampliada — ida-e-volta preserva a **classe** e a raiz transposta preserva a classe nas 12 raízes.

### R1.1 · Formatos estendidos (entregue 2026-11-24)

**Objetivo:** Suporte a MusicXML e ATEX/GPIF (Guitar Pro) como formatos de entrada, além do ChordPro nativo.

- [x] **MusicXML parser**: `score-partwise` e `score-timewise`, extração de acordes (harmony+kind), letras (lyrics), metadados (título, compositor, tom, compasso).
- [x] **Multi-part selection**: coleta todas as partes, seleciona a melhor (mais harmony elements); índice explícito via `parse_part()`.
- [x] **Backup/forward**: eventos ordenados por posição (divisions), com `<backup>` (subtrai) e `<forward>` (adiciona).
- [x] **MXL (ZIP)**: descompressão inline (sem ZIP crate), leitura de `container.xml` → `rootfile`.
- [x] **ATEX/GPIF parser**: Guitar Pro XML com IDs e referências; extração de letras (CDATA, sílabas ATEX `+`/`-`), acordes (MIDI pitch → chord name), metadados, tablatura (traste/corda).
- [x] **Bundle integration**: `save_bundle_with_musicxml()` + `load_musicxml_from_bundle()` no `bundle_store`.
- [x] **Ponte FFI**: `parse_musicxml` e `read_musicxml` expostas ao Dart.
- [x] **21 testes MusicXML + 15 testes ATEX** — 128 total no `notation_bundle`.

**Portão:** S5 não se aplica (fizemos sem ele); ATEX funcional (tablatura renderizada) fica como stub — o motor AlphaTab é um projeto separado.

### R1-B · Projeção manual
**Nota (2026-12-19, [ADR-0061](adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)):** a matriz de compatibilidade por consumidor (Holyrics/OpenLP) e o restante de OpenLyrics/OBS saíram da fila da V1 para a [E-013](epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md), pending; o que já foi entregue abaixo permanece.
- [x] Exportação OpenLyrics com validação XML: módulo `openlyrics::export` no `notation_bundle` gera XML a partir do modelo `Song` (8 testes).
- [x] Matriz de compatibilidade — **Holyrics 2.30.0**, import pelo caminho **Música → Importar → Outros** com `.json` (`holyrics::export_json`, 4 testes). O `.mufl` é serialização Java (não geramos) e o `.txt` perde seções. O modelo dele **não tem acorde**: cifra fica no Kentron. Ver [matriz](insights/2026-12-10-matriz-holyrics.md).
- [x] Bootstrap de projeção por URL (`?projecao=<base64url do ChordPro>`) e botão "Copiar link de projeção" no leitor, sem `obs-websocket`.
- [x] Provar o Browser Source dentro do OBS: `scripts/piloto-obs.sh` abre a projeção no Browser Source por `obs-websocket`, captura a fonte e reprova quando a tela fica chapada. Aprovado em duas rodadas (353/354 cores, σ≈19,5) e a prova negativa reprovou a URL morta.
- [x] Paginação intra-seção: seções longas são divididas automaticamente em sub-páginas (6 linhas/página). Acentos e pseudolocalização testados (12 testes Flutter, 8 Rust).

### R1-C · Alpha utilizável (portão inicial, ADR-0009)
**Objetivo:** provar o fluxo completo em uso real de ensaio, sem depender de calendário de culto.
- [x] Leitor de cifras (Modo Palco) com transposição por tom, acorde sobre a letra e alternância de contraste.
- [x] Setlist utilizável no Modo Palco (navegação entre músicas via LibraryPage).
- [x] Modo projeção manual em tela cheia a partir do leitor: uma seção por vez, letra grande, avanço por toque, teclado ou rodapé.
- [x] Projeção em segunda tela via URL (`?projecao=`). Provado com testes de widget (duas instâncias independentes) e com `piloto-obs.sh` (Browser Source do OBS).
- [ ] Alpha assistido **não executado**: a infraestrutura de leitura existe (LibraryPage + SongReaderPage + bundle_store + restauração), mas o ensaio da ADR-0009 não rodou — e o alpha que o dono pediu em 2026-12-13 é o da **banda inteira**, em *Alpha da banda* (acima). Constava `[x]` até 2026-12-13; a ADR-0021 já registrava essa dívida.
- [x] Dados sobrevivem a fechar e reabrir o app (bundle restaurado). `main()` verifica se há biblioteca salva e abre na `LibraryPage` em vez da `HomeScreen` de exemplo.

### R1-D · Piloto automatizado e release (portão final, ADR-0010)
**Objetivo:** provar a release em ambiente controlado, sem depender de calendário de igreja.
- [x] Piloto automatizado na VM Windows + OBS: projeção carregada por Browser Source, cifra aberta, projetada e navegada por seção — `scripts/piloto-obs.sh` prova o render dentro do OBS e a troca de seção mudando o pixel. **Aberto:** o app sobreviver a fechar/reabrir. A transposição dentro do OBS (a projeção não mostra acorde, então transpor não muda o pixel; é provada em `scripts/e2e-web.sh` e nos testes Rust) foi replanejada para a [E-013](epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md), depois da V1, por ADR-0061 (2026-12-19).
- [x] Duas rodadas consecutivas simuladas (substituem os "dois cultos" como espera) — o roteiro roda as duas e compara o hash do pixel entre elas.
- [x] Nenhuma perda de dados, crash bloqueante ou falha de projeção: 2 testes de piloto (leitor → projetar → avançar/voltar 1 seção; navegar 3 seções sem perder estado), 54 testes Flutter, 187 Rust — todos verdes.
- [x] pt-BR, en-US e es-419 revisados por falantes nativos — em paralelo, não como portão de calendário. **Fechado em 2026-12-13 por aceite do dono** sobre a revisão feita por agente ([guia](runbooks/2026-12-13-revisao-nativa-l10n.md)): **não há leitura de falante nativo de en-US nem de es-419 registrada**; 104 valores corrigidos nos ARBs e os 12 julgamentos de conteúdo decididos pelo dono no mesmo dia.
- [x] MusicXML e ATEX — **entregues no R1.1** (partwise/timewise, MXL, backup/forward; ATEX/GPIF, 128 testes). O escopo de formatos da ADR-0002 permanece integral (ADR-0005 rejeitada).

**Depois da release:** o uso ao vivo em culto acontece e realimenta a próxima release; **não** bloqueia a publicação.

**Depois da release · alvos desktop (2026-11-22, [ADR-0015](adr/0015-alvos-desktop-e-tela-de-palco-por-url.md) aceita):** Windows, macOS e Linux, porque tecladista usa notebook. A tela de palco é **view por URL** (`?palco=`) — o mesmo endereço serve navegador da TV, segunda janela do desktop e Browser Source —, então a segunda tela não exige multi-janela. Ordem: Windows → Linux → macOS (notarização do macOS é o custo mais alto e o menor alcance). Não entra na R1.

**Prévia de telas em mock (2026-11-30, [ADR-0024](adr/0024-previa-de-telas-em-mock.md) aceita; [E-004](epics/E-004-previa-navegavel-das-telas.md)):** o brief de frontend (2026-11-30) ampliou o inventário para **11 famílias de telas** ([ADR-0023](adr/0023-inventario-de-telas-e-navegacao.md) — **aceita em 2026-12-01**; substitui a ADR-0020). A prévia navegável — todas as famílias com dados de exemplo, no idioma visual do brief — foi entregue como artefato **descartável** (`flutter run -t lib/main_preview.dart`); a **l10n (F7) fechou em 2026-12-13** (aceite do dono) e a **revisão F8.1 fechou em 2026-12-11**; a **F8.2** (remover do mock o que a tela real já cobre) segue aberta nas famílias que dependem de E-006/R3 (banda, palco, workstation, FOH) e nos eixos do Ajustes ainda sem produto.

**Validação R1:** unitária, regressiva, exploratória e acessibilidade em todo push; E2E por alpha assistido (R1-C) e, no fim, piloto automatizado (R1-D).

---

## 🌐 R2 · Banda Conectada
**Objetivo:** Sincronização de estado e comunicação entre músicos.
**Portão de Entrada:** Spike S4 (Matrix e Push no iOS).
**Decisão estrutural:** [ADR-0022](adr/0022-identidade-sincronizacao-e-backup.md) — **aceita em 2026-12-11**; a sessão ao vivo da LAN segue a [ADR-0035](adr/0035-sessao-ao-vivo-na-lan.md), também aceita e com o transporte **entregue e medido** (broadcast).
**Contrato de UX e aceite do palco conectado:** [E-006](epics/E-006-palco-conectado.md) — telas de Banda P2P/Agenda-sync do brief e os números do checklist do dono (ACK < 2 ms, failover < 800 ms, modo avião).
**Fila:** **4º na ordem de execução vigente** (acima). **Estado (2026-12-17):** a **sessão LAN** (líder → seguidores, ACK) está entregue, medida no Mac × VM Windows 11 com o app nas duas pontas (unicast, 2026-12-14) e com os três defeitos de sessão fechados (`f7fbddc`, `fc978bd`); o **pareamento por QR, o cofre, a aprovação e a leitura cifrada** foram entregues (ADR-0037, fatias A–E) e o **enviar à banda** está provado em loopback (ADR-0039, 2026-12-15). **Não começaram:** Matrix/Iroh, chat, Trust & Safety e a identidade/perfil do músico dependente da ADR-0038; o S4 só barra Matrix/Push; aparelhos físicos, Bluetooth (S7) e Wi-Fi com isolamento (S8) seguem pendentes (D2). O que entra no alpha da banda está em *Alpha da banda* (acima).

### Etapas:
1. **Identidade:** Perfis, chaves de dispositivo e convites por QR Code.
2. **Sincronização:** Agenda, escalas e setlists via Matrix/Iroh.
3. **Comunicação:** Chat mínimo (texto e salas) integrado ao fluxo de ensaio.
4. **Trust & Safety:** Sistema de denúncia e lista de bloqueio assinada.

---

## ⏱️ R3 · Palco ao Vivo
**Objetivo:** Regência em tempo real e sincronia de palco.
**Portão de Entrada:** Spike S2 (Sincronia de Tempo/Bateria).
**Contrato de UX:** [E-006](epics/E-006-palco-conectado.md) — cues [1]–[6], ACK, Master Clock, workstation e FOH (telas do brief).
**Fila:** compartilha a **E-006** (4º na ordem de execução vigente, acima); o portão de entrada é o spike S2. **Prioridade (2026-12-19, [ADR-0061](adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)):** R3 e fases relacionadas (E-006 F3 e F4.1/F4.4) ficam **à frente** da [E-013](epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md) (OpenLyrics+OBS, pós-V1; a projeção bilíngue F4.2 foi migrada para lá em 2026-12-22) e dos dependentes; o alpha da banda não muda. **Estado (2026-12-17):** Master Clock, cues e FOH **não começaram** (E-006 F3 e F4); o que existe é a autonomia local do músico (F2.6) e a sessão LAN cifrada/pareada (F5.17–F5.19).

### Etapas:
1. **Stage Clock:** Maestro manual, Sync de Start e auto-scroll por compasso.
2. **Regência:** Transições litúrgicas e avisos (cues) via rede LAN efêmera.
3. **Integração OBS:** Controle remoto via `obs-websocket` — **movida para a [E-013](epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md) (pending, depois da V1) pela ADR-0061; não é mais etapa ativa da R3.**
4. **Painel FOH:** Interface para o técnico de som.

---

## 🧠 R4 · Motor MIR (Music Information Retrieval)
**Objetivo:** Automação de cifras e tablaturas via análise de áudio.
**Portão de Entrada:** Spikes S1 (MIR on-device), S2 e S3 (Identidade da Obra).
**Integração ao app:** [E-005](epics/E-005-integracao-do-motor-no-app.md) — importação de áudio, stems, estudo e a letra do usuário até a tela (o mapa de integração está no épico).
**Fila:** **1º na ordem de execução vigente** (acima) — o motor existe por CLI; a E-005 o leva ao app. A etapa 5 (registro do evento) é a [E-001](epics/E-001-registro-do-evento-e-alinhamento-metrico.md) (**3º**).

> **Primeiro incremento entregue (2026-11-21, ADR-0011):** dinâmica (EBU R128, contraprovada contra o `ffmpeg`), andamento, acordes e estrutura — **DSP puro, sem modelo**, aberto por decisão do dono como instrumento de trabalho e **fora do portão da R1**. O portão de entrada acima segue valendo para a parte com ML (stems, letra, tablatura).
>
> **Segundo incremento (2026-11-21, ADR-0012 aceita em 2026-11-21):** a **letra** entra na cifra por fonte declarada (texto do usuário ou corpus de domínio público) e é **alinhada ao áudio** por frases vocais; os acordes caem sobre a sílaba. O provedor "oficial" de letra é pago e proíbe armazenar o texto; o app usa fonte declarada do usuário, corpus de domínio público e ASR local (ADR-0012; provedor licenciado não foi integrado).
>
> **Camada de dados do corpus (2026-11-21, `scripts/verificar_fichas.py`):** as fichas do hinário carregam o **`lyrics_scope`** (se a letra pode ser exibida: `public_domain`, `licensed`, `none`) e o **vínculo `obra_original`** (ficha cujo texto é a fonte da tradução brasileira). O verificador valida as duas colunas contra o corpus de domínio público e o dicionário de variantes; o vínculo impede que uma tradução seja lida como obra independente. É o que sustenta a decisão de letra no app — sem `lyrics_scope` declarado, a ficha não pode exibir letra.
>
> **Link, playlist e áudio (2026-11-22, [ADR-0013](adr/0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md) aceita):** o link entra como **referência** (identidade da obra e do fonograma) e a playlist como **lista de referências**; o áudio continua vindo do usuário. Spotify não tem caminho de áudio — sem endpoint, e a quota estendida só aceita organização desde 15/05/2025 — e o YouTube proíbe isolar o áudio pela via oficial ("separate, isolate, or modify the audio or video components", Developer Policies). O produto **não baixa de provedor nenhum**. A etapa 4 fica dividida: **link → identidade da obra** é implementável agora; **→ cifra** exige o áudio do usuário.
>
> **Análise harmônica (2026-11-22, [ADR-0014](adr/0014-analise-harmonica-pos-extracao.md) aceita):** centro tonal por perfil no eixo de quintas, afinamento global, terça decidida pela **melodia** (F0), baixo por compasso para a **inversão** e região harmônica separada da seção timbrística. Resolve como causa comum a inversão, a terça fraca e a tensão — e **não** depende de stems: a nota anterior, que exigia baixo isolado, era hipótese, não medição.

> **Separação de bateria (2026-11-24, [ADR-0017](adr/0017-separacao-de-bateria-por-modelo.md) aceita):** a medida de metro falha porque **a bateria não está separada** — medido: quatro variantes do offset caixa×bumbo, nenhuma separou `3/4` de `6/8`, porque a banda de 30–110 Hz carrega o **baixo** e porque bumbo e caixa batem juntos no tempo 1. Proposta: **`htdemucs_6s` em ONNX por `ort`**, **MIT**, **52,4 MB medidos**, com o STFT no motor. É o **primeiro modelo** do motor — o aceite depende da decisão do dono sobre o portão e da confirmação da licença **dos pesos**.
>
> **Identidade de instrumento (2026-11-29; atualizado em 2026-12-24 — épico [E-002](epics/E-002-identidade-de-instrumento.md) **congelado**, sem pendência de gravação):** a pergunta “**qual instrumento toca**” foi aberta e fechada **dentro do E-001** (F3–F7) com **cinco reprovações medidas** — coincidência de onsets lê **textura**, planicidade lê **pureza tonal** (o pad de teclado é o mais puro de todos, **abaixo** das cordas), centroide lê **registro** e a fatia 3–6 kHz lê **produção**; o **controle perfeito** (136 loops isolados da mesma biblioteca) mostrou **sobreposição em todos os eixos** e que o **rótulo da biblioteca é de arranjo** (`String Synth`, `String Pad`). ⇒ “qual instrumento” exige **modelo de material**; a **ADR-0019** foi aceita quanto à direção (2026-11-29, emendas de 2026-12-06 e 2026-12-12), o material de violão/guitarra/piano foi medido e o **descritor de material v2 (pitch-free, nos onsets do app) está integrado ao app com 97,83% OOF**, gate de mix e abstenção; a identidade segue com limites declarados (DI brilhante, violão/guitarra). **Sem pendência de gravação (2026-12-24):** o dono decidiu em 2026-12-18 que o material existente é suficiente — as **36 tomadas do plano de coleta** das cordas ([runbook](runbooks/2026-12-12-gravacao-das-cordas.md)) não serão exigidas; a calibração aço×nylon foi encerrada em 2026-12-19 e o épico está **congelado**. A validação externa/C5 segue registrada como limite declarado, sem fila ativa. **Entregue ainda:** a **textura de naipe** (linha de seção × bloco de acorde) e a **detecção de cauda**. Ver [PENDING](PENDING.md) (Frente do motor MIR / E-002).
>
> **Módulo stems + pecas (entregue 2026-11-24):** `crates/mir_engine/src/stems.rs` carrega `drums.wav` e produz análise comparativa (mix × stem de bateria). `crates/mir_engine/src/pecas.rs` identifica peças individuais (bumbo, caixa, chimbau, surdo, tom, prato) por banda de frequência + decaimento. CLI `--stems <dir>` ativa a análise. **221 testes.**
>
> **O caso do jazz: 5/4 pela harmonia, sem bateria (2026-11-29) — e os casos de aceite guardados.** O dono trouxe *Take Five* na versão do **Kenny Banks Jr** (gospel-jazz, **piano solo** — a igreja toca jazz) com a exigência: *“descubra as mudanças de compasso sem você ter referência com uma bateria.. é piano puro”*. Medido em 2026-11-29: `COMPASSOS` era `[2, 3, 4]`, então um 5/4 era **impossível por construção** (no sintético saía 4 batidas, margem 0,058 — frágil); com o **5 na lista**, sai **5 batidas com margem 0,070 contra 4 batidas**, e quem decide é o **`perfil_harmonico`** — a mudança de harmonia concentrada no tempo 1 —, que **não depende de bumbo nenhum**. **Atualização (2026-12-17):** o A.4 arbitrou a oitava do cinco e a `GradeRitmica`/partitura polifônica produziu a primeira notação de *Take Five* real (224 compassos de 5/4, BPM 166,7, 2130 notas; ver PENDING e ADR-0041/0042). **Nota de notação, decidida nesta sessão:** o denominador de um compasso é a **figura de nota** (2/4/8/16/32) — `7/5` **não existe**, e o parser passou a **recusá-lo com a razão e com a saída** (`7/8`).
>
> **Referências de estudo guardadas** (pela [ADR-0013](adr/0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md): *o link entra como referência, sempre*; o áudio é do usuário e o produto **não baixa de provedor nenhum**):
> - ***Take Five* — Kenny Banks Jr. — 2019 American Pianists Awards:** <https://www.youtube.com/watch?v=WmGFM0j-fus>
> - **playlist “Modern jazz piano”** (o material de estudo do dono): <https://youtube.com/playlist?list=PL5l-azVhi7jqdYAPqvpY7cV0HqrsMD_t7>
>
> **O que esses casos exigem quando o motor amadurecer:** gerar a **partitura/cifra** de *Take Five* — o **5/4**, as **mudanças de compasso por seção** e a grade com duração — a partir de **piano solo**, onde a leitura forte do metro (bumbo × caixa) **cala**. É o pior caso do motor e o melhor teste dele.
>
> **O caso da categoria "Alternados": *Our Film*, de Tigran Hamasyan (2026-11-29).** O dono levou o teste ao extremo de propósito — *“com jazz e rock progressivo e até música experimental… é o que calibra e demonstra até onde conseguimos chegar”*. A obra é de **Tigran Hamasyan**, o pianista da **modulação métrica** e dos compassos aditivos (5/4, 7/8, 9/8): na taxonomia dos oito compassos ela é **exatamente a categoria “Alternados”** — a lacuna nº 1 que esta casa deixou em aberto, porque o motor publica **uma grade por música**.
>
> **Medido (versão ao vivo, Trio, Spoleto Jazz Festival):** 83,3 bpm · **E♭** (2ª Ab) · compasso lido **3** — conf 0,046, **margem 0,025** · **`grade_confiavel: False`** · aviso de nível **razão 1.50 (o composto)**. ⇒ **O motor não publicou grade nenhuma — e num material assim isso é o acerto: ele sabe que não sabe.** E mediu a **introdução** com precisão: **42,4 s** a energia 0,30, um **vamp sustentado de IV (`Abmaj7` por ~20 s)** com a **tônica (`Ebmaj7`) chegando só aos 34,8 s** — a “diferença sutil, mas medível” que o dono apontou, virada em número.
>
> **A prova de fora (15 faixas) refutou a previsão da casa:** as métricas de bateria desta sessão foram desenhadas e refutadas em 14 faixas (1 jazz · 8 rock · 5 pop/congregacional) e medidas depois nesta 15ª, que nunca viram. A previsão — “cai no lado jazz/pop” — **caiu**: a peça aterrissou no **extremo do rock** (mínimo da caixa no ciclo **0,024**, igual ao `Better`; razão CV **1,10**), e **as duas famílias concordaram**. ⇒ **A “caixa que não escolhe onde bater” é propriedade do ARRANJO (o backbeat), não do gênero** — o *Anthropology* mediu plano **por não ter backbeat**, não por ser jazz.

> **GAP motor MIR (itens 1-4, corrigido 2026-11-24):** 1) formato ChordPro é válido e roundtripa — erro de medição no script; 2) super-segmentação corrigida (fator 1.5→2.0, cosseno 0.9→0.95); 3) tonalidade com segunda opção + alerta `DECISÃO FRÁGIL`; 4) título das tags ID3/MP4 via Symphonia, com fallback para nome do arquivo. **Item 5 (compasso) permanece aberto — depende da ADR-0017.**

### Etapas:
1. **Análise Local:** Áudio $\rightarrow$ Acordes, Tom e Compasso (Desktop primeiro). *Acordes e andamento entregues; **tom por perfil de tonalidade** desde 2026-11-22 (ADR-0014, bloco 1). Compasso: a **barra em segundos** e o **acento por instrumento** (bumbo/caixa/chimbau, com `backbeat()`) entregues em 2026-11-22; a **`GradeRitmica` (ADR-0042) passou a testar 6 batidas** (0362/0276/0091) com trade-off declarado em `0071`/`0751` e o golden do Harmonix mede batida/downbeat (2026-12-17); o `Compasso` legado segue no gate de notação.*
2. **Geração Automática:** Tablaturas e partituras via inferência ONNX. ***Entregue em 2026-12-15/17:** `notation_bundle` (MusicXML/GPIF escritores e leitores), `mir_engine::notacao` (cifra com grade + linha do baixo, com abstenção) e a **partitura polifônica de piano com Basic Pitch** (`nmp.onnx` com sha256, ponte e `ScorePage`; ADR-0041), validada em gabaritos de amostras; o peso/orçamento de memória e o gate de performance/mix seguem declarados. A base de bateria de 2026-11-22 (bumbo/caixa por banda; caixa×chimbau exige decaimento) segue como vocabulário de futura escrita de bateria; ver [insight](insights/2026-11-22-faixas-de-hz-da-bateria.md).*
3. **Auto-Maestro:** Sugestão de dinâmica e formação baseada no áudio. *Curva de LUFS do áudio inteiro entregue; por instrumento depende dos stems.*
4. **Resolução de Links:** Link de streaming $\rightarrow$ Identidade da Obra $\rightarrow$ Cifra. *Fora do repositório: o áudio é obtido fora do app, por decisão do dono.*
5. **Registro do Evento e Alinhamento Métrico:** a gravação sai **rotulada por trecho** (`letra` · `fala/oração` · `improviso/melisma` · `congregação` · `outro idioma`) e **nada é descartado**; a letra ganha **tempo** e vira **figura rítmica**; as palavras se casam com os **tempos fortes** do compasso; e o motor **avisa** quando a letra fornecida parece incompleta. *Frente em [E-001](epics/E-001-registro-do-evento-e-alinhamento-metrico.md) — proposta, com o medido e o não-medido separados.*

---

## 🌍 R5 · Rede Global e Lojas
**Objetivo:** Distribuição pública, indexação global e monetização.
**Portão de Entrada:** Spike S6 (Backend do Índice Global).
**Estado (2026-12-22):** iniciado pela [E-014](epics/E-014-rede-global-e-lojas.md) por decisão do dono (*"Comece a atacar R5, começando pela pipeline"*): **P1 entregue e validado no GitHub Actions** — [ADR-0064](adr/0064-pipeline-de-release-manual-no-github-actions.md), workflow `workflow_dispatch` em runners **GitHub-hosted** gerou o rascunho do Release `v0.1.0-alpha.1` com Android APK, iOS zip sem codesign, macOS DMG arm64, Windows instalador e Linux tar.gz (todos com `.sha256` conferido). **P2 em andamento:** Windows pelo SignPath Foundation ([ADR-0065](adr/0065-assinatura-windows-via-signpath-foundation.md); política e workflow prontos, aguardando aplicação/aprovação e release pública) e Android assinado por secrets `ANDROID_*` (APK+AAB; secrets recriados pelo script `scripts/configurar-release.sh android`, dispatch `51184098776` verde com APK + AAB assinados no rascunho e `.sha256` conferidos); Apple (Mac/iOS) adiado por decisão do dono. **P3 em andamento:** WIF do Google Play configurado pelo script `scripts/configurar-release.sh google-wif` (pool `github-actions`, provider `github`, `roles/iam.workloadIdentityUser`, variáveis `GOOGLE_PLAY_*`, sem chave JSON; runbook [configurar-wif-google-play.md](runbooks/configurar-wif-google-play.md)); conta de serviço ativada no Play Console; upload manual do `.aab` implementado em `.github/workflows/play-publish.yml` + `scripts/release/publicar_google_play.py` (padrão rascunho na faixa interna; runbook [publicar-google-play.md](runbooks/publicar-google-play.md)); upload executado no run `51196023580` (verde; rascunho `versionCode 1` na faixa `internal`); ficha da Play pronta em `store/google-play/` (ícone 512×512, gráfico 1024×500, 9 capturas de telefone 1080×1920 — onboarding, ajustes e início entre elas —, 7 capturas de PC/telas grandes 1920×1080, descrições e alt texts; ícones de marca das plataformas atualizados — 2026-12-22) e Política de Privacidade v1.1 em `docs/legal/politica-de-privacidade.md` (link público já na `main` do `origin`); faltam revisar/liberar no Play Console, declarações de conteúdo/privacidade/termo e primeira liberação de produção. **v0.1.0-alpha.2 (2026-12-23):** bump para reconstruir Linux, Windows e macOS com os ícones de marca atuais (run `51235558521` verde; três artefatos + `.sha256` no rascunho); Play mantida em `versionCode 1 (0.1.0-alpha.1)`; macOS sem notarização por decisão do dono; SignPath aguardando publicação de release pública/aplicação/configuração (passo a passo no runbook). **2026-12-24:** tag realinhada para `8b50e7fa`; run `51485328983` verde refez o rascunho `v0.1.0-alpha.2` com as cinco plataformas (Android APK+AAB assinados, iOS zip sem assinatura, macOS dmg ad-hoc, Windows setup sem Authenticode, Linux tar.gz; 12 assets); run `51488610379` verde liberou o `versionCode 2 (0.1.0-alpha.2)` na faixa `internal` da Google Play (`release_status=completed`). Seguem pendentes a publicação do rascunho no GitHub, SignPath, notarização macOS, IPA/TestFlight e as declarações/primeira liberação de produção no Play Console. Índice global (P4) segue com o dono/credenciais.

### Etapas:
1. **Índice Harmônico:** Busca global de mapas harmônicos via ID canônico.
2. **Lojas:** Publicação oficial na App Store, Google Play e F-Droid.
3. **Backup:** Sincronização opcional com Drive/OneDrive.
4. **L10n Expandida:** Faixas 2 (regionais) e 3 (comunidade).

---

## 🛠️ Matriz de Validação Global
Para cada etapa, aplica-se o seguinte rigor:
- **Funcional:** Testes unitários e de integração cobrindo 100% dos casos de uso.
- **Regressivo:** Snapshots de UI (Golden Tests) e tabelas de referência musical.
- **Exploratório:** Testes de estresse, limites de memória e casos de borda.
- **Acessibilidade:** Contraste WCAG, alvos de toque $\ge 48\text{px}$ e Screen Readers.
- **E2E:** Fluxos completos do usuário em dispositivos de referência.

**Execução:** o pipeline local (`./scripts/ci-local.sh`) roda a matriz antes de cada push; o Actions cobre PRs em ambiente limpo e o agendamento semanal detecta *drift* de dependências (ADR-0004).

