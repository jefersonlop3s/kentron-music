"""COMO MEDIMOS -- o pipeline completo, para o experimento ser repetivel (2026-11-30).

MATERIAL   /tmp/incond/voz16.wav -- o track de voz (16 kHz mono). O audio NAO entra no repo.
MODELO     ~/.sovereign/models/whisper/ggml-large-v3-turbo.bin (o MESMO da sessao).
BINARIO    whisper-cli  (brew install whisper.cpp -- atencao: com PONTO; whisper-cpp nao e alias)
AS VARIANTES DE AUDIO sao geradas com ffmpeg, sempre -ar 16000 -ac 1 -c:a pcm_s16le:
    ffmpeg -y -i voz16.wav -af "volume=6dB"                                   ... g6.wav   (+12, -6, -12...)
    ffmpeg -y -i voz16.wav -af "loudnorm=I=-16:TP=-1.5:LRA=11"                 ... gnorm.wav
    ffmpeg -y -i voz16.wav -af "dynaudnorm=p=0.9:s=5"                          ... dyn.wav
    ffmpeg -y -i voz16.wav -af "highpass=f=90,equalizer=f=3000:width_type=q:w=1.2:g=4" ... eq.wav
A TRANSCRICAO:
    whisper-cli -m MODELO -f ARQUIVO -l pt -otxt -of asr_NOME -t 8 [FLAGS]
    flags usadas: -mc 0 | -mc 16/64/128/256 | -nf | -nth 0.8 |
                  --prompt "Transcreva LITERALMENTE a letra cantada neste audio, em portugues,
                  uma linha por verso. Escreva apenas as palavras cantadas. NAO descreva,
                  NAO comente, NAO traduza." --carry-initial-prompt
A METRICA: este script -- palavra a palavra, contra o baseline.
BASELINE: o arquivo CRU, sem flag nenhuma = 222 palavras (29/11/2026, 13:0x).
    O turbo_voz.txt da sessao anterior tinha 158: OUTRO REGIME (outro -tp/idioma/temperatura)
    -- nao comparavel. Regra: re-meca o baseline antes de comparar com numero antigo.
AS TRES LICOES QUE O INSTRUMENTO JA DEU NESTA FRENTE:
  1. O EXIT CODE MENTE: sete vezes o yt-dlp retornou 0 sem arquivo -- a prova e o DISCO.
  2. NUMERO DE OUTRO REGIME NAO COMPARA: re-meca o baseline agora.
  3. A CONTAGEM SOZINHA ENGANE: o g6 "perdeu" 67 palavras porque estava REPETINDO --
     so o diff palavra-a-palavra distingue recuperacao de invencao.
O QUE NAO ENTRA NO REPOSITORIO: as transcricoes (conteudo de terceiro) e o audio.
"""

import pathlib
import re
import unicodedata

PASTA = pathlib.Path("/tmp/incond")


def palavras(texto):
    limpo = unicodedata.normalize("NFC", texto.lower())
    return re.findall(r"[\w\u00c0-\u017f']+", limpo)


def le(nome):
    caminho = PASTA / f"asr_{nome}.txt"
    return palavras(caminho.read_text()) if caminho.exists() else None


base = le("g0")
if base is None:
    print("sem baseline ainda (asr_g0.txt nao existe) -- o ASR ainda esta rodando")
    raise SystemExit(0)

print(f"BASELINE (ganho 0): {len(base)} palavras · {len(set(base))} distintas")
print()
print(f"{'variante':<10} {'palavras':>9} {'+novas':>7} {'-perdidas':>10}")
resultados = {}
for v in ("g6", "g12", "g18", "gnorm", "m6", "m12", "m18", "dyn", "eq", "dyneq", "d1", "d2", "d3", "d4", "mc16", "mc64", "mc128", "mc256"):
    p = le(v)
    if p is None:
        print(f"{v:<10} (ainda rodando)")
        continue
    # multiset: as palavras que a variante tem A MAIS e A MENOS que o baseline
    from collections import Counter

    cb, cv = Counter(base), Counter(p)
    novas = list((cv - cb).elements())
    perdidas = list((cb - cv).elements())
    resultados[v] = (p, novas, perdidas)
    print(f"{v:<10} {len(p):>9} {len(novas):>7} {len(perdidas):>10}")

print()
for v, (p, novas, perdidas) in resultados.items():
    print(f"--- {v}: o que APARECEU (candidatas a atona recuperada) ---")
    print("   " + " ".join(novas[:24]))
    print(f"--- {v}: o que SUMIU ---")
    print("   " + " ".join(perdidas[:16]))
    print()
