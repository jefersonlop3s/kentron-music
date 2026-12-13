#!/usr/bin/env bash
# Prova tools/triagem_amostras.py nos DOIS sentidos (skills `prova-vira-gate` e
# `disciplina-de-validacao`). A lição que ele mecaniza: em 2026-12-09 o PoC
# treinou com um arquivo que era MÚSICA INTEIRA chamado de "órgão". A triagem
# tem de reprovar mix e liberar fonte isolada — e não pode inventar medida.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
TOOL=(python3 tools/triagem_amostras.py)
falhas=0
ok()   { printf '✅ %s\n' "$1"; }
erro() { printf '❌ %s\n' "$1" >&2; falhas=1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 1) a tabela de decisão nos dois sentidos
"${TOOL[@]}" --autoteste || erro "autoteste da decisão reprovou"

# 2) áudio e stems sintéticos: o nível de cada stem é o que decide
mkdir -p "$tmp/audio" "$tmp/stems"
cat > "$tmp/fazer.py" <<'PY'
import math, struct, sys, wave
from pathlib import Path

audio_dir, stems_dir = Path(sys.argv[1]), Path(sys.argv[2])
SR = 8000


def wav(caminho, amp, dur, freq=220.0, canal="mono"):
    caminho.parent.mkdir(parents=True, exist_ok=True)
    n = int(SR * dur)
    amostras = [int(amp * 32767 * math.sin(2 * math.pi * freq * i / SR)) for i in range(n)]
    with wave.open(str(caminho), "wb") as w:
        if canal == "mono":
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(struct.pack("<%dh" % n, *amostras))
        else:
            # estéreo com TODA a energia no canal direito: é o caso que fez o
            # RMS por amostra (passo par) ler só o esquerdo e submedir 2,4×.
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            inter = [v for a in amostras for v in (0, a)]
            w.writeframes(struct.pack("<%dh" % (2 * n), *inter))


# (nome, duração, níveis por stem) — níveis derivados das medições reais
casos = {
    # Fonte com o grave da guitarra caindo no stem "bass" (34-52% medido): a
    # regra antiga reprovava isto. Voz baixa tem de bastar para aceitar.
    "isolada":   (30.0, {"drums": 0.02, "bass": 0.50, "vocals": 0.001, "other": 0.02,
                         "guitar": 0.50, "piano": 0.02}),
    # Canção: voz alta
    "musica":    (30.0, {"drums": 0.40, "bass": 0.30, "vocals": 0.30, "other": 0.20}),
    # Faixa ambígua de voz (4-8%)
    "suspeita":  (30.0, {"drums": 0.10, "bass": 0.05, "vocals": 0.05, "guitar": 0.50,
                         "piano": 0.30}),
    "nota":      (4.9,  {"drums": 0.01, "bass": 0.005, "vocals": 0.001, "guitar": 0.50}),
    # Duo instrumental sem voz: dois stems melódicos dominantes
    "duo":       (30.0, {"drums": 0.01, "bass": 0.01, "vocals": 0.001, "other": 0.02,
                         "piano": 0.44, "guitar": 0.46}),
    "piano_so":  (30.0, {"drums": 0.01, "bass": 0.01, "vocals": 0.001, "other": 0.03,
                         "piano": 0.80, "guitar": 0.05}),
    # Mix instrumental SEM voz: é o caso que a regra de voz aceitava (Little
    # Wing, Voodoo Child, Messing around, Watchtower: drums 22,1-36,0% reais).
    "banda_sem_voz": (30.0, {"drums": 0.35, "bass": 0.31, "vocals": 0.001,
                             "other": 0.01, "guitar": 0.33}),
    # Fonte solo com o ataque no stem de bateria (máximo real 0,95%): abaixo do
    # limiar de 5%, tem de continuar aceita.
    "solo_percussivo": (30.0, {"drums": 0.01, "bass": 0.50, "vocals": 0.001,
                               "other": 0.01, "guitar": 0.48}),
}
for nome, (dur, niveis) in casos.items():
    wav(audio_dir / f"{nome}.wav", 0.5, dur)
    for stem, amp in niveis.items():
        wav(stems_dir / nome / f"{stem}.wav", amp, dur)

# o MESMO material de "isolada", com os stems panoramizados à direita
wav(audio_dir / "isolada_est.wav", 0.5, 30.0)
for stem, amp in casos["isolada"][1].items():
    wav(stems_dir / "isolada_est" / f"{stem}.wav", amp, 30.0, canal="estereo")
PY
python3 "$tmp/fazer.py" "$tmp/audio" "$tmp/stems" || erro "não gerou as fixtures"

rodar() { "${TOOL[@]}" "$tmp/audio/$1.wav" --stems-dir "$tmp/stems" --sem-identidade 2>&1; }

# 3) NEGATIVO: fonte isolada tem de PASSAR (senão a triagem barra material bom)
saida="$(rodar isolada)"; rc=$?
if [ "$rc" -eq 0 ] && grep -q "\[aceita\]" <<<"$saida"; then
  ok "aceitou a fonte com graves no stem \"bass\" e voz baixa"
else
  erro "reprovou fonte isolada — falso positivo: $saida"
