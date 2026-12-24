# E-002 · Identidade de instrumento (qual instrumento toca)

**Aberto em 2026-11-29 por decisão do dono** — *“registre para um futuro e seguimos… deixamos um épico próprio de melhoria com ADR própria no futuro.”* A frente foi **aberta e fechada dentro do E-001** (seções F3–F7) com **cinco reprovações medidas**; este épico guarda **o que ficou provado**, **o material que fecha** e **a decisão (ADR) que falta**.

**Triagem de 2026-12-19:** **congelado** — a calibração aço×nylon foi encerrada pelo dono em 2026-12-19 (nylon e aço = violão; limiar 0,45 e assets mantidos) e o material de Berlim segue inexistente; não é fila ativa. O que estava aberto/registrado foi marcado no [PENDING](../PENDING.md). **Estado em 2026-12-24:** **sem pendência de gravação** — decisão do dono (2026-12-18): o material existente é suficiente; as 36 tomadas controladas do roteiro não serão exigidas. O item de material correspondente no PENDING foi fechado em 2026-12-24.

## Medição de 2026-12-08 — o que os timbres importados decidem

Com `piano_C4`, `violao_C4`, `violao_C6`, `orgao_C4` e `metal_C4`:

- **Espectro não separa o par:** piano e violão dão **centroide 423 × 413 Hz**,
  flatness 0 nos dois, harmonicidade 0,91 nos dois. Nenhuma feature espectral
  distingue os dois na mesma nota.
- **Envelope separa:** em 100 ms o piano retém **0,83** da energia de pico e o
  violão **0,31**; em 300 ms, 0,43 × 0,15. Órgão e guitarra com efeito formam
  uma terceira classe — sustentados (0,88–0,95) com ataque lento (440–700 ms).
- **Nos stems corrigidos**, a vizinhança espectral é ambígua (o próprio vocal cai
  perto de uma amostra de violão), porque um stem é polifônico: falta **envelope
  por nota** (segmentar onsets) para decidir.
- **Consequência para o épico:** timbre define **identidade e abstenção** de um
  stem já separado, e serve de **supervisão** a um separador multi-target. Ele
  **não separa o mix** — features descrevem fonte isolada. O material atual (5
  amostras, uma nota cada) serve para demonstrar a margem, não para validar
  classificador.

### O envelope por nota — mede a ARTICULAÇÃO (implementado e testado)

`mir_engine::identidade` mede onset → pico → retenção em +100/+300 ms, com
abstenção a menos de 0,04 da fronteira e filtro de **notas isoladas** (≥350 ms).
As classes descrevem o **envelope** (`Curto`, `Medio`, `Sustentado`,
`Percussivo`, `Indefinido`).

- **Passa:** as 5 amostras importadas (piano → `Medio` 0,83/0,43; violão →
  `Curto` 0,31/0,15; órgão/metal → `Sustentado` ≥0,88) e o stem de bateria
  (**28 de 39 `Percussivo`**).
- **Reprova fora da amostra:** a escala real de violão (13 notas de ~2 s) cai
  `Medio` em 11 de 13.
- **Experimento controlado (SampleTank 4, o MESMO piano):** *legato* → **12 de 13
  `Medio`**; *staccato* → **13 de 13 `Curto`**. O mesmo instrumento muda de classe
  com a articulação — está provado que o decaimento **não** identifica
  instrumento.
- **Nos stems** não fecha: guitarra do *Tudo é Teu* dá 8 medio / 6 sustentado /
  2 curto (vazamento guitarra↔piano, 0,27).
- **Transiente de ataque (2026-12-08):** testado como discriminador, **não
  separa** — o piano de biblioteca é o *mais limpo* (flatness 0,0004) e o violão
  cru o mais ruidoso (0,035; até 0,07 na escala). A feature mede **produção**
  (biblioteca × gravação crua), não instrumento; e a direção é oposta à intuição.
  Para testar (inclusive a hipótese do dono de que o martelo se destaca nos
  extremos) é preciso as duas classes na **mesma cadeia** — mesmo mic, sala e
  ganho, com o SampleTank saindo pelo alto-falante.
- **Transiente na MESMA cadeia (2026-12-08, o avanço):** piano do SampleTank
  **pelo alto-falante + microfone do notebook** × violão **no mesmo microfone**.
  A **flatness do ataque** (0–20 ms) separa em todos os registros comparáveis:
  piano ≤ 0,0022 × violão 0,0048–0,045 (**C4: 88×**; C3: 12×). E **sobrevive aos
  stems**: `piano` 0,0013 × `guitar` 0,0275 (20×). Mas o **vocal** também cai do
  lado ruidoso (0,0078) — a feature mede **ataque tonal × ataque ruidoso**, o que
  basta para separar piano de guitarra entre stems e **não** para dizer
  "guitarra". **Acorde não funciona** (dedo 0,0918 × palheta 0,0686): a medida é
  de nota isolada. Falta **piano acústico cru** no mesmo mic (o SampleTank é
  biblioteca) para tirar o confundidor de produção.
