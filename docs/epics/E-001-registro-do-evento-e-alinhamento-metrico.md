# E-001 — Registro do evento e alinhamento métrico da letra

Estado: **proposto** (2026-11-28) — **critérios de aceite ACEITOS pelo dono em 2026-11-29**; **a implementação começou** pela F1/F2 (`mir_engine::aderencia`, publicada). Responsável: dono (direção) + sessão de engenharia. Repositórios: `app-music` (`crates/mir_engine`, `apps/kentron_app`).

## Resultado e escopo

**Problema medido:** numa gravação ao vivo há **mais do que letra** — fala com o público, oração, improviso/melisma, congregação cantando, trechos em outro idioma. Hoje isso entra como **erro** na métrica e é **descartado** na leitura. Medição: **10,2% das palavras emitidas estão fora do vocabulário da letra** (888 s nas 17 músicas), em **três naturezas** com evidência (`oh oh` por 236 s; `vive, vitorioso` repetido; `nós estamos aqui nessa noite para dizer isso`; e um trecho **em inglês**).

**Resultado observável** (o que o dono pediu, com nome técnico):

1. **A gravação sai rotulada por trecho** — e **"fora da letra" NÃO é "fora da música"**. A taxonomia corrige a primeira redação: `letra` · **`vocalização`** (melisma, ostinato, vamp, síncope — **conteúdo musical com ritmo e altura**) · `fala/oração` · `congregação` · `outro idioma` · `overdub`. **Nada é descartado:** a vocalização entra como **nota e figura musical** (tem ritmo e altura — é o "`oh oh oh`" que existe desde que o canto existe), e a fala entra como **registro do evento**, para cantores e ministros.
2. **A letra tem tempo** (melodia vocal) e vira **figura rítmica** para a partitura futura (R4.2).
3. **Alinhamento métrico:** palavras e frases casadas com os **tempos fortes do compasso** — é o que **elimina viés e invenção** (um alinhamento restrito não pode inventar) e **convoca o humano** onde não fechar.
4. **Aviso explícito** quando a letra fornecida **parece incompleta** naquela gravação, ou com partes faltando.
5. **Mão dupla:** o motor indica o ponto; o humano corrige a letra **ou** mantém como está.

**Inclusões:** rótulo por trecho, tempos, aviso, sinalização para revisão, e a nota do evento. **Exclusões:** (a) **publicar** o conteúdo de terceiros — a fala do ministro e a voz da congregação são **conteúdo de terceiro** e **não saem do dispositivo** (termo §6 e §12.2; ADR-0013); (b) gerar a partitura final (R4.2); (c) **usar LLM como `--prompt` para saber/ajustar a letra** — **medido como ruína** (acerto de 94,9% → **9,1%**: o modelo continua o prompt em vez de transcrever; ver [nota técnica §10](../runbooks/transcricao-de-letra-experimental.md)). **A letra é para ALINHAR, não para PROMPT.** O **juiz de aderência** por LLM fica como **caso separado e não autorizado** até ser validado contra a verdade (correlação com o erro medido + controle negativo). **Pressupostos:** o áudio é do usuário (ADR-0013); a letra é dele (ADR-0012).

## Origem e decisões

Origem: [onde o erro mora por trecho](../insights/2026-11-28-onde-o-erro-mora-por-trecho.md), [métrica contaminada](../insights/2026-11-28-metrica-contaminada-conteudo-fora-da-letra.md), [a ideia do dono (assinatura vocal)](../insights/2026-11-28-ideia-do-dono-assinatura-vocal.md) e os [dois](../insights/2026-11-28-estudo-5-projetos-de-transcricao.md) [estudos](../insights/2026-11-28-segunda-leva-4-projetos-dub-formato-omr-visualizador.md). Medições que fundam o épico: **WER cheio 0,796 × erro sobre a letra 0,555**; **detector de trecho derrubado** (74% de recall, 0% de falso positivo); **alinhamento NW** 2,9× o cursor guloso; **`-tp 0,4`**; e o instrumento da [nota técnica](../runbooks/transcricao-de-letra-experimental.md). ADRs: [0012](../adr/0012-letra-fonte-alinhamento-e-limites.md), [0013](../adr/0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md), [0014](../adr/ADR-INDEX.md). **Proposta — não decisão aceita.**

## Fases e dependências

O motor **já tem** `analyze_com_letra`, `lyrics::Letra`, `melody::extrair` (F0), `onset`, `compasso::analisar` + `PerfilBandas::backbeat()` (compasso e acento), `structure::{estimate_tempo, segment}` (tempo e seções) e **`sheet::montar(relatorio, alinhadas: &[LinhaAlinhada], ficha)`** — que **já consome linhas alinhadas**. Portanto a feature é, em boa parte, **composição**; o que é **novo** está marcado.

| fase | entrega | dependência do que já existe | o que é NOVO | estado |
|---|---|---|---|---|
| **F1 · Rótulo do que não é letra** | timeline com `letra` / `fala-oração` / `improviso-melisma` / `congregação` / **`outro-idioma-legítimo` (versão da obra)** / `descarrilamento` + **nota** do evento | alinhamento (NW a portar para Rust), detector de derrubada, `stems`, `onset`, `dynamics` | **classificador das naturezas** | peças **medidas**; classificador **proposto** |
| **F2 · Aviso de letra incompleta** | aviso quando a letra não fecha | métrica dupla + F1 | a redação/limiar do aviso | **entregue 2026-12-02** (redação por causa + cortes declarados) |
| **F3 · Tempo da letra → figura rítmica** | por sílaba: início e duração → figura | alinhamento silábico (ADR-0012), `melody`, `onset`, `compasso`, `sheet::montar` | integração e a marcação rítmica | peças existem; **integração não medida** |
| **F4 · Alinhamento métrico (palavra ↔ tempo forte)** | frases com seus tempos fortes; sinalização do que não fecha | F3 + `backbeat()`/`Compasso` | **o casamento palavra↔tempo forte** | **proposto, não medido** |
| **F5 · Convocar o humano** | sinalização + conferência assistida | F1–F4 | a UX (fluxo do AudiTranscribe, estudado) | proposto |

## Aceites

**F3 — a camada musical é medida por técnica, e cada sinal é composição do que o motor já tem:**

| técnica | sinal medível | peças que já existem |
|---|---|---|
| **melisma** (várias notas por sílaba) | onsets por sílaba ≥ 2 na janela da sílaba | `onset::detectar` + `lyrics::silabas` + `alinhar` |
| **fermata / legato** | duração da nota sustentada (F0 contínuo) | `report::MelodiaSegment` (`fracao_dominante`) |
| **staccato** | notas curtas (onset a onset pequeno) | `onset::detectar` |
| **ostinato / vamp** | periodicidade do padrão de onsets/F0 na janela | `onset` + `melodia` + `structure::segment` |
| **síncope** | onset fora do tempo forte / deslocado do `backbeat` | `compasso::analyze` + `PerfilBandas::backbeat()` + `onset` |
| **frase vocal** (o que está cantado vs falado) | presença de F0 sustentado na janela | `lyrics::frases_vocais` + `melodia` |
| **overdub** (a MESMA voz dobrada) | **candidato, não medido:** densidade harmônica sem segunda voz distinta | `melodia` (dominante) — *hoje monofônica: só hipótese com sinal candidato* |

**Controles de F3:** uma linha cantada **com 1 nota por sílaba** **não pode** ser rotulada `melisma` (controle negativo); a vocalização de *Maior é Jesus* (**236 s**) **deve** ser rotulada como **conteúdo musical**, nunca como "sobra". **F4** — dois números: (a) **% de sílabas iniciais de frase em/near tempo forte**; (b) **redução do conteúdo inventado** (o alinhamento restrito não pode inventar) — a parte *invenção* das inserções precisa ser **separada da parte conteúdo-real**, que hoje somam 17%. **Idioma:** pt-BR primeiro; o caso em **inglês** entra como caso de **F2** (letra incompleta), não como requisito multilíngue. **Ambiente/limite:** **tudo local**; o rótulo é **registro para o usuário**, nunca publicação — voz da congregação e fala do ministro são **conteúdo de terceiro** (termo §6/§12.2).

**Dependência do F4, com o caso de aceite guardado (2026-11-29):** o casamento palavra↔tempo forte **exige a leitura de compasso**, e o pior caso dela está registrado no [ROADMAP §R4](../ROADMAP.md) — *Take Five* na versão do **Kenny Banks Jr** (**piano solo**, 5/4): sem percussão a relação bumbo×caixa **cala** e sobra a **harmonia** (`perfil_harmonico`). O **5 já sai da harmonia** (medido: margem 0,070 contra 4 batidas, onde antes lia 4 com margem frágil 0,058); **o nível** e a **mudança por seção** ainda não. O link de referência vive no ROADMAP, pela ADR-0013 — o áudio é do usuário.

**Nota sobre `overdub` (corrige o veredito do insight da assinatura vocal):** *overdub* é **a mesma voz dobrada** — e um isolador por assinatura de locutor (PSE/VoiceFilter, o análogo do Teams) **não pode suprimi-lo**, porque o alvo *é* o locutor. Ou seja: **o caso "outra voz" (congregação) a ideia cobre; o caso "mesma voz dobrada" ela não cobre** — e os dois quebram o alinhamento de formas diferentes (voz simultânea distinta vs a mesma letra duas vezes). Fica separado, para não se confundirem.

### F1 — o outro idioma: **conteúdo legítimo** ou **descarrilamento** (medido, 2026-11-29)

O dono trouxe a obra em **duas línguas** (`Incondicional` / `Unconditional`, Oficina G3) e pediu: *"ajudar a eliminar dualidade ou reforçá-la quando realmente acontece"*. Medido — e a assinatura métrica é a **mesma** nos dois casos:

| áudio | pontuado contra a letra **portuguesa** | cobertura | fora da letra |
|---|---|---|---|
| versão **portuguesa** | a letra PT | **80,0%** | 0 |
| **versão inglesa** (`Unconditional`) | a letra PT | **4,0%** | **88 palavras** |
| *Marca da Promessa* (o "inglês" que **não** existe) | a letra PT | 6,2% | 74 s |

**"Cobertura baixa + muito fora da letra" não diz qual dos dois é.** Sem mais nada, o motor não pode escolher entre *"a letra está incompleta"* e *"esta gravação é a versão em outra língua da obra"*.

**A regra em três testes**, do mais barato ao mais caro:

