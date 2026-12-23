#!/usr/bin/env python3
"""Relatório de auditoria da entrega: nomes humanos no Backup (2026-12-23).

Escopo: catálogo do Backup (`kentron_ffi::backup::selecionar`) passa a montar
`ItemDeBackup.nome` com título e artista para Obras e cifras, Áudio Original e
Stems (via metadado da obra, ID3v2/MP4 e, para stem órfão, o caminho guardado em
`analises/<hash>.json`). A tela `backup_page.dart` só exibe `item.nome`; o campo
de seleção (`caminho_relativo`) não mudou.

Rode neste venv isolado: "$TMPDIR/venv-audit2/bin/python" <este arquivo>
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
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
SAIDA = AQUI / "2026-12-23-backup-nomes-humanos.pdf"
TMP = AQUI / "_tmp-audit-backup-nomes"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-23"
ESCOPO = "E-005 / ADR-0034: Backup com nomes legíveis das obras, áudio e stems"
RODAPE = "Backup com nomes humanos (2026-12-23)"
COR = {"crítica": "#B91C1C", "alta": "#EA580C", "média": "#D97706", "baixa": "#2563EB", "informativa": "#6B7280"}

ACHADOS = []
ISSUES = []
FORTES = [
    "<b>Escopo de leitura apenas:</b> a mudança vive em "
    "<code>crates/kentron_ffi/src/backup.rs::selecionar</code> e só altera o "
    "<code>nome</code> exibido. O <code>caminho_relativo</code> (chave da seleção e "
    "do manifesto do ZIP), o <code>origem</code> (caminho do áudio) e o conteúdo do "
    "backup/restauração não mudaram; nenhum byte é escrito no catálogo.",
    "<b>Metadados da obra, sem adivinhação:</b> título e artista vêm do bundle já "
    "validado (<code>load_bundle</code> / <code>SongBundle::title</code>/"
    "<code>artist</code>/<code>versao().interprete()</code>); o ID3v2 e as tags "
    "MP4 são lidos pelo leitor local já existente (<code>id3::ler_tags</code>/"
    "<code>ler_tags_mp4</code>) e o título do nome do arquivo usa "
    "<code>titulo::titulo_do_arquivo</code>. Quando não há título nem artista, "
    "cai no id/hash técnico em vez de inventar rótulo.",
    "<b>Stems têm rastro da obra:</b> primeiro pelo mapa "
    "<code>hash_da_gravação → rótulo da obra</code> (determinístico por ordenação "
    "da pasta); para cache antigo/órfão, lê <code>analises/&lt;hash&gt;.json</code> "
    "(caminho local do áudio) e usa as tags do arquivo se ele existir, ou o título "
    "limpo do nome. O hash continua sendo o caminho/chave do item, só deixa de ser "
    "o único texto que o usuário vê.",
    "<b>Contenção preservada:</b> o hash usado no JSON de análise vem de "
    "<code>read_dir(stems)</code> (nome de entrada, sem separador de caminho) e a "
    "leitura é local; não há novo parâmetro de UI, nova permissão, rede, segredo ou "
    "escrita a partir de metadado. A exibição é <code>Text</code> simples no "
    "Flutter, sem HTML/XML.",
    "<b>Sem superfície de segredo:</b> os rótulos são metadados locais do próprio "
    "acervo do usuário; nenhum token/chave foi adicionado; o relatório não contém "
    "dado pessoal nem segredo.",
    "<b>Textos:</b> nenhuma string hardcoded de UI; os nomes são dados do usuário "
    "(título/artista) e os rótulos continuam vindo dos ARBs. "
    "<code>check_arb</code>/<code>verificar_l10n --tudo</code> seguem verdes.",
    "<b>Provas:</b> <code>cargo test -p kentron_ffi --lib backup</code> 45 verdes "
    "(novos: título/artista em obra+áudio+stem, áudio sem ID3 usando a obra, stem "
    "órfão pelo caminho da análise e regra de rótulo sem repetir artista); "
    "<code>backup_page_test.dart</code> 11 verdes (exibição de nomes legíveis no "
    "lugar de id/hash, padrões de seleção e restauração); exemplos do catálogo na "
    "biblioteca real do Mac mostraram as 7 obras reconhecidas e os 10 stems com "
    "nome legível (incluindo os órfãos pelos caminhos de análise). "
    "<code>flutter analyze</code> limpo; clippy sem issues.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A / OK</b>", "Não há exportação/projeção de conteúdo de terceiro; o backup é local e a seleção continua usando os mesmos caminhos."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor/papéis (N/A). Nenhuma permissão nova; leitura local de metadados já acessíveis ao app."),
    ("3. IDOR / caminho", "<b>OK</b>", "Nenhum caminho novo vem de texto do usuário; o hash de <code>stems/</code> é nome de diretório e <code>analises/&lt;hash&gt;.json</code> é leitura local. A seleção/restauração continua pelas mesmas chaves e contenções da ADR-0034."),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo/token adicionado; o catálogo só lê título/artista locais. O PDF não contém segredo."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Bundle/tag/JSON ausente ou ilegível cai em fallback técnico; texto exibido em <code>Text</code> simples; sem HTML/XML montado a partir de metadado."),
]
RECOMENDACOES = [
    ("P2", "—", "Se o usuário tiver muitas obras/MP3 grandes, medir o tempo do catálogo: a leitura de tags lê o arquivo de áudio inteiro; se pesar, restringir a leitura ao cabeçalho ID3."),
    ("P3", "—", "Para stems órfãos cujo áudio original sumiu e cuja análise também não existe, manter o hash (fallback atual) e não tentar inferir título."),
]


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


def tabela(linhas, larguras):
    t = Table(linhas, colWidths=larguras, repeatRows=1)
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#1f3a5f")),
        ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
        ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#b0b0b0")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 5),
        ("RIGHTPADDING", (0, 0), (-1, -1), 5),
        ("TOPPADDING", (0, 0), (-1, -1), 3),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f4f6f9")]),
    ]))
    return t


def grafico(dados, titulo, destino, tipo):
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    val = [v for _, v in dados if v > 0]
    plt.figure(figsize=(6.4, 2.2), dpi=150)
    if not val:
        plt.text(0.5, 0.5, "sem achados", ha="center", va="center", fontsize=12, color="#6b7280")
        plt.axis("off")
    elif tipo == "rosca":
        rot = [r for r, v in dados if v > 0]
        plt.pie(val, labels=[f"{r} ({v})" for r, v in zip(rot, val)], colors=[COR[r] for r, v in dados if v > 0], autopct="%1.0f%%", startangle=90, wedgeprops={"width": 0.42}, textprops={"fontsize": 8})
    else:
        plt.bar(["achados"], [0], color="#374151")
        plt.ylim(0, 1)
    plt.title(titulo, fontsize=10)
    plt.tight_layout()
    plt.savefig(destino)
    plt.close()


def conferir_pdf():
    try:
        import pymupdf
    except ImportError:
        return
    texto = "".join(pg.get_text() for pg in pymupdf.open(SAIDA))
    for r in ("`", "<b>", "</b>", "<i>", "</i>", "<code>", "</code>", "@@"):
        assert r not in texto, f"resíduo no PDF: {r!r}"


def build():
    TMP.mkdir(exist_ok=True)
    grafico([(s, 0) for s in COR], "Achados em aberto por severidade", TMP / "rosca.png", "rosca")
    grafico([], "Achados por categoria", TMP / "barras.png", "barras")
    doc = SimpleDocTemplate(str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm, title=f"{TITULO} — {ESCOPO}", author="Kentron Music Hub")

    def rodape_pg(canvas, d):
        canvas.saveState()
        canvas.setFont("Helvetica", 7.5)
        canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO} · {RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    h = [
        Spacer(1, 1.2 * cm),
        Paragraph(TITULO, TITULO_S),
        Paragraph(f"{ESCOPO} · {DATA}", SUB),
        Spacer(1, 6),
        Paragraph("Escopo e nota metodológica", SECAO),
        p("Escopo: a entrega que troca id/hash por título e artista no catálogo do Backup — <code>crates/kentron_ffi/src/backup.rs</code> (catálogo) e <code>backup_page.dart</code> (exibição). As cinco categorias foram mapeadas à stack local-first (sem servidor); pontos verificados no código real, nos testes Rust/Flutter e numa listagem da biblioteca local do Mac."),
        Paragraph("Resumo executivo", SECAO),
        Image(str(TMP / "rosca.png"), width=7.6 * cm, height=2.6 * cm),
        Image(str(TMP / "barras.png"), width=7.6 * cm, height=2.6 * cm),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta entrega")]]
            + [[chip(s), c("0"), c("—")] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> A mudança é de apresentação: lê metadados locais já suportados (ChordPro/meta, ID3v2/MP4 e, para stems antigos, o caminho da análise) e não altera o recorte, os caminhos-chave, a escrita do ZIP nem a restauração."),
        Paragraph("As cinco categorias", SECAO),
        tabela([[cb("categoria"), cb("veredito"), cb("evidência")]] + [[c(a), c(b), c(d)] for a, b, d in CATEGORIAS], [3.6 * cm, 2.6 * cm, 10.8 * cm]),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Achados em aberto", SECAO),
        tabela([[cb("id"), cb("severidade"), cb("arquivo:linha"), cb("descrição")]], [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm]),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela([[cb("prioridade"), cb("achado"), cb("ação")]] + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES], [2.0 * cm, 3.0 * cm, 12.0 * cm]),
        Paragraph("Método e evidência", SECAO),
        p("<b>Validação:</b> <code>cargo test -p kentron_ffi --lib backup</code> 45 verdes; <code>cargo clippy -p kentron_ffi --all-targets -- -D warnings</code>; <code>flutter analyze</code> limpo; <code>flutter test test/backup_page_test.dart</code> 11 verdes; <code>check_arb</code>/<code>verificar_l10n --tudo</code> verdes. <b>Listagem real:</b> no catálogo da biblioteca local do Mac, as 7 obras aparecem com título/artista, o áudio original com a tag do arquivo (ou da obra), e os 10 stems com nome legível — 3 deles órfãos, resolvidos por <code>analises/&lt;hash&gt;.json</code>. <b>Limites:</b> stems realmente sem obra e sem análise continuam com hash; o ID3 é lido do arquivo inteiro (P2)."),
        PageBreak(),
        Paragraph("ISSUES PARA O GITHUB", SECAO),
        Preformatted("Nenhum achado acionável nesta entrega.", ParagraphStyle("issue", parent=estilos["Code"], fontSize=8)),
    ]
    doc.build(h, onFirstPage=rodape_pg, onLaterPages=rodape_pg)
    conferir_pdf()
    print(f"ok: {SAIDA}")


if __name__ == "__main__":
    build()