- **Uso real (2026-12-08, sete reels):** o piano solo em celular mantém a
  feature (0,0001, 146 notas). O piso de ruído **não** pode ser estimado por
  percentil de RMS em música contínua (o primeiro veredito, "inutilizável", era
  **erro de método**); pelo **mínimo espectral** as sete gravações têm SNR
  **10,9–24,8 dB** e todas são usáveis. Flatness mediana: **piano acústico real (alemão de cauda, gravação do filho)
  0,0017** (junto da biblioteca), **violões 0,0043**, **guitarra 0,0104**,
  **órgão 0,0210**; a mistura piano+violão (0,0390) não se atribui. A ordem
  piano < violões < guitarra < órgão é estável, mas **por nota há sobreposição**
  (p90 do piano 0,0047 > p10 dos violões 0,0011): vale a **mediana do
  arquivo/stem**, com faixa de abstenção 0,0028–0,0035. Falta **mais de um
  arquivo por classe** para virar constante.
- **Gate: indeterminado para guitarra (2026-12-08, 2ª correção).** O reel novo
  tem **backtrack**, o `PTT` tem voz e o "Guitarras…" tem loop — **toda** a
  evidência de guitarra é **mix**, e o conteúdo do mix domina o ataque. Em
  material **solo**, piano (0,0000–0,0022) × violão (0,0030–0,0058) se separa
  (margem 1,4–2,6×, apertada). A sobreposição que eu reportei comparava **mix com
  solo** — erro de método. O gate **não** está retirado: está **medido só para
  piano × violão** e **não medido para guitarra**. Falta uma **guitarra solo**
  (limpa e com amp sim) para fechar a classe.
- **Bend/vibrato MEDIDO (2026-12-08):** a **excursão de altura** por nota
  (p5–p95 em cents, F0 por autocorrelação com interpolação parabólica) separa por
  **2,5× na mediana**: guitarras **54–84 cents** (limpa, com efeitos OD+delay,
  blues Cort), violão **nylon com solo 56**, contra **piano 22** (acústico alemão
  e SampleTank Berlin) e **violão de aço sem vibrato 6,4**. É **física**, não
  produção (a mão dobra a corda; o martelo não), e o piano não é zero por causa
  do batimento das cordas em uníssono. **Por nota há sobreposição** (31% do piano
  passa de 50 cents): a decisão é pela **mediana do arquivo/stem**. Limiar
  proposto: **<35 cents ⇒ teclado; >45 ⇒ corda; 35–45 ⇒ abster** (a validar com
  mais arquivos). É a primeira feature do épico que **não depende da mão**
  enquanto *ruído* — depende da mão enquanto *modulação*, que o piano não tem.
- **Implementação (2026-12-08): a família acerta 8 de 8.** `mir_engine::identidade`
  ganhou `classificar_familia` (regra medida, 11 testes) e `familia(audio)`. O
  medidor passou a usar a **mesma seleção de nota** da medição (notas
  **isoladas**) — medir em todos os onsets inflava a retenção com o pedal — e
  **abdica** com menos de 3 notas isoladas. Resultado nos arquivos de referência:
  piano alemão (1b), Berlin (1a), **órgão (1b)**, escala de aço, guitarra limpa,
  guitarra com efeitos, nylon com solo e nylon base → **8 de 8 na família**
  (classe 1 × classe 2). **O que segue frágil é só o sub-rótulo 1a × 1b** — o
  piano com pedal sustenta a energia e cai em 1b como o órgão —, mas **as duas
  são a classe 1**, então o produto não muda. O **tempo de ataque** (piano 20 ms
  × órgão 700 ms) é o que separaria 1a de 1b com robustez; falta implementá-lo
  com janela limitada.
- **A exceção é o nylon (2026-12-08):** violão real de **nylon**, dedo, solo
  (`8 de nov`) dá **0,0001** — faixa do piano. A separação vale para **aço/
  eletrificado**; nylon exige **abstenção**. Indício de nylon: pouca energia
  acima de 2 kHz (0,0044 no nylon × 0,036–0,165 nos violões de aço), mas o
  sampler cai no meio (0,0124) — **não é detector validado**.
- **O que fica para o épico:** o módulo é **gate de articulação** (percussão,
  curto, médio, sustentado, "não sei"). Para piano × violão faltam features
  **invariantes ao toque** — transiente de ataque e **inarmonicidade** — e
  material de **piano acústico** (o SampleTank é sampler).

Ver [envelope por nota](../insights/2026-12-08-envelope-por-nota.md).

Ver [insight](../insights/2026-12-08-timbres-importados-identidade-ou-separacao.md).

## Objetivo

Dizer **qual instrumento** soa em cada trecho — **família** (arco, sopro/metal, teclado, cordas dedilhadas, percussão) e, quando possível, o instrumento — para que a **cifra** escolha entre **acorde** e **linha de seção**, a **partitura** saiba **quem toca** e o **registro do evento** ganhe o naipe. **Sem isso**, a partitura mentiria sobre o instrumento — e foi por isso que a frente existiu.

## A distinção `violão` × `guitarra` (dono, 2026-12-04)

