#!/usr/bin/env python3
"""Gate de segurança por entrega — skill `auditoria-de-seguranca`.

Fonte: prompt do dono (2026-12-01) — *"torne gate para nosso código desenvolvido"*.

A stack deste projeto é **local-first**: Rust (`crates/`), Flutter (`apps/kentron_app`),
Python (`tools/`, `scripts/`); **sem servidor, sem banco, sem ORM, sem auth de servidor**.
As cinco categorias do prompt do dono são mapeadas assim (ver a skill):

  1. inquilino/dono       -> fronteira de publicação (portão `sheet::pode_publicar`)
  2. permissão no cliente -> sem servidor: N/A hoje (não há papéis); reavaliar com a E-006
  3. IDOR                 -> acesso por caminho/id na ponte FFI (`crates/kentron_ffi`)
  4. chaves expostas       -> código/bundle/docs/scripts + histórico git
  5. input sem tratamento -> injeção na saída (XML OpenLyrics, ChordPro, base64 de URL, HTML web)

O **decidível** é verificado aqui; o que exige julgamento fica na skill e no radar
(`.harness/radar.tsv`) — sintaxe não decide intenção.

  uso: tools/auditoria_seguranca.py [--entrega] [--json] [--autoteste]

  --entrega    exige um relatório em docs/audit/ (a entrega de épico adota a auditoria)
  --json       saída legível por máquina
  --autoteste  prova os padrões contra amostras conhecidas — os DOIS lados: casa o segredo
               sintético e NÃO casa o exemplo inofensivo vizinho.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
# Pasta dos relatórios (override por env para a prova no sentido negativo).
PASTA_RELATORIOS = Path(os.environ.get("AUDITORIA_DIR", RAIZ / "docs/audit"))

# --- Padrões de segredo de ALTO SINAL (bloqueiam). Sintaxe decerto para a maioria;
#     falso positivo é possível, por isso a mensagem diz o que fazer, não só "achou".
PADROES_ALTO_SINAL = [
    ("chave privada PEM", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
    ("AWS access key", re.compile(r"\bAKIA[0-9A-Z]{16}\b")),
    ("token GitHub", re.compile(r"\bgh[pousr]_[A-Za-z0-9]{36,}\b")),
    ("token Slack", re.compile(r"\bxox[baprs]-[A-Za-z0-9-]{10,}\b")),
    ("chave Google API", re.compile(r"\bAIza[0-9A-Za-z_\-]{35}\b")),
    ("chave OpenAI/Anthropic", re.compile(r"\bsk-[A-Za-z0-9_\-]{20,}\b")),
    (
        "possível JWT embutido",
        re.compile(r"\beyJ[A-Za-z0-9_\-]{10,}\.eyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}\b"),
    ),
]

# Atribuição genérica de credencial: AVISO, não bloqueio (fixture de teste casa aqui).
PADRAO_AVISO_CREDENCIAL = re.compile(
    r"(?i)\b(password|senha|secret|token|api[_-]?key|client[_-]?secret)\b\s*[:=]\s*[\"'][^\"'\s]{8,}[\"']"
)

# Onde procurar segredo embutido (o gitleaks cobre o push; aqui o foco é o artefato do app).
DIRETORIOS_DO_BUNDLE = [
    "apps/kentron_app/lib",
    "apps/kentron_app/assets",
    "apps/kentron_app/web",
    "docs",
    "scripts",
    "tools",
]

PONTE = RAIZ / "crates/kentron_ffi/src/bridge.rs"
# Todo módulo que o gerador da ponte lê (`rust_input` do flutter_rust_bridge.yaml) é superfície
# exposta ao app: o inventário percorre **todos**, não só o `bridge.rs`. A lista **não é escrita
# à mão**: nasce do próprio `rust_input`, para que um módulo novo na ponte entre no inventário
# sem ninguém lembrar (o `revisoes.rs` e o `acervo.rs` ficaram de fora assim, até 2026-12-20).
FRB_YAML = RAIZ / "flutter_rust_bridge.yaml"


def modulos_do_rust_input(texto_yaml: str) -> list[str]:
    """Os módulos (`crate::a::b` → `a::b`) da linha `rust_input:` do YAML do gerador."""
    achou = re.search(r"^rust_input:\s*(.+?)\s*$", texto_yaml, re.MULTILINE)
    if not achou:
        raise ValueError("flutter_rust_bridge.yaml sem `rust_input:`")
    modulos = []
    for item in achou.group(1).split(","):
        item = item.strip()
        if not item.startswith("crate::"):
            raise ValueError(f"rust_input fora do formato `crate::modulo`: {item!r}")
        modulos.append(item[len("crate::"):])
    return modulos


def arquivo_do_modulo(raiz_do_crate: Path, modulo: str) -> Path:
    """`a::b` → `src/a/b.rs` (ou `src/a/b/mod.rs`); módulo sem arquivo é erro, não omissão."""
    base = raiz_do_crate / "src" / Path(*modulo.split("::"))
    for candidato in (base.with_suffix(".rs"), base / "mod.rs"):
        if candidato.exists():
            return candidato
    raise FileNotFoundError(f"módulo {modulo!r} do rust_input não tem arquivo em {base}.rs")


def pontes_do_gerador(yaml: Path = FRB_YAML, crate: Path = RAIZ / "crates/kentron_ffi") -> list[Path]:
    return [arquivo_do_modulo(crate, m) for m in modulos_do_rust_input(yaml.read_text(encoding="utf-8"))]


PONTES = pontes_do_gerador()
OPENLYRICS = RAIZ / "crates/notation_bundle/src/openlyrics.rs"


def _arquivos_texto(raizes: list[str]) -> list[Path]:
    """Arquivos de texto sob as raízes dadas, ignorando alvos de build e binários."""
    ignorar = {".git", "target", "build", "node_modules", ".dart_tool", ".idea"}
    out: list[Path] = []
    for raiz in raizes:
        base = RAIZ / raiz
        if not base.exists():
            continue
        for caminho in base.rglob("*"):
            if not caminho.is_file():
                continue
            if any(parte in ignorar for parte in caminho.parts):
                continue
            if caminho.suffix.lower() in {".png", ".jpg", ".jpeg", ".gif", ".ttf", ".otf", ".wav", ".pdf", ".ico"}:
                continue
            out.append(caminho)
    return out


def _linhas_com_padrao(caminho: Path, padrao: re.Pattern[str]) -> list[tuple[int, str]]:
    achados: list[tuple[int, str]] = []
    try:
        for n, linha in enumerate(caminho.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            if padrao.search(linha):
                achados.append((n, linha.strip()[:160]))
    except OSError:
        pass
    return achados


def checar_segredos() -> tuple[list[dict], list[dict]]:
    """(bloqueantes, avisos) — padrões de alto sinal bloqueiam; atribuição genérica avisa."""
    bloqueantes: list[dict] = []
    avisos: list[dict] = []
    for caminho in _arquivos_texto(DIRETORIOS_DO_BUNDLE):
        rel = caminho.relative_to(RAIZ)
        for nome, padrao in PADROES_ALTO_SINAL:
            for linha, trecho in _linhas_com_padrao(caminho, padrao):
                bloqueantes.append({"arquivo": str(rel), "linha": linha, "tipo": nome, "trecho": trecho})
        for linha, trecho in _linhas_com_padrao(caminho, PADRAO_AVISO_CREDENCIAL):
            avisos.append({"arquivo": str(rel), "linha": linha, "tipo": "credencial literal", "trecho": trecho})
    return bloqueantes, avisos


def inventario_da_ponte() -> list[dict]:
    """Categoria 3 — IDOR desta stack: funções da ponte que recebem caminho/id.

    Não decide contenção (isso exige leitura); **lista a superfície** para o revisor e
    confirma que o guard `id_de_arquivo` existe. Sintaxe não decide intenção — é radar.
    """
    assinatura = re.compile(r"pub fn (\w+)\s*\(([^)]*)\)", re.DOTALL)
    itens = []
    for ponte in PONTES:
        if not ponte.exists():
            continue
        texto = ponte.read_text(encoding="utf-8", errors="replace")
        for m in assinatura.finditer(texto):
            nome, params = m.group(1), m.group(2).replace("\n", " ")
            if re.search(r"\b(caminho|base_dir|dir|path|id)\b", params):
                linha = texto[: m.start()].count("\n") + 1
                itens.append(
                    {
                        "funcao": nome,
                        "arquivo": ponte.name,
                        "linha": linha,
                        "params": " ".join(params.split())[:120],
                    }
                )
    return itens


def checar_contencao_da_ponte() -> dict:
    """Confirma que o guard de nome de arquivo existe (o teste de `..` vive no crate)."""
    if not PONTE.exists():
        return {"guard_presente": False, "detalhe": "ponte ausente"}
    texto = PONTE.read_text(encoding="utf-8", errors="replace")
    tem_guard = "fn id_de_arquivo(" in texto and ".." in texto
    return {
        "guard_presente": tem_guard,
        "detalhe": "id_de_arquivo recusa '..', '/' e '\\'" if tem_guard else "guard de contenção NÃO encontrado na ponte",
    }


def checar_escape_xml() -> dict:
    """Categoria 5 — a saída XML (OpenLyrics) precisa escapar texto do usuário."""
    if not OPENLYRICS.exists():
        return {"ok": True, "detalhe": "openlyrics ausente"}
    texto = OPENLYRICS.read_text(encoding="utf-8", errors="replace")
    usa_escape = "escape" in texto
    return {
        "ok": usa_escape,
        "detalhe": "a exportação referencia função de escape" if usa_escape else "exportação XML sem escape aparente",
    }


def relatorio_existe() -> bool:
    pasta = PASTA_RELATORIOS
    return pasta.exists() and any(p.suffix.lower() == ".pdf" for p in pasta.iterdir())


def _autoteste_das_pontes() -> int:
    """O inventário da ponte tem de seguir o `rust_input`, nos dois sentidos."""
    import tempfile

    falhas = 0
    if modulos_do_rust_input("rust_input: crate::bridge, crate::novo::sub\nrust_root: x") != ["bridge", "novo::sub"]:
        print("❌ autoteste: o rust_input não foi lido por módulo", file=sys.stderr)
        falhas += 1
    nomes = {p.name for p in PONTES}
    declarados = {m.split("::")[-1] + ".rs" for m in modulos_do_rust_input(FRB_YAML.read_text(encoding="utf-8"))}
    if nomes != declarados:
        print(f"❌ autoteste: o inventário ({sorted(nomes)}) difere do rust_input ({sorted(declarados)})", file=sys.stderr)
        falhas += 1
    with tempfile.TemporaryDirectory() as tmp:
        crate = Path(tmp)
        (crate / "src").mkdir()
        (crate / "src" / "novo.rs").write_text("pub fn f(base_dir: String, id: String) {}\n")
        if arquivo_do_modulo(crate, "novo") != crate / "src" / "novo.rs":
            print("❌ autoteste: módulo novo não foi achado", file=sys.stderr)
            falhas += 1
        try:
            arquivo_do_modulo(crate, "sumiu")
            print("❌ autoteste: módulo sem arquivo deveria falhar alto", file=sys.stderr)
            falhas += 1
        except FileNotFoundError:
            pass
    try:
        modulos_do_rust_input("rust_root: x")
        print("❌ autoteste: YAML sem rust_input deveria falhar", file=sys.stderr)
        falhas += 1
    except ValueError:
        pass
    return falhas


def autoteste() -> int:
    """Prova os padrões nos DOIS sentidos — o gate que não reprova o positivo é inútil."""
    # Amostras CONSTRUÍDAS em execução: assim este arquivo não contém o literal que
    # o próprio scanner procura (senão o gate reprova a si mesmo — falso positivo).
    falsos = [
        "-----BEGIN " + "RSA PRIVATE KEY-----",
        "AKIA" + "IOSFODNN7EXAMPLE",
        "ghp_" + "a" * 40,
        "sk-" + "b" * 32,
        "eyJhbGciOiJIUzI1NiJ9." + "eyJzdWIiOiIxMjM0NTY3ODkwIn0." + "abcdef1234567890",
    ]
    negativos = [
        "let api_key = process.env.API_KEY;",
        "// AKIA e ghp_ são exemplos de FORMATO, sem valor real",
        "eyJhbGciOiJIUzI1NiJ9.so_um.pedaco",
        "senha: 'curta'",  # < 8 chars: não casa o aviso genérico
    ]
    falhas = 0
    for amostra in falsos:
        if not any(p.search(amostra) for _, p in PADROES_ALTO_SINAL):
            print(f"❌ autoteste: o padrão deveria casar {amostra[:32]!r}", file=sys.stderr)
            falhas += 1
    for amostra in negativos:
        if any(p.search(amostra) for _, p in PADROES_ALTO_SINAL):
            print(f"❌ autoteste: falso positivo em {amostra[:40]!r}", file=sys.stderr)
            falhas += 1
    falhas += _autoteste_das_pontes()
    if falhas == 0:
        print("✅ autoteste: os padrões casam o sintético e ignoram o inofensivo; o inventário segue o rust_input")
    return 1 if falhas else 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Gate de segurança por entrega (skill `auditoria-de-seguranca`).")
    ap.add_argument("--entrega", action="store_true", help="exige relatório em docs/audit/")
    ap.add_argument("--json", action="store_true", help="saída legível por máquina")
    ap.add_argument("--autoteste", action="store_true", help="prova os padrões nos dois sentidos")
    args = ap.parse_args()

    if args.autoteste:
        return autoteste()

    bloqueantes, avisos = checar_segredos()
    ponte = inventario_da_ponte()
    contencao = checar_contencao_da_ponte()
    escape = checar_escape_xml()
    tem_relatorio = relatorio_existe()

    if args.json:
        print(json.dumps(
            {
                "bloqueantes": bloqueantes,
                "avisos": avisos,
                "ponte": ponte,
                "contencao": contencao,
                "escape_xml": escape,
                "relatorio_presente": tem_relatorio,
            },
            ensure_ascii=False,
            indent=2,
        ))
    else:
        print("━━━ auditoria de segurança · Kentron (stack: Rust + Flutter + Python; local-first) ━━━")
        print("\n[1] Segredos de alto sinal no bundle/docs/scripts/tools:")
        if bloqueantes:
            for a in bloqueantes:
                print(f"   ❌ {a['arquivo']}:{a['linha']} — {a['tipo']}: {a['trecho']}")
        else:
            print("   ✅ nenhum")
        if avisos:
            print("   ⚠️  credenciais literais (verificar — fixture de teste casa aqui):")
            for a in avisos:
                print(f"      · {a['arquivo']}:{a['linha']} — {a['trecho']}")
        print(f"\n[3] Superfície da ponte FFI (IDOR desta stack) — revisar contenção de {len(ponte)} função(ões):")
        for f in ponte:
            print(f"   · {f['funcao']} ({f['arquivo'] if 'arquivo' in f else 'bridge.rs'}:{f['linha']}) — {f['params']}")
        print(f"   {'✅' if contencao['guard_presente'] else '❌'} {contencao['detalhe']}")
        print("\n[5] Escape na saída (XML/OpenLyrics):")
        print(f"   {'✅' if escape['ok'] else '❌'} {escape['detalhe']}")
        print("\nChecklist do julgamento (skill `auditoria-de-seguranca`):")
        print("   [1] fronteira de publicação — export/projeção passam por `sheet::pode_publicar`?")
        print("   [2] permissão no cliente — N/A hoje (sem servidor/papéis); reavaliar com a E-006.")
        print("   [4] segredos — `gitleaks detect --log-opts='--all'` no histórico + bundle do frontend.")
        if args.entrega:
            print(f"\n[entrega] Relatório em docs/audit/: {'✅ presente' if tem_relatorio else '❌ AUSENTE'}")

    # Veredito: bloqueiam segredos de alto sinal e (em --entrega) a ausência do relatório.
    reprovou = bool(bloqueantes) or (args.entrega and not tem_relatorio)
    if not args.json:
        print()
        if reprovou:
            print("❌ REPROVADO — corrija acima (ou HARNESS_SKIP=seguranca numa exceção consciente).")
        else:
            print("✅ Auditoria de segurança: nenhum bloqueio decidível.")
    return 1 if reprovou else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as erro:  # noqa: BLE001 — falha alta, nunca silenciosa
        print(f"auditoria_seguranca: não consegui medir: {erro}", file=sys.stderr)
        sys.exit(2)