1. **Redecodificar a janela isolada** — se **reproduz**, é conteúdo; se **muda**, é **descarrilamento** (medido: o "inglês" da *Marca* virou `Glória a Deus/Aleluia` quando isolado; a versão inglesa reproduz).
2. **O conteúdo corresponde à letra, no sentido?** — na versão inglesa, `I believe in you / Hear my voice / My love is unconditional` = *Eu acredito em você / Ouça minha voz / Meu amor é incondicional*, **verso a verso**; o descarrilamento dá frase genérica (`I'm going to be like`).
3. **Existe versão registrada nesse idioma?** — o **registro de versões da obra**.

**Lacuna do motor, nomeada:** `Obra` já modela **derivação** (`obra_original`, `adaptador`, `adaptador_morte` — *"mesma música, outro título e outras frases"*), mas **não tem `idioma`**. Sem ele o motor **alarma dualidade legítima** em vez de reconhecê-la.

**Consequência para a métrica:** em versão dual, a cobertura só vale **contra a letra do MESMO idioma** — 4,0% contra a letra portuguesa não é erro do motor, é **comparação errada**.

### F1 — detecção **automática** de repetição: três detectores falsificados, e o que sobra (2026-11-29)

O dono: *"repetições, como coro e refrões, acompanham harmonias e compassos… isto precisa de feature na medição para não causar mais um viés **e precisa ser automático** — a letra fornecida nem sempre preverá o que aconteceu em um dado evento."* Medido na *Desde os confins* (motor: **53 s** por música, relatório de 95 KB; 89 trechos de acorde, **157 bpm**, 395 batidas):

| detector ingênuo | medição | veredito |
|---|---|---|
| **ciclo de rótulo de acorde** (mesmo rótulo no mesmo deslocamento) | **14%** no melhor deslocamento (k=72 s) | **falsificado** — o rótulo é ruidoso: a gravação tem `E5`/`A5`/`B5`/`Esus4`, **quintas e quartais sem a terça** (guitarra distorcida; já medido: raiz 93,4%, rótulo exato 29,2%) |
| **ciclo de raiz** (só a fundamental) | **3–5× melhor** (16–47%), mas sem periodicidade limpa | **insuficiente** — melhor deslocamento em **k=102 s** (267 batidas), que não é período musical |
| **croma agregado** (cosseno do histograma de classes de altura da janela) | **mediana 0,987** e melhor **0,995** contra *qualquer* região anterior | **falsificado com folga** — **toda janela se parece com toda janela**: a música está numa **tonalidade só** (campo **E/A/B = I–IV–V**, 87/63/50 s), então a **distribuição** é dominada pela tonalidade e **apaga a informação de ordem** |

**O que a medição deixa de pé** (e é a especificação da feature): o sinal **não está na distribuição de alturas** — está na **ordem**. E há dois indícios concretos:

1. **As trocas de acorde caem na grade de batidas**: espaçamento medido em **3 batidas (15×), 2 (11), 4 (11), 8 (8), 9 (10)** — a harmonia **anda no compasso**, como o dono disse.
2. **O método que já venceu uma vez** é o **alinhamento de sequência** (Needleman-Wunsch, que deu **2,9×** o cursor guloso nas palavras). Aplicado à **sequência de raízes** (e/ou ao **contorno de F0** de `melodia`) — e não a estatísticas agregadas — é o candidato com base medida.

### F1 — repetição: o **invariante é a melodia** (não a harmonia) — e o "bloco" é a mesma letra cantada de novo (2026-11-29)

O dono: *"vão existir casos de repetições com **harmonias diferentes, mas melodias dentro da estrutura**. É normal!"* Medido — e ele tem razão:

| representação da melodia | bloco | mediana das outras regiões | **melhor casamento** | separação |
|---|---|---|---|---|
| **classe de altura** (absoluta) | 147,9–207,8 s | 0,331 | **0,500** em **66 s** | +0,17 |
| **intervalo em semitons** | 147,9–207,8 s | 0,162 | 0,277 em 68 s | +0,11 |
| **direção sobe/desce** (o mais robusto) | 147,9–207,8 s | 0,485 | **0,669** em **58 s** | **+0,18** |
| classe de altura | 209,6–228,5 s | 0,175 | **0,525** em 64 s | **+0,35** |

**A melodia separa a repetição do controle — e a representação mais robusta é a DIREÇÃO do contorno**, que por construção **não usa a harmonia nem depende da tonalidade** (sobe/desce/igual não muda com transposição nem com re-harmonização). **É o que o dono descreveu: harmonia diferente, melodia igual.** O intervalo em semitons saiu **pior** (0,277) — honesto: na quantização por trecho (nota dominante a cada ~2,5 s) o intervalo perde informação e ganha ruído.

**O cruzamento com as PALAVRAS expôs o que o instrumento está fazendo de errado:**

| | |
|---|---|
| onde a letra foi **casada** | **77 s → 146 s** (as 15 linhas, **uma vez cada**) |
| bloco 1 | **0,4 → 77 s** — e o ASR ali canta **as mesmas linhas** (`desde os confins da terra…`) |
| bloco 2 | 147,9 → 207,8 s — a melodia liga a **~58–68 s**, que está **dentro do bloco 1** |

**A gravação canta a seção ~3 vezes; o alinhamento casa cada linha da letra UMA só vez** (o NW maximiza o escore global e, entre ocorrências equivalentes, escolhe uma) — e as **outras ocorrências viram "fora da letra"**. Ou seja: nesses casos **o "bloco" não é conteúdo fora da letra — é a mesma letra cantada de novo**. E isso **contamina a métrica** exatamente no ponto que o dono temia: o *aviso* acusa letra incompleta onde houve **repetição**.

**Correção de desenho que isto exige (a implementar em `aderencia`):** contar **ocorrências múltiplas** de uma linha (a linha "aparece N vezes na transcrição") como **repetição**, e **não** como omissão/fora da letra. Hoje o módulo casa cada palavra uma vez; `LinhaAlinhada` já tem o campo `repetida`, mas ele fala da **letra**, não da **gravação**.

> **IMPLEMENTADO em 2026-11-29 (o aceite do F1, a volta à voz/letra):** a **repetição** passou a ser **ocorrência da letra**, não sobra — `aderencia::medir` compara o material sem par com as **linhas da letra**, fatia o trecho em **ocorrências do tamanho da linha** e expõe `repeticoes`, `repetidas_palavras` e `linhas_repetidas` (relatório, JSON e CLI). O **aviso de letra incompleta para de disparar na repetição**; vocalização e fala **não** viram repetição (controles testados). **3 testes novos** (10 no módulo), **suíte completa verde**, corte de 0,60 declarado como primeiro a ajustar. CHANGELOG `[feat]`.

> **F2 IMPLEMENTADO em 2026-11-29 (a LEITURA POR STEM):** `aderencia::Fonte::{Voz, Mix}` + `medir_com_fonte` — a fonte é **declarada** (CLI `--fonte voz|mix`; `medir` mantém o default **Mix** e a assinatura antiga). **A fonte não muda o número; muda a leitura:** a repetição medida no **mix** é **suspeita por construção** (o mix conflaciona voz e instrumental — medido: a mesma repetição em **58 s no mix**, **32 s na voz**, **72 s no instrumental**) e a CLI diz isso: *“⚠ pode ser do CONTRA-CANTO INSTRUMENTAL (música, não palavra): confirme com `--fonte voz`”*. **Demonstração ao vivo** (linha cantada 3×): **mix** e **voz** dão os **mesmos** 2 ocorrências · 10 palavras · linha 1 e **fora da letra 0** — antes do F1 aquelas 10 palavras eram “fora da letra” e **disparavam o aviso**. **Teste novo** (11 no módulo), suíte verde.

> **F2c MEDIDO em 2026-11-29 (a ATRIBUIÇÃO AUTOMÁTICA DA FONTE — o critério proposto, medido):** a energia da banda **40–250 Hz** (a mesma faixa que o motor já usa para o baixo) separa o **mix** do **stem vocal** — **no PAR**: nas **17 músicas** do repertório a razão `energia(mix) / energia(voz)` deu **min 2,1× · mediana 6,7× · máx 24,6×**, com **17 de 17 acima de 2×**; no *Incondicional*, **9,7×** (mix 39,3 × voz 4,05). **E NÃO separa no arquivo ISOLADO**: as faixas se sobrepõem (o mix da música 01 = 4,59 × a voz da 09 = 12,79; a fração 40–250 também cruza). ⇒ **decisão de desenho, com número:** a atribuição automática é possível **quando há dois arquivos** (o caminho de stems do motor tem os dois — é só comparar), e **sem o par o motor ABSTÉM e pergunta** — como já faz com a inversão do baixo e o compasso. **A alavanca não é melhorar o modelo: é saber de onde veio o áudio** (a fonte vale a diferença entre uma leitura **limpa** — voz: 0 derrubadas, 0 repetições — e uma **ambígua** — mix: 8 derrubadas, 2 repetições de 7 palavras).

> **F2c IMPLEMENTADO em 2026-11-29 (a ATRIBUIÇÃO AUTOMÁTICA DA FONTE):** módulo novo **`fonte`** (`crates/mir_engine/src/fonte.rs`) — `atribuir(mix, voz)` compara a **energia grave mediana** (40–250 Hz) e devolve `Some(Voz)` com a razão ≥ **2×** (o chão medido: 17 de 17 pares; mediana 6,7×), **e `None` quando não dá para decidir** — o motor **abstém e pergunta**, como já faz com a inversão do baixo e o compasso. **CLI:** `--voz voz.wav` ⇒ `fonte: VOZ` + *"atribuída pelo PAR: energia grave 31,9× (corte 2)"*; **sem o `--voz`** a fonte fica **declarada** e o motor **não adivinha**. **4 testes** (atribui; absteve sem diferença; absteve com a voz vazia). **Validado ao vivo no par real** do *Incondicional*. **Limite declarado:** a razão **depende da janela** (a sonda de 5 s deu 9,7×; a implementação, quadro de 256 ms, 31,9×) — a direção e o corte se mantêm, o número absoluto **não** é comparável entre janelas. CHANGELOG `[feat]`.

> **F2b IMPLEMENTADO em 2026-11-29 (a melodia do instrumental vira NOTA):** módulo novo **`motivo`** (`crates/mir_engine/src/motivo.rs`) + campo **`motivos`** no relatório + linha no resumo (`em X s (já em Y s · contorno N% igual)`). **Método = o medido nesta frente:** a **direção do contorno** (0,669 × 0,485), **invariante à transposição** — o caso do dono, *“harmonias diferentes, mas melodias dentro da estrutura”*; o passo sai da **tabela de nomes do motor** (`chords::nome_da_classe`). **Validado no instrumental real** (*Desde os confins*): o detector achou **`em 71,6 s (já em 27,9 s)`** — os **72 s** da medição da sessão. **3 testes** (repetido, transposto, e o controle que **não inventa**). **O que a medição exigiu:** o primeiro corte deu **35 voltas em 228 s** e o meu diagnóstico inicial (*curta distância*) estava **errado** — as voltas eram **distantes**, o problema era **granularidade** (janelas sobrepostas); com a **fusão** de detecções contíguas caiu para **16** e a repetição real ficou na frente. Guarda de **15 s** de distância mínima. **Suíte verde.** **Pendente:** a atribuição automática da fonte; cortes 0,75/15 s são os primeiros.