fi

# 4) POSITIVO: música inteira tem de REPROVAR — o caso `ig_ChAQawXgOVN`
saida="$(rodar musica)"; rc=$?
if [ "$rc" -eq 1 ] && grep -q "\[mix\]" <<<"$saida"; then
  ok "reprovou a canção (voz alta)"
else
  erro "LIBEROU música inteira como fonte: $saida"
fi

# 5) POSITIVO: a faixa 15–40% não pode ser aceita em silêncio
saida="$(rodar suspeita)"; rc=$?
if [ "$rc" -eq 1 ] && grep -q "\[suspeita\]" <<<"$saida"; then
  ok "marcou a faixa de voz ambígua (4-8%) como suspeita"
else
  erro "aceitou em silêncio um arquivo na faixa suspeita: $saida"
fi

# 6) nota única não vira evidência de família (e não trava o uso como alvo)
saida="$(rodar nota)"; rc=$?
if [ "$rc" -eq 1 ] && grep -q "\[nota única\]" <<<"$saida"; then
  ok "marcou nota única (4,9 s) como alvo, não como fonte"
else
  erro "não distinguiu nota única: $saida"
fi

# 7) SEM MEDIDA: sem stems não pode devolver veredito (sai 2, não 0)
saida="$("${TOOL[@]}" "$tmp/audio/isolada.wav" --stems-dir "$tmp/vazio" --sem-identidade 2>&1)"; rc=$?
if [ "$rc" -eq 2 ] && grep -q "não mediu" <<<"$saida"; then
  ok "sem stems, saiu 2 (não mediu) em vez de aceitar"
else
  erro "sem stems, devolveu veredito (rc=$rc): $saida"
fi

# 8) POSITIVO: mix de dois instrumentos sem bateria/baixo/voz tem de REPROVAR.
#    Foi o `100percent_SampleTank4` (violão + órgão), que a fração de banda aceitou.
saida="$(rodar duo)"; rc=$?
if [ "$rc" -eq 1 ] && grep -q "\[mix\]" <<<"$saida"; then
  ok "reprovou o duo instrumental sem voz (dois stems melódicos)"
else
  erro "ACEITOU violão + órgão como fonte: $saida"
fi

# 9) NEGATIVO: um instrumento só, mesmo com o outro stem presente e baixo, PASSA
saida="$(rodar piano_so)"; rc=$?
if [ "$rc" -eq 0 ] && grep -q "\[aceita\]" <<<"$saida"; then
  ok "aceitou piano sozinho (80% piano, 5% guitarra)"
else
  erro "reprovou fonte legítima por causa do segundo stem baixo: $saida"
fi

# 10) POSITIVO: mix instrumental sem voz tem de REPROVAR pela BATERIA, não pela
#     voz. Foi o furo medido em 2026-12-12: os quatro mixes de banda medem
#     22,1-36,0% de drums e a regra de voz (0,0-1,7%) os aceitava como fonte.
saida="$(rodar banda_sem_voz)"; rc=$?
if [ "$rc" -eq 1 ] && grep -q "\[mix\]" <<<"$saida" && grep -q "bateria" <<<"$saida"; then
  ok "reprovou o mix instrumental sem voz pela fração de bateria"
else
  erro "LIBEROU mix instrumental (banda) como fonte: $saida"
fi

# 11) NEGATIVO: fonte solo com ataque no stem de bateria (até 1,0% medido)
#     continua aceita — o limiar é 5%, não 0.
saida="$(rodar solo_percussivo)"; rc=$?
if [ "$rc" -eq 0 ] && grep -q "\[aceita\]" <<<"$saida"; then
  ok "aceitou fonte solo com ataque no stem de bateria (1,0%)"
else
  erro "reprovou fonte solo por causa do ataque no stem de bateria: $saida"
fi

# 12) REGRESSÃO: stem panoramizado não pode mudar a fração de banda. O RMS por
#    amostra (passo par sobre estéreo intercalado) lia só o canal esquerdo e
#    submedia a bateria 2,4× — foi o que quase aceitou um arquivo suspeito.
mono="$("${TOOL[@]}" "$tmp/audio/isolada.wav" --stems-dir "$tmp/stems" --sem-identidade --tsv 2>/dev/null | awk -F'\t' '$1=="isolada.wav"{print $4}')"
est="$("${TOOL[@]}" "$tmp/audio/isolada_est.wav" --stems-dir "$tmp/stems" --sem-identidade --tsv 2>/dev/null | awk -F'\t' '$1=="isolada_est.wav"{print $4}')"
if python3 -c "import sys; a,b=float(sys.argv[1]),float(sys.argv[2]); sys.exit(0 if abs(a-b)<1.0 else 1)" "$mono" "$est"; then
  ok "stem panoramizado à direita mede o mesmo (mono $mono% × estéreo $est%)"
else
  erro "panoramização mudou a fração de banda: mono $mono% × estéreo $est%"
fi

if [ "$falhas" -ne 0 ]; then
  printf '\n❌ triagem de amostras: prova REPROVOU\n' >&2
  exit 1
fi
printf '\n✅ triagem de amostras: prova nos dois sentidos passou\n'
