# ADR-0026 — Afinador por corda: estimador de pitch para afinação (e o limite contra a identidade)

Status: **Aceito** pelo dono em 2026-12-01 (escolha explícita do escopo do F5.1 nesta sessão).
Repositórios/contratos afetados: `kentron-music` — `crates/mir_engine` (motor) e `crates/kentron_ffi` (ponte).
Emenda: **ADR-0019** (delimita o escopo — o rastreador de pitch por identidade **continua bloqueado**).

## Contexto

O épico [E-005](../epics/E-005-integracao-do-motor-no-app.md) F5.1 pede o **pitch monitor por corda** (Hz/cent) e o dicionário por instrumento/afinação, e o critério de saída é duro: *"afinação medida de gravação real bate com o afinador de referência dentro de ±5 cents; senão, **não sai**"*.

O motor hoje entrega **só a afinação global** — `spectrum::desvio_de_afinacao` (mediana do desvio dos picos, ±0,5 semitom), publicada como `Report::afinacao_cents`. Não há leitura **por corda**: a 82,4 Hz (E2), o bin da STFT de 4096 vale ~10,8 Hz — mais largo que um semitom —, então a resolução de pico não sustenta ±5 cents na corda grave.

A **ADR-0019** decidiu que o motor ganharia um **rastreador de pitch** (F0 contínuo + segmentação de nota) para responder *"qual instrumento"* — e o deixou **bloqueado por material** (biblioteca real com sala/microfones). O F5.1 **não** é identidade de instrumento: é **afinação**. São perguntas distintas, e o dono escolheu implementar o estimador **por corda** agora.

## Decisão

1. **O motor ganha um estimador de pitch por corda, escopado à AFINAÇÃO.** Ele **não** reabre a identidade de instrumento (ADR-0019 §1/§2 seguem valendo): o estimador mede **o desvio de cada corda ao alvo**, não afirma família nem instrumento.
2. **Método:** autocorrelação com **interpolação parabólica** do pico (a mesma de `structure`/`percussao`), com a **busca de lag restrita a uma janela em torno do alvo** (± ~1,5 semitom) — é o que evita o erro de oitava que já derrubou três estimadores (ADR-0019 §Consequências). Mediana por corda ao longo dos quadros; **abstenção** quando não há periodicidade (o motor não inventa corda).
3. **O catálogo de afinações é DADO, não código do motor.** O motor recebe **frequências-alvo**; os nomes, as notas e as posições (shapes) vivem na apresentação. O motor mede; a tela rotula.
4. **Aceite (medível, com controles):** ±5 cents contra referência — (a) **tom sintético** na frequência exata de cada corda (E2…E4) e **detunado** de propósito; (b) **corda dedilhada sintética** (série harmônica com decaimento); (c) **gravação real** — o global cruzado com leitura independente, e o por-corda com **abstenção** onde o mix não isola as cordas. **Reprovou o critério, não sai.**
5. **Fora de escopo:** pitch monitor em **tempo real** (o épico já o exclui) e a identidade de instrumento (ADR-0019).

## Consequências

**Ganhos:** o critério da F5 vira verificável (número, não opinião); a tela do Dicionário ganha dado real; e a medição **global** — que já existia — passa a ser **relatada junto** da por-corda, dando o cruzamento que o aceite pede.

**Custos e riscos assumidos:**
- **Mais um caminho de pitch no motor** (dívida declarada): a ADR-0019 avisou que três estimadores caíram — a barra de verificação é **controle de resposta conhecida antes de qualquer leitura**, e é o que o aceite exige.
- **O por-corda depende de material que isole a corda.** Num mix (as gravações de música do dono) a leitura **abstém** — o que é resultado legítimo, não falha. A leitura fina por corda pressupõe uma gravação do **instrumento** (uma corda por vez ou acorde exposto).
- **A identidade de instrumento segue bloqueada** — nada aqui a destrava.

## Referências e evolução

- **Épico:** [E-005](../epics/E-005-integracao-do-motor-no-app.md) F5.1.
- **Emenda:** [ADR-0019](0019-identidade-de-instrumento.md) (identidade × afinação).
- **Precedentes:** [ADR-0011](0011-mir-primeiro-incremento-de-analise-de-audio.md) (MIR) · [ADR-0014](0014-analise-harmonica-pos-extracao.md) (melodia por classe — **preservada**).
- **Implementação:** `crates/mir_engine/src/afinacao.rs` (+ ponte e tela). Evidência no `CHANGELOG` e no `CONCLUSION`.