### F1 — `contra-canto`: a repetição que é **da voz** e a que é **da guitarra** (medido, 2026-11-29)

O dono: *"o cantor canta 1 frase, o **backing vocal repete a mesma frase** logo após ou no meio da frase do cantor — às vezes **sobrepondo**… e eu, sendo guitarrista, faço isto **melodicamente**, repetindo a melodia do canto, mas **na guitarra**."* Medido nos três stems (mesma música, mesmo bloco):

| onde a melodia repete | bloco 147,9–207,8 s | bloco 209,6–228,5 s |
|---|---|---|
| **MIX** (a medição anterior) | **0,669** em 58 s (mediana 0,485) | — |
| **VOZ separada** (Demucs) | **0,605** em **32 s** (0,519) | **0,840** em 188 s (0,620) |
| **INSTRUMENTAL** (guitarra/base/bateria) | **0,593** em **72 s** (0,523) | **0,786** em 162 s (0,371) |

**Os dois acontecem, e com força comparável** — a voz repete (contra-canto vocal / repetição cantada) **e** o instrumental ecoa a melodia (contra-canto instrumental). **E o MIX conflaciona os dois**: a medição anterior apontava 58 s, enquanto a voz aponta 32 s e a guitarra 72 s — **três fatos musicais diferentes** misturados num número só.

**Taxonomia acrescentada:**

| rótulo | o que é | consequência |
|---|---|---|
| **`contra-canto vocal`** | o backing repete a frase do cantor, **às vezes sobrepondo** | **mesma família do `overdub`**: **vozes simultâneas** — o ASR ouve as duas |
| **`contra-canto instrumental`** | a melodia do canto volta **na guitarra**, **sem palavras** | **é MÚSICA, não letra** ⇒ entra como **nota musical**, **não** como repetição de letra nem como omissão |

**Correção do claim anterior:** o "0,669 em 58 s" foi medido no **mix** e **conflaciona voz e guitarra**. Corrigido por stem: **voz 0,605 (32 s) × instrumental 0,593 (72 s)**.

**Consequência de desenho (a implementar):** o sinal de repetição melódica deve ser lido **por stem** — **na voz** ⇒ repetição de letra (conta como **letra entregue**); **no instrumental** ⇒ **nota musical**. **Sem separar os stems, atribui-se à letra uma repetição que é da guitarra** — mais um viés, e do mesmo tipo dos que já fechamos.

### F2 — a **assinatura de timbre** ATRIBUI (não separa): medido com a STFT do motor (2026-11-29)

O dono: *"lembra quando eu instruí sobre o **registro vocal**, a **assinatura musical**? **Cabe aqui!** A repetição vira **feature para a cifra e para a futura partitura** quando se trata de **overdub vocal**. Estas vozes possuirão **timbres diferentes** em grande parte dos casos!"* — **Calha**: o que foi falsificado em 2026-11-28 (v0: trocar a entrada pelo stem vocal não recupera linha) foi a assinatura como **SEPARADOR**. Aqui ela volta como **ATRIBUIDOR** — e aí tem **alvo medível**.

Medição (sonda **fora do repo**, descritores da **STFT do próprio motor** — `Spectrogram::quadros` + `energia_banda` + `harmonico`/HPSS: centroide, rolloff85, planicidade, HNR e 3 bandas). Identificação dos arquivos **conferida por soma**: `mix − voz − instrumental = **−31,0 dBFS**` (−16,8 dB sob o mix ⇒ `mix ≈ voz+inst`; `stems17/02` = **voz**, `confins_inst16` = **instrumental**).

| par | distância relativa |
|---|---|
| **VOZ: repetição 148–208 s × origem 28–68 s** | **0,066** |
| VOZ: origem × **outra seção** (78–118 s) | 0,062 |
| VOZ: repetição × outra seção | 0,084 |
| **VOZ × INSTRUMENTAL** (mesmo instante) | **0,32–0,45** |
| INSTRUMENTAL: origem × repetição | 0,252 |
| INSTRUMENTAL: repetição × outra seção | 0,488 |

**Três conclusões, todas com número:**
1. **Na voz o descritor separa ~5×** (0,06–0,08 dentro-da-voz × 0,32–0,45 contra fonte diferente) ⇒ **existe limiar** ⇒ a assinatura de timbre **atribui** de quem é a repetição.
2. **Nesta gravação a repetição é a MESMA voz** (0,066 ≈ 0,062, e menor que uma seção diferente) ⇒ é o caso **`overdub`** (a mesma voz dobrada) — exatamente o caso em que a regra já registrada diz que um separador por assinatura **não pode** funcionar. O dono disse *"em grande parte dos casos"*: a medição **não o contradiz** — mostra **uma** gravação em que os timbres **não** diferem **e prova a sensibilidade** do instrumento para pegar as em que diferem.
3. **No INSTRUMENTAL o descritor NÃO serve** (variação interna 0,25–0,49 = mesma ordem da diferença entre fontes: a guitarra muda de timbre ao longo da música) ⇒ o teste de timbre tem de ser feito **na voz** — coerente com o aceite de F1.

**Feature para a cifra/partitura (o encaminhamento do dono):** o timbre decide se a repetição entra como **UMA voz** (a mesma, repetindo) ou **DUAS vozes** (segunda linha/harmonia) — é a **contagem de vozes** da partitura e a marca `contra-canto` na cifra.

**Aceite:** a natureza da repetição (`overdub` de mesma voz × `contra-canto` de outra voz) é declarada **pelo timbre medido na VOZ**, com **controle embutido** (dentro-da-voz ≤ ~0,1 × fonte-diferente ≥ ~0,3, mesmo descritor).

**Limite declarado:** a medição usa a **média da região**; se as duas vozes **se sobrepõem** (o caso que o dono descreveu), a média pode mascarar. **Próximo teste:** a **distribuição por quadro** (largura/bimodalidade do centroide e do HNR) na repetição × origem. **Previsão falsificável:** em música com **outro cantor** no backing, a repetição deve dar distância ≫ 0,06.

### F3 — expansão de **timbres instrumentais**: sopro/metais × cordas (registrado, 2026-11-29)

O dono: *"isto me fez pensar em expansão de timbres instrumental: **sopro/metais** · **cordas (clássico)**. Sabermos separar estes timbres é um **ganho**!"*

**Por que é ganho, no encaminhamento já aceito:** o F1 fechou que a repetição no **instrumental** vira **nota musical** (não letra); o F2 fechou que o **timbre** atribui a natureza. Falta **qual instrumento** — e isso muda o que sai na **cifra** e na **partitura**: guitarra/teclado ⇒ cifra de acordes; **cordas/sopro** ⇒ **linha sustentada** (pad/nape, harmonia de seção), com a **contagem de vozes** da seção. Sem separar as famílias, o eco instrumental entra como se fosse o mesmo instrumento do resto — e a partitura mente sobre quem toca.

**O que já existe para isto (composição, sem dependência nova):** `spectrum::{quadros, energia_banda, harmonico (HPSS — tira percussão)}`, `onset::detectar`, `melody` (F0 por trecho) e `dynamics`. **O que NÃO basta:** centroide/rolloff/planicidade/HNR separam *fontes* (voz × instrumental, provado em F2), mas **não** separam famílias dentro do instrumental — o próprio F2 mediu que a variação interna do instrumental (0,25–0,49) é da **mesma ordem** da diferença entre fontes.

**O eixo que falta é o ENVELOPE, não o espectro:**

| família | ataque | sustentação | decaimento | vibrato |
|---|---|---|---|---|
| **cordas (arco) / sopro** | lento (arco) / médio | **alta** | lento | **sim** (vibrato) |
| **metais** | rápido | alta | médio | sim (mais amplo) |
| **cordas (dedilhado) / guitarra** | **rápido** | baixa | **rápido** | não |
| **percussão** | impulsivo | ~0 | rápido | não |

**Previsão falsificável, tirada do depoimento do dono:** *"eu, sendo guitarrista, faço isto melodiacamente, repetindo a melodia do canto **na guitarra**"* ⇒ o eco melódico no instrumental deve ler **DEDILHADO** (ataque rápido + sustentação baixa + decaimento rápido), **não** sustentado. É o **primeiro teste** desta frente: mede-se ataque/sustentação/decaimento (e vibrato) no instrumental, com **controles dentro da própria gravação** — a **voz** (nota sustentada = controle positivo de "sustentado") e um trecho **percussivo** (controle de "impulsivo").

**Aceite:** (a) o eco da melodia no instrumental é classificado numa família com **controle embutido** (voz sustentada e percussão impulsiva têm de cair em extremos opostos no mesmo descritor); (b) a família entra na **cifra** (acordes × linha) e na **partitura** (vozes por seção). **Limite a declarar:** separar as famílias **sopro/metais × cordas de arco** exige **material real com esses timbres** — o corpus atual é guitarra/baixo/bateria (o próprio F2 mediu a guitarra distorcida: `E5`/`A5`/`Esus4`) ⇒ **sem material rotulado, o par arco×metal NÃO se mede** (não se inventa rótulo com o próprio descritor). **Não-medido: as famílias sopro/metais e cordas de arco.**

#### F3.1 — primeira rodada medida (2026-11-29): o instrumento passou no controle conhecido e **falsificou duas hipóteses minhas**

**(a) A v1 da sonda estava QUEBRADA — e não virou resultado.** Salto 512 ⇒ **32 ms por quadro**, e ataque de guitarra tem 5–20 ms: saiu `ataque_ms = 0` e `sustent% = 100` **em tudo** (inclusive no instrumental e na voz). Descartada. **Lição de método: instrumento sem controle de resposta conhecida não se lê.**

**(b) v2 com CONTROLE SINTÉTICO de envelope conhecido por construção** (dedilhado: ataque 5 ms/τ=0,15 s · arco: 250 ms/τ=8 s · metal: 20 ms/τ=0,9 s + vibrato), salto 32 (**2 ms/quadro**), envelope do **HPSS do motor**:

| controle sintético | onsets/s | crista | ataque_ms | sustent% | decaimento dB/s |
|---|---|---|---|---|---|
| **dedilhado** | 1,9 | **2,76** | **2** | **19** | 5,61 |
| **arco** | **0,3** | **1,62** | 0* | **70** | **0,93** |
| metal | 1,9 | 1,72 | 10 | 60 | 3,79 |

