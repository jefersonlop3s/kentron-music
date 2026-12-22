#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega R5/E-014 P1 (2026-12-22).

Escopo: `.github/workflows/release.yml`, `scripts/release/{matriz,versao}.py`,
`apps/kentron_app/linux/` e o pipeline manual de release em runners
GitHub-hosted. O ponto de auditoria é a superfície de supply chain/CI: inputs
do `workflow_dispatch`, checkout de tag, permissões do `GITHUB_TOKEN`, actions
fixadas por SHA, uso de segredos e ausência de runners self-hosted.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-22-pipeline-de-release-manual.py

Saída: docs/audit/2026-12-22-pipeline-de-release-manual.pdf
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.pdfbase.pdfmetrics import stringWidth
from reportlab.platypus import (
    Image,
    PageBreak,
    Paragraph,
    Preformatted,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-22-pipeline-de-release-manual.pdf"
TMP = AQUI / "_tmp-audit-release"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-22"
ESCOPO = "R5/E-014 P1: pipeline de release manual (workflow_dispatch, runners GitHub-hosted, 5 plataformas)"
RODAPE = "Pipeline de release manual R5/E-014 P1 (2026-12-22)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = []

FORTES = [
    "<b>Só disparo manual e entrada validada:</b> o workflow não tem gatilho de push/tag; "
    "<code>workflow_dispatch</code> recebe <code>tag</code> e <code>platforms</code>. A tag tem "
    "formato estrito <code>vX.Y.Z[-pre]</code>, é conferida com <code>git rev-parse</code> e "
    "<code>git merge-base --is-ancestor</code> contra <code>origin/main</code>, e precisa bater "
    "com a versão dos três manifestos (<code>tools/verificar_versao.py</code> + "
    "<code>scripts/release/versao.py</code>). <code>platforms</code> é normalizado em "
    "<code>scripts/release/matriz.py</code> e reprova vazio, desconhecido ou <code>all</code> "
    "misturado.",
    "<b>Runners GitHub-hosted, não self-hosted:</b> <code>runs-on</code> é sempre "
    "<code>ubuntu-latest</code>, <code>macos-26-intel</code> ou <code>windows-latest</code>; "
    "nenhuma máquina/credencial do homelab entra no build (decisão do dono em 2026-12-22).",
    "<b>Permissões mínimas e token:</b> <code>permissions: contents: read</code> no topo; só "
    "<code>plan</code> e <code>build</code> recebem <code>contents: write</code>. O único "
    "token usado é <code>secrets.GITHUB_TOKEN</code> em <code>gh release view/create/upload</code>; "
    "nenhum PAT/segredo novo é referenciado na P1. Entradas vão por <code>env</code>, nunca "
    "interpoladas em <code>run</code>; o checkout do plano é fixo em <code>main</code> e a tag "
    "só é usada como <code>ref</code> nos builds depois de validada.",
    "<b>Supply chain fixada por SHA:</b> actions de checkout, Flutter, Rust, cache e JDK 21 usam "
    "commit SHA (com comentário de versão); o envio dos artefatos usa o <code>gh</code> do runner "
    "com <code>--clobber</code> no rascunho por tag. <code>concurrency</code> por tag evita dois "
    "disparos concorrentes; o release nasce <code>--draft</code>, não é publicado por este "
    "workflow e o plano recusa reutilizar um Release já publicado (só rascunho).",
    "<b>Artefatos sem assinatura de loja declarada:</b> as notas do rascunho dizem que o APK "
    "usa a chave de debug do Gradle, iOS/macOS não têm assinatura de distribuição e Windows não "
    "tem Authenticode; nada é enviado a Google Play/App Store/F-Droid. O limite deixa de ser "
    "texto quando P2 (E-014/E-011) configurar as credenciais do dono.",
    "<b>Sem I/O ou permissão nova no app:</b> o <code>linux/</code> é scaffold Flutter padrão "
    "com título <code>Kentron Music Hub</code>; o analyzer exclui <code>linux/**</code>. Os "
    "scripts novos só leem <code>pubspec.yaml</code>/argumentos e imprimem JSON/versão.",
    "<b>Provas:</b> <code>actionlint</code> (com shellcheck) verde em <code>ci.yml</code> e "
    "<code>release.yml</code>; <code>shellcheck scripts/*.sh</code> verde; "
    "<code>matriz.py</code> testado para <code>all</code>, lista/duplicatas/caixa, desconhecido, "
    "vazio e <code>all</code> misto; <code>versao.py</code> devolve <code>0.1.0-alpha.1</code>; "
    "<code>flutter analyze</code> limpo; <code>tools/verificar_versao.py</code>, "
    "<code>auditoria_seguranca.py --entrega</code>, refs e ADR verdes.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "Só <code>workflow_dispatch</code>; tag validada e "
     "ancestral da main; release criado como rascunho e assets via <code>gh release upload</code>; "
     "nenhuma publicação automática em loja ou release pública."),
    ("2. Permissão no cliente", "<b>OK / N/A</b>", "Sem servidor/papel novo; o workflow roda em "
     "runners GitHub-hosted e só usa o <code>GITHUB_TOKEN</code> do próprio repositório; "
     "nenhum segredo de aplicação é exposto."),
    ("3. IDOR / caminho", "<b>OK</b>", "A tag e a versão são validadas por regex/consulta git "
     "antes de virar ref; o nome dos assets inclui a tag validada; a matriz só aceita nomes "
     "fechados de plataforma. Nenhum caminho vem de entrada sem validação."),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo novo; o único token é o GITHUB_TOKEN com escopo "
     "do repositório e permissão de escrita apenas nos jobs que criam/uploadam no rascunho. "
     "gitleaks e o gate de segurança seguem verdes."),
    ("5. Entrada sem tratamento", "<b>OK / INFO</b>", "Entradas <code>tag</code>/<code>platforms"
     "</code> validadas; JSON da matriz gerado por Python e consumido por <code>fromJSON</code>; "
     "notas construídas com printf e variáveis entre aspas; o comando gh usa o token só no "
     "ambiente. Sem interpolação direta de entrada em <code>run</code> (exceto ref de checkout "
     "após o plano validar a tag)."),
]