No Brasil, **`acoustic guitar` é `violão`** e **`electric guitar` é
`guitarra`**. São **dois mundos**: os **acordes são os mesmos**, mas as
**técnicas** e os **timbres** são diferentes — *"não se colidem apesar de
parecer"*. Quando os dois estão na mesma gravação, o motor tem de **separá-los**;
"guitarra" genérica **não serve** como classe.

- **Referência de timbre:** `Steel String` (violão, o `.st4i` do SampleTank) × o
  AmpliTube (guitarra, o amp). O material próprio tem os dois.
- **O separador atual** (`guitar` do `htdemucs_6s`) **não** distingue — e o
  rótulo do modelo não é o objeto (a lição de F7). O teste de reconstrução
  mostrou que ele não isola nem a guitarra.
- **Na taxonomia da saída:** `violão` e `guitarra` são **classes distintas**,
  não uma família "cordas dedilhadas" com sub-rótulo.

## Estado: o que ficou PROVADO em E-001 (F3–F7), com número

**Cinco tentativas, cinco reprovações no material real** — e nenhuma delas foi por falta de material: **quatro** foram derrubadas pelo material ou pela leitura do dono.

| sinal medido | o que ele **de fato** mede | prova da reprovação |
|---|---|---|
| **coincidência de onsets** (3 bandas, ±120 ms) | **textura / arranjo** | dois violinos em **terças paralelas = 0,56** e trio de cordas **0,70** — a **mesma zona do bloco de teclado (0,69)**; o dono previu: *“dois tecladistas fariam o mesmo”* |
| **planicidade / HNR** | **pureza tonal do trecho** | **pad de teclado = 0,0000** × cordas **0,0003**; o **mesmo teclado** dá **0,0000 (pad)** e **0,0711 (piano+ritmo)** ⇒ **não é família** (F5) |
| **centroide** | **registro** | no controle perfeito (136 loops isolados), o **violin lead dá 2145 Hz por estar AGUDO**, não por ser violino; o pad dá 343 Hz por ser grave (F7) |
| **fatia 3–6 kHz** | **produção / alta frequência** | separa **medianas** e **não** distribuições: o **p10 das cordas (0,0002)** está **dentro** da faixa dos pads; **piano+prato** caem na zona das cordas (F6) |
| **vibrato (energia 4–8 Hz)** | — | sintético **7×** de separação virou **1,3×** no real; **pads sem fala nenhuma = 0,195–0,313** × violino 0,330–0,360 (F3.7) |

**Controle perfeito já executado (F7):** **136 Apple Loops** de `~/Music/Loops/01 Hip Hop/` — **um instrumento por loop, isolado, mesma biblioteca** ⇒ sem o confundidor de “música diferente”. Resultado: **as famílias se sobrepõem em todos os eixos** (planicidade das “strings” 0,0012–0,0488 **dentro** da do brass 0,0006–0,0767; 3–6 kHz das cordas 0,004–0,153 **cruzando** brass e piano), e **os rótulos da biblioteca são de arranjo** (`String Synth`, `String Pad`, `Strings and Brass`). **Num sampler, o “strings” é um patch de synth.**

> **Lição que este épico carrega:** um rótulo **não é** o objeto. Medir “strings” pelo nome do loop, ou “teclado” pelo nome da música, **já é medir o arranjo** — e foi assim que a conclusão do F4 nasceu errada e caiu no F5.


## O material que FECHA este épico (indicado pelo dono)

O dono: *“tenho biblioteca **própria** com **Pianos e Orquestras reais**, **sala de Berlim** com **vários microfones captando uma mesma nota**… mas não tenho instalado neste momento pois ocupa muito espaço.”*

Esse material é **decisivo**, e por três razões que **nenhum** material anterior dava:

1. **A mesma nota, o mesmo gesto, instrumentos REAIS e distintos** ⇒ o **registro** e o **patch** deixam de variar junto com o instrumento (foi o que matou o centroide e a planicidade);
2. **Vários microfones da MESMA nota, na mesma sala** ⇒ dá para **separar o que é do instrumento do que é da sala/microfone** — o confundidor que **nunca** foi controlado nesta frente;
3. **Real, não sampler** ⇒ **o rótulo é o objeto**: um violino de orquestra gravado em Berlim **é** uma corda friccionada (F7 mostrou que o “strings” de um sampler **não** é).

> **Correção do dono (2026-12-12):** o material desta frente são **guitarras e
> violões** — não piano/orquestra. As 36 tomadas do lote são **4 classes × 3
> registros × 3 gestos**, com duas captações simultâneas onde houver equipamento:
> o roteiro completo (notas, acordes, frase, nomes, cadeia, checklist e critério)
> está em [Gravação das cordas para o E-002](../runbooks/2026-12-12-gravacao-das-cordas.md).
> O que isso muda: a aceitação (a) passa a ser provada com **nylon × aço ×
> guitarra limpa × guitarra com efeito** no mesmo registro; a (b) e a (c) usam os
> 3 registros e as 2 captações; o controle negativo (d) é o SampleTank no mesmo
> microfone; e a (e) é a abstenção do nylon. A parte de piano/orquestra do
> material original **não** entra neste lote e continua aberta.