⇒ **valida** sustentação, crista, decaimento e densidade no eixo **sustentado × dedilhado**. (*Ataque de **fade longo satura em 0**: a medida não excede o início da janela — limite declarado.)

**(c) No material real (instrumental e voz), duas hipóteses MINHAS caíram:**

| região | onsets/s | crista | ataque_ms | sustent% | decaimento dB/s |
|---|---|---|---|---|---|
| INSTR: intro 0–24 s | 0,1 | 2,23 | 2 | 37 | 3,82 |
| INSTR: refrão 24–40 s | 0,9 | 2,85 | 2 | 69 | 9,76 |
| **INSTR: eco 68–76 s** | 2,9 | 4,78 | 10 | 45 | **26,66** |
| **INSTR: eco 148–208 s** | 3,0 | 4,64 | 14 | 70 | **27,95** |
| VOZ: origem 28–68 s | 3,2 | 3,32 | 12 | 78 | 12,54 |
| VOZ: repetição 148–208 s | 3,4 | 3,48 | 12 | 89 | 11,87 |
| VOZ: outra seção 78–118 s | 1,9 | 2,89 | 2 | 78 | 8,70 |

- **FALSIFICADO: densidade de onsets e ataque de nota NÃO separam voz × instrumento dedilhado** — a voz dá **3,2–3,4 onsets/s** e **12 ms** de ataque: **a sílaba tem ataque rápido como a palhetada**. Não podem ser o discriminante de família sozinhos (era a minha hipótese).
- **O eixo que separa é DECAIMENTO + SUSTENTAÇÃO:** o **eco do instrumental decai 26,7–28,0 dB/s** (sustentação 45–70%), a **voz decai 11,9–12,5** (78–89%) e o **trecho sustentado da intro 3,8** ⇒ **o eco lê DEDILHADO/CURTO — coerente com o depoimento do dono** (ele repete a melodia **na guitarra**) —, mas **a atribuição conclusiva de família (guitarra × sopro/metais × cordas) exige material real rotulado**, e o decaimento é medida **relativa à fonte**, não rótulo absoluto.
- **Aceite (a) cumprido:** o eco caiu no extremo **curto/dedilhado** e a voz no **sustentado**, com o controle sintético separando os mesmos extremos. **Pendente (b):** levar a família à cifra/partitura.
- **Previsão falsificável para o par sopro/metais × cordas:** com material rotulado, **arco** deve dar decaimento ≪ 3 dB/s **e** vibrato detectável; **metal** deve dar sustentação alta **com** decaimento lento e ataque rápido (o caso que hoje **não** consigo separar do arco sem material). **Não-medido.**

#### F3.2 — o material veio: **sopro/metal MEDIDO** (Toque no Altar/Trazendo a Arca, “Aleluia Hosana”, 2026-11-29)

O dono entregou o caso: *“antes de entrar o canto (não a parte ministrada, fala do cantor), tem um **metal marcante** ali, **sopro**… a música toda tem sopro/metal.”* **Arquivo identificado por metadados** — `~/Music/Repertorio/Trazendo a Arca/Aleleuia, Hosana (Ao Vivo) [3GtFSFcQ4FU].m4a`: *title* **“Aleluia Hosana”**, uploader **“Toque no Altar”** (nome anterior do Trazendo a Arca), **232 s** ✔ (o nome do arquivo escreve “Aleleuia”). O motor achou a seção do depoimento: **`introducao` 0–23,6 s, energia relativa 0,40** (mais baixa que os refrões — coerente com “metal marcante” sobre base enxuta).

**O contraste decisivo é DENTRO da mesma gravação** (mesmo mix, mesmo mastering, seções adjacentes) — o que **tira** o confundidor de comparar músicas diferentes:

| região | centroide | rolloff85 | planicid | HNR | b900-3k | onsets/s | crista | ataque | decai dB/s |
|---|---|---|---|---|---|---|---|---|---|
| **INTRO (metal) 0–23,5 s** | **895** | **1511** | 0,179 | **0,503** | **0,323** | **0,5** | **3,99** | **2 ms** | 11,69 |
| interlúdio 23,5–41,5 s | **405** | **691** | 0,146 | **0,740** | 0,235 | 0,7 | 3,45 | 2 ms | **3,91** |
| refrão 41,5–56,6 s | 812 | 1354 | 0,353 | 0,534 | 0,207 | 2,4 | 2,61 | 28 ms | 4,49 |
| final 211–231,5 s | 660 | 1107 | 0,293 | 0,647 | 0,254 | 4,5 | 2,40 | 26 ms | 16,85 |

- **Dentro do mesmo take**, a distância **intro-metal × interlúdio = 0,367** (só interlúdio×refrão chega a 0,398), e a **direção é a prevista**: o metal é **mais brilhante** (centroide 895 × 405; rolloff 1511 × 691), com **mais 900–3 000 Hz** (0,323 × 0,235) e **HNR menor** (0,503 × 0,740) — mais **aspereza** no espectro, o “rasp” do naipe.
- O **interlúdio** (HNR 0,740 / centroide 405) lê **como o programa de guitarra** da âncora (Confins: HNR 0,66–0,77 / centroide 572–812) ⇒ **o descritor separa as duas naturezas no mesmo take**.
- **Programa com sopro × programa de guitarra** (mix × mix, o par como-par): **planicidade 0,18–0,39 × 0,09–0,12 — sem sobreposição** em 11 janelas; **HNR 0,50–0,65 × 0,66–0,77**.
- **Sopro/metal = poucos onsets + ataque rápido + crista alta + decaimento lento** (0,5/s · 2 ms · 3,99 · 11,7) — **o oposto** da guitarra dedilhada (3,0/s · 14 ms · 4,64 · **27,9**) ⇒ **o par sopro × cordas dedilhadas fica separado nos DOIS eixos** (espectro e envelope).
- **Nuance que corrige o F3.1:** a **densidade de onsets funciona aqui** (0,5/s no metal × 2,4–4,5/s nos refrões) porque o metal **sustenta notas longas** — o que o F3.1 falsificou foi usá-la entre **voz × dedilhado** (a sílaba ataca rápido). Não é contradição: **é o mesmo eixo, aplicado a quem sustenta**.
- **Achado colateral que interessa a F1/F2:** o detector de melodia do motor reporta **F0 desde 0,0 s** nesta música ⇒ **ele ouve o metal como “melodia”**. Num mix **sem stems**, o **naipe de sopro pode ser tomado por voz** — mais um motivo para a leitura **por stem** de F2.
- **Limites declarados:** (1) é **mix**, sem stems (o HPSS tira a percussão, mas baixo/guitarra/teclado seguem no envelope); (2) **a faixa arco × metal ainda não tem material de arco** — o que ficou separado foi **brass-rich/brilhante × guitarra-escura/tonal**, e a previsão do arco (decaimento ≪ 3 dB/s + vibrato) **segue não-medida**; (3) **vibrato não medido** (a sonda não extrai F0 por quadro — próximo instrumento).
- **Aceite F3(a) cumprido com material do próprio dono.** **Pendente:** (b) família → **cifra/partitura**; e o **controle de cordas de arco** (material rotulado).

#### F3.3 — busca do lado ARCO nos candidatos do dono (2026-11-29): 2 negativos medidos e **1 lead forte**

O dono não confirmou o rótulo (a pergunta expirou), então **medi os candidatos do repertório** e deixo o rótulo para ele — o **negativo com número** vale mais que a espera.

| candidato medido | onsets/s | crista | ataque | sustent% | **decai dB/s** | planicid | HNR |
|---|---|---|---|---|---|---|---|
| Asaph Borba — *Alto Preço* (Acústico), 45 s janelas | 1,0–4,0 | 2,76–3,98 | 2–30 ms | 75–90 | **10,2–14,0** | 0,036–0,187 | 0,64–0,83 |
| Coral Bom Pastor — *Celebrai a Cristo* (ao vivo) | 2,1–4,4 | 3,5–5,0 | 2–20 ms | **16–59** | **7,0–18,4** | 0,090–0,105 | 0,57–0,62 |

- **Nenhum dos dois apresenta a assinatura prevista para ARCO** (decaimento **≪ 3 dB/s**): o *Alto Preço* decai **10–14 dB/s** com sustentação alta (é **cordas dedilhadas + voz** num arranjo acústico) e o **coral ao vivo** é dominado por **percussão** (sustentação baixa 16–59%, decaimento alto).
- **Mas o INTRO do *Alto Preço* (0–16,3 s, `introducao`, energia 0,37) é o LEAD mais forte que medimos:** **0 (ZERO) onsets em 16,3 s** e o espectro **mais tonal e menos ruidoso de tudo até aqui** — **planicidade 0,0211 · HNR 0,876 · centroide 632 · rolloff 999**. É o **extremo oposto** do metal (0,179 / 0,503) e **além** da guitarra (0,089 / 0,769). **Textura contínua, sem ataque nenhum, puramente tonal** — o perfil de **arco ou pad sustentado**.
- **Paisagem de famílias medida até agora (tudo STFT do motor):** metal **0,179 / 0,503 / 0,5 onsets/s** · guitarra **0,089–0,118 / 0,76–0,77 / 0,7–0,9** · **sustentado-tonal (intro do Alto) 0,021 / 0,876 / 0,0** · coral-percussivo 0,09–0,11 / 0,57–0,62 / 2,1–4,4. ⇒ os descritores **ordenam os programas num eixo coerente** (aspereza × tonalidade × ataque).
- **Limites declarados:** (1) com **0 onsets** o meu **decaimento NÃO é computável** (a medida é por nota) — **limite do instrumento para textura contínua**; (2) o perfil sustentado-tonal **não separa arco de pad/teclado** — quem separaria é o **vibrato** (bowed tem vibrato), que é **o instrumento que ainda não construí**; (3) é a **mistura** (sem stems).
- **Erro de harness que eu cometi e registro:** rodei **dois CLIs em paralelo com `2>/dev/null`** e **descartei o stderr** — os dois morreram e escreveram **0 bytes**, e eu quase registrei isso como falha do produto. Sozinhos, ambos rodaram (`CLIEXIT=0`, 100 KB e ~100 KB). **Lição: nunca descartar stderr numa medição** (não é bug do motor).
- **Próximo passo do arco:** o dono confirmar **o que toca no intro do *Alto Preço*** (cordas/pad) — e, se for cordas, construir o **descritor de vibrato** (F0 por quadro) para separar **arco × teclado**. **Aceite F3 (a)** segue cumprido; **(b)** pendente.

#### F3.4 — A CAUDA DO yt-dlp: vinheta do canal + prévia de OUTRA música (achado do dono, medido, 2026-11-29)

