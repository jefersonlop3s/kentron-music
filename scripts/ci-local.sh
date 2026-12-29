#!/usr/bin/env bash
# Pipeline local do Kentron Music Hub (ADR-0004).
#
# Executa a mesma matriz do workflow remoto sem depender de runners:
# Rust (formatação, Clippy, testes), licenças, paridade de ARBs e Flutter.
# O GitHub Actions permanece como rede de segurança para pull requests.
#
# Uso: ./scripts/ci-local.sh
# Variáveis: FLUTTER_BIN (caminho do executável do Flutter, opcional).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

step() { printf '\n==> %s\n' "$1"; }

require() {
  command -v "$1" >/dev/null 2>&1 || {
    printf 'ERRO: %s não encontrado no PATH. Instale-o antes de rodar o pipeline local.\n' "$1" >&2
    exit 1
  }
}

# Detecção explícita do Flutter: sem fallback silencioso.
resolve_flutter() {
  if [[ -n "${FLUTTER_BIN:-}" ]]; then
    [[ -x "$FLUTTER_BIN" ]] || {
      printf 'ERRO: FLUTTER_BIN aponta para %s, que não é executável.\n' "$FLUTTER_BIN" >&2
      exit 1
    }
    printf '%s\n' "$FLUTTER_BIN"
    return 0
  fi
  if command -v flutter >/dev/null 2>&1; then
    command -v flutter
    return 0
  fi
  if [[ -x "$HOME/development/flutter/bin/flutter" ]]; then
    printf '%s\n' "$HOME/development/flutter/bin/flutter"
    return 0
  fi
  cat >&2 <<'EOF'
ERRO: Flutter não encontrado.
Instale o SDK 3.50.x (canal stable) ou defina FLUTTER_BIN com o caminho do executável.
Sugestão:
  git clone --filter=blob:none -b stable https://github.com/flutter/flutter.git ~/development/flutter
  export PATH="$HOME/development/flutter/bin:$PATH"
EOF
  exit 1
}

require cargo
require python3
require cargo-deny
require shellcheck

FLUTTER="$(resolve_flutter)"

# Versão fixada em .flutter-version (fonte única, espelhada no workflow).
if [[ -f .flutter-version ]]; then
  expected="$(tr -d '[:space:]' < .flutter-version)"
  installed="$("$FLUTTER" --version 2>/dev/null | head -1 | awk '{print $2}')"
  if [[ "$installed" != "$expected" ]]; then
    printf 'ERRO: Flutter %s instalado; .flutter-version exige %s.\n' "$installed" "$expected" >&2
    printf 'Atualize o SDK ou ajuste .flutter-version e o workflow.\n' >&2
    exit 1
  fi
fi