> **Atualização (2026-12-18, decisão do dono):** o material existente é
> suficiente — as 36 tomadas controladas do roteiro não foram gravadas, e o
> nylon foi extraído nota a nota das gravações existentes (2.076 notas
> nomeadas por nota, D2–E5; material derivado fora do repositório). O bloco de
> resíduo/ataque foi implementado (5 features; 55 no total) e medido no corpus
> reconstruído: **não melhora o OOF por grupo** (4-class 98,57% e binário
> 97,14% iguais nas 50 e nas 55); o retreino com as notas extraídas mostra nylon
> 30/30 × 1/30 do modelo atual neste corpus. Modelos do app **não** foram
> trocados. **Validação nos arquivos originais (2026-12-18):** o retreino
> treinado nos cortes **não transfere** (nylon 4/30 grupos; 80,00% no 4-class);
> o OOF direto sobre features do arquivo inteiro fica em 92,14% (50) / 93,57%
> (55), nylon 28/30 e 29/30. **Candidato ONNX (2026-12-18):**
> treinado/exportado no pipeline do arquivo inteiro e validado no formato do app;
> não adotado (público OOF 136/140 × 134/140 do atual, mas 5 falsos `nylon` em
> aço, detalhe validação 9/14 × 14/14 e externo 6/15 × 7/15). Nenhum asset
> trocado. **Calibração do detalhe (2026-12-18):** detalhe binário aço×nylon
> testado (GB 200/depth3/p25) não é robusto em 5 partições (1–4 FP em aço no
> limiar 0,45); regra conservadora (≥20 notas, limiar 0,50) empata o atual
> (0 FP nas 5 partições, 22–25/30 OOF, externo 7/15). Sensibilidade do ONNX atual:
> 0,45→0,38 melhora externo 7→9/15 com 0 FP nos 57 aço observados, mas só 16
> capturas externas — mantido 0,45 até decisão do dono/mais aço externo.
> **Notas de violão de aço (2026-12-19):** 1.919 notas extraídas de 41
> gravações do lote local; treinar com cortes de aço piorou o limiar
> (0,765×0,706) e treinar com onsets no contexto do original melhorou o máximo
> (0,493) mas derrubou o conjunto externo (4/15×9/15 em 0,45); nenhuma
> combinação com pesos 0,1–2,0 venceu a base. **Encerrado pelo dono em
> 2026-12-19:** sem alterações; motor/limiar 0,45 e assets intactos, nylon e aço
> seguem **violão** na taxonomia pública
> (ADR-0019). Ver
> [notas de nylon](../insights/2026-12-18-notas-nylon-extraidas.md) e
> [validação nos originais](../insights/2026-12-18-validacao-do-retreino-nylon-nos-arquivos-originais.md).

