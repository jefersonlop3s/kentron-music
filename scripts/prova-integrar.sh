#!/usr/bin/env bash
# Prova do `.agents/integrar.sh` nos dois sentidos, em repositórios descartáveis:
#   A. o diretório principal está na branch de OUTRA sessão: a main avança por
#      referência e a branch dela, o HEAD e o working tree sujo dela não se mexem;
#   B. a main está em checkout: o fast-forward acontece nesse worktree;
#   C. o que não é fast-forward é recusado e a main não muda;
#   D. o comando ingênuo (`git -C <principal> merge --ff-only`) reproduz o erro de
#      2026-12-15: anda a branch da outra sessão e deixa a main parada. Este caso
#      existe para provar que a prova enxerga o defeito que o script evita.
# Uso: scripts/prova-integrar.sh   (sai 0 se todas as provas passam)
set -u
# O ambiente do executor (um hook de git, por exemplo) não pode atravessar a bolha.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

RAIZ=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$RAIZ/.agents/integrar.sh"
[ -x "$SCRIPT" ] || { echo "integrar.sh não é executável: $SCRIPT"; exit 1; }

T=$(mktemp -d "${TMPDIR:-/tmp}/prova-integrar.XXXXXX")
trap 'rm -rf "$T"' EXIT
falhas=0
confere() { # confere <descrição> <esperado> <obtido>
  if [ "$2" = "$3" ]; then echo "  ok: $1"; else echo "  FALHOU: $1 (esperado '$2', obtido '$3')"; falhas=$((falhas + 1)); fi
}
g() { git -C "$P" -c user.name=prova -c user.email=prova@example.invalid "$@"; }
commit_em() { # commit_em <dir> <arquivo> <texto>
  echo "$3" > "$1/$2"
  git -C "$1" add "$2"
  git -C "$1" -c user.name=prova -c user.email=prova@example.invalid commit -q -m "$3"
}

monta() { # cria principal (em 'outra'), worktree 'trabalho'
  rm -rf "${T:?}"/*
  P="$T/principal"; W="$T/wt"
  git init -q -b main "$P"
  commit_em "$P" base.txt base
  g worktree add -q -b trabalho "$W"
  commit_em "$W" feito.txt feito
  g checkout -q -b outra
  BASE=$(git -C "$P" rev-parse main)
  echo "alteração não commitada da outra sessão" > "$P/base.txt"
}

echo "A. principal na branch de outra sessão (a main não está em checkout)"
monta
( cd "$W" && "$SCRIPT" trabalho >/dev/null 2>&1 ); rc=$?
confere "o script terminou bem" 0 "$rc"
confere "a main avançou até a branch de trabalho" "$(git -C "$P" rev-parse trabalho)" "$(git -C "$P" rev-parse main)"
confere "a branch da outra sessão não andou" "$BASE" "$(git -C "$P" rev-parse outra)"
confere "o HEAD do principal segue na branch dela" "outra" "$(git -C "$P" branch --show-current)"
confere "o working tree sujo dela está intacto" "alteração não commitada da outra sessão" "$(cat "$P/base.txt")"

echo "B. a main está em checkout no principal"
monta
git -C "$P" checkout -q -- base.txt
git -C "$P" checkout -q main
( cd "$W" && "$SCRIPT" trabalho >/dev/null 2>&1 ); rc=$?
confere "o script terminou bem" 0 "$rc"
confere "a main avançou" "$(git -C "$P" rev-parse trabalho)" "$(git -C "$P" rev-parse main)"
confere "o working tree do principal recebeu o arquivo" "feito" "$(cat "$P/feito.txt" 2>/dev/null)"

echo "C. o que não é fast-forward é recusado"
monta
git -C "$P" checkout -q -- base.txt
git -C "$P" checkout -q main
commit_em "$P" so_na_main.txt so-na-main
ANTES=$(git -C "$P" rev-parse main)
( cd "$W" && "$SCRIPT" trabalho >/dev/null 2>&1 ); rc=$?
confere "o script recusou" 1 "$rc"
confere "a main não mudou" "$ANTES" "$(git -C "$P" rev-parse main)"

echo "E. a main já contém a branch (anda à frente dela): nada a integrar, e não é erro"
monta
git -C "$P" checkout -q -- base.txt
git -C "$P" checkout -q main
git -C "$P" -c user.name=prova -c user.email=prova@example.invalid merge -q --ff-only trabalho >/dev/null 2>&1
commit_em "$P" depois.txt depois
ANTES=$(git -C "$P" rev-parse main)
( cd "$W" && "$SCRIPT" trabalho >/dev/null 2>&1 ); rc=$?
confere "o script terminou bem" 0 "$rc"
confere "a main não mudou" "$ANTES" "$(git -C "$P" rev-parse main)"

echo "D. o comando ingênuo reproduz o erro que o script evita"
monta
git -C "$P" checkout -q -- base.txt
git -C "$P" -c user.name=prova -c user.email=prova@example.invalid merge -q --ff-only trabalho >/dev/null 2>&1
confere "o comando ingênuo ANDOU a branch da outra sessão" "$(git -C "$P" rev-parse trabalho)" "$(git -C "$P" rev-parse outra)"
confere "e deixou a main parada" "$BASE" "$(git -C "$P" rev-parse main)"

if [ "$falhas" -eq 0 ]; then echo "prova do integrar.sh: tudo certo"; exit 0; fi
echo "prova do integrar.sh: $falhas falha(s)"; exit 1
