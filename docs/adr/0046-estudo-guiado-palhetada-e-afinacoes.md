# ADR-0046: Estudo guiado — palhetada no pulso do metrônomo e afinações à vista (Drop D e DADGAD)

**Atualização 2026-12-18 (ADR-0047):** os `ChoiceChip`s de afinação foram substituídos por um seletor compacto (`estudo-afinacao`), mantendo as quatro opções e o mesmo recálculo pelo motor; ver [ADR-0047](0047-estudo-guiado-controles-compactos.md).

**Atualização 2026-12-25 ([ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md), emenda 1):** a palhetada sai do cabeçalho fixo (§2) e passa a aparecer para quem a ligar nos ajustes do Estudo, quando o player descer (E-016, F4.1). Padrões e sincronia não mudam.
**Status**: **Aceito pelo dono em 2026-12-18** ("Prossiga nas próximas etapas" e "E mostre acordes em Drop D, DADGAD também", na sequência da ADR-0044/ADR-0045). Implementado.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) (Estudo guiado e o tempo do player), [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md) (visões do bloco de acordes), [ADR-0026](0026-afinador-por-corda.md) (afinações e dicionário) e [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F3).

## Contexto

Depois da primeira fatia do Estudo guiado (acorde ativo, diagramas, auto-rolagem e contagem — ADR-0044) e do teclado/ocultar (ADR-0045), o músico pediu duas coisas na continuação:

1. **praticar a palhetada junto com o pulso** — a referência de estudo que o dono trouxe mostra o padrão de palhetada marcando o golpe no tempo; o nosso Estudo já tem o pulso, o clique, o loop A–B e o BPM que manda na velocidade;
2. **ver os acordes em Drop D e DADGAD** — o motor (`dicionario_de_acordes`/`kAfinacoes`) já sabe desenhar as quatro afinações (E standard, E♭, Drop D, DADGAD), mas na tela do Estudo elas estavam escondidas num `DropdownButton` que só mostrava a selecionada; não era evidente que Drop D e DADGAD existiam ali.

O padrão de palhetada não é uma leitura do áudio: o motor não detecta palhetada. É um guia de prática **escolhido pelo músico**, sem catálogo externo, e por isso precisa ser apresentado como tal — não como um dado da gravação.

## Decisão

### 1. As quatro afinações ficam à vista no bloco de acordes

Na visão **Violão**, o seletor de afinação virou uma fileira de `ChoiceChip`s com todas as `kAfinacoes` (`E standard`, `Meio tom abaixo (E♭)`, `Drop D`, `DADGAD / open`), cada uma com `Key('estudo-afinacao-<id>')`. Escolher uma chama o mesmo `_mudouAfinacao` de antes e refaz o desenho pelo motor; a chave identifica já o id da afinação. Em **Teclado** e **Ocultar** a fileira continua ausente, como os demais seletores do violão.

- O capotraste continua no `DropdownButton` (`0–7`), porque é um ajuste numérico e não uma escolha de catálogo.
- Nenhuma mudança no motor, na ponte ou no significado das posições: a tela só torna visíveis as opções que o motor já recebia.
- Testes de tela conferem que `Drop D` e `DADGAD / open` aparecem, que o motor é chamado com a abertura da afinação (Drop D começa em D2 ≈ 73,416 Hz; DADGAD termina em D4 ≈ 293,665 Hz) e que a volta ao violão depois de teclado/ocultar mantém a fileira disponível.

### 2. Palhetada: padrões locais em meios pulsos, sincronizados ao tempo do player

Novo `apps/kentron_app/lib/src/stage/palhetada_do_estudo.dart`:

- **`batidasDePalhetada(time)`** lê o numerador de `{time}` (`4/4` → 4, `3/4` → 3, `6/8` → 6; `null`/inválido → `null`). Sem compasso legível, a faixa usa **4 pulsos** e mostra `studyStrumNoMeter` ("Sem compasso conhecido: padrão em 4 pulsos") — não afirma um compasso que a obra não trouxe, como a contagem da ADR-0044.
- **Grade**: cada pulso tem **dois espaços** (tempo e contratempo), então um compasso de `n` pulsos tem `2n` espaços. `PadraoDePalhetada` é `{id, golpes}` com `GolpeDePalhetada?` (`paraBaixo`, `paraCima`, `null` = pausa).
- **Catálogo local** (`padroesDePalhetada(pulsos)`): `down` (para baixo em cada pulso, contratempos em pausa), `alternate` (baixo/cima alternado em todos os espaços) e, para 3, 4 e 6 pulsos, `syncopated` (`D · D U · U D U` para 4; `D · D U D U` para 3; o equivalente repetido em 6). Para outros numeradores ficam só os dois primeiros — o catálogo é do estudo, não do motor, e o músico escolhe o padrão no `DropdownButton` (`estudo-palhetada-padrao`).
- **Sincronia**: `indiceDoGolpe(posicao, bpm, espacos)` = `floor(segundos_de_mídia × bpm_detectado / 60 × 2) mod espaços`. Usa o BPM **detectado** com a posição de mídia porque o time-stretch do player escala a posição: o pulso visual acompanha o BPM pedido (×2, ÷2, ±BPM) sem uma segunda fórmula. A faixa só acende o golpe quando `tocando`; parada não há destaque. O golpe atual recebe `Key('palhetada-ativa')`; cada espaço tem `Key('palhetada-slot-i')` e as pausas mostram um traço.
- **Lugar**: a faixa fica no cabeçalho fixo do `StudyPage` (abaixo de agora × depois), e só aparece quando há BPM (`widget.bpm != null`), pois sem andamento não há pulso a acompanhar. O padrão escolhido é estado local da tela (não persiste entre aberturas).
- **O que não existe**: não há som de palhetada, nem detecção de palhetada no áudio, nem atribuição de padrão por música/seção na gravação; a tela não desenha um acento de compasso que o motor não decidiu. A–B, clique, loop e velocidade não mudam.

## Consequências

**Ganhos**

- O músico vê as quatro afinações sem abrir um menu e escolhe Drop D/DADGAD em um toque; o motor continua sendo quem decide as posições e a abstenção.
- A prática de palhetada acompanha o mesmo pulso do metrônomo e do agora × depois, com três padrões comuns e a possibilidade de pausa no contratempo; o padrão é escolha explícita do músico, não uma inferência.
- Sem compasso, a tela avisa que o guia é de 4 pulsos em vez de fingir 4/4; sem BPM, não aparece.

**Custos e limites declarados**

- A palhetada é **guia visual**, não som: não há clique de palhetada nem áudio sintetizado; o som fica para depois, se o ouvido do dono pedir (e não é requisito desta fatia).
- O padrão não é salvo por obra/seção e não persiste ao fechar o Estudo; o padrão escolhido começa em "Para baixo".
- O catálogo cobre 3, 4 e 6 pulsos para o padrão sincopado; em outros numeradores ficam "Para baixo" e "Alternado". O compasso vem do `{time}` da cifra; a tela não mede o compasso.
- O destaque segue a posição de mídia que o player publica (e não um relógio de 5 ms como o clique audível); em BPM muito rápido o stream do `just_audio` (~200 ms) pode agrupar dois espaços — limite declarado, sem mudar o motor.
- A fileira de afinações ocupa mais altura que o dropdown; em tela pequena ela quebra em linhas, como o resto do estudo.

## Validação exigida (e feita)

- **Unitários:** `palhetada_do_estudo_test.dart` (3 de lógica: numerador, catálogo 3/4/6/5 e meios pulsos; 2 de tela: golpe atual/troca para alternado e parado/3-4/sem compasso) e `estudo_guiado_test.dart` (inalterado).
- **Widget:** `study_page_test.dart` — o teste de afinação agora usa os chips e confere `Drop D` (73,416 Hz) e `DADGAD` (293,665 Hz) e que eles somem em teclado/ocultar e voltam no violão; novo teste da palhetada confere ausência de destaque parado, destaque no slot 0 ao tocar e no slot 1 a 250 ms/120 BPM.
- **Mutações:** forçar `_mudouAfinacao(0)` reprova o teste de DADGAD; deixar a palhetada acesa com `tocando=false` reprova o teste de tela; remover o fator `× 2` de `indiceDoGolpe` reprova os testes de meios pulsos. Restaurados, os testes passam.
- **Plataforma:** `integration_test/estudo_guiado_plataforma_test.dart` passou em Android 16 (API 36, emulador `kentron`) e iOS 27.2 (simulador iPhone 18 Pro) com a ponte Rust real; novos passos conferem `Palhetada` e `palhetada-ativa`, Drop D e DADGAD, e geram capturas `estudo-guiado-06-drop-d` e `estudo-guiado-07-dadgad` (mais as anteriores `01`–`05`). Dispositivos virtuais encerrados por `scripts/encerrar-dispositivos.sh` (`adb devices`/`simctl list devices booted` vazios).
- **Suíte/gates:** `flutter analyze` limpo; suíte Flutter **910 verdes (5 pulados)**; `scripts/ci-local.sh` completo verde.

## Referências

- [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md) · [ADR-0026](0026-afinador-por-corda.md)
- [E-005 · Integração do motor no app](../epics/E-005-integracao-do-motor-no-app.md)
- [Insight da execução](../insights/2026-12-18-estudo-guiado-palhetada-e-afinacoes.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a resposta 8 do dono muda o lugar da palhetada do §2; ver a atualização de 2026-12-25 no topo.