> **Material entregue e medido (2026-12-12):** 26 arquivos + **4 novos** (2 de
> violão, 2 cadeias de efeito). No primeiro lote, **24 aceitos** no gate (8 notas
> limpas, 1 progressão limpa, 15 efeitos; 2 avulsos fora). A regra **falhou** na
> guitarra limpa: **6 de 8 notas viraram `Teclado`**, e a mesma guitarra mudou de
> família com registro e captador; só a distorção com os dois captadores virou
> `Corda` — o efeito, não o instrumento. Os **4 novos** mudam o quadro: o
> **violão é `Corda`** (notas 0,0047; acordes 0,0918) e a cadeia limpa também
> (0,0131), mas a **guitarra limpa continua `Teclado`** e a cadeia com distorção
> vira `Indefinido` (modulação 48; retenção 0,87). O gate reprovou **3 dos 4**
> novos por nível/clip (violão de notas −0,9; violão de acordes 0,0 com 3 amostras
> no teto; distorção −2,6; só a cadeia limpa passou em −4,3), e os violões têm o
> **canal R mudo** (mono no L). Por nota, a mediana do violão (0,0146) separa da
> guitarra (0,0025), mas o **piano real** fica em 0,0074 e o p90 da guitarra
> (0,0154) cruza a mediana do violão: **não há limiar único** para as três
> classes. O separador **não** separa overdrive × distorção no mesmo conteúdo
> (+0,37 dB × +0,03 do mix). ⇒ A regra atual **não pode ser gate de produto para
> guitarra limpa**: falseia `Teclado` onde devia abster; a decisão é da ADR-0019.
> Medição completa em [Material das cordas medido](../insights/2026-12-12-material-das-cordas-medido.md).
> **Corpus de validação (2026-12-12):** 77 m4a de violões reais (**52
> solo**, 1 mix, nylon e aço, cru × amp, stroke × arpejo) + 5 piano (3 solo, 2
> mix). **Regra anterior (2026-12-08):** 37 `Corda` / **13 `Teclado`** / 8
> `Indefinido`; **12 dos 13 `Teclado` eram cordas** (7 arpejos de aço + 5 nylon).
> **Regra abstinente aplicada (2026-12-12):** **37 `Corda` / 1 `Teclado` / 19
> `Indefinido`**; **0 cordas → `Teclado`** e **0 piano → `Corda`**. Os 19 strokes
> de aço seguem `Corda`; o nylon cru e o arpejo agora **abstêm**, não viram
> teclado. O recall de teclado cai para 1/3 (2 pianos abstêm). O material é
> **próprio do dono** (publicado), para **treino interno**; não se publicam dados
> nem nomes de obras (rótulo = instrumento x; cover/interpretação só com
> referência). A fonte é AAC lossy — o lote próprio segue melhor pelo áudio limpo,
> não por licença. Catálogo em
> [Corpus de violões](../insights/2026-12-12-corpus-de-violaos.md).
> **Baseline aprendido e corrigido (2026-12-12):** 14.150 notas, Random Forest
> com validação por gravação. O 90,9% bruto era **sem normalização** e não o teste
> certo; com **normalização por gravação** e teste balanceado, o cross-estilo e o
> cross-modelo dão **96–100%** (stroke→arpejo 96,0%; arpejo→stroke 100%; L→FG
> 95,7%; FG→L 100%; 7/7 nylon de fora em todos). **Nylon × aço está resolvido
> como protótipo**; o modelo é **não linear** (RF/ONNX), não uma fórmula. Com os **17 pianos novos**
> (22 gravações), **piano 19/22** e 3 classes **88,3% / 84,3% balanceada**: a
> classe de piano está resolvida como protótipo. **Guitarra limpa 7/9** (uma
> guitarra/cadeia) continua fora — abstenção no par violão × guitarra limpa.
> Medição em
> [Baseline de identidade](../insights/2026-12-12-baseline-identidade-corpus.md).
> **Material novo (2026-12-12):** 5 elétricas solo (voz 0,0–0,1%) + Ilona nylon
> (0,7%) + Ana Vidovic ao vivo (0,4%) + 3 mixes de banda. A recall interna subiu:
> **elétrica 7/9 → 12/14**, **nylon 10/14 → 12/15**, piano 18/22; 3 classes
> **88,5% / 85,6% balanceada**; 4 classes 87,0% / 84,0%. **A validação externa
> falhou:** o nylon ao vivo da Ana foi previsto como **piano** (0,352 × 0,239).
> Os mixes (drums/bass/guitar) passavam na triagem porque ela mede **voz**, não
> banda; o **detector de mix instrumental** foi implementado (2026-12-12) pela
> fração do stem de bateria (**22,1–36,0%** nos mixes × **≤1,0%** nas fontes,
> limiar **5%**). A acurácia
> interna subiu; a externa continua não provada — abstenção no produto.
> **Ana em 15 cortes só de música (2026-12-12):** 1/15 `nylon`, 9/15 `aço`, 5/15
> `piano`; treinar com 10 e testar 5: **0/5 `nylon`**. Cortar voz/aplauso não
> resolve; o limite é o **timbre/sala ao vivo**. A Ana fica como **validação
> externa**, não treino; o caminho é domínio/representação.
> **Treino final (2026-12-12):** 92 gravações/13.543 notas, **50 features**,
> z-score por gravação, RF 80 árvores em ONNX **5,38 MB**; LOOCV **89,1% / 87,5%
> balanceada** (piano 18/22, nylon 12/15, aço 39/41, elétrica 13/14). Limiar
> **0,45**: cobre 42,4% com **100%**; Ana externa abstém inteira e mix 0,433.
> Features em Rust (`identidade_descritor`) e inferência ORT provadas; o modelo
> **não está integrado** (tela/motor + ADR-0019; distribuição ADR-0027). Model
> card: [Identidade de material](../insights/2026-12-12-model-card-identidade.md).
> **Piano primeiro (2026-12-13, decisão do dono):** o **treino principal** passa
> a ser o piano — binário **piano × corda**, 50 features, RF 120 árvores, **AUC
> 0,9831**; em 0,45, piano **18/22** e corda **69/70** (1 falso positivo, a
> elétrica de braço); em 0,50, corda **70/70** e precisão **17/17**. ONNX
> **4.259.265 bytes**, sha256 `beb52940…`, paridade 1,5e-7. O 4-classes fica como
> **segundo estágio** (corda: 90,0%/86,9%). Os 4 misses são pianos acústicos
> reais (captura de extremos + 2 covers + 1 antigo). Model card:
> [Piano primeiro](../insights/2026-12-13-model-card-piano.md). **Não integrado**;
> distribuição pendente (ADR-0027).
> **C5 (2026-12-13):** o piano no mic e o aço CSF-TA compartilham H2/H3; o nylon
> é o fora-da-curva. O aço do dono brilha e vira elétrica (0,41/0,33); o mesmo
> piano no mic (0,418) e na saída digital (nylon 0,505) mostra a cadeia, mas o
> binário piano-first segura (0,670 × 0,531). O ataque metálico separa; o sustain
> não. Teste pareado no C5 fica para o momento apropriado.
> [Medição](../insights/2026-12-13-c5-piano-aco-nylon.md).
> **Resíduo de ataque (2026-12-13):** o ataque/resíduo separa piano × violão
> (AUC 0,93–0,98) e nylon × aço (0,71–0,75); a inarmonicidade não separa
> nylon × aço (0,459). Ordem piano < elétrica limpa < nylon < aço. O ataque do
> piano é consistente nos 17 covers (0,0011); o C4/C5 é **lacuna de feature**
> (piano 0,0019 × aço 0,0138; o modelo diz nylon). Próximo: bloco de
> resíduo/ataque no descritor. [Medição](../insights/2026-12-13-residuo-de-ataque.md).

