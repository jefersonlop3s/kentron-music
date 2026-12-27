# ADR-0070: Portão e escopo do alpha da banda (ensaio em LAN real, Wi-Fi no pareamento)

**Status**: **Aceita pelo dono em 2026-12-24** (respostas 1–8 às perguntas da E-006/alpha respondidas no chat nesta data)
**Emenda 1 (decisão do dono, 2026-12-25):** *"Faz total sentido também. Recomendado"*. O §7 vale até o fim do alpha. Depois dele, a primeira tela pergunta o que a pessoa veio fazer, e “Entrar na minha banda” é a primeira resposta. A declaração de licença ([ADR-0012](0012-letra-fonte-alinhamento-e-limites.md)) continua e passa a acompanhar a primeira importação. E-016, F3.1.
**Emenda 2 (decisão do dono, 2026-12-26):** *"podemos trabalhar a F3.1. prossiga com ela também"*. A emenda 1 deixa de esperar o fim do alpha: a primeira tela por propósito entra já, e o §7 deixa de valer. As respostas são “Entrar na minha banda”, “Montar meu repertório”, “Criar uma banda” e “Trazer um backup”, e todas são possíveis desde a primeira abertura. O resto do escopo do alpha (§1 a §6 e §8) não muda.
**Data**: 2026-12-24
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-006 · Palco conectado](../epics/E-006-palco-conectado.md)
**Emenda / relaciona-se com:** [ADR-0009](0009-portao-inicial-da-r1-alpha-antes-do-piloto.md) e [ADR-0021](0021-estagios-de-entrega-build-alpha-release.md) (portão do alpha), [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (Bluetooth fora do alpha; Wi-Fi no pareamento), [ADR-0038](0038-funcao-do-musico-perfil-evento-e-lider.md) (líder presente por formação/administração, detalhes depois), [ADR-0061](0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md) (projeção Holyrics/OBS fora do alpha)

## Contexto

O mapa do alpha da banda ([ROADMAP · Alpha da banda](../ROADMAP.md), [E-006 · F5](../epics/E-006-palco-conectado.md)) tinha decisões do dono em aberto que impediam fechar o escopo e agendar o ensaio: D2 (aparelhos da banda), D3 (escopo da sessão no alpha), D4 (aceite formal do portão), Bluetooth (exigência original da ADR-0037), câmera do QR em aparelho físico, mapeamento do líder presente, o que entra na primeira abertura (F5.10) e a prova com dois aparelhos. O dono respondeu às oito perguntas em 2026-12-24; esta ADR registra as respostas e o que permanece aberto.

## Decisão

1. **D2 — Aparelhos e testadores (respondida).** O dono listou como aparelhos da banda: **Xiaomi Redmi 9T**, **Xiaomi Redmi Note 10s**, **Xiaomi Redmi Note 11**, **iPhone 8**, **Motorola Moto Edge 50 Neo**, notebook **Lenovo (AMD Ryzen 5 5500, 20 GB, Windows 11 Pro ou 10 — não é do dono)**, **MacBook Air M5** e **MacBook Air M1** (os dois MacBooks são do dono). Como **testers**: **Xiaomi Redmi Note 14**, **Blackview Tab 16** e **Samsung M55**. O pacote Android (`arm64-v8a`) e o macOS são os caminhos já existentes. **iPhone 8:** alvo por **sideload**; todo teste de iOS é **local no simulador** e **o que o simulador registrar de pronto é o aceitável**; o dono não deseja reescrever parte do código para compatibilidade iOS (resposta de 2026-12-24).
2. **D4 — Portão do alpha (aceita; critério confirmado em "Ok" de 2026-12-24).** O dono **aceita** que o portão do alpha da banda seja o **ensaio assistido com a banda inteira em LAN real**, a realizar **em breve** (sem data marcada). Critérios iniciais: os números do checklist R1-D (**ACK < 2 ms** e **seguidor aplica em < 200 ms**); o dono considera o ACK < 2 ms difícil na rede e diz que **até 270 ms** é aceitável, com expectativa de média em LAN entre **7 ms e 35 ms** (experiência do dono, não medição atual do app). O valor medido no ensaio será registrado; a medição atual do app (Motorola líder × macOS seguidor, LAN real) ficou com mudanças p95 ~116 ms e RTT mediano ~6,5 ms. O dono confirmou o critério ("Ok").
3. **D3 — Escopo do alpha (respondida).** No alpha a banda precisa de **cifra e tom**; **não haverá projeção em Holyrics nem em OBS** no momento (mantém a ADR-0061, E-013 pós-V1). **Master Clock/cues (F3) e FOH (F4.4)** podem ser adiantados **se possível**, mas **não são obrigatórios para a V1**. Seção da cifra dentro da música (F5.5) e projeção seguindo o líder (F5.6) não foram pedidas para o alpha; ficam para depois.
4. **Bluetooth (respondida).** O dono deixa o **Wi-Fi** como transporte do pareamento agora; **iPhone, quando compatível, segue 100% Wi-Fi**; Android **pode ter a opção Bluetooth depois**, mas **não é obrigatório agora**. O Bluetooth (F5.13/spike S7) sai do portão do alpha.
5. **QR pela câmera (respondida).** O dono confirma que **já validou a câmera lendo o QR entre o Mac (gerando o QR) e o Moto Edge (entrando na banda)**. O texto do convite colado continua como alternativa.
6. **Líder presente (parcial).** Para abrir a votação do âncora/desempatar e para o mapeamento automático, o dono escolheu **B: a pessoa marcada como líder/administração na formação local**; os detalhes da liderança plural (ADR-0038) serão tratados "no momento apropriado" (frente E-012).
7. **Primeira abertura — F5.10 (fechada; valeu até a emenda 2, de 2026-12-26).** O dono concorda que o mínimo é **Onboarding + Importar repertório/planilha + Restaurar backup**, sem outros atalhos por enquanto.
8. **Prova com dois aparelhos (encaminhada).** O dono tem outro celular, mas **não acessível no momento**; vai ver com **familiares** um aparelho para o teste de dois celulares + Wi-Fi. A prova física com dois aparelhos e Wi-Fi com isolamento de clientes fica a agendar.

## Consequências

- **Ganho:** o portão deixa de estar "à espera de aceite"; o ensaio com a banda é o marco combinado, e o escopo do alpha fica restrito ao que importa (cifra, tom, sessão Wi-Fi e pareamento já validado).
- **Custo / risco assumido:** o critério numérico do ACK ficou entre a referência de 2 ms e a tolerância prática de 270 ms; o primeiro ensaio precisa registrar o medido e fechar a regra com o dono. O iPhone 8 listado como aparelho da banda ainda não tem caminho de distribuição iOS; não é prometido no alpha até essa definição.
- **Dívida declarada:** Bluetooth sai do alpha (volta como opção Android se o dono quiser depois); Master Clock/cues/FOH continuam possíveis, mas não são portão; a liderança plural completa (ADR-0038, nove pontos) e o detalhamento do líder presente ficam para a frente E-012.
- **Não muda:** a decisão de projeção Holyrics/OBS já fora da V1 (ADR-0061), o acesso por Wi-Fi do pareamento/sessão cifrada já entregue e os critérios do portão final da R1-D (ADR-0010).

## O que fica aberto

- **iPhone 8 / iOS:** **decidido em 2026-12-24** — iPhone 8 é alvo por **sideload**; todo teste de iOS é **local no simulador** e o que o simulador registrar de pronto é o aceitável; **sem reescrita de compatibilidade iOS** por decisão do dono. O passo técnico de gerar/instalar o sideload pode ficar para depois, sem virar bloqueio de qualidade do alpha.
- **Número final do ACK no ensaio:** o dono confirmou ("Ok") o critério registrado — referência 2 ms/200 ms, tolerância prática ~270 ms e expectativa de 7–35 ms em LAN; registrar mediana/p95 no ensaio e fechar o teto com o medido.
- **Agenda do ensaio e do segundo aparelho:** o dono confirmou ("Ok") que o ensaio será em breve e que verá com familiares o segundo Android.
- **Detalhes da liderança (ADR-0038):** respondidos em 2026-12-27 ([ADR-0038](0038-funcao-do-musico-perfil-evento-e-lider.md), emenda 2). Para o alpha continua valendo o líder indicado na formação/administração local.

## Referências

- [E-006 · Palco conectado](../epics/E-006-palco-conectado.md) — mapa do alpha e subtarefas F5.
- [ROADMAP](../ROADMAP.md) — seções "Alpha da banda" e "Decisões do dono que destravam o alpha".
- [runbook do ensaio do alpha](../runbooks/2026-12-15-ensaio-do-alpha-da-banda.md) — roteiro e números.
- [ADR-0009](0009-portao-inicial-da-r1-alpha-antes-do-piloto.md), [ADR-0010](0010-piloto-automatizado-antes-do-uso-ao-vivo.md), [ADR-0021](0021-estagios-de-entrega-build-alpha-release.md) — estágios e portões.
- [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), [ADR-0038](0038-funcao-do-musico-perfil-evento-e-lider.md), [ADR-0061](0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md), [ADR-0069](0069-votacao-de-emergencia-do-ancora-restrita-a-candidatos-com-copia.md).
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a Fase 0 prepara o ensaio, e a resposta 10 do dono virou a emenda 1 (primeira tela por propósito, depois do alpha). Vínculo de 2026-12-25.
