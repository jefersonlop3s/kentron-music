#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega: articulação do acorde na cifra renderizada (E-009 H2).

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-21-articulacao-na-cifra.py

Saída: docs/audit/2026-12-21-articulacao-na-cifra.pdf

Escopo: `crates/kentron_ffi/src/bridge.rs` (campo `ChordMark.articulacao` e mapeamento do enum do parser),
bindings FRB regenerados e a renderização em Dart (`chord_line.dart`, `cifra_renderizada.dart`,
`song_reader_page.dart`). O parser/writer do ChordPro (`notation_bundle/src/chordpro.rs`) já guardavam e
devolviam a marca; não foi alterado. Ficam fora: as demais fases de E-009 e o Voice/áudio.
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
SAIDA = AQUI / "2026-12-21-articulacao-na-cifra.pdf"
TMP = AQUI / "_tmp-audit-articulacao"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-21"
ESCOPO = (
    "Articulação do acorde na cifra renderizada (^ push, > acento, <> let ring) — E-009 H2"
)
RODAPE = "Articulação na cifra (E-009 H2)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = []

FORTES = [
    "<b>Enum fechado, não repassa texto do usuário:</b> o parser (<code>chordpro::separar_articulacao</code>) "
    "só reconhece os prefixos <code>^</code> e <code>&gt;</code> e o sufixo <code>&lt;&gt;</code>, e guarda "
    "<code>Option&lt;Articulacao&gt;</code> (<code>Push</code>/<code>Acento</code>/<code>LetRing</code>). "
    "<code>detail</code> mapeia esse enum para uma das três strings fixas (<code>push</code>, <code>acento</code>, "
    "<code>let_ring</code>) ou <code>None</code>; nenhum texto livre do ChordPro atravessa o DTO.",
    "<b>A renderização só insere constantes:</b> <code>textoDoAcorde</code> usa um <code>switch</code> sobre as "
    "três marcas e devolve <code>^</code> + acorde, <code>&gt;</code> + acorde, acorde + <code>&lt;&gt;</code> ou o "
    "acorde sem marca para qualquer outro valor; o acorde em si já passava por <code>nomeDoAcorde</code> antes. Não "
    "há HTML/XML/URL nem interpretação de marca como sintaxe.",
    "<b>Coluna preservada:</b> <code>montarLinhaDeAcordes</code> passou a medir a largura do texto do acorde com a "
    "marca (o próximo acorde não cola nem sobrepõe); o teste cobre <code>^C</code> + <code>G</code> na coluna 1 "
    "saindo <code>^C G</code>.",
    "<b>Leitura e transposição consistentes:</b> <code>read_song</code>, <code>transpose_song</code> e "
    "<code>read_musicxml</code> usam o mesmo <code>detail</code>; o teste Rust prova que a marca volta em cada "
    "acorde e é preservada ao transpor (<code>^C</code> → <code>^D</code>, <code>&gt;G</code> → <code>&gt;A</code>, "
    "<code>Am&lt;&gt;</code> → <code>Bm&lt;&gt;</code>) e que acorde sem marca dá <code>None</code>.",
    "<b>Sem superfície nova de I/O, permissão ou rede:</b> a mudança é um campo de saída em DTO e a renderização "
    "em widget; nenhuma função nova com <code>base_dir</code>/<code>id</code>/<code>caminho</code>, nenhuma escrita "
    "de arquivo, nenhuma rede e nenhum segredo novo.",
    "<b>Bindings e testes:</b> FRB 2.13.0 regenerado (<code>ChordMark.articulacao</code> opcional, os 50 usos "
    "anteriores compilam sem mudança); o <code>cdylib</code> foi reconstruído para o teste real de "
    "<code>cifra_com_letra</code> (o sintoma de schema velho é o erro de decode, como já documentado); "
    "<code>flutter test</code> 1134 verdes (6 pulados), <code>cargo test -p kentron_ffi</code> 259 verdes "
    "(1 ignorado), <code>flutter analyze</code>/clippy/fmt limpos e o gate de l10n sem achado nos arquivos alterados.",
    "<b>Sem segredo:</b> nenhuma chave, token ou dado de terceiro entrou em código, teste ou documento.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "A articulação é metadado da cifra do usuário e não cria publicação nova; "
     "o texto ChordPro que a carrega continua sendo tratado como antes pelo Backup/pacote de agenda; o portão "
     "<code>sheet::pode_publicar</code> não foi alterado."),
    ("2. Permissão no cliente", "<b>N/A</b>", "Não há papéis nem servidor; a cifra local pertence ao usuário."),
    ("3. IDOR / caminho", "<b>OK</b>", "Nenhuma função ou caminho novo; o campo <code>articulacao</code> é dado de "
     "saída no DTO da cifra, sem id/base_dir/caminho."),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo ou log novo; o gitleaks continua cobrindo o push."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Marca limitada a enum fechado no parser; o DTO devolve só três "
     "strings fixas ou None; a UI insere apenas as constantes <code>^</code>, <code>&gt;</code>, <code>&lt;&gt;</code> "
     "no texto do acorde; sem HTML/XML/URL."),
]