**Material instalado (2026-12-04, obrigado):** a biblioteca está no disco
(`/Users/Shared/IK Multimedia`, ~5,7 GB) e o SampleTank voltou a carregar os timbres
após corrigir o `LibraryPath` quebrado. **Primeira medição controlada feita** —
mesma nota (C4), mesmo gesto, Berlin Grand Piano × Steel String F: o **centroide**
dá **772 Hz × 2257 Hz** (2,9×) e, uma oitava acima, **892 Hz × 2149 Hz** (2,4×); o
**HNR não separa** (1,00 × 0,92/0,97). O que antes matava o centroide era o controle
(altura e instrumento variando juntos), não a feature. [Medição](../insights/2026-12-04-timbre-de-violao-e-piano-a-mesma-nota.md),
medidor em `tools/bench/timbre_de_nota.py`. **Controle negativo executado e
reprovado para o centroide:** quatro pads do Sigma Centauri chegam a **2082 Hz em
C6**, a 3% do violão (2149) — o brilho sobe com a altura e o centroide mede
**brilho**, não família; o **ataque** separa percussivo de sustentado (7–9 ms ×
140–385 ms), não piano de violão. **Continua bloqueado** pelo **violão elétrico
(AmpliTube)** e pela **ADR-0019**.

## As pistas que sobraram (todas NÃO validadas)

| pista | por que sobrevive | como medir |
|---|---|---|
| **ruído de arco NO ATAQUE** | é do **gesto** do instrumento (fricção/breu), não do rótulo, do registro nem da produção | separar o componente **percussivo** (total − HPSS harmônico) nos primeiros 50–150 ms da nota, em **notas expostas** |
| **vibrato** | é **físico** do arco/sopro (4–8 Hz); um pad **não** vibra — o que falhou foi o **estimador**, não a física | **rastreador de pitch com segmentação de nota** (medir a modulação **dentro** da nota, fora das transições e da fala) |
| **estrutura de parciais / inarmonicidade** | o corpo do instrumento **assina** a série de parciais de forma própria (o arco excita, o martelo golpeia) | o perfil dos parciais **normalizado pela fundamental**, ao longo do tempo da nota |
| **envelope dos parciais** | o ataque do arco **cresce** com o contato; o martelo **decai** desde o início | a dinâmica de cada parcial nos primeiros 300 ms |

**Vibrato medido (2026-12-04).** O estimador antigo caiu; o novo
(`tools/bench/modulacao_da_nota.py`) decide a fundamental no **espectro médio**
(o órgão tem fundamental fraca e travava no 4º harmônico), rastreia a F0 por
quadro e separa **o que** modula: no órgão, o wheel no **máximo** dá **14–15
cents a 6 Hz** (altura) e no **zero** dá **tremolo de 0,35–0,42** (amplitude);
no **centro**, modulação desligada (≤0,4 cents, ≤0,06). Provado em sintéticos:
30 cents @5,5 Hz → **20,5 cents @5,6 Hz**; nota estável → **0,0**. [Medição](../insights/2026-12-04-modulacao-de-orgao-zero-centro-maximo.md).

## Aceite (para o dia em que houver material e ADR)

- **(a) instrumento, com registro controlado:** a **mesma nota** tocada por **≥ 3 instrumentos reais** (violino, violoncelo, trompete, piano, flauta) **no mesmo registro** ⇒ o classificador **separa as famílias**;
- **(b) invariância ao registro:** o **mesmo instrumento em registros diferentes** ⇒ o rótulo de família **não muda** (é o que o centroide falha hoje);
- **(c) invariância ao microfone/sala:** a **mesma nota, microfones diferentes** ⇒ o rótulo **não muda** (separa o instrumento do recinto);
- **(d) controle negativo obrigatório:** um **sampler da mesma família** deve ser rotulado **sintético**, **não** como o instrumento acústico — o teste do “rótulo ≠ objeto”;
- **(e) abstenção:** sem evidência, o motor **não inventa** instrumento — como já faz com a inversão do baixo e o compasso.

## A ADR (ADR-0019, aceita quanto à direção; emenda 2026-12-12 aplicada)

O épico **não se resolve por parâmetro**: exige decisão registrada, porque toca o **motor** e o **produto**:

1. **O motor ganha um RASTREADOR DE PITCH?** (F0 contínuo + segmentação de nota) — hoje `melody::Melodia` publica **só a classe de altura**, por decisão da ADR-0014; o vibrato provou que classe **não** serve para modulação;
2. **Como o motor modela o ataque** (componente percussivo por nota) sem virar classificador opaco — **DSP puro** é a tradição do motor, e um modelo treinado exigiria a mesma discussão da ADR-0017 (licença dos pesos, tamanho, portão);
3. **Qual é a SAÍDA e seu escopo:** família × instrumento × confiança × **abstenção** — e onde entra na **cifra**, na **partitura** e no **registro** (a cifra já escolhe acorde × linha pelo sinal de textura);
4. **O limite declarado:** a identidade é do **som gravado** (com sala, microfone e produção), **não** da partitura da obra; e o motor **não** afirma instrumento que não pode provar.