O dono: *“a música acaba aos 4 minutos e o áudio tem 4m49s **devido ao yt-dlp**. A música acaba, tem uma chamada com **‘violino e cordas’** do tema do canal, e uma **prévia de outra música** — às vezes do mesmo cantor, outras de outros… isso **quebra um pouco**. Tocou ao final **‘Comunhão e Adoração’**, apenas um trecho!”*

**Medido em `Paulo Rogério/Ao Que É Digno (Ao Vivo) [RaIM579pqpM].m4a`** (`~/Music/Repertorio/Paulo Rogério/`), 289,7 s = **4m49,7s** (a conta do dono fecha):

| trecho | tempo | o que é |
|---|---|---|
| **música** | **0–240 s** | fade de saída (RMS caindo -13,5 → -34,4) |
| **vão** | **241,5–242,0 s** | **silêncio DIGITAL absoluto (-240 dBFS)** |
| **vinheta do canal** | **242–248 s** | “violino e cordas” (o tema do canal) |
| **prévia de outra música** | **248,5–289,7 s** | **“Comunhão e Adoração”** — outra música, dentro do mesmo arquivo |

**Consequências de PRODUTO (não é detalhe de corpus):** (a) o relatório trata a cauda como **parte da música** — as últimas seções, a **tonalidade** e a estrutura da cauda passam a poluir a análise; (b) **em 263 arquivos** do repertório (`find ~/Music/Repertorio -name '*.m4a' | wc -l`) isso é sistemático; (c) **a regra de detecção NÃO pode ser só o vão** — medido: o vão sozinho dá **falso positivo no início** do *Alto Preço* e numa **pausa musical interna aos 8,2 s** do stem vocal da *Desde os confins*. **O que separa a cauda é o VÃO + MUDANÇA DE CONTEÚDO depois dele:** medido, **vinheta × prévia = 0,393** de distância (planicidade 0,058 × **0,331**; onsets 0,7/s × **4,8/s**) — dois programas diferentes colados. **Regra a implementar:** vão ≥ 0,3 s + trecho seguinte com **conteúdo/tonalidade diferente** ⇒ **cortar ou marcar** a cauda (nunca analisar como música).

**Auditoria das MINHAS próprias medições (feita, não presumida):** varri os 7 arquivos que usei — **só o *Ao Que É Digno* tem cauda**; `hosana16`, `alto16`, `coral16`, `mix16/02`, `confins_inst16` e `stems17/02` **não** têm vão com retorno a nível cheio perto do fim ⇒ **as janelas que eu medi nas rodadas F3.2/F3.3 NÃO estão contaminadas**. (*Alto Preço*: o “vão” detectado é o **fade-in do início**, aos 0 s.)

**A vinheta é a REFERÊNCIA DE ARCO que faltava** (o dono diz que é violino e cordas): **planicidade 0,0583 · HNR 0,791 · 0,7 onsets/s · centroide 598** — a família **sustentado-tonal**, e **distinta da prévia** (distância 0,393). **Limite declarado:** é uma **vinheta de 6 s, produzida** (não é execução musical) e fica **mais perto dos números da guitarra** (0,089 / 0,769) do que do intro do *Alto Preço* (0,021 / 0,876) ⇒ **arco × teclado segue exigindo o VIBRATO**.

**VIBRATO v1: QUEBRADO, e eu descarto os números.** Mediu **715 cents** (vinheta) e **1002 cents** (fim da música) de desvio-padrão de F0 — **absurdo** (100 cents = 1 semitom) ⇒ o estimador de F0 por autocorrelação **erra oitava** (pico cru, sem normalização e sem **porta de periodicidade**). **Não vira resultado.** Próximo passo, seguindo o princípio do projeto: **não escrever um terceiro estimador de F0 — compor com o F0 que o motor já extrai** (`melody::extrair` usa o método correto).

**Erros MEUS de harness nesta rodada (dois, ambos registrados):** (1) **rodei a conversão e a análise em paralelo** e li um WAV pela metade (`0.0s`) — o mesmo erro de *produtor/consumidor concorrente*; (2) os **dois CLIs em paralelo com `2>/dev/null`** (F3.3). **Lição única: numa medição, serializar e nunca descartar stderr.**

**IMPLEMENTADO em 2026-11-29 (o dono pediu: *"a detecção de calda precisa ser implementada para não entrar vinhetas, nem 'demonstrações' curtas de uma próxima música"*):** módulo **`crates/mir_engine/src/cauda.rs`** + `Opts.manter_cauda` (default **false** = corta) + campo **`cauda`** no `Report` + **`--manter-cauda`** na CLI. **Vão** por nível curto próprio (blocos de 50 ms — a curva de `dynamics`, janela de 3 s, **não** enxerga vão de 0,5 s: medido) + **mudança de conteúdo** por croma com **limiar relativo à própria música** (`1,4×`, piso 0,10) — o limiar saiu do dado: a cauda real deu **0,198** contra limiar **0,134** e variação própria **0,095**. **Medley protegido** (a exigência do dono): cauda **< 75 s** ⇒ **CORTAR**; **≥ 75 s** ⇒ **`suspeita_medley`, MARCAR e NÃO cortar**. **Validado:** *Ao Que É Digno* **289,7 → 242,0 s** · *Aleluia Hosana* **231,8 s intacta**. **6 testes** de resposta conhecida + suíte completa verde. **Dois falsos positivos que os TESTES pegaram:** fixture de 22 s cortado para 17 s (→ guardas de **90 s** e **15 s**) e material uniforme cortando com 0,006 (→ **piso 0,10**). **Limite:** vão na 2ª metade com seção legítima em outra tonalidade pode cortar — vigiar. CHANGELOG `[feat]`.

#### F3.5 — o critério do dono é MEDÍVEL: **LINHAS INDEPENDENTES** (não timbre) — e sustenta a hipótese (2026-11-29)

O dono: *“Alto Preço tem cara de realmente serem **cordas** e não **pads tocados pelo teclado**, pois eles **caminham em melodias diferentes**.”* ⇒ é um critério **novo e não-tímbrico**: **independência dos ataques entre registros** (linhas que entram/mudam em tempos diferentes × bloco harmônico que muda junto).

**Instrumento (sonda fora do repo, composto do motor):** `onset::detectar_banda` (novidade da banda **normalizada pela própria média** → `detectar`) em **3 bandas** (180–420 / 500–1100 / 1300–2600 Hz) + **coincidência de onsets entre bandas** (±120 ms).
**Erro meu corrigido antes de medir:** na v1 usei `onset::detectar` na **energia crua** — piso `média + k·desvio` **nunca é superado em textura sustentada** ⇒ **0 onsets em tudo, inclusive no controle**. O motor **já tinha** a composição certa (`detectar_banda`); era eu usando a peça errada.

**CONTROLE SINTÉTICO (mesmo timbre; só a independência muda):** `linhas_independentes` (3 notas entrando em 0,00/0,25/0,45 s) ⇒ **coincidência 0,00**; `pad_bloco` (as **mesmas** 3 notas entrando juntas) ⇒ **1,00** ⇒ **instrumento validado por resposta conhecida.**

**Material real (coincidência de onsets entre bandas):**

| região | coincidência |
|---|---|
| **ALTO Preço — INTRO 0–16,3 s** | **0,39** ← **a MENOR de todo o material** |
| ALTO Preço — 16,3–35 s | 0,52 |
| ALTO Preço — 90–135 s | 0,59 |
| ALTO Preço — 240–275 s | 0,67 |
| HOSANA — metal 0–23,5 s | 0,50 |
| HOSANA — interlúdio | 0,58 |
| HOSANA — refrão | 0,62 |
| HOSANA — final | 0,83 |
| DIGN — fim da música | 0,75 |
| DIGN — prévia | 0,74 |
| DIGN — vinheta | 0,00 (**n = 7 onsets — degenerado, NÃO conta**) |

⇒ **o intro do *Alto Preço* é o ponto mais “linhas independentes” que medimos** (0,39 × 0,50–0,83 em todo o resto), e é **exatamente** o trecho que o dono aponta como cordas ⇒ **a hipótese do dono fica SUSTENTADA pela medição**. Na própria música a ordem é **monotônica** (0,39 → 0,52 → 0,59 → 0,67): o intro é o mais polifônico e o fim o mais “bloco”.

**Limites declarados:** (a) o que a medida detecta é **movimento independente (polifonia)** — **não “arco”**: um **teclado com contracanto arpejado** também baixaria a coincidência; (b) **não há negativo REAL rotulado** no corpus (o extremo “bloco” só está validado no **sintético**, 1,00) ⇒ o número 0,39 do intro é **relativo**; (c) a vinheta deu **n = 7 onsets** ⇒ **degenerado, não conta** (apesar de 0,00 ser consistente com arco); (d) **vibrato segue quebrado** (v1) — é ele que fecharia **arco × teclado**.

**Aceite:** “linhas independentes” entra na taxonomia como **sinal de NAIpe/seção** (com controle sintético) e **o dono confirmou a natureza** (cordas, não pad). **Pendente:** o **vibrato** (F0 do motor) para separar arco × teclado; e o negativo **real** de pad rotulado.

> **ATUALIZADO em F4 (2026-11-29, medido no material do dono):** ele levantou que **dois tecladistas em teclados separados fariam o mesmo** — e o material confirmou: dois violinos em **terças paralelas = 0,56**, trio de cordas **0,70**, violino+violoncelo **0,68** ⇒ **mesma zona do bloco de teclado (0,69)**, longe dos intros de cordas expostos e independentes (0,15–0,39). Esta medida é **textura de naipe — nunca rótulo de família**; a família sai do **eixo espectral** (planicidade + HNR).

#### F4 — O MATERIAL DE ARCO DO DONO (5 clipes): a POLIFONIA não identifica arco; o TIMBRE identifica (2026-11-29)

O dono mandou cinco referências por link (`yt-dlp`, convertidas a 16 kHz mono, medidas com as sondas já validadas): **dois violinos em terças/quintas paralelas** · **violino + violoncelo** (hino CCB 260) · **violoncelo + violino + piano** · **2 violinos + 1 violoncelo** · cover com a **melodia do vocal no violino** (com pad+piano) · e a referência orquestral (“Titanic”).