step "Shell: shellcheck (scripts/*.sh)"
# O hook de push checa só os .sh que o push toca; aqui é a bateria inteira.
# O próprio hook fica de fora: ele roda DURANTE o push e tem falsos positivos
# (SC2329 em função chamada por `run_gate`).
shellcheck scripts/*.sh

step "Rust: formatação (cargo fmt --check)"
cargo fmt --all -- --check

step "Rust: Clippy (-D warnings)"
cargo clippy --workspace --all-targets -- -D warnings

step "Rust: testes"
cargo test --workspace

step "Rust: bancada de onset (detector × 7 casos rotulados)"
# Estava FORA de toda a bateria até 2026-12-09 — e é ela que separa ataque de
# modulação, subida lenta de tremolo e nota de borda de ataque. Bancada que
# ninguém roda não protege nada: aqui ela passa a valer, com código de saída
# como critério (falha = caso fora do esperado).
cargo run -q --release -p mir_engine --example onset_banco

step "Licenças e fontes (cargo deny)"
cargo deny check

step "i18n: paridade de ARBs"
python3 tools/check_arb.py

step "Android: toolchain × ABIs suportados + prova nos dois sentidos"
# Medido em 2026-12-06: o rust-toolchain.toml não listava armv7 e o build
# abortou; listado, o ort-sys não tem binário para armv7. O gate prende a lista
# de alvos ao ABI que o build script pede.
python3 tools/verificar_toolchain.py
bash scripts/prova-verificar-toolchain.sh

step "Release: a versão semântica é a mesma nos três lugares (R1-D)"
# O AGENTS diz "conferida nos dois manifestos antes de qualquer push de versão" —
# conferência manual é prosa. Cargo.toml (núcleo), pubspec.yaml (app) e a
# constante que a tela mostra podem divergir em silêncio; este gate as une.
python3 tools/verificar_versao.py --autoteste
python3 tools/verificar_versao.py
# A versão nova não sai sem o texto de novidades da loja (o play-publish o envia).
python3 scripts/release/novidades.py --autoteste
python3 scripts/release/novidades.py >/dev/null

step "Docs: referências entre .md (verificar_refs.py)"
# Estava FORA de toda a bateria até 2026-11-26 (medido: nenhuma referência ao
# script em `ci-local.sh`, nos hooks ou no harness) — e é justamente ele que
# estava reprovando a `main`, por resolver `AGENTS.md` relativo a `docs/` (o
# arquivo mora na raiz). Verificador que ninguém roda não protege nada, e um que
# reprova a árvore boa ensina a ser ignorado: aqui ele passa a valer, com o
# falso positivo corrigido e a prova negativa no teste do próprio verificador.
python3 .harness/verificar_refs.py

step "Docs: prova do verificador de referências (sentido negativo)"
# O verificador foi consertado hoje (aceita `.md` da raiz); o conserto só vale
# se o teste provar os DOIS lados — nome da raiz passa, alvo que não existe
# continua reprovando. Sem isso, o conserto poderia virar "nunca reprova".
bash .agents/test_verificar_refs.sh

step "Fichas do hinário: asset + prova no sentido negativo"
# O hook de push roda os dois quando o push toca asset/verificador/prova. Aqui é
# a bateria inteira: o asset de fatos nunca tem letra nem cifra (limite legal da
# edição protegida) e a prova garante que o verificador ainda reprova o que deve.
python3 scripts/verificar_fichas.py
bash scripts/prova-verificar-fichas.sh

step "Segurança: auditoria por entrega + prova no sentido negativo"
# Skill `auditoria-de-seguranca` (prompt do dono, 2026-12-01): padrões de segredo no
# bundle/docs/scripts, inventário da ponte FFI (IDOR desta stack) e escape da saída.
# A prova cobre os DOIS sentidos — reprova o sintético, libera a árvore real.
python3 tools/auditoria_seguranca.py
bash scripts/prova-auditoria-seguranca.sh

step "Amostras de treino: mix não entra como fonte + prova no sentido negativo"
# Lição de 2026-12-09: o PoC treinou com uma música inteira chamada de "órgão".
# A triagem mede a fração de bateria+baixo+voz nos stems; aqui roda a decisão e a
# prova (aceita fonte isolada, reprova mix, marca a faixa suspeita, não inventa
# medida sem stems e não muda com stem panoramizado).
python3 tools/triagem_amostras.py --autoteste
bash scripts/prova-triagem-amostras.sh

step "Amostras de treino: chegada do lote (formato, nível, nome) + prova negativa"
# A triagem responde "é fonte isolada?"; esta responde a pergunta de ARQUIVO, que
# não depende de modelo: pasta/nome do plano de coleta, taxa, canais, duração,
# clip e nível. Mecaniza os defeitos do lote anterior (tomada curta passando por
# família, arquivo 13 dB abaixo por normalização por pico).
python3 tools/ingerir_lote.py --autoteste
bash scripts/prova-ingerir-lote.sh

step "Régua do Harmonix Set: fronteiras, BPM, compasso e batida + prova negativa"
# Andamento, compasso e estrutura só tinham régua no NOSSO material. O Harmonix
# Set (anotações MIT) é a verdade externa; a régua mede fronteira (F com ±3 s),
# BPM (com dobra), compasso e batida (F com ±70 ms) — e sai 2 quando falta
# áudio/anotação, em vez de inventar número.
python3 tools/regua_estrutura.py --autoteste
bash scripts/prova-regua-estrutura.sh

step "Régua do GradeRitmica: beat-a-tatum por performance + calibração medida"
# A Golden Set beat-a-tatum (Harmonix, anotações MIT; áudio local fora do repo)
# mede o relógio expressivo por faixa, compara com o Compasso legado e prova que
# o escore bruto de confiança ainda não tem skill — sem inventar probabilidade.
python3 tools/regua_grade.py --autoteste

step "Estrutura: novidade aprendida — prova do experimento (sentido negativo)"
# O experimento completo (26 faixas, LOO) leva ~5 min e não roda aqui; o que roda
# é o autoteste que prova a avaliação nos dois sentidos (sinal separável pontua
# alto, ruído não inventa fronteira) — para o medidor não apodrecer sem ninguém
# notar.
python3 tools/novidade_aprendida.py --autoteste

step "l10n: string de interface nasce no ARB + prova no sentido negativo"
# Padrão de 2026-12-01: código NOVO não hardcoda texto de UI. O gate é escopado
# ao diff no `pre-push`; aqui roda o relatório da dívida (F7) e a prova dos dois
# sentidos (reprova o literal, libera o dinâmico).
python3 tools/verificar_l10n.py --tudo
bash scripts/prova-verificar-l10n.sh

step "agentes: integrar na main sem pisar na branch de outra sessão"
# O diretório principal costuma estar na branch de outra sessão; o merge ingênuo
# anda a branch dela (2026-12-15). A prova roda em repositórios descartáveis e
# inclui o caso que reproduz o erro com o comando ingênuo.
bash scripts/prova-integrar.sh

step "banda: a tabela de formato Unicode dos nomes (Rust = Dart = Unicode)"
# Um U+202E num nome inverte a ordem do nome na lista dos outros músicos. O núcleo
# recusa o formato invisível por uma tabela escrita à mão (o Rust não traz a categoria
# Cf) e a tela tem uma cópia; o gate confere as duas contra o Unicode e prova, nos
# dois sentidos, que reprova a tabela quebrada.
python3 tools/verificar_formato_unicode.py --autoteste
python3 tools/verificar_formato_unicode.py

step "Apple: a tabela de strings do Mach-O está alinhada (dyld)"
# O `strip = "debuginfo"` que o Cargo aplica por padrão no release deixava o
# `LC_SYMTAB.stroff` ≡ 4 (mod 8) nesta toolchain e o dyld recusava o framework
# com "mis-aligned LINKEDIT string pool" — o defeito que quebrava o app no macOS
# e no iOS (2026-12-01/02). O gate roda o autoteste nos dois sentidos e checa os
# artefatos construídos (quando existem).
python3 tools/verificar_macho_apple.py --autoteste
python3 tools/verificar_macho_apple.py --tudo

step "Rust: cdylib da ponte Rust ↔ Flutter (ADR-0007)"
# O teste de ponte do app carrega `target/debug/libkentron_ffi.<ext>`; sem este
# build o `flutter test` falha com "cdylib ausente".
cargo build -p kentron_ffi

step "i18n: geração de localizações (packages/core_l10n)"
# Geração NO LUGAR, não mais numa cópia temporária (2026-11-20): o app depende
# do pacote e precisa de `lib/l10n/app_localizations.dart` para analisar e
# testar. Os arquivos gerados estão no .gitignore, então a árvore segue limpa
# para o git — e a ordem importa: gerar antes dos passos do app.
(cd packages/core_l10n && "$FLUTTER" pub get >/dev/null && "$FLUTTER" gen-l10n)
test -f packages/core_l10n/lib/l10n/app_localizations.dart || {
  echo "ERRO: gen-l10n não gerou app_localizations.dart." >&2
  exit 1
}

step "i18n: analyze do pacote core_l10n"
# --no-fatal-infos: o código gerado por gen-l10n emite `info` de depreciação
# (Global*Localizations). Erros e warnings continuam bloqueando.
(cd packages/core_l10n && "$FLUTTER" analyze --no-fatal-infos)

step "Flutter: dependências (apps/kentron_app)"
(cd apps/kentron_app && "$FLUTTER" pub get)

step "Licenças Dart/Flutter: dependências permitidas + prova negativa"
# `cargo-deny` cobre só o Rust; este gate lê o package_config resolvido do app
# e do core_l10n, classifica o LICENSE de cada pacote externo e reprova
# copyleft, licença desconhecida ou pacote sem licença.
python3 tools/verificar_licencas_dart.py --autoteste
python3 tools/verificar_licencas_dart.py

step "Flutter: analyze (apps/kentron_app)"
(cd apps/kentron_app && "$FLUTTER" analyze)

step "Flutter: testes (apps/kentron_app)"
(cd apps/kentron_app && "$FLUTTER" test)

step "Android: build do APK debug arm64 (gate que vê o app)"
bash scripts/gate-apk-debug.sh

step "Pipeline local concluído: todos os portões passaram."