**Emenda 2026-12-12 — aplicada:** o corpus de 58 (55 violões + 3 piano) calibrou
a **abstenção** da decisão 4. `Teclado` só com ataque ≤ 0,0005, modulação ≤ 8
cents e retenção ≤ 0,60; `Corda` mantém os ramos fortes; o resto é `Indefinido`.
No corpus: **37 `Corda`, 1 `Teclado`, 19 `Indefinido`; 0 cordas → `Teclado`, 0
piano → `Corda`.** A identidade **continua fora do produto**; o que mudou é que o
motor não chama mais corda de teclado. O limite conhecido é o piano real no
microfone (ataque 0,0074 → `Corda`): o alvo da próxima feature é
inarmonicidade/decaimento, não um limiar.

**Dependências:** E-001 (F3–F7) como base de evidência · **as 36 tomadas de guitarras e violões** ([roteiro](../runbooks/2026-12-12-gravacao-das-cordas.md), correção de 2026-12-12) — **não gravadas e não exigidas** (validação do disco em 2026-12-18: nenhum arquivo segue o roteiro; em 2026-12-18 o dono decidiu que o material existente é suficiente e em 2026-12-24 confirmou-se **sem pendência de gravação**; o corpus local anterior já é o usado no baseline/descritor) · **ADR-0019** (aceita; emenda 2026-12-12 aplicada ao motor). A **taxonomia de textura** já aceita (E-001 F3.5) segue valendo **independentemente** deste épico.

**O que NÃO depende deste épico:** a **textura de naipe** (linha de seção × bloco de acorde) e a **detecção de cauda** — ambas entregues, validadas e em uso.

### Violão **real** × sampler, no mesmo registro (2026-12-06)

Escala de C maior em violão real (cordas de aço, C3→C5) e o patch `Steel String`
do sampler nas mesmas notas. Medido por quadro (STFT 2048/512, 22 kHz):

| nota | real: centroide | real: >1 kHz | real: >3 kHz | sampler: centroide | sampler: >1 kHz | sampler: >3 kHz |
|---|---|---|---|---|---|---|
| C3 | **959** | 5% | 0% | — | — | — |
| C4 | **1452** | 12% | 1% | **2380** | 11% | 6% |
| C5 (real) / C6 (sampler) | **3112** | 84% | 22% | **2400** | 86% | 11% |

**O que separa:** o **centroide do violão real escala com a altura** (959 → 1452 →
3112, ×3,2 de C3 a C5), enquanto o do **sampler fica preso** (2380 → 2400, ×1,008).
É a assinatura física: o instrumento muda de corda/corpo com o registro; o patch
mantém o brilho. No mesmo C4, o patch é **1,6× mais brilhante** (2380 × 1452) e tem
mais energia acima de 3 kHz (6% × 1%).

**O que NÃO separa:** a **fatia >1 kHz por si** — no mesmo patch ela vai de **8%
(soma) / 11% (quadro) em C4** a **86% em C6**: é **registro**, não instrumento. É a
mesma armadilha do centroide isolado (F7), agora com o número do próprio patch.

**Limite:** uma tomada de cada, um violão, um patch, sem controle de microfone
(nem de sala) — a assinatura "centroide × registro" é o que a medição sustenta; o
valor absoluto do centroide não identifica ninguém sozinho.

**Condição do instrumento da referência (2026-12-06):** o violão real usado na
escala é o do dono, e **precisa de luthier** (ação/truss rod — não mensurável por
áudio). O que a medição mostra: **afinação global +19 cents** (consistente em C3,
C4 e C5 — é a corda/tuner, não a escala) e **intonação residual de 0 a ±10 cents**
(o ±10 é a resolução do `pyin`). Ou seja, **a intonação está boa**; o defeito que
ele aponta não aparece na altura. A tomada foi salva como
`~/Music/kentron-amostras/violao_real_escala_C3-C5_antes_luthier.wav` — a mesma
escala regravada **depois do ajuste** vira um antes × depois do **estado do
instrumento** (mesma sala, mesmo gesto), que é o controle que falta para separar
instrumento de sala/microfone.

**E o sampler não é "base real":** o `Steel String` é referência do **patch**; no
mesmo C4 ele mede centroide **2380** contra **1452** do violão real, e o centroide
do patch **não varia com a altura** (2380 em C4, 2400 em C6) enquanto o do real
varia (959 → 1452 → 3112 de C3 a C5). A base **acústica** é a escala real; o
sampler é o contraexemplo do critério (d).

### A assinatura que atravessa instrumentos: centroide cresce com a altura (2026-12-06)

O expoente da reta `log(centroide) × log(f0)` — medido por nota — separa o **instrumento real** do **patch**:

| caso | notas | expoente | R² |
|---|---|---|---|
| violão real (C3/C4/C5) | 3 | **0,85** | 0,97 |
| guitarra real (Cort CR300, EMG ativos, AmpliTube 5) | 3 | **0,86** | 0,99 |
| sampler `Steel String` (C4/C6) | 2 | **0,01** | — |
| sampler `Berlin` (piano, C4/C5) | 2 | 0,42 | — |