| material | **planicidade** | HNR | **coincidência** | onsets/s | decai dB/s |
|---|---|---|---|---|---|
| **dois violinos (terças paralelas)** | **0,0051** | **0,936** | **0,56** | 1,6 | 13,4 |
| **violino + violoncelo** | **0,0061** | **0,945** | **0,68** | 1,4 | 13,2 |
| **cello + violino + piano** | **0,0022** | 0,909 | **0,64** | 2,7 | 10,9 |
| **2 violinos + 1 violoncelo** | **0,0114** | 0,857 | **0,70** | 2,5 | 10,2 |
| **cordas orquestrais — Swan Lake** (Tchaikovsky) | **0,0002–0,0037** | **0,914–0,951** | **0,29** (início exposto) → **0,79** (meio denso) | — | — |
| *(ref.)* **TECLADO puro** — *Amor Fraternal* | 0,0601 | 0,785 | 0,69 | 1,9 | 6,7 |
| *(ref.)* guitarra — *Desde os confins* | 0,089–0,118 | 0,66–0,77 | 0,79 (denso) | 0,7–5,1 | 4,6–24,4 |
| *(ref.)* sopro/metal — *Hosana* | 0,179 | 0,503 | 0,50 | 0,5 | 11,7 |

**1. O critério de “linhas independentes” (F3.5) NÃO identifica arco — e o dono estava certo ao dizer que dois tecladistas fariam o mesmo.** Medido: dois violinos em **terças paralelas** dão **0,56**, o trio de cordas **0,70**, violino+violoncelo **0,68** — a **mesma zona** do bloco de teclado (**0,69**) e longe dos intros de cordas **expostos e independentes** (0,15–0,39). ⇒ **o que a medida lê é MOVIMENTO (mútuo × independente), e arco pode ser os dois**: paralelo/homofônico (0,56–0,70) **ou** independente (0,15–0,39). **Não é, em nenhum caso, rótulo de família.**

**2. O TIMBRE separa as famílias, com margem — e é aí que a atribuição que o dono pediu existe.** **Planicidade**: **cordas orquestrais 0,0002–0,0037** < **cordas de câmara 0,0022–0,0114** < **teclado 0,060–0,076** < **guitarra 0,089–0,118** < **sopro/metal 0,179** — ordenação **monotônica** com **30 a 300× de separação entre cordas e teclado**; **HNR**: cordas **0,857–0,951** (o mais alto de tudo) × teclado 0,769–0,791 × guitarra 0,66–0,77 × metal 0,503. O arco é **maximamente tonal e estável** no espectro; teclado/guitarra/metal trazem aspereza em graus crescentes. **E o Swan Lake dá o extremo** (0,0002 no início exposto, com a coincidência em 0,29 — o famoso solo — contra 0,79 no meio denso): **exposição ⇒ coincidência baixa; densidade ⇒ alta**, a mesma leitura de textura de F3.5, agora numa orquestra.

**Limites declarados:** (a) são **clipes curtos** (Shorts, 43–134 s) e **produzidos** — reverb, compressão e mixagem mexem na planicidade; (b) o **piano dentro do trio** (2,7 onsets/s) **não** subiu a planicidade acima de 0,0022 — as cordas dominam o conteúdo harmônico; (c) **n pequeno** (4 clipes de arco, 1 de teclado rotulado) ⇒ **separação forte neste conjunto, não limiar universal**; (d) **falta o vibrato** (F3.7) — é ele que separa **arco × teclado sustentado** quando o espectro empata, e é o único instrumento ainda em falta.

**Onde isto deixa a frente:** a **família** sai do **eixo espectral** (planicidade + HNR), não da polifonia; a **textura de naipe** sai da coincidência; e o **vibrato** fecha arco × teclado. **Aceite F3(a)** cumprido com material do dono; **(b)** família → cifra/partitura segue pendente.

> ⚠️ **CORRIGIDO EM F5 (2026-11-29): a afirmação acima está ERRADA.** Material novo do dono (1 h e 18 min de **teclado/pad**) mediu **planicidade 0,0000** — **abaixo das cordas**. O eixo espectral **não é família**; ver F5.

#### F5 — FALSIFICAÇÃO: a planicidade **NÃO** é família — o pad de teclado é o mais puro de todos (2026-11-29)

O dono mandou os **dois negativos que faltavam** — e eles derrubaram a conclusão de F4:
- **1 h de fundo musical com teclado** (`vphkMPgKElk`, 3.602 s — “dá pra quebrar em pedaços para medir e ver as variações”);
- **17m59s, gravado ao vivo**, com **variações de timbre no pad** (`IjQJesa_-2o`, 1.079 s).

Medido por **janelas de 30 s** (mesmo método, sonda `distribuicao`):

| material | planicidade (mediana · max) | janelas na “faixa das cordas” (≤ 0,0114) |
|---|---|---|
| **teclado/pad — 1 h** | **0,0000 · 0,0001** | **120 de 120 (100%)** |
| **teclado/pad — 18 min (ao vivo)** | **0,0000 · 0,0006** | **35 de 35 (100%)** |
| cordas orquestrais (Swan Lake) | 0,0003 · 0,0049 | 6 de 6 (100%) |
| violino (tutorial, 60 s) | 0,0100 | 1 de 1 (100%) |
| **TECLADO com piano+ritmo** (*Amor Fraternal*) | **0,0711 · 0,0755** | **0 de 4 (0%)** |

**⇒ Duas conclusões que matam a leitura de F4:**
1. **O teclado/pad é o material MAIS tonal de todos** (0,0000), **abaixo das cordas** (0,0003) — um pad de synth é **mais puro** que uma corda friccionada (que traz ruído de arco, ressonância de corpo e vibrato). A ordenação que eu publiquei (cordas < teclado) é **falsa**; ela é, no máximo, **acústico × sintético em direções que eu não previ**.
2. **O MESMO teclado dá 0,0000 e 0,0711** conforme o arranjo (pad sustentado × piano+ritmo com transientes). ⇒ **a planicidade mede a PUREZA TONAL DO TRECHO, não a família do instrumento.** O que F4 mediu foi **“teclado com piano+ritmo” × “instrumentos acústicos”** — e eu li isso como “teclado × cordas”. **Erro meu, publicado, e agora corrigido com número.**

**Estado honesto da frente da família, depois de tudo:** **“qual instrumento” NÃO está resolvido.**
- **coincidência de onsets** = **textura/arranjo** (nunca família) — F3.5/F4;
- **planicidade/HNR** = **pureza tonal do trecho** (nunca família) — **F5, falsificado**;
- **vibrato** = **não validado** (sintético 7×, real 1,3×) — precisa de **rastreador de pitch com segmentação de nota** (estrada (a), com ADR).

**Pistas que sobram, todas NÃO validadas:** ruído de arco / transiente de contato, envelope do harmônico, e o próprio vibrato. **Nenhuma medida.** O que a frente entrega hoje é **textura** (e isso a cifra/partitura usa), **não** o nome do instrumento.

#### F6 — o candidato de ALTA FREQUÊNCIA: separa as MEDIANAS, e as DISTRIBUIÇÕES se sobrepõem (2026-11-29)

Com a planicidade morta como família (F5), testei o próximo candidato físico: **o conteúdo em alta frequência** — nas cordas ele vem do **arco** (ruído de fricção/breu) e das ressonâncias do corpo; um pad de synth é **limpo** lá em cima. Medido com a sonda `distribuicao` (janelas de 30 s, **centroide** e **fatia 3–6 kHz**), sobre **4 gravações de pad** (1 h + 18 min + 2 × 20 min da playlist do dono, **+320 janelas**) contra as cordas:

| material | centroide (mediana) | **fatia 3–6 kHz (mediana · máx)** |
|---|---|---|
| pad 1 h | 253 Hz | 0,0001 · 0,0004 |
| pad 18 min (ao vivo) | 306 Hz | 0,0000 · 0,0033 |
| **padpl1** (20 min, vários tons) | 486 Hz | **0,0017 · 0,0047** |
| **padpl2** (20 min, vários tons) | 549 Hz | **0,0007 · 0,0012** |
| **pad menor** (8,6 min, tom menor) | **249 Hz** | **0,0000 · 0,0009** |
| **cordas — Swan Lake** | **684 Hz** | **0,0056 · máx 0,0112 · p10 0,0002** ⚠ |
| violino (tutorial) | 884 Hz | 0,0275 |
| teclado **com piano+ritmo** | 380 Hz | **0,0083** ⚠ |

**Duas leituras, e a segunda mata o candidato como classificador:**
1. **As MEDIANAS separam bem**: pads **≤ 0,0017** × cordas **0,0056** (e o máximo dos pads, 0,0047, fica **abaixo** do mínimo das cordas medidas) — **~3 a 20×** na mediana, e o centroide separa **486–549 × 684–884 Hz**.
2. **As DISTRIBUIÇÕES se sobrepõem**: o **p10 das cordas é 0,0002** — **dentro** da faixa dos pads (os trechos **sustentados e quietos** das cordas têm tão pouca alta frequência quanto um pad), e o **teclado com piano+ritmo (0,0083) cai na zona das cordas** (martelo e prato também trazem alta frequência). ⇒ **é conteúdo de alta frequência, não família**: nas cordas vem do arco, no teclado vem de martelo/prato.

**⇒ Nenhum dos QUATRO sinais medidos nesta frente é rótulo de família:**

| sinal | o que mede de fato | status |
|---|---|---|
| coincidência de onsets | **textura / arranjo** | nunca família (F3.5/F4 — “dois tecladistas”) |
| planicidade / HNR | **pureza tonal do trecho** | **falsificado** (F5 — o pad ganha das cordas) |
| centroide | **brilho** | **sobrepõe** (quieto das cordas ≈ pad) |
| fatia 3–6 kHz | **conteúdo de alta frequência** | separa **medianas**, **não** distribuições; piano+prato caem na zona das cordas |

O **pad em tom menor** (8,6 min) é o **extremo da família**: planicidade **0,0000 em todas as 17 janelas**, **HNR 0,982** (o mais alto de tudo que se mediu), centroide **249 Hz**, 3–6 kHz **≤ 0,0009** — e ele **confirma a sobreposição** já registrada (o p10 das cordas, 0,0002, segue abaixo do máximo deste pad, 0,0009). **Nota de método:** os itens `pl1`/`pl2`/`pl3` da playlist têm **exatamente o mesmo tamanho** de `padpl1`/`padpl2` — são as mesmas faixas, e **não se mede duas vezes** (medir duplicata inflaria a amostra e mentiria a distribuição).

**O que a família exigiria, agora com evidência acumulada:** um **modelo físico do som do instrumento** — **ruído de arco** medido **no ataque** (e não no agregado), **vibrato com rastreador de pitch e segmentação de nota** (estrada (a)), e **estrutura de parcial/inarmonicidade**. Não há atalho estatístico: **quatro tentativas, quatro reprovações no material real** — e é isso que os dados desta frente dizem hoje.

#### F7 — O CONTROLE PERFEITO (loops isolados por instrumento): as famílias se SOBREPÕEM em todos os eixos (2026-11-29)

