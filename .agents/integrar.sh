#!/usr/bin/env bash
# integrar.sh <branch> — integra uma branch de trabalho na `main` LOCAL, por
# fast-forward, sem pisar na branch de outra sessão.
#
# Por que existe: o diretório principal costuma estar na branch de OUTRA sessão.
# `git -C <principal> merge --ff-only <minha-branch>` ali anda a branch dela, não a
# `main` (aconteceu em 2026-12-15: o commit foi para a branch de outra sessão e a
# `main` ficou parada; corrigido sem reescrever nada). Este script confere ONDE a
# `main` está em checkout e escolhe o caminho certo:
#   - `main` em checkout em algum worktree  -> `merge --ff-only` NAQUELE worktree;
#   - `main` em checkout em lugar nenhum    -> `update-ref` com compare-and-swap, sem
#     tocar na branch nem no working tree de ninguém.
# Nunca faz merge em outra branch que não seja a `main`; recusa o que não é
# fast-forward (traga a `main` para a sua branch, valide e repita).
#
# Uso: .agents/integrar.sh <branch-de-trabalho>
# Não publica: push é ato do dono.
set -u

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
falha() { echo -e "${RED}$*${NC}" >&2; exit 1; }

[ $# -eq 1 ] || falha "uso: integrar.sh <branch-de-trabalho>"
ramo=$1
[ "$ramo" != "main" ] || falha "a branch de trabalho não pode ser a própria main"

git rev-parse --git-dir >/dev/null 2>&1 || falha "isto não é um repositório git"
novo=$(git rev-parse --verify --quiet "refs/heads/$ramo") || falha "a branch '$ramo' não existe"
atual=$(git rev-parse --verify --quiet "refs/heads/main") || falha "não existe a branch main"

if [ "$novo" = "$atual" ]; then
  echo -e "${GREEN}a main já está em $(git rev-parse --short "$novo"): nada a integrar${NC}"
  exit 0
fi
if git merge-base --is-ancestor "$novo" "$atual"; then
  echo -e "${GREEN}a main ($(git rev-parse --short "$atual")) já contém '$ramo': nada a integrar${NC}"
  exit 0
fi
git merge-base --is-ancestor "$atual" "$novo" \
  || falha "a main ($(git rev-parse --short "$atual")) não é ancestral de '$ramo': não é fast-forward. Traga a main para a sua branch (git merge main), valide e repita"

# Onde a main está em checkout (se estiver)? `worktree list --porcelain` traz um
# bloco por worktree, com `worktree <caminho>` e `branch refs/heads/<nome>`.
onde=$(git worktree list --porcelain | awk '
  /^worktree / { caminho = substr($0, 10) }
  $1 == "branch" && $2 == "refs/heads/main" { print caminho }')

if [ -n "$onde" ]; then
  git -C "$onde" merge --ff-only "$ramo" >/dev/null \
    || falha "o fast-forward em '$onde' foi recusado (arquivo alterado que a integração tocaria?); nada mudou"
  echo -e "${GREEN}main integrada por fast-forward em '$onde': $(git rev-parse --short "$atual") -> $(git rev-parse --short "$novo")${NC}"
else
  principal=$(git worktree list --porcelain | awk '/^worktree /{print substr($0, 10); exit}')
  dono=$(git -C "$principal" branch --show-current 2>/dev/null)
  git update-ref refs/heads/main "$novo" "$atual" \
    || falha "a main andou desde a leitura (ou a guarda de referência recusou); nada mudou. Releia e repita"
  echo -e "${GREEN}main avançada por referência: $(git rev-parse --short "$atual") -> $(git rev-parse --short "$novo")${NC}"
  echo -e "${YELLOW}o checkout principal ('$principal') está na branch '${dono:-?}', de outra sessão: nem ela nem o working tree dela foram tocados${NC}"
fi