**Dois instrumentos reais, gravações e cadeias diferentes** (violão acústico × guitarra
com captação ativa passando por modelagem de ampli) **convergem em 0,85–0,86**; o
patch de violão fica **plano** (0,01). É a primeira feature desta frente que (i) se
mantém entre **instrumentos diferentes** e (ii) separa **real de sampler** — o
critério (d) do épico.

**Limite:** 3 pontos por instrumento real (C3, C4, C5), uma tomada de cada, um
violão e uma guitarra; a guitarra passou pelo AmpliTube (a modelagem colore, mas a
fonte é corda real). O piano tem só 2 pontos — não entra na conclusão. O expoente
descreve a **família de cordas pulsadas**; sopros, vozes e percussão ainda não têm
medição.

### Ataque e decaimento por nota: o ataque não separa; o decaimento separa pulsado de sustentado (2026-12-06)

Medido com `timbre_de_nota.py` (ataque 10–90% e queda em dB/s) nas mesmas notas:

| nota | violão real | guitarra real (AmpliTube) | sampler `Steel` | sampler `Berlin` |
|---|---|---|---|---|
| C3 | (tomada curta — HNR 0,15, inválida) | 13,8 ms · −13,7 dB/s | — | — |
| C4 | **8,0 ms · −10,3 dB/s** | **8,7 · −9,3** | 9,3 · **−3,9** | 6,7 · −4,0 |
| C5 | **4,4 · −22,4** | 16,0 · −11,7 | — | — |
| C3 segurada | — | **19,6 · −3,5** | — | — |

**O ataque não separa nada** (4–20 ms em todos — inclusive no sampler). **O
decaimento separa o pulsado do sustentado**: violão real −10 a −22 dB/s, guitarra
−9 a −14 (e **−3,5** na nota segurada). **Mas não separa real de sampler**: o patch
`Steel` decai a −3,9 dB/s, mais devagar que o violão real — o release/loop do
sampler. **A separação real × sampler continua sendo o expoente centroide × f0**
(0,85 × 0,01), não o envelope.

**Correção de ferramenta (2026-12-06):** o `timbre_de_nota.py` lia a fundamental
pelo `pyin` e travava uma oitava abaixo nos takes reais (C4 → 131 Hz, com o 130 Hz
a −44,7 dB e o 262 a 0 dB). A fundamental passou a vir do **primeiro pico forte do
espectro médio** (≥15% do máximo em 40–2000 Hz) — a tabela acima já é com a
correção.

### A assinatura centroide × f0 **depende da cadeia** — a pedaleira achata (2026-12-06)

A mesma guitarra (Cort CR300, EMG ativos) gravada com **pedaleira** (overdrive + reverb + delay), escala diatônica em C, E2→C5 (17 notas): o expoente cai para **0,18** (R² 0,81), contra **0,86** na mesma guitarra por **AmpliTube limpo** e **0,85** do violão acústico. O patch `Steel` dá 0,01.

| cadeia | expoente |
|---|---|
| violão acústico (natural) | 0,85 |
| guitarra + AmpliTube limpo | 0,86 |
| **guitarra + pedaleira (drive/reverb/delay)** | **0,18** |
| sampler `Steel` | 0,01 |

**Leitura:** o expoente **não é só do instrumento — é da cadeia**. O overdrive/compressão satura o espectro e o centroide deixa de acompanhar a altura; a assinatura separa **natural × processado**, não **instrumento × instrumento**. O critério (d) continua valendo para som natural (o patch é plano), mas **não** identifica instrumento através de processamento pesado.

**Qualidade do material:** o take `O_que_aconteceu_aqui_com_bust.wav` tem **48.708 amostras em 1,0** (pico 1,00, RMS 0,33) — é o boost que o dono suspeitou; **não serve de referência** e fica registrado como exemplo de take estourado.

**Decaimento por harmônico: medido e instável (2026-12-06).** A hipótese física — o
violão amortece os agudos mais rápido, o sampler sustenta o loop — apareceu no C4
(violão −1,4 dB/s por harmônico × sampler +1,0; h5/h6 do violão a −9,5/−15,0 contra
−3,2/−1,2 do patch) e **quebrou no C5** (violão **+0,3**, sampler C6 **−6,2** com h1
em **+22,5 dB/s**). O estimador (fit de dB por harmônico em notas de 1,0–1,4 s, com
batimento de cordas iguais e quadros acima de −25 dB) pega o ataque, não o
decaimento. **Não é feature ainda** — precisa de rastreador de parcial com janela
longa e remoção do batimento.

**Emenda da ADR-0019 (2026-12-06):** com o material medido, a ADR registra que o
expoente centroide × f0 separa **natural × processado** (0,85–0,86 × 0,18/0,01) e
**não** instrumento; a regra de produto é **abster** em violão × guitarra limpa e
dizer **"guitarra elétrica com efeito"** na processada. O critério que mudaria a
decisão está declarado lá (separar o par limpo com margem, ≥3 notas, ≥2 gravações).
