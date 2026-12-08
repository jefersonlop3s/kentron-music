# Confronto do relatório externo de stems (2026-12-08)

**Status:** auditoria do relatório; não é decisão. Cada afirmação foi checada
contra o código, os ADRs e as medições do projeto.

## Veredito por afirmação

### 1. “O motor alimenta o Demucs com mono duplicado; o estéreo se perde no decode” — **CONFIRMA**

`stems_onnx.rs`/`preparar_audio` diz, no próprio comentário: *“`Audio.amostras` é
mono em todo o motor: o decodificador mistura os canais (`decode.rs`) e o
modelo pede duas entradas, então vai o mesmo mono nas duas.”* O `decode.rs`
confirma (*“áudio multicanal é misturado para mono”*). O Demucs foi treinado em
estéreo. **É hipótese forte para o Demucs inválido, e não foi medida.** “Não muda
memória nem CPU” é plausível (a forma da entrada não muda), mas o sinal estéreo
real é 2× dado — medir.

### 2. “O Demucs 6 deu inválido (vocal 0,0002, piano mudo); a causa não foi diagnosticada” — **CONFIRMA**

Nosso spike: vocals 0,0002 (AM/Angels), guitar 0,0924 (Angels), piano 0,0002;
SDR −17 a −38. **A causa não foi diagnosticada** — o mono é a hipótese 1.

### 3. “Pico ~4,1 GiB; a guarda recusa 6 GB” — **CONFIRMA**

ADR-0028: pico ~4,1 GiB de PSS no aparelho; guarda dura de **4 GiB livres**;
6 GB entrega 3,8 GiB → recusado. O `htdemucs_6s` no host: 2,74 GiB; o de 4
stems: 2,81 GiB. **O relatório acerta.**

### 4. “SCNet 4: 12,9 MB, 2,5 GiB, 4 stems; `other` SDR −1,2 a 5,0” — **CONFIRMA (com ressalva)**

O SDR −1,24 a 4,98 é o nosso spike (3 faixas). O **2,5 GiB** é o RSS do
**harness Python** (`scnet_run.py`), não do app em Rust; o número do app não foi
medido. Os 4 stems e os 12,9 MB conferem.

### 5. “Os pesos do Demucs podem não ter licença; o MIT é do código” — **EXAGERA**

- O **StemSplitio/htdemucs-6s-onnx** (o ONNX que usamos) declara **`license: mit`
  e “This repo is MIT-licensed, matching the original HT-Demucs”**.
- A **origem Meta** (os `.th` em `dl.fbaipublicfiles.com`) é servida **sem
  termo** — o ADR-0027 já registra esse **risco residual** (*“a MIT do Meta é a
  do repositório; não há concessão…”*), e o aceite do dono foi com esse risco
  declarado.
- **Não é o mesmo caso do BS viperx**: o BS **não declara licença em ponto
  algum**; o Demucs tem o repositório MIT + o derivado StemSplit MIT + o termo
  ausente só na CDN original. O critério é **mais fraco** para o Demucs, mas
  **não é idêntico**. Dizer “os pesos não têm licença” é **forte demais** para o
  arquivo que usamos. (Não é parecer jurídico.)

### 6. “O upstream trata guitarra como ‘okay’ e piano com vazamento/artefatos; o `other` é fraco por construção (~5,5 dB)” — **PLAUSÍVEL**

Vem de páginas externas (CoreML/StemSplit); o nosso dado é **coerente**: o
`other` do SCNet 4 é o pior (−1,2 a 5,0) e o Demucs 6 deu piano mudo. **Não
medimos** o SDR do guitar/piano do Demucs 6 (o teste saiu inválido), então o
“5,5 dB” é **do relatório**, não nosso.

### 7. “BS-RoFormer-SW (6 stems) é melhor; 336 MB; sem licença” — **PLAUSÍVEL, fora**

O SDR reportado (baixo 14,62, bateria 14,11, guitarra 9,05, piano 7,83, other
8,71) é **de terceiros** (MVSEP); não medimos. “Pesos rehosted sem licença
declarada” é consistente com a nossa regra: **fora** (licença + 336 MB).
**Não é candidato** até haver licença escrita.

### 8. “SCNet6 (paper) melhora guitarra/piano; sem checkpoint público” — **PLAUSÍVEL**

O paper (arXiv 2512.15532) reporta guitarra 6,3 / piano 4,0 dB no MoisesDB. Não
há checkpoint público que tenhamos achado; **não é entrega**. O MoisesDB é
**CC BY-NC-SA 4.0** (pesquisa não comercial) — quem treina nele leva a dúvida
para os pesos.

### 9. “Banquet (por consulta; 24,9 M; MoisesDB)” — **PLAUSÍVEL**

O paper (arXiv 2406.18747) e o modelo existem; **não verificado** o checkpoint/
licença. Mesma dúvida do MoisesDB.

### 10. “Host/desktop: o MIMO small2 tira a voz e o Demucs 6 roda no
acompanhamento; em sequência, o pico é o do maior” — **COERENTE**

É o desenho do **ADR-0029** (desktop separa, app importa o pacote com hash). A
sequência MIMO → Demucs no acompanhamento é **hipótese** (o MVSEP usa fontes
filtradas); **não medimos**. O pico em sequência é o do maior modelo, **se** a
memória for liberada entre os passos — medir.

### 11. “Órgão, sopro e cordas não têm stem aberto; o ganho por timbre (2026-12-04)
é o mais honesto” — **CONFIRMA**

É o que a skill `captura-e-extracao-de-instrumentos` e o spike de instrumentos
registram: o `other` é um saco; as famílias não são stems abertos. A regra de
produto (violão limpo × guitarra limpa = abstenção; processada = “com efeito”)
vem da ADR-0019/2026-12-06.

### 12. “Perguntar ao autor do SCNet (issue #35) se há checkpoint multi-stem; e
ao jarredou/MVSEP sobre o BS-SW comercial” — **AÇÃO RAZOÁVEL**

A licença do SCNet 4 foi confirmada por escrito (issue #35) — **isso confere**.
O `Essid/SCNet_MultiStems` no HF **não foi verificado** por nós; a pergunta é
barata e vale. O BS-SW comercial depende do autor; sem resposta, **fora**.

### 13. “Não trocar o Demucs 6 agora; faltam a régua válida e a decisão de licença”
— **COERENTE**

Concorda com o nosso PENDING: o Demucs 6 no MUSDB 7 s saiu **inválido**; a régua
(guitarra/piano) não existe; a licença do Demucs tem o risco residual declarado.
**Não trocar antes de medir** é a posição certa.

## O que o relatório **não** prova

- Que o **mono** é a causa do Demucs inválido (é hipótese; medir).
- Que o **SCNet 4** é “2,5 GiB no app” (é o harness Python).
- Que o **BS-SW** é melhor no **nosso** material (o SDR é de terceiros).
- Que o **piano mudo** é só limite do modelo (pode ser o mono/port).
- Que o **Demucs** está no mesmo grau de risco de licença do **BS** (o derivado
  StemSplit declara MIT; o BS não declara nada).

## Próximo passo (o que mede, não o que opina)

1. **Paridade**: o Demucs 6 no mesmo clipe pelo `infer.py` de referência
   (StemSplit) × o `stems_onnx.rs`; 30 s (o MUSDB 7 s é menor que a janela 7,8 s).
2. **Estéreo real**: preservar os canais no `decode`/`Audio` e medir o Demucs 6;
   a hipótese 1 é a mais barata.
3. **SI-SDR** do SCNet 4; **Demucs 6** válido; depois o **MIMO+Demucs** no
   host, medido.