RECOMENDACOES = [
    ("P3", "—", "Manter o padrão: metadados da cifra expostos por enum fechado (ou string de enum no DTO) e nunca o texto cru do acorde."),
]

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
    grafico([(s, sev[s]) for s in COR], "Achados em aberto por severidade", "rosca", TMP / "rosca.png", [COR[s] for s in COR])
    grafico([], "Achados por categoria", "barras", TMP / "barras.png", [])

    doc = SimpleDocTemplate(
        str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm,
        topMargin=2 * cm, bottomMargin=2 * cm,
        title=f"{TITULO} — {ESCOPO}", author=PROJETO,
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
            "A entrega é a <b>articulação do acorde na cifra renderizada</b> (E-009 H2): o "
            "<code>ChordMark</code> da ponte passou a carregar <code>articulacao</code> "
            "(<code>push</code>, <code>acento</code>, <code>let_ring</code>) e a linha de acordes + "
            "<code>CifraRenderizada</code>/Modo Palco passaram a desenhar <code>^C</code>, <code>&gt;C</code> e "
            "<code>C&lt;&gt;</code>; o parser e o writer do ChordPro já guardavam a marca. Toca a <b>ponte FFI</b> "
            "(novo campo de DTO em <code>bridge.rs</code> e bindings FRB) e a renderização em Dart. As cinco "
            "categorias foram mapeadas à stack local-first: <b>(1) publicação</b> → nada novo é publicado; a marca "
            "é metadado da cifra; <b>(2) permissão no cliente</b> → N/A (sem servidor/papéis); <b>(3) IDOR</b> → "
            "nenhuma função de I/O/caminho nova, só DTO de saída; <b>(4) segredos</b> → nenhum; <b>(5) entrada sem "
            "tratamento</b> → o texto do ChordPro é reduzido a enum fechado e a UI só insere constantes. Todo "
            "achado foi conferido no código; a renderização foi provada em testes Rust e Dart."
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
            "<b>Nenhum achado crítico, alto, médio, baixo ou informativo.</b> A mudança expõe um campo de saída "
            "com valor de enum fechado no DTO da cifra e renderiza a marca como texto constante; não há nova "
            "entrada não confiável, caminho, permissão, segredo ou publicação. Os relatórios anteriores seguem "
            "como estavam (N-32 e N-33/N-34 da entrega anterior, sem relação com esta)."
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
            "<b>Local:</b> <code>cargo test -p kentron_ffi</code> <b>259 verdes (1 ignorado)</b>, com o teste novo "
            "<code>read_song_expoe_a_articulacao_e_a_transposicao_preserva</code>; <code>cargo build -p "
            "kentron_ffi</code> (o <code>cdylib</code> lido pelos testes que tocam o núcleo); <code>flutter test</code> "
            "<b>1134 verdes (6 pulados)</b>, com os testes novos de <code>chordLine</code> (marca e não-colisão) e do "
            "widget <code>CifraRenderizada</code>; <code>flutter analyze</code>, <code>cargo clippy -p kentron_ffi "
            "--all-targets -- -D warnings</code> e <code>cargo fmt --all -- --check</code> limpos; "
            "<code>tools/verificar_l10n.py</code> sem achado nos arquivos alterados. <b>Prova de preservação:</b> a "
            "leitura de <code>[^C]Santo [>G]santo [Am<>]</code> devolve <code>push</code>/<code>acento</code>/"
            "<code>let_ring</code> e a transposição para D preserva as três marcas; acorde sem marca devolve "
            "<code>None</code>. <b>Limite:</b> a cifra <b>gerada pela análise</b> (<code>sheet::montar</code>) não "
            "produz articulação (não há marca na análise); a marca aparece quando existe no ChordPro lido "
            "(arquivo, edição, colagem)."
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