O dono: *“Eu acho que tenho isto via **samplers** sobre ‘qual instrumento’… olha para a pasta `~/Music` como um todo, mas **não** no material do repertório.”* Achado: **`~/Music/Loops/01 Hip Hop/`** — **Apple Loops**, **um instrumento por loop, isolado, sem voz e sem mix**, da **mesma biblioteca**. ⇒ **o confundidor de “música diferente” desaparece**: trocando só o instrumento, qualquer diferença medida seria **do instrumento**. **136 loops medidos** (janela = o loop inteiro):

| família (rótulo da BIBLIOTECA) | n | **planicidade** (min–med–máx) | **centroide** (med) | **3–6 kHz** (med–máx) |
|---|---|---|---|---|
| SYNTH | 69 | 0,0000 – 0,0072 – **0,2302** | 746 Hz | 0,0500 – 0,2880 |
| PIANO | 34 | 0,0000 – **0,0003** – 0,0080 | 656 Hz | 0,0170 – 0,1290 |
| BRASS | 10 | 0,0006 – **0,0326** – 0,0767 | 805 Hz | 0,0490 – 0,0750 |
| PAD | 8 | 0,0000 – 0,0010 – 0,0249 | 343 Hz | 0,0090 – 0,0760 |
| **STRINGS** | 8 | 0,0012 – **0,0277** – 0,0488 | 612 Hz | **0,0800** – 0,1530 |
| **VIOLIN LEAD** | 1 | **0,0031** | **2145 Hz** ← o maior de tudo | **0,1450** |
| PIZZICATO | 2 | 0,0023 – 0,0092 | 691 Hz | 0,0310 |
| TRUMPET · SAX · FLUTE | 1 · 1 · 2 | 0,0025 · 0,0019 · 0,0000–0,0003 | 1501 · 1137 · 557–821 Hz | 0,095 · 0,095 · 0,007 |

**Três conclusões, e a terceira é a que encerra a questão:**
1. **As famílias se SOBREPÕEM em TODOS os eixos medidos.** A **planicidade** das cordas (0,0012–0,0488) está **dentro** da do brass (0,0006–0,0767) e cruza synth e piano; a **fatia 3–6 kHz** das cordas (0,004–0,153) cruza brass (0,002–0,075) e piano (0,017–0,129). O **violino solo tem planicidade 0,0031** — **abaixo da mediana das “strings”** e dentro da faixa do piano. **Nada separa.**
2. **Os rótulos da própria biblioteca são de ARRANJO, não de instrumento**: *“Falling Rain **String Synth**”*, *“Sophistication **String Pad**”*, *“Rise Up **Strings and Brass**”*. Medir “strings” por rótulo já é medir o arranjo — e num sampler, o “strings” **é** um patch de synth.
3. **O QUE OS EIXOS REALMENTE SEGUEM, com o controle na mão:** o **centroide segue o REGISTRO** (o violin *lead* dá **2145 Hz** por estar agudo — não por ser violino; o PAD dá 343 Hz por estar grave); a **planicidade segue o PATCH** (0,0000 num synth lead e 0,0485 num brass da mesma biblioteca); a **fatia 3–6 kHz segue a PRODUÇÃO**. ⇒ **nenhum deles é família** — e agora está provado com o controle que faltava (mesmo instrumento trocando só o instrumento).

**⇒ A pergunta “qual instrumento” fica ENCERRADA como não alcançável por estes eixos.** O que exigiria: **modelo físico por instrumento** (ruído de arco **no ataque**, vibrato com **rastreador de pitch + segmentação de nota**, inarmonicidade e estrutura de parciais) — e mesmo assim, um **sampler** de “strings” não é uma corda friccionada: **o rótulo não é o objeto**. **Cinco tentativas, cinco reprovações**, e a última com o controle perfeito.

#### F3.6 — CORREÇÃO DE ESCOPO do dono: “dois tecladistas fariam exatamente isto” (2026-11-29)

O dono: *“**Dois tecladistas, cada um em seu teclado, poderia fazer exatamente isto**… Mas veja a música **‘Amigo de Deus (Ao Vivo)’**: temos **cordas, sopro, piano, violão, bateria** — harmonicamente completa.”*

⇒ **A correção é dura e eu a aceito: a medida de F3.5 lê ARRANJO (polifonia), NÃO FAMÍLIA de instrumento.** Dois tecladistas em teclados separados produzem **exatamente 0,00 de coincidência** — igual a um naipe de arco. Logo **o aceite de F3.5 fica restrito a “textura de naipe”** (o que a partitura precisa para escolher **linha de seção × bloco de acorde**) e **NÃO** inclui **atribuição de família**. O `0,39` do intro do *Alto Preço* permanece **evidência de arranjo polifônico**, e a natureza “cordas” continua apoiada no **depoimento do dono**, não na minha medida — **corrijo a redação anterior, que dava a entender mais do que o número sustenta**.

**E o material do dono para o problema de família** — *Adhemar de Campos, “Amigo de Deus (Acústico Ao Vivo)”* (`~/Music/Repertorio/Adhemar De Campos/Amigo de Deus (Ao Vivo) [N2AMyjcoNuI].m4a`, *title* “Amigo de Deus (Acústico Ao Vivo)”, 224 s) — é o caso **certo**: **cordas + sopro + piano + violão + bateria** na mesma gravação. É onde a família **tem** de aparecer (seções expostas), e onde a polifonia deixa de ser discriminante (com cinco instrumentos, a coincidência de onsets tende a subir por **arranjo denso**, não por bloco). **Família exige timbre+envelope+vibrato** — e o **vibrato** é justamente o instrumento que ainda está quebrado.

**MEDIDO (motor: 224,4 s, 11 seções, `introducao` 0–36,2 s energia 0,33, tonalidade **D maior** correlação 0,915):**

| região | onsets/s | crista | sustent% | decai | **coincidência** | centroide | planicid | HNR |
|---|---|---|---|---|---|---|---|---|
| **INTRO 0–36,2 s** | **0,0** (1 evento em 36 s) | 3,91 | 20 | 6,05 | **0,15** ← menor já medida | 534 | **0,0076** | **0,882** |
| REFRÃO DENSO 163,7–178,8 s | **5,1** | 2,24 | 99 | **24,37** | **0,79** | 645 | 0,089 | 0,776 |
| FINAL 197,4–224,2 s | 0,8 | 2,90 | 85 | 9,49 | 0,54 | — | — | — |

- **O intro é o extremo mais “sustentado e tonal” de TODO o projeto:** **planicidade 0,0076** (a menor já medida — intro do *Alto Preço* 0,0211; vinheta 0,0583), **HNR 0,882**, centroide 534, corpo em 200–900 Hz (0,836) e **UM único evento de ataque em 36,2 s**. Distância ao refrão denso: **0,545**, dentro do mesmo take.
- **E a polifonia SOBE com a densidade do arranjo** (0,15 → 0,41 → 0,53 → **0,79** na janela mais cheia, energia relativa 2,07) ⇒ num arranjo de cinco instrumentos a medida **deixa de discriminar** — **confirmação empírica da correção do dono**, com número.
- **Provado:** com energia baixa (0,33), antes do primeiro refrão, existe uma **textura sustentada, sem ataques e maximamente tonal** — consistente com **naipe de cordas (ou pad) entrando**; o refrão denso é o oposto (5,1 onsets/s, decaimento 24,4 dB/s). **NÃO provado: arco × teclado** — exatamente o que o dono apontou, e é o limite honesto desta rodada.
- **Próximo instrumento obrigatório:** **vibrato pelo F0 do motor** (`melody::extrair`), medido neste intro exposto — 36 s de material contínuo é o caso ideal para estimar **modulação de F0** (arco vibra, teclado sustentado não).

#### F3.7 — o vibrato **NÃO** é composição do motor: está bloqueado por decisão de ADR (2026-11-29)

Antes de escrever o vibrato eu conferi a peça que eu mesmo indiquei — e **a minha indicação estava ERRADA**:

- `melody::Melodia` publica **só a CLASSE de altura**: `pub classes: Vec<Option<usize>>` (+ `fps`) — **não há F0**. E o doc do módulo diz o porquê, por decisão de ADR-0014: *“Aqui só se extrai **uma coisa**: a classe de altura da voz por quadro. **Não se promete nota exata.** Oitava errada não atrapalha — a decisão é por classe… **sem carregar um rastreador de pitch completo**.”*
- **Consequência dura:** o vibrato vive em **poucos por cento de semitom** — **quantizado em 12 classes, ele é imensurável por construção**. ⇒ **“compor o vibrato do F0 do motor” não é possível**, e eu corrijo a frase que registrei em F3.5/F3.6: **o motor não tem F0, tem classe.**

**O que isso significa para a frente, sem eu me autorizar:** o vibrato **não é composição — é capacidade NOVA**, e há duas estradas:

| estrada | o que é | custo/decisão |
|---|---|---|
| **(a) rastreador de pitch** no motor | capacidade nova (F0 contínuo) | pede **ADR + medição própria** (entra no motor, é dívida de projeto — não escrevo por conta própria) |
| **(b) modulação do PICO ESPECTRAL** | aproximação com dado que o motor **já tem** (`Spectrogram.quadros` + interpolação parabólica de `para_cada_pico`) | **sonda fora do repo**, com **controle sintético de vibrato conhecido** (tom com 5,5 Hz / ±0,8% × tom estável) **antes** de qualquer leitura |

**Limite de método que eu imponho a mim mesmo:** **não escrevo um terceiro estimador de F0 por conta própria** — **dois já caíram** (autocorrelação com **oitava errada**, 715–1002 cents; envelope com **hop grosso**, 0 ms/100% em tudo). **A escolha entre (a) e (b) é do dono/projeto**, e a recomendação técnica é começar por **(b)** — é barata, usa a STFT do motor e tem controle de resposta conhecida; se (b) falhar no controle, então (a) deixa de ser opção e passa a ser necessidade, com ADR.

**SONDA v2 CONSTRUÍDA (via (b), 2026-11-29) — e o CONTROLE SINTÉTICO diz qual medida confiar.** Sonda fora do repo: rastreia o **pico espectral** (`Spectrogram::quadros` + interpolação parabólica de 3 pontos, com continuidade entre quadros), tira o **movimento lento** por mediana (0,35 s) e olha o resíduo. Controle de resposta conhecida = **mesmo tom, mesma envoltória, só o vibrato muda** (5,5 Hz, ±0,8% ≈ ±13,8 cents):

| controle | quadros | f0_med | **profundidade (cents)** | **pico da modulação** | **energia 4–8 Hz** |
|---|---|---|---|---|---|
| **com_vibrato** | 290 | 392 | **421,4** ⚠ | **5,2 Hz** ✅ | **0,528** ✅ |
| **sem_vibrato** | 350 | 439 | **0,1** ✅ | 16,8 Hz ✅ | **0,073** ✅ |

