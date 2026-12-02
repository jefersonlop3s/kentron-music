# GAP: o compasso **e o andamento** não são indicáveis pelo usuário

**Data:** 2026-12-02
**Origem:** Uso real do dono: *"a função principal que é o usuário indicar o andamento se 3/4, 4/4 ou 6/8 está totalmente sem essa feature"*; e, em 2026-12-02: *"já é previsto bpm ser dobrado ou não"*
**Severidade:** **Alta** — sem o compasso certo o metrônomo, o loop por barra e a grade mentem; e o BPM lido pode vir **dobrado ou pela metade**, o que inverte a sensação do pulso
**Status:** **entregue em parte (2026-12-02)** — seletor, grade da cifra e persistência; faltam clique e ×2/÷2 do BPM

---

## O que existe hoje

- O **motor** decide o compasso (`Compasso::leitura`, com `confiavel` e `aviso_de_nivel`) e a tela mostra a decisão — ou a abstenção ("o motor não decidiu").
- O `StudyPage` recebe `compassoS`/`batidas` do chamador (análise salva) e desenha o metrônomo; **não há como o usuário trocar**.
- A tela de importação exibia "3/4 (o motor não decidiu)" (corrigido: sem decisão confiável, mostra só a abstenção).
- O `{time:}` do ChordPro existe no formato; nada o edita.

## O que falta (decisão de produto já tomada pelo dono)

1. **Seletor visível** (Motor · 3/4 · 4/4 · 6/8) no import e/ou no Estudo, com a escolha **mandando** no metrônomo e na grade — o motor propõe, o usuário decide.
2. **Persistência na obra:** gravar em `{time:}` (notação) e ler de volta ao abrir; se o usuário trocar, reescrever o `{time:}` sem tocar na versão/gravação.
3. **Efeito no clique:** `gerar_click` usa `compassoS`/`batidas`; a escolha precisa alimentá-lo (e regenerar o click).
4. **Casos 3/4, 4/4 e 6/8** medidos com gravações reais do dono — inclusive o caso em que o motor erra e o usuário corrige.
5. **O andamento também é indicável — com ×2 e ÷2** (decisão do dono, 2026-12-02: *"já é previsto bpm ser dobrado ou não"*). O motor erra a **ordem de grandeza** do tempo com frequência (leu **146 BPM** em *Faz Chover*, contra a sensação de ~76): o usuário precisa poder **dobrar** ou **dividir por 2** com um toque, além de corrigir o número. O pulso do Estudo passa a seguir o **valor do usuário**, não o do motor; a persistência é na obra (um `{tempo:}` editado, não o da análise).
6. **Um só lugar para os dois:** compasso e andamento são a mesma pergunta — "como esta música anda?" — e devem ser corrigidos juntos, na mesma tela, com a mesma persistência.

## Por que ele destrava a cifra

O dono (2026-12-02): *"pra resolver este GAP é onde entra o compasso"*. A cifra
só vira leitura musical quando o acorde cai na **cabeça do tempo**, e para isso o
motor precisa da **grade** (barra e batida em segundos). O quantizador existe
(`sheet::acordes_na_grade`), mas ele **só age quando `grade_confiavel()`** — e na
gravação em que o dono testou o motor **não decidiu** o compasso. Sem o usuário
poder indicar 3/4, 4/4 ou 6/8, a cifra continua densa e inútil nesse material.
**Os dois GAPs são um:** cifra na cabeça do tempo ⇐ compasso indicável.

## Entregue em 2026-12-02

- **Seletor** na importação (motor · 3/4 · 4/4 · 6/8). A escolha **manda na
  grade** da cifra: `forcar_compasso` põe barra/batida a partir do BPM e do
  compasso (`barra = 60/bpm × numerador × 4/denominador`), com `Compasso::forcado`
  — a grade do usuário vale mesmo sem margem do motor.
- **Medido na gravação do dono** (*Agnus Dei*, 144 BPM, letra fornecida): com o
  motor, a cifra sai densa (`[Fsus2]Santo, [Am7]San[C5]to`); **com 4/4 indicado**,
  sai na batida (`[Fsus2]Santo, Santo` / `[Fsus2]É o Senhor, Deus Poderoso` /
  `[F]Digno de louvor…`).
- **Persistência:** o `{time: 4/4}` vai na cifra gerada, e a cifra **passa a ser
  salva na obra** (antes vivia só na tela de importação) — o leitor e o Estudo
  desenham a mesma. O Estudo mostra `144 BPM · 4/4` quando o compasso é conhecido.
- **Falta:** o clique (regenerar com o compasso indicado), **×2/÷2** do BPM
  (item 5) e a conferência do dono nos três compassos.

## O que a tela faz hoje (2026-12-02)

O Estudo mostra **um pulso regular + o BPM lido** e **não desenha as batidas do compasso** (as bolinhas afirmavam 3/4, 4/4 ou 6/8 sem poder). O número exibido é a **leitura do motor**, inclusive quando ela vem dobrada — o que é honesto, mas ainda não é corrigível.

## Por que não foi feito antes

F3.3 entregou o metrônomo **no compasso do motor**; a possibilidade de o usuário indicar o compasso não estava no contrato da fase. É requisito novo do dono (2026-12-02) e entra como fase própria.

## O que **não** se afirma

- Que a decisão do motor esteja errada nesta gravação: não foi comparada com uma referência humana. O que se afirma é que **não há como corrigir** quando ela erra.
- Que 146 BPM em *Faz Chover* seja exatamente o dobro do tempo sentido: a leitura foi registrada na tela, a sensação de metade é do dono e **não medida**. Por isso a correção é **oferecida** (×2/÷2), não imposta.
