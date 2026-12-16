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
  `tools/bench/referencias/tudo_e_teu.json` e na variante
  `tudo_e_teu_cifraclub.json`. Tempos de seção foram alinhados ao CD pelo ASR
  (whisper medium); dentro de cada linha os acordes são divididos em partes
  iguais — aproximação declarada (a divisão não é exata como a posição na
  sílaba).

## Instrumento de validação

`tools/bench/validar_cifras.py --referencia <json> --relatorio <mir --json>`
mede por trecho de referência e reporta, além de `raiz`/`básico`:
`centro` (acorde no meio do trecho — imune à divisão aproximada da linha),
`maioria` (acorde que mais ocupa o trecho) e `sequência` por seção (LCS entre a
ordem colapsada de acordes da referência e a do motor), com a sequência de cada
lado impressa ao lado. A normalização usa a mesma regra de nome pelo tom da
cifra entregue; potência/sus/dim continuam contando como `outro` na qualidade.

## Diagnóstico no motor antigo

*Tudo é Teu*, 151,5 s avaliados contra a referência `cifras.com.br`:

| métrica | motor antigo |
|---|---|
| básico (raiz + tríade) | **45,0 %** |
| centro | 45,6 % |
| maioria | 53,8 % |
| sequência (LCS/seção) | **54,3 %** |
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

## Resultado medido

Contra `cifras.com.br` (151,5 s; referência oficial de uso):

| métrica | antes | depois |
|---|---|---|
| básico | 45,0 % | **66,1 %** |
| centro | 45,6 % | **69,8 %** |
| maioria | 53,8 % | **69,8 %** |
| sequência (LCS/seção) | 54,3 % | **79,4 %** |
| ponte 2 (sequência) | 47,1 % | **100,0 %** |
| ponte 1 (sequência) | 35,3 % | **90,9 %** |
| verso 1 (sequência) | 50,0 % | **100,0 %** |
| refrão 1/2/3 (sequência) | 71/57/62 % | **80/75/80 %** |

Contra a variante `CifraClub` (que usa `Am` na última linha do refrão):
**71,4 % básico · 76,6 % centro · 83,7 % sequência**; refrão 1/2/3 em
**93/88/93 %** de sequência. A divergência entre sites (`Em/C` × `Am/C`) é real:
o áudio em várias ocasiões prediz `Am`, não `Em` — o motor aproxima-se da versão
CifraClub nessa linha; a referência usada pela igreja (cifras.com.br) tem `Em`.

Sequência depois (cifras.com.br):
- **ponte 1** referência `Am Em D C Am Em D Am Em D C G` → motor
  `Am Em D C Am Em D Am C G` (perdeu `Em D` no meio da 3ª linha; 90,9 %);
- **ponte 2**: idêntica `Am Em D C Am Em D Am Em D C G` (**100 %**);
- **refrão**: `G D Em C G D Am` (ou `Am G` na volta) — correta até a última
  linha, onde falta `C` e/ou o `Em/C` é lido `Am`;
- **versos**: `G` em 100 % do verso 1; verso 2 `G Bm Em C` (o `Bm` extra em
  66–68 s é resíduo do trecho de ponte do verso).

## O que ainda não bate (declarado)

1. **Seção esparsa/breakdown (169,4–182,2 s)**: o instrumento grave some
   (energia 40–250 Hz cai ~20–50×), o croma fica dominado por voz/guitarra e o
   motor lê `G/Bm`; a referência ainda pede `G D Em C` (21 % de básico nesse
   trecho). É o mesmo "refrão perde notas na extração" do dono, e pede
   tratamento de seção esparsa (memória de progressão/estrutura ou modelo de
   voz separado), não um novo limiar de template.
2. **Timing de referência aproximado**: a divisão igual dentro da linha erra
   por 0,3–0,5 s; o `centro`/`maioria` e a sequência mostram que a ordem dos
   acordes está melhor do que a taxa por quadro sugere.
3. **Divergência entre sites**: `Em` × `Am` no refrão; o motor não tem como
   acertar os dois ao mesmo tempo — a referência de uso do dono é `cifras.com.br`,
   mas o áudio medido às vezes concorda com o `CifraClub` (e a CifraClub tem
   `Am` no texto que o dono mostrou).
4. **Extensões/cores**: o caminho de tom confiante devolve só tríades; o
   `acorde_avancado` fica igual ao simples. Recolocar extensões em cima da raiz
   correta (com evidência de sustentação) fica para o próximo corte.
5. **Fixture dourada atualizada**: `cantar_quatro_frases` agora sai `C/G/Am/F`
   (os blocos reais do sintético) em vez de `C/G/Am/F/Fm`; a prova de Flutter
   só exige `C` e `F` e a posição do acorde — o teste dourado de Rust foi
   regerado com `MIR_ATUALIZAR_FIXTURE=1`.
6. **Hillsong original** (*Take It All*) ainda sem áudio/referência temporal
   codificada localmente; os links ficam registrados no JSON de referência.

## Provas

- `tools/bench/validar_cifras.py` rodado contra o relatório antigo
  (`/tmp/tudo_teu.json`) e o novo (`/tmp/tudo_teu_v2.json`) — números acima.
- Teste novo `chords::tests::o_detector_de_triades_segue_a_harmonia_e_preserva_emprestimo`
  (C maior → F menor em C, empréstimo preservado).
- `mir_engine`: **305** testes totais (2 ignorados), clippy `-D warnings`, fmt
  limpos; fixture dourada regenerada e teste de fixture 5/5.