⇒ **Duas medidas passam** e uma **não**: a **energia 4–8 Hz** separa **0,528 × 0,073 (7×)** e o **pico da modulação** acerta o vibrato (5,2 Hz contra 16,8 Hz do tom estável, fora da faixa) — **essas duas são usáveis**. A **profundidade está QUEBRADA** (421 cents para um vibrato de ±13,8): o rastreio **salta entre parciais** e o resíduo recebe espigões; a mediana robusta limpou o caso **estável** (0,1 cent ✔) mas **não** o vibrato. **Não se usa a profundidade** até o rastreio de linha ser corrigido (é o mesmo problema que fez a v1 cair: um rastreador de pitch de verdade — estrada (a)).

**O que falta para fechar:** **solo de violino com vibrato** (positivo) × **solo de teclado/pad** (negativo) — que o dono ofereceu. **Aceite:** o violino tem de dar **energia 4–8 Hz ≫** e o pad **≪**, com as duas medidas já validadas no sintético. **Só linhas dominantes (solo)**: com acorde, dois picos competem e o rastreio salta — limite declarado da via (b).

**O MATERIAL REAL CHEGOU — E NÃO SEPARA COM MARGEM (2026-11-29).** O dono mandou dois **tutoriais de violino** (com voz explicativa) e **Swan Lake** (`yt-dlp`, 16 kHz). Medido com a v2:

| fonte | f0 med | profundidade | pico da modulação | **energia 4–8 Hz** |
|---|---|---|---|---|
| sintético **com** vibrato | 392 | 421,4 ⚠ | 5,2 Hz | **0,528** |
| sintético **sem** vibrato | 439 | 0,1 | 16,8 Hz | **0,073** |
| **violino real** (tutorial, 3 janelas) | 451–489 | 8,3–27,7 | 3,8–4,6 Hz | **0,330–0,360** |
| **teclado real** (negativo rotulado) | 175–184 | 20,5–29,2 | 0,2–4,3 Hz | **0,242–0,270** |

⇒ **a separação cai de 7× (sintético) para 1,3× (real)**: o negativo **real** (teclado, que **não** vibra) pontua **0,24–0,27** — quase o mesmo que o violino (**0,33–0,36**). **A medida NÃO tem margem no material real**, e o motivo é medido: a **banda 4–8 Hz fica cheia pelo MOVIMENTO MELÓDICO e pela VOZ EXPLICATIVA** dos tutoriais (o próprio dono avisou que há fala), enquanto o sintético tinha **três notas paradas** — o controle fácil deu a falsa segurança.

**VEREDITO, e ele é duro comigo:** dos três estimadores tentados nesta frente, **três caíram no material real** — autocorrelação (oitava errada), envelope com hop grosso (0 ms/100% em tudo) e agora a modulação de pico espectral (**sintético passa, real não separa**). ⇒ **a estrada (a) — RASTREADOR DE PITCH com segmentação de nota, medindo a modulação SÓ DENTRO de notas sustentadas — deixa de ser preferência e passa a ser NECESSIDADE, com evidência.** O que a medição exige é claro: **tirar as transições de nota e a fala** da banda antes de olhar o vibrato; sem isso, qualquer número de 4–8 Hz em música real é ambíguo.
**Material do dono guardado (pronto quando o instrumento estiver certo):** `violinoexp` (tutorial com fala), `passo4` (4 passos, em inglês), `lago` (Swan Lake, Tchaikovsky, 186 s).

**E A LINHA DE BASE LIMPA FECHA O CASO (mesmo dia):** o dono mandou **1 h** e **18 min de teclado/pad** — material **sem fala nenhuma** — e a sonda de vibrato mede neles **0,195–0,313** (pad 1 h: 0,195 · 0,221 · 0,313; pad 18 min: 0,204 · 0,227 · 0,250 · 0,270), contra o **violino real 0,330–0,360**. ⇒ **a sonda está reprovada por mérito próprio, não pela voz explicativa do tutorial**: sem vibrato algum, música de teclado já enche a banda 4–8 Hz (tremolo de pad, reverb, batida, envoltória das notas) e a separação fica em **~1,4×**. **A medida “energia 4–8 Hz” não serve para vibrato em música real** — nem com material limpo. O veredito de F3.7 passa a ter **duas** provas independentes: o negativo rotulado (teclado) e o negativo **limpo** (pads de 1 h/18 min).

#### F3.8 — o NEGATIVO ROTULADO chegou: **teclado** (piano/pads/ritmo) × os candidatos a cordas (2026-11-29)

O dono: *“Vou te dar um exemplo do que **não é cordas**: **Amor Fraternal** — gravado por uma pessoa motivada a expressar culturalmente o ritmo de um louvor do cantor cristão, do qual **tudo foi feito com um teclado (piano/pads/ritmo)**.”* Arquivo: `~/Music/Repertorio/381 CC/Amor fraternal [Eydu3STRwYY].m4a` (`title` **“HINO 381 (CC) - AMOR FRATERNAL”**, uploader “Gospel Som TV”, 149,1 s; motor: 10 seções, **`introducao` 0–17,2 s com energia 0,78**, tonalidade **Bb maior** corr 0,936).

**A tabela que interessa — medido com as MESMAS sondas:**

| caso (rótulo do dono) | energ. do intro | onsets/s | **coincidência** | decai dB/s | centroide | **planicidade** | HNR |
|---|---|---|---|---|---|---|---|
| **TECLADO — Amor Fraternal, INTRO 0–17,2 s** | **0,78** | **1,9** | **0,69** | 6,72 | **342** | **0,0601** | 0,785 |
| **TECLADO — a música toda** (5 janelas) | 1,0–1,1 | 1,9–3,7 | **0,66–0,74** | 5,7–15,0 | 373–389 | 0,070–0,076 | 0,769–0,791 |
| **CORDAS? — Alto Preço, INTRO 0–16,3 s** | 0,37 | **0,0** | **0,39** | — | 632 | **0,0211** | **0,876** |
| **CORDAS? — Amigo de Deus, INTRO 0–36,2 s** | 0,33 | **0,0** (1 evento) | **0,15** | 6,05 | 534 | **0,0076** | **0,882** |

**⇒ separação sem sobreposição em CINCO eixos, neste par:**
1. **coincidência de onsets (independência)** — teclado **0,66–0,74** × cordas **0,15–0,39** (**vão de 0,27**);
2. **planicidade espectral** — teclado **0,060–0,076** × cordas **0,0076–0,0211** (**≈3–8×**, sem sobreposição);
3. **onsets/s** — teclado **1,9–3,7** (piano + ritmo) × cordas **0,0** (sem ataque);
4. **centroide** — teclado **342–389 Hz** (escuro) × cordas **534–632 Hz**;
5. **energia do intro** — teclado **0,78** (entra já no nível do refrão) × cordas **0,33–0,37** (intro **exposto e quieto**).

E o teclado é **homogêneo na música toda** (distâncias internas **0,025–0,060** — o mesmo palette do começo ao fim), enquanto a música com cordas tem **contraste interno de 0,545** entre intro e refrão.

**Limites declarados (o que estes números NÃO são):** (a) é **uma** gravação rotulada do lado teclado (n = 1) e **uma** família de descritores ⇒ **separação forte NESTE par, não um limiar universal**; (b) o lado “cordas” **segue sendo depoimento do dono** — o próprio dono vai trazer a música **oposta com cordas reais**, que é o que fecha o par com positivo rotulado; (c) o eixo **onsets** está **confundido com o ritmo** de máquina do teclado — um **pad puro sem ritmo** também seria sem ataques ⇒ **os eixos que sustentam a separação são coincidência + planicidade + centroide**, que **não** dependem do ritmo; (d) a coincidência continua sendo medida **de arranjo** (F3.6) — e aqui o teclado toca **blocos** (0,66–0,74), como previsto.

**Aceite:** com **um negativo rotulado**, os descritores **separam** (5 eixos, sem sobreposição) — e o critério “dois tecladistas fariam o mesmo” **segue valendo como limite de escopo**: o que separa aqui é **bloco × naipe polifônico + aspereza espectral**, não “arco” em si. **Pendente:** o **positivo rotulado** (a música com cordas reais que o dono vai indicar) e o **vibrato** (F3.7).

## Encerramento

*(a preencher com evidência por fase; referência ao `CONCLUSION` no fecho.)* **Limitação declarada hoje:** o classificador de naturezas e o alinhamento métrico **não foram medidos** — o que está medido é a **existência e o tamanho** do conteúdo fora da letra, o **detector** de trecho derrubado, a **métrica dupla** e as **peças** de melodia/compasso que as fases consomem. **Reabertura é novo registro vinculado ao histórico.**



### F2 — entrega de 2026-12-02: o aviso diz **qual** é o problema

O motor já tinha `aviso_letra_incompleta` (conteúdo em bloco ≥ 25% do que a transcrição emitiu). O que faltava era a **redação** — e um segundo sinal, porque "incompleta" sozinho manda o usuário procurar no lugar errado.

**Entregue:** `DiagnosticoDaLetra` em `mir_engine::aderencia` — quatro casos, dois sinais independentes:

| caso | condição | o que a tela diz |
|---|---|---|
| `fecha` | cobertura ≥ 0,70 e sem bloco fora | "A letra fecha com esta gravação." |
| `conteudo_fora` | cobertura ≥ 0,70 e bloco ≥ 25% | "A gravação canta trechos que a letra não lista (N palavras em bloco)…" |
| `cobertura_baixa` | cobertura < 0,70 e sem bloco | "Parte da letra não foi encontrada nesta gravação (cobertura de X%)…" |
| `ambos` | as duas coisas | "A letra e a gravação não são a mesma coisa…" |

**Cortes declarados, não universais:** `AVISO_LETRA_INCOMPLETA = 0,25` (já existia, calibrado no repertório: 10,2% média, 28–39% com fala) e `COBERTURA_MINIMA = 0,70` (**novo**, declarado — deixa passar ~1 de 4 linhas ausentes e barra o resto; revisar quando houver referência por versão).

**Prova:** `mir_engine` (4 diagnósticos num teste com as fixtures da métrica), `kentron_ffi` (o rótulo atravessa a ponte), `flutter test` (3 telas: conteúdo fora com números, cobertura baixa com %, e o controle negativo — letra que fecha **não** vira alarme). `cargo test --workspace` **422**, `flutter test` **184**, `analyze` limpo, `l10n` verde.

**Continua aberto (não é F2):** a calibração dos dois cortes com referência humana por versão; e o `{time}`/compasso (GAP próprio).
