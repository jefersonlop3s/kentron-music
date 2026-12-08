# Pesquisas oficiais — triagem contra o motor (2026-12-08)

**O que é esta pasta:** as 12 pesquisas que o dono trouxe, salvas em texto
(pandoc, do HTML oficial do arXiv) para leitura, com a **triagem** contra o nosso
motor — o que serve, o que é fora de escopo, e o que vira ação. Fonte de cada uma
no cabeçalho da respectiva seção.

> **Regra de entrada:** paper não entra no motor por ser paper. Vale o crivo do
> projeto: licença de código/pesos, reprodutibilidade no **nosso** material, e se
> a ideia resolve um gap medido. Nenhuma foi implantada nesta triagem.

## Triagem (12)

| # | arXiv | título | toca o motor? | veredito |
|---|---|---|---|---|
| 1 | 1706.09588 | Multi-scale Multi-band DenseNets for Audio Source Separation | separação de fontes (histórico, 2017) | **referência** — o Demucs 6s é superior; nada a adotar |
| 2 | 2612.07074 | LC-Beating: online beat/downbeat com latência controlada | **compasso/tempo e palco ao vivo (R3)** | **spike** — código MIT |
| 3 | 2612.09442 | Mnemotif: melody development agêntico em DAW | `motivo`/`melody` e o assistente | **inspiração** — sem ação de motor |
| 4 | 2612.09564 | RoomSFX: video-to-audio com RIR e stems editáveis | geração de áudio | fora de escopo |
| 5 | 2612.10275 | R²Sing: clonagem de voz cantada zero-shot | geração de voz | fora de escopo |
| 6 | 2612.10289 | EnergyDance | dança | fora de escopo (e **CC BY-NC-SA**: NC) |
| 7 | 2612.10578 | LSCoT-ASR: CoT estruturado leve p/ ASR de baixo recurso | **camada de transcrição** | **spike pequeno** — o achado transfere |
| 8 | 2612.10640 | Pikaia Chord: turn-taking | assistente de voz | fora de escopo |
| 9 | 2612.11144 | Equal ε, Unequal Exposure (LDP p/ música) | privacidade de dados musicais | **referência futura** |
| 10 | 2612.11193 | Vulnerabilidades adversariais de codecs neurais | segurança de codec | fora do modelo de ameaça (local-first) |
| 11 | 2612.11348 | MusicJudge: benchmark de estética musical | **avaliação (teste cego)** | **referência a adotar** nas dimensões |
| 12 | 2612.11383 | AVCache: caching para difusão áudio-vídeo | geração | fora de escopo |

## Os três que valem ação

### 2 · LC-Beating (beat/downbeat online, latência controlada)

**Claim:** modelos de batida com estrutura dilatada (TCN, DSAN) precisam ver todo
o contexto; o mecanismo **latency-controlled** deixa o modelo olhar só alguns
quadros à frente e ainda assim melhora o online. Código **MIT**
(`github.com/meteroad/LC-beating`, `inference.py`).

**Onde toca:** o `compasso` (BPM, grade, metrônomo) e o **palco ao vivo (R3)** —
hoje o motor mede BPM em janela e a grade local; um rastreador online com latência
controlada é exatamente o que o ao vivo pede. O dono já mediu que **o tempo
respira** (variação de 5% em 200 s), e a grade fixa falha por isso.

**Validação proposta (spike):** rodar o modelo em 2–3 músicas do acervo (onde há
BPM/compasso medidos) e comparar batida/downbeat com o `compasso` e com a grade
conhecida; medir latência e memória. **Não entra** sem reproduzir.

### 7 · LSCoT-ASR (CoT estruturado, baixo recurso)

**Claim:** um **padrão estrutural** de raciocínio antes de transcrever reduz CER
**14,09% → 12,48%** no hokkien, comparável a um Whisper-large-v3 ajustado
(12,54%) com <40% dos parâmetros. **O ablacionamento é o achado:** o benefício vem
da **estrutura**, não do conteúdo — um *placeholder* vazio rende quase o mesmo, e
contexto rico gerado por LLM **piora**.

**Onde toca:** a transcrição experimental (whisper-cli + `--prompt`). A ideia
transfere como **template estruturado** no prompt, não como LLM gerando contexto.

**Validação proposta:** no harness de WER das 9 letras, comparar o prompt atual
com um template estrutural (e um placeholder vazio como controle). Baixo custo.

### 11 · MusicJudge (avaliação estética)

**Claim:** os benchmarks existentes são enviesados para música **gerada por IA e
vocal**; o MusicJudge equilibra humano × IA e vocal × instrumental (10.532
faixas) e propõe **seis dimensões**: letra, melodia, arranjo, canto, mixagem e
qualidade geral.

**Onde toca:** o **teste cego** de escuta — hoje ele pergunta "só voz" numa
escala. As dimensões dão um vocabulário melhor para o dono julgar (e para separar
o que é do separador e o que é da mixagem).

**Validação proposta:** adotar as dimensões no próximo teste cego; sem código a
integrar.

## Os demais (por que ficam fora)

- **1 (DenseNets 2017):** histórico; o Demucs 6s (Hybrid Transformer) é superior.
- **3 (Mnemotif):** bom desenho de **agente que propõe tema** no DAW; inspira o
  assistente, não o motor de análise.
- **4, 5, 6, 12 (geração de áudio/vídeo/dança):** fora do produto.
- **8 (turn-taking):** assistente de voz em tempo real; fora.
- **9 (LDP):** referência de privacidade — se um dia exportarmos dados musicais.
- **10 (codecs adversariais):** o produto é local-first; o modelo de ameaça não
  inclui ataque adversarial em codec.
