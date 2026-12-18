#!/usr/bin/env bash
# Prova de fumaca em navegador real do alvo web (ADR-0004, R1-B/R1-C).
#
# Sobe o build web, espera a ponte wasm responder e percorre o que o alvo web
# entrega hoje: inicio -> bootstrap da projecao por URL -> leitura por URL
# (`?cifra=`, sem disco) + copiar link de projecao -> etapa 1 da importacao.
# A Biblioteca e a gravacao dependem de std::fs, que o wasm32-unknown-unknown
# nao tem (GAP no PENDING).
#
# Uso: scripts/e2e-web.sh [porta]
# Requisitos: Flutter no PATH (ou ~/development/flutter), node/npx, python3.
# O Playwright e instalado em diretorio temporario: nada disto entra no repo.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORTA="${1:-8099}"
APP="$RAIZ/apps/kentron_app"
TMP="/tmp/kentron-e2e"

FLUTTER="${FLUTTER_BIN:-}"
if [[ -z "$FLUTTER" ]]; then
  if command -v flutter >/dev/null 2>&1; then FLUTTER="$(command -v flutter)"
  elif [[ -x "$HOME/development/flutter/bin/flutter" ]]; then FLUTTER="$HOME/development/flutter/bin/flutter"
  else echo "ERRO: Flutter nao encontrado; defina FLUTTER_BIN." >&2; exit 1; fi
fi

passo() { printf '\n==> %s\n' "$1"; }

passo "Wasm da ponte em dia"
WASM="$APP/web/pkg/kentron_ffi_bg.wasm"
if [[ ! -f "$WASM" || "$WASM" -ot "$RAIZ/crates/kentron_ffi/src/bridge.rs" || "$WASM" -ot "$APP/lib/src/rust/bridge.dart" ]]; then
  echo "ERRO: web/pkg (wasm) ausente ou mais velho que a ponte/bindings." >&2
  echo "  Rode (da raiz do app): flutter_rust_bridge_codegen build-web --dart-root . --rust-root ../../crates/kentron_ffi --release" >&2
  exit 1
fi

passo "Build web (release)"
( cd "$APP" && "$FLUTTER" build web --release )

passo "Servidor local com COOP/COEP"
python3 "$RAIZ/scripts/servir-web.py" --porta "$PORTA" >/tmp/kentron-e2e-servidor.log 2>&1 &
SERVIDOR=$!
trap 'kill "$SERVIDOR" 2>/dev/null || true' EXIT
for _ in $(seq 1 20); do
  curl -sf -o /dev/null "http://127.0.0.1:${PORTA}/" && break
  sleep 0.5
done
curl -sf -o /dev/null "http://127.0.0.1:${PORTA}/pkg/kentron_ffi.js" \
  || { echo "ERRO: build sem pkg/kentron_ffi.js; rode flutter_rust_bridge_codegen build-web." >&2; exit 1; }

passo "Playwright (fora do repositorio)"
mkdir -p "$TMP"
[[ -d "$TMP/node_modules/playwright" ]] || ( cd "$TMP" && npm init -y >/dev/null && npm i playwright@1.65.1 >/dev/null )
npx --yes playwright@1.65.1 install chromium >/dev/null 2>&1 || true

cat > "$TMP/prova.mjs" <<'JS'
import { chromium } from 'playwright';
import { mkdirSync } from 'node:fs';
const BASE = process.env.KENTRON_URL;
const OUT = '/tmp/kentron-e2e/shots';
mkdirSync(OUT, { recursive: true });
const cifra = '[Verse]\n[F]Santo, [C]santo\n\n[Chorus]\n[G]Aleluia, [F]aleluia\n';
const b64 = Buffer.from(cifra, 'utf8').toString('base64url');
const erros = [];
const browser = await chromium.launch();
const ctx = await browser.newContext({
  locale: 'pt-BR', viewport: { width: 1280, height: 800 },
});
await ctx.grantPermissions(['clipboard-read', 'clipboard-write']);
const page = await ctx.newPage();
page.on('pageerror', (e) => erros.push(e.message));
const esperar = async (p) => {
  await p.waitForSelector('flutter-view, flt-glass-pane', { state: 'attached' });
  await p.waitForTimeout(2500);
};
const falhas = [];
const naoBranca = async (p, nome) => {
  const buf = await p.screenshot({ path: `${OUT}/${nome}.png` });
  if (buf.length < 12000) falhas.push(`${nome} parece em branco (${buf.length} bytes)`);
  return buf;
};
// 1. Início: o app web inicializa a ponte (o wasm está no lugar) e desenha.
await page.goto(BASE, { waitUntil: 'load' });
await esperar(page);
await naoBranca(page, 'home');
// 2. Bootstrap da projeção por URL: o caminho que o OBS/segunda tela usa e que
//    não depende do sistema de arquivos (o wasm32-unknown-unknown não tem
//    `std::fs`; Biblioteca/leitor ficam declarados fora do alvo web).
const p2 = await ctx.newPage();
p2.on('pageerror', (e) => erros.push(e.message));
await p2.goto(`${BASE}?projecao=${b64}`, { waitUntil: 'load' });
await esperar(p2);
await naoBranca(p2, 'bootstrap-url');
// 3. Leitura por URL (`?cifra=`): abre o leitor direto com a cifra em memória,
//    sem Biblioteca nem disco (ADR-0055; caminho que o web entrega hoje).
const p3 = await ctx.newPage();
p3.on('pageerror', (e) => erros.push(e.message));
await p3.goto(`${BASE}?cifra=${b64}`, { waitUntil: 'load' });
await esperar(p3);
await naoBranca(p3, 'leitor-url');
// 3b. O botão de copiar link de projeção (ícone de corrente) funciona sobre o
//     leitor aberto por URL, sem depender de disco.
await p3.mouse.click(1215, 27);
await p3.waitForTimeout(800);
const linkCopiado = await p3.evaluate(() => navigator.clipboard.readText());
if (!linkCopiado.includes(`projecao=${b64}`)) {
  falhas.push(`clipboard sem link de projeção esperado: ${linkCopiado.slice(0, 120)}`);
}
// 4. O fluxo da importação (etapa 1) abre pelo botão do Início.
await page.mouse.click(640, 525);
await page.waitForTimeout(1800);
await naoBranca(page, 'importacao');
const fatais = erros.filter((e) => /Failed to fetch|NotFoundException|TypeError|already been declared|Error/.test(e));
if (fatais.length) falhas.push(`erros fatais: ${fatais.join(' | ')}`);
console.log('screenshots:', OUT);
console.log('falhas:', JSON.stringify(falhas));
await browser.close();
process.exit(falhas.length ? 1 : 0);
JS

passo "Percorrendo as telas"
( cd "$TMP" && KENTRON_URL="http://127.0.0.1:${PORTA}/" node prova.mjs )
echo ""
echo "Prova de fumaca concluida; screenshots em $TMP/shots"