RECOMENDACOES = [
    ("P2", "—", "Ao configurar assinatura/notarização (E-014 P2/E-011), adicionar secrets por "
     "plataforma e um gate que recuse publicar o rascunho como release de loja enquanto as "
     "credenciais/assinaturas não estiverem presentes."),
    ("P3", "—", "Execução real em 2026-12-22: o rascunho da tag v0.1.0-alpha.1 (ef92e70f) "
     "recebeu 5 artefatos + .sha256 conferidos; Apple em macos-26-intel por cross-compile "
     "arm64 (macos-latest arm64 ficou 15 min na fila por capacidade). Assinatura/lojas "
     "seguem com P2/P3 do dono."),
]

ACHADOS = []

ISSUES = []

def p(t: str) -> Paragraph:
    return Paragraph(t, CORPO)


def c(t: str) -> Paragraph:
    return Paragraph(t, CELULA)


def cb(t: str) -> Paragraph:
    return Paragraph(t, CELULA_B)


def chip(sev: str) -> Paragraph:
    return Paragraph(f'<font color="{COR[sev]}"><b>{sev.upper()}</b></font>', CELULA)


estilos = getSampleStyleSheet()
TITULO_S = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=17, leading=21)
SUB = ParagraphStyle("sub", parent=estilos["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
SECAO = ParagraphStyle("secao", parent=estilos["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
CORPO = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
CELULA = ParagraphStyle("celula", parent=estilos["BodyText"], fontSize=8.5, leading=11)
CELULA_B = ParagraphStyle("celula_b", parent=CELULA, fontName="Helvetica-Bold", textColor=colors.white)
ISSUE = ParagraphStyle("issue", parent=estilos["Code"], fontSize=7.8, leading=10, leftIndent=0)


def tabela(linhas, larguras):
    t = Table(linhas, colWidths=larguras, repeatRows=1)
    t.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#1f3a5f")),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#b0b0b0")),
                ("VALIGN", (0, 0), (-1, -1), "TOP"),
                ("LEFTPADDING", (0, 0), (-1, -1), 5),
                ("RIGHTPADDING", (0, 0), (-1, -1), 5),
                ("TOPPADDING", (0, 0), (-1, -1), 3),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
                ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f4f6f9")]),
            ]
        )
    )
    return t


def grafico(dados, titulo, tipo, destino, cores):
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    rot = [r for r, v in dados if v > 0]
    val = [v for _, v in dados if v > 0]
    plt.figure(figsize=(6.4, 2.4), dpi=150)
    if not val:
        plt.text(0.5, 0.5, "sem achados", ha="center", va="center", fontsize=12, color="#6b7280")
        plt.axis("off")
    elif tipo == "rosca":
        plt.pie(
            val,
            labels=[f"{r} ({v})" for r, v in zip(rot, val)],
            colors=[cores[i] for i, (_, v) in enumerate(dados) if v > 0],
            autopct="%1.0f%%",
            startangle=90,
            wedgeprops={"width": 0.42},
            textprops={"fontsize": 8},
        )
    else:
        plt.bar(rot, val, color="#374151")
        plt.xticks(fontsize=8, rotation=0)
    plt.title(titulo, fontsize=10)
    plt.tight_layout()
    plt.savefig(destino)
    plt.close()


def quebrar(texto, largura=98):
    saida = []
    for linha in texto.split("\n"):
        while len(linha) > largura:
            corte = linha.rfind(" ", 0, largura)
            corte = corte if corte > 0 else largura
            saida.append(linha[:corte])
            linha = "  " + linha[corte:].lstrip()
        saida.append(linha)
    return "\n".join(saida)


def conferir_pdf():
    try:
        import pymupdf
    except ImportError:
        print("aviso: sem pymupdf; texto do PDF não conferido")
        return
    texto = "".join(pg.get_text() for pg in pymupdf.open(SAIDA))
    for r in ("`", "<b>", "</b>", "<i>", "</i>", "<code>", "</code>", "@@"):
        assert r not in texto, f"resíduo no PDF: {r!r}"


def build():
    rodape = f"{TITULO} · {RODAPE}"
    disponivel = A4[0] - 4 * cm - stringWidth("página 99", "Helvetica", 7.5) - 12
    assert stringWidth(rodape, "Helvetica", 7.5) <= disponivel
    TMP.mkdir(exist_ok=True)
    sev = {s: sum(1 for _, x, _, _ in ACHADOS if x == s) for s in COR}
    grafico(
        [(s, sev[s]) for s in COR],
        "Achados em aberto por severidade",
        "rosca",
        TMP / "rosca.png",
        [COR[s] for s in COR],
    )
    grafico([], "Achados por categoria", "barras", TMP / "barras.png", [])

    doc = SimpleDocTemplate(
        str(SAIDA),
        pagesize=A4,
        leftMargin=2 * cm,
        rightMargin=2 * cm,
        topMargin=2 * cm,
        bottomMargin=2 * cm,
        title=f"{TITULO} — {ESCOPO}",
        author=PROJETO,
    )

    def rodape_pg(canvas, d):
        canvas.saveState()
        canvas.setFont("Helvetica", 7.5)
        canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, rodape)
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    h = [
        Spacer(1, 1.2 * cm),
        Paragraph(TITULO, TITULO_S),
        Paragraph(f"{ESCOPO} · {DATA}", SUB),
        Spacer(1, 6),
        Paragraph("Escopo e nota metodológica", SECAO),
        p(
            "O escopo é a entrega <b>R5/E-014 P1 — pipeline de release manual</b>: "
            "<code>.github/workflows/release.yml</code> (workflow_dispatch para Android, iOS, "
            "macOS, Windows e Linux), <code>scripts/release/matriz.py</code>, "
            "<code>scripts/release/versao.py</code> e <code>apps/kentron_app/linux/</code>. O "
            "repositório de referência foi lido no CT <code>workspace</code> "
            "(<code>/srv/projects/sovereign-pair/sp-ui-shell/.github/workflows/release.yml</code> "
            "e <code>sp-service</code>); runners são GitHub-hosted por decisão do dono. As cinco "
            "categorias foram mapeadas à stack local-first: <b>(1) publicação</b> → rascunho "
            "manual; <b>(2) permissão</b> → só GITHUB_TOKEN do repo; <b>(3) IDOR/caminho</b> → "
            "tag/versão validados por regex/git; <b>(4) segredos</b> → nenhum novo; <b>(5) "
            "entrada</b> → matriz estrita, env e printf. Todo ponto foi conferido no código real."
        ),
        Paragraph("Resumo executivo", SECAO),
        Image(str(TMP / "rosca.png"), width=8.0 * cm, height=3.0 * cm),
        Image(str(TMP / "barras.png"), width=8.0 * cm, height=3.0 * cm),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta entrega")]]
            + [[chip(s), c(str(sev[s])), c("—")] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p(
            "<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> O "
            "workflow só dispara manualmente, valida tag ancestral da main e versão, usa "
            "runners GitHub-hosted, actions fixadas por SHA, permissões mínimas e rascunho de "
            "Release; os artefatos não assinados estão declarados nas notas. A execução real "
            "no GitHub Actions (2026-12-22) gerou e conferiu os cinco artefatos + .sha256 no "
            "rascunho v0.1.0-alpha.1; a assinatura de loja (P2) e as lojas (P3) seguem com o dono."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [[cb("categoria"), cb("veredito"), cb("evidência")]]
            + [[c(a), c(b), c(d)] for a, b, d in CATEGORIAS],
            [3.6 * cm, 2.6 * cm, 10.8 * cm],
        ),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Achados em aberto", SECAO),
        tabela(
            [[cb("id"), cb("severidade"), cb("arquivo:linha"), cb("descrição")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in ACHADOS],
            [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm],
        ),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela(
            [[cb("prioridade"), cb("achado"), cb("ação")]]
            + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 3.0 * cm, 12.0 * cm],
        ),
        Paragraph("Método e evidência", SECAO),
        p(
            "<b>Pipeline/validação:</b> <code>actionlint</code> verde em "
            "<code>ci.yml</code>/<code>release.yml</code>; <code>shellcheck scripts/*.sh</code> "
            "verde; <code>scripts/release/matriz.py</code> testado nos dois sentidos (all, lista "
            "com duplicatas/caixa, desconhecido, vazio, all misto); <code>versao.py</code> → "
            "<code>0.1.0-alpha.1</code>; <code>flutter analyze</code> limpo; "
            "<code>tools/verificar_versao.py</code>, <code>verificar_refs.py</code>, "
            "<code>verificar_adr.py</code>, <code>auditoria_seguranca.py --entrega</code> e "
            "<code>flutter test</code> verdes. <b>Execução real:</b> runs "
            "<code>51067581940</code> (Linux+Windows), <code>51071257941</code> (iOS+macOS), "
            "<code>51074706348</code> (Android) e <code>51077764089</code> (Windows, checksum LF) "
            "verdes; os cinco artefatos e seus <code>.sha256</code> foram baixados do rascunho e "
            "passaram em <code>shasum -a 256 -c</code>. <b>Limites declarados:</b> assinatura/"
            "notarização e lojas são P2/P3 (E-014/E-011); o macOS arm64 é cross-compile no "
            "runner Intel; o bundle Linux ainda não tem .deb/.rpm/AppImage."
        ),
        PageBreak() if ISSUES else Spacer(1, 22),
        Paragraph("ISSUES PARA O GITHUB", SECAO),
    ]
    if not ISSUES:
        h.append(Preformatted("Nenhum achado acionável nesta entrega.", ISSUE))
    for n, tit, labels, prob, ev, imp, cor, crit in ISSUES:
        corpo = (
            f"--- ISSUE {n} ---\nTítulo: {tit}\nLabels: {labels}\n\n"
            f"Problema: {prob}\nEvidência: {ev}\nImpacto: {imp}\nCorreção: {cor}\n"
            "Critérios de aceite:\n" + "\n".join(f"- [ ] {k}" for k in crit) + f"\n--- FIM ISSUE {n} ---"
        )
        h.append(Preformatted(quebrar(corpo), ISSUE))
    doc.build(h, onFirstPage=rodape_pg, onLaterPages=rodape_pg)
    conferir_pdf()
    print(f"ok: {SAIDA}")


if __name__ == "__main__":
    build()
