# GAP: o separador custa ~3 GB de memória **pelo modelo**, não pelo tamanho do arquivo

**Data:** 2026-12-01
**Origem:** Prova em dispositivo da E-005 (`instalar o peso → separar`) + medição no host por tamanho de entrada
**Severidade:** **Bloqueante** para aparelhos com menos de ~4 GB livres — o download e a instalação funcionam; a separação exige muito mais memória do que um celular comum oferece.
**Status:** **Mitigado** (configuração do `ort` e duas execuções verdes no aparelho); a **decisão de produto** sobre o peso do modelo é o que falta.

---

## O diagnóstico errado que a medição derrubou

A hipótese inicial era *"o LLM cresce a janela de contexto com o tamanho do MP3"*. **Não há LLM no caminho da separação**: o `htdemucs_6s` é um **Hybrid Transformer** com janela **fixa** de 7,8 s (343.980 amostras) e roda **por segmentos** — não há decodificação autoregressiva nem contexto que acumule texto.

Medido no host (`./target/release/mir <arq> --stems onnx`, RSS amostrado a cada 0,2–0,3 s):

| entrada | pico de RSS |
|---|---|
| **5 s** (um segmento) | **2,95 GiB** |
| **30 s** (~5 segmentos) | **3,49 GiB** |
| **168 s** (~23 segmentos) | **3,19 GiB** |

⇒ **o custo é praticamente o mesmo com 5 s e com 168 s.** A parte que cresce com o arquivo é a **acumulação das saídas** (6 stems + uma cópia, ~2 MB por segundo de áudio: ~0,7 GB numa faixa de 3 min) — ela é **linear**, não exponencial, e é a menor parcela.

**Onde o dinheiro vai:** a atenção do transformer sobre o espectrograma de 7,8 s é O(quadros²); esse *working set* é fixo (~3 GB com a configuração padrão do `ort`) e não depende do arquivo. Num celular, 3 GB de *working set* é o problema — não o tamanho da música.

## Por que o aparelho morria (medido antes da correção)

| execução | aparelho | resultado |
|---|---|---|
| 1ª | emulador **2 GB** | download **OK (24 s)**; separação **morta** — `lowmemorykiller … 1.183.084 kB rss + 1.559.544 kB swap` |
| 2ª | emulador **6 GB** | download OK (30 s); separação **OK (116 s)** |
| 3ª | emulador **6 GB** | download OK (36 s); separação **morta** — `3.117.656 kB rss + 2.507.120 kB swap`, **pico de PSS 5.226.441 kB** |

O padrão padrão do `ort` (`with_auto_device` + arena) inflava o pico e o tornava **variável** — daí passar numa execução e morrer na seguinte.

## Correção aplicada (medida)

Em `crates/mir_engine/src/stems_onnx.rs`:

- **`ep::CPU` explícito** com **`with_arena_allocator(false)`** — o arena cresce em potências de dois e não devolve entre execuções; desligado, o pico acompanha o necessário;
- **`with_memory_pattern(false)`** — sem plano de alocação reservado por forma;
- threads de inferência mantidas em 2.

**Efeito no host:** 168 s de **4,34 GB → 3,19 GB** (−1,1 GB); 30 s de 3,80 → 3,49 GB. O pico deixa de ser elástico.

**No aparelho (emulador 6 GB, depois da correção):**

| execução | resultado |
|---|---|
| A (peso já instalado) | separação **OK em 148 s** |
| B (instalação do zero: **download 27 s** + separação) | separação **OK em 123 s** |

**Duas execuções seguidas sem morte** — com **pico de PSS 4.339.138 kB (~4,1 GiB)** durante a B. Ou seja: cabe em 6 GB **com pouca folga**; num aparelho de 4 GB seria morto.

## O que **não** fecha aqui

1. **O requisito real de aparelho.** O pico medido é ~4,1 GiB. Antes de publicar qualquer coisa com stems no celular, isso precisa de **guarda**: consultar a memória disponível e **recusar com mensagem** em vez de ser morto pelo sistema (hoje o app morre calado — o pior modo de falha).
2. **A parcela que cresce com o arquivo** (acumulação dos stems): escrever cada stem em disco por segmento e devolver por movimento corta ~0,7 GB numa faixa de 3 min e elimina a cópia duplicada. É barato e mede-se com o mesmo `mir`.
3. **A decisão de produto** — o custo fixo de ~3 GB é do **modelo**. As saídas possíveis, para o dono escolher com número:
   - **(A) spike de modelo mais leve** para o aparelho (medir RAM × qualidade contra a mesma gravação; candidatos: variantes 4-stem, quantizações, modelos menores de separação);
   - **(B) stems só em desktop/host**, com o celular importando stems prontos (o app já importa áudio; importar stems é a extensão natural);
   - **(C) mobile com requisito declarado** (≥4 GB livres), guarda de memória e a acumulação corrigida.
4. **iOS**: a prova foi Android (arm64). O mesmo teto vale, mas **não foi medido** em iOS — não afirmar o que não foi medido.

## Evidência bruta

```
# host, 168 s — pico por tamanho
PICO_5s_KB=3099520     # 2,95 GiB
PICO_30s_KB=3493280    # 3,33 GiB (antes da correção: 4001168)
PICO_hino_KB=3194224   # 3,05 GiB (antes: 4338464)

# aparelho, emulador 2 GB (antes da correção)
lowmemorykiller: Kill 'com.kentron.kentron_app' … 1183084 kB rss, 1559544 kB swap

# aparelho, emulador 6 GB (depois da correção)
STEMS htdemucs_6s cache=false 148s   # execução A
PESOS pronto em 27s (baixou=true)
STEMS htdemucs_6s cache=false 123s   # execução B
PICO_PSS_KB=4339138                  # pico durante a B
```
