# As cifras que o músico usa como referência — validação do motor e o detector de tríades (2026-12-16)

**Origem:** o dono mandou comparar a cifra entregue pelo motor com as referências
que a igreja/músico usa (`cifras.com.br`; também `bananacifras`, `CifraClub`,
Hillsong original) e disse: *"enquanto as cifras forem entregues erroneamente,
não temos um produto."* O trecho citado foi a **ponte** de *Tudo é Teu* (Aline
Barros) e o **refrão** (perdendo trocas de acorde).

## Referências (sem letra no repositório)

- Cifras usadas pela igreja: <https://www.cifras.com.br/cifra/aline-barros/tudo-e-teu>
  (impressão: `/imprimir`), tom **G**.
- Outras versões comparadas: `bananacifras` (mesma harmonia simples),
  `CifraClub` (tem **Am** em vez de **Em** na última linha do refrão) e o original
  Hillsong (*Take It All*): <https://www.cifraclub.com/hillsong-united/take-it-all/>,
  <https://www.cifraclub.com/hillsong-music-australia/take-it-all/>.
- Só a **harmonia** (acordes + tempos aproximados, sem letra) foi codificada em
  `tools/bench/referencias/`:
  - `tudo_e_teu.json` (cifras.com.br), `tudo_e_teu_cifraclub.json` (última
    linha do refrão `Am–C`) e `tudo_e_teu_banana.json` (`Am–Am`);
  - `hillsong_take_it_all_youtube_estudio.json` (áudio
    <https://www.youtube.com/watch?v=X2QXwm1zJ6g>, 197,3 s) e
    `hillsong_take_it_all_youtube_live_miami.json` (áudio
    <https://www.youtube.com/watch?v=pjt0t3MJ230>, 254,6 s), ambos derivados
    da cifra em **B** (<https://www.cifraclub.com/hillsong-music-australia/take-it-all/>);
    a versão em **G** (<https://www.cifraclub.com/hillsong-united/take-it-all/>)
    é a mesma harmonia com capotraste 4 (`G+4=B`, `D+4=F#`, `Em+4=G#m`,
    `Am+4=C#m`), e o validador aceita `transposicao_semitons`/`--transpor`.
- Tempos de seção/linha foram alinhados ao áudio pelo ASR (whisper medium);
  dentro de cada linha com dois (ou três) acordes a divisão é igual —
  aproximação declarada (a divisão não é exata como a posição na sílaba).

## Instrumento de validação

`tools/bench/validar_cifras.py --referencia <json> --relatorio <mir --json>`
mede por trecho de referência e reporta, além de `raiz`/`básico`:
`centro` (acorde no meio do trecho — imune à divisão aproximada da linha),
`maioria` (acorde que mais ocupa o trecho) e `sequência` por seção (LCS entre a
ordem colapsada de acordes da referência e a do motor), com a sequência de cada
lado impressa ao lado. A normalização usa a mesma regra de nome pelo tom da
cifra entregue; potência/sus/dim continuam contando como `outro` na qualidade.
`--transpor N` (ou `"transposicao_semitons": N` no JSON) transpõe os acordes da
referência para comparar cifras escritas em forma de capotraste com o tom que o
motor entrega.

## Diagnóstico no motor antigo

*Tudo é Teu*, 138,7 s avaliados (sem o solo instrumental) contra a referência
`cifras.com.br`:

| métrica | motor antigo |
|---|---|
| básico (raiz + tríade) | **46,0 %** |
| centro | 46,5 % |
| maioria | 55,5 % |
| sequência (LCS/seção) | **55,3 %** |
| ponte 1 / ponte 2 (sequência) | 35 % / 47 % |
| refrão 1..3 (sequência) | 71 / 57 / 62 % |

O motor antigo escolhia `G5` (96 s), `Gsus2`, `Asus2`, `Dsus4`, `Bm7`,
`Asus4` num mix onde a cifra lê `G`, `D`, `Em`/`Am`, `C`. **A causa medida é o
template**: no mix, o template de duas notas (`G5`) ou de quatro (`Bm7`) vence
o de três; notas de voz/arranjo trocam root/qualidade. Na ponte, o motor antigo
devolvia `G5/Asus4`/`Gdim` no lugar de `Am–Em–D–C`.

## O que mudou no motor

`chords::detect_triades(&Chroma, tonica, menor)` (em `crates/mir_engine/src/chords.rs`),
usado em `analyze` **quando o tom é confiante** (perfil Krumhansl–Schmuckler
com correlação ≥ 0,72 e margem ≥ 0,08; independente dos acordes):

1. **Vocabulário de tríades** — 24 tríades maiores/menores; a tríade diatônica
   do tom leva um bônus de **0,10** (empréstimo como `Fm` em C continua
   possível quando o croma o sustenta; testado em unidade).
2. **Blocos de ~0,10 s** com média do croma normalizada e cosseno contra o
   template da tríade.
3. **Viterbi com bônus de permanência 0,8** — o acorde dura e troca quando a
   harmonia muda, não a cada pico de voz; produz os `ChordSegment` já no formato
   do relatório.
4. Sem tom confiante (ou sem energia/candidato), cai no detector genérico
   anterior (`detect_com_melodia`), que continua no código e nos testes.

O `detect_com_melodia` não foi apagado: o **modo avançado**/experimentos ainda
podem usá-lo; a limitação declarada é que o caminho confiante por tom agora
entrega tríades simples (sem extensões/cores; a próxima iteração deve recolocar
a cor como avançado em cima de uma raiz correta, não antes dela).

## Resultado medido em *Tudo é Teu*

A primeira rodada media 151,5 s porque incluía `refrao4` (169,4–182,2 s), que
depois se mostrou **solo instrumental alucinado pelo ASR** (ver abaixo e §
"Validação nos áudios dos links"). Com o trecho removido (138,7 s avaliados):

| métrica | motor antigo | motor novo (24 tríades) |
|---|---|---|
| básico (raiz + tríade) | 46,0 % | **70,2 %** |
| centro | 46,5 % | **74,2 %** |
| maioria | 55,5 % | **74,2 %** |
| sequência (LCS/seção) | 55,3 % | **83,3 %** |
| ponte 2 (sequência) | 47,1 % | **100,0 %** |
| ponte 1 (sequência) | 35,3 % | **90,9 %** |
| verso 1 (sequência) | 50,0 % | **100,0 %** |
| refrão 1/2/3 (sequência) | 71/57/62 % | **80/75/80 %** |

Comparação com as outras cifras (mesmo relatório novo, 138,7 s):

| referência | básico | centro | sequência |
|---|---:|---:|---:|
| cifras.com.br (`Em–C` no fim do refrão) | 70,2 % | 74,2 % | 83,3 % |
| CifraClub (`Am–C`) | 76,0 % | 81,7 % | 88,0 % |
| bananacifras (`Am–Am`) | **80,9 %** | **86,6 %** | **91,3 %** |

O motor diz `Am` na última linha do refrão, não `Em`; o **baixo medido no
relatório é A2 (80,1–83,3 s)** e confirma `Am`. As três cifras concordam em
`G D Em C G D Am`; só divergem no último acorde (cifras.com.br usa `Em` e
`C`, CifraClub usa `C`, bananacifras usa `Am`). Nesse ponto o motor dá razão
a CifraClub/bananacifras e a `cifras.com.br` é a que diverge do áudio.

Sequência depois (bananacifras):
- **ponte 2**: `Am Em D C` ×2 → motor idêntico (**100 %**);
- **ponte 1**: referência `Am Em D C Am Em D Am Em D C G` → motor
  `Am Em D C Am Em D Am C G` (perdeu `Em D` no meio da 3ª linha; 90,9 %);
- **refrão**: `G D Em C G D Am` (o motor não separa o último `Am/C` quando
  há troca; `G D Em C G D Am` foi lido 7/8 e o `C` final ficou curto);
- **versos**: `G` em 100 % do verso 1; verso 2 `G Bm Em C` (o `Bm` extra em
  66–68 s é resíduo do trecho de ponte do verso).

## Validação nos áudios dos links — Hillsong *Take It All*

Baixados localmente (fora do repositório) e analisados com o mesmo
`mir --json`:

- **Estúdio** — `X2QXwm1zJ6g`, 197,3 s. Tom do motor **B**
  (Krumhansl corr 0,89 / margem 0,29).
- **Ao vivo (Miami)** — `pjt0t3MJ230`, 254,6 s. Tom do motor **B**
  (corr 0,79 / margem 0,12).

A cifra em B do CifraClub (`hillsong-music-australia`) tem coro
`B F# G#m E B F# C#m`, ponte `C#m G#m F# E C#m G#m F# C#m G#m F# E B` e
versos `B … B G#m / G#m E`; a cifra em G (`hillsong-united`, capotraste 4) é a
mesma coisa transposta. Depois de corrigir a referência contra o áudio
(trechos que o ASR do arquivo inteiro alucinou/arranjo divergente — ver
abaixo):

| áudio | s avaliados | básico | centro | sequência |
|---|---:|---:|---:|---:|
| estúdio | 130,8 | 57,8 % | 57,3 % | 72,4 % |
| ao vivo | 111,6 | **73,1 %** | **79,0 %** | **82,0 %** |

Por seção no **ao vivo**, os coros 2–6 saem quase inteiros:
`B F# G#m E B F# C#m` com **83,6–90,1 % de básico**, centro 85,7–100 % e
sequência 93,3–100 % (refrao4 = 100 % de sequência e centro). Os versos ficam
em 65–68 % de básico (o motor acrescenta `D#m`/`A#m` onde a cifra pede `B`,
`G#m`, `E`); pontes 36,7–60,9 % de básico com sequência 56–91 %. No
**estúdio**, coros 1–3 em 56–59 % de básico / 80 % de sequência (o motor lê
`D#m` no fim do coro onde a cifra pede `C#m` e alonga `B`), versos 83–85 % de
básico; o coro 145,3–158,1 s foi **excluído da avaliação** porque o arranjo
do estúdio segura um **pedal de B** (baixo em ~122 Hz do início ao fim) sob
o refrão, enquanto a cifra pede `B–F#–G#m–E–B–F#–C#m` — divergência de
arranjo, não erro do detector.

O que resta de erro no Hillsong: confusão entre relativa menor (`D#m`/`A#m` no
lugar de `B`/`G#m`/`C#m`), sobretudo em versos e no último acorde do coro; a
ponte tem tempo de linha apertado (divisão aproximada do ASR) e o motor perde
trocas rápidas. O coro — o que mais importa na cifra de uso — está alinhado.

## O que ainda não bate / o que o áudio ensinou

1. **O trecho 169–182 s de *Tudo é Teu* não é refrão esparso: é solo.** O ASR
   do arquivo inteiro alucinava ali o refrão (e por isso eu tinha codificado
   `refrao4` com `G D Em C`). Rodando o ASR **só na janela 166–186 s**, ele
   devolve `[Música]`; a energia de grave (40–250 Hz) cai ~24× (0,107 →
   0,0044) e a linha melódica é monofônica — é solo de guitarra/teclado. O
   `refrao4` foi removido da referência (e do comparativo); o motor ler
   `G/Bm` ali é a linha do solo, não perda de harmonia do refrão. O mesmo
   aconteceu ao vivo no Hillsong: o ASR do arquivo inteiro inventava um refrão
   em 20,3–45,0 s, mas o ASR isolado só ouve introdução/“Take it out!”.
2. **O que se espera da cifra (aprendizado das referências):** vocabulário de
   **tríades simples** (o `G5/sus/Bm7` do detector antigo não existe nas
   cifras), progressão diatônica do tom, sem letra armazenada; quando o áudio
   e a cifra divergem, a divergência pode ser do **arranjo** (pedal de B no
   estúdio do Hillsong), do **ASR** (alucinação em solo) ou da **cifra**
   (`Em` do cifras.com.br contra `Am` do áudio em *Tudo é Teu*). O validador
   deixa isso visível em vez de esconder numa média.
3. **Timing de referência é aproximado**: a divisão igual dentro da linha erra
   por 0,3–1,5 s (no estúdio do Hillsong chega a derrubar `centro`), por isso
   a leitura conjunta de `básico`, `centro`/`maioria` e `sequência`.
4. **Extensões/cores**: o caminho de tom confiante devolve só tríades; o
   `acorde_avancado` fica igual ao simples. Recolocar extensões em cima da
   raiz correta (com evidência de sustentação) fica para o próximo corte.
5. **Fixture dourada atualizada**: `cantar_quatro_frases` agora sai `C/G/Am/F`
   (os blocos reais do sintético) em vez de `C/G/Am/F/Fm`; a prova de Flutter
   só exige `C` e `F` e a posição do acorde — o teste dourado de Rust foi
   regerado com `MIR_ATUALIZAR_FIXTURE=1`.
6. **Hillsong original agora tem áudio e referência temporal** (os dois links
   acima), mas a referência é aproximada e a cifra em G/B diverge em detalhes;
   ficam declarados os trechos excluídos (solo deles e arranjo em pedal de B).

## Provas

- `tools/bench/validar_cifras.py` rodado contra o relatório antigo
  (`/tmp/tudo_teu.json`) e o novo (`/tmp/tudo_teu_v3.json`) nas três variantes
  de *Tudo é Teu* — números acima; `--transpor 4` testado contra a referência
  transpota -4 e deu o mesmo resultado.
- Teste novo `chords::tests::o_detector_de_triades_segue_a_harmonia_e_preserva_emprestimo`
  (C maior → F menor em C, empréstimo preservado).
- `mir_engine`: **305** testes totais (2 ignorados), clippy `-D warnings`, fmt
  limpos; fixture dourada regenerada e teste de fixture 5/5.
- ASR isolado 155–225 s e 166–186 s de *Tudo é Teu* (whisper medium); ASR
  isolado 10–50 s do Hillsong ao vivo; ASR 130–165 s do estúdio; energia de
  grave 40–250 Hz do *Tudo é Teu* (0,107 em 130–143 s × 0,0044 em 174–182 s).

## Desdobramento (2026-12-16)

Os erros restantes são majoritariamente de **fronteira/expressão** (73–76% dos
segundos errados são o acorde vizinho da referência; o acerto por terços no
Hillsong ao vivo cai 84,4→79,0→54,0%), e a literatura mostra que ataque não é
fronteira (nota de passagem/arpejo), que beat-synchronous puro erra acordes no
tempo 3/`3&` e que a cozinha deve ancorar o relógio. A pesquisa completa está
em [tempo expressivo e repertório popular](2026-12-16-tempo-expressivo-repertorio-popular-pesquisa.md)
e a decisão estrutural proposta em
[ADR-0042](../adr/0042-tempo-expressivo-e-repertorio-popular.md) (aceita
pelo dono em 2026-12-16; F1–F3 implantadas). Com a nova grade expressiva e o
detector em tatum, a mesma régua passa a medir 71,1–81,7% de básico em *Tudo
é Teu* (conforme a cifra), 58,1% no Hillsong estúdio e **75,0% no ao vivo**
(85,1% de sequência, coros 2–6 em 83,6–90,9% de básico); detalhes na nota de
execução da ADR e no PENDING.
