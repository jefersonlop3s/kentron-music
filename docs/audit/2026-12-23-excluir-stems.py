#!/usr/bin/env python3
"""Relatório de auditoria da entrega: exclusão de stems guardados (2026-12-23).

Escopo: nova ponte `kentron_ffi::bridge::excluir_stem(base_dir, caminho)` —
apaga um cache `stems/<hash>` pelo caminho relativo do catálogo (limpa também
`mixdown/<hash>` e os `.wav`/`.wav.part` soltos do layout antigo) — e as duas
telas que a usam: `StemsPage` em Ajustes > Acesso rápido e a lixeira por item
na categoria Stems do `BackupPage`.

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
SAIDA = AQUI / "2026-12-23-excluir-stems.pdf"
TMP = AQUI / "_tmp-audit-excluir-stems"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-23"
ESCOPO = "E-005 / ADR-0034: exclusão de stems guardados em Ajustes e no Backup"
RODAPE = "Exclusão de stems guardados (2026-12-23)"
COR = {"crítica": "#B91C1C", "alta": "#EA580C", "média": "#D97706", "baixa": "#2563EB", "informativa": "#6B7280"}

ACHADOS = []
ISSUES = []
FORTES = [
    "<b>Contenção do caminho validada antes de apagar:</b> "
    "<code>excluir_stem</code> (<code>crates/kentron_ffi/src/bridge.rs:3420</code>) "
    "passa o caminho por <code>backup::caminho_seguro</code> "
    "(<code>crates/kentron_ffi/src/backup.rs:706</code>) — recusa caminho "
    "absoluto, <code>..</code> e prefixo — e exige exatamente duas partes "
    "<code>stems/&lt;nome&gt;</code> não vazias depois de normalizar a barra. "
    "Só então monta <code>base.join(\"stems\").join(hash)</code>.",
    "<b>Nenhum caminho arbitrário vem da tela:</b> a UI lista "
    "<code>backupSelecionar</code> e só oferece lixeira para itens com "
    "<code>categoria == 'stem'</code> cujo <code>caminho</code> é o "
    "<code>caminho_relativo</code> do catálogo (<code>stems/&lt;hash&gt;</code>); "
    "a confirmação é por item e o app não aceita texto livre de caminho. A "
    "exclusão é local, sem rede, sem permissão nova e sem segredo.",
    "<b>Escopo da remoção limitado à gravação:</b> "
    "<code>limpar_mixdowns</code> (<code>bridge.rs:3444</code>) só apaga "
    "<code>mixdown/&lt;hash&gt;</code> e os <code>.wav</code>/<code>.wav.part</code> "
    "soltos do layout antigo; <code>remove_dir_all</code> não segue symlink "
    "(remove o link, não o alvo). O teste "
    "<code>excluir_stem_apaga_so_o_hash_indicado_e_limpa_mixdowns</code> prova "
    "que <code>stems/h2</code> e <code>mixdown/h2</code> ficam intactos e que "
    "caminhos <code>../fora</code>, absoluto, subpasta, <code>audio/h1</code> "
    "e <code>stems</code> são recusados sem apagar nada.",
    "<b>Idempotência e erro explícito:</b> excluir um hash já ausente devolve "
    "<code>Ok(false)</code> sem tocar no vizinho; falha de E/S vira "
    "<code>Err</code> com o caminho, propagado ao Flutter como SnackBar de erro "
    "(estado de erro visível, sem apagar da lista local).",
    "<b>Sem nova saída nem segredo:</b> as telas exibem nomes/bytes já "
    "produzidos pelo catálogo em <code>Text</code> simples; não há HTML/XML, "
    "exportação nem dado novo de terceiro. Nenhum token/chave entrou no "
    "código, nos ARBs ou no relatório.",
    "<b>Textos i18n:</b> as chaves <code>stemsGerenciar*</code> novas estão em "
    "<code>app_pt.arb</code>, <code>app_en.arb</code> e <code>app_es.arb</code> "
    "com os placeholders declarados no template (<code>en</code>); "
    "<code>check_arb.py</code> e <code>verificar_l10n.py --tudo</code> verdes.",
    "<b>Provas:</b> <code>cargo test -p kentron_ffi --lib excluir_stem</code> "
    "4 verdes (novo <code>excluir_stem_apaga_so_o_hash_indicado_e_limpa_mixdowns</code>); "
    "<code>cargo test --workspace --lib</code> 762 verdes (3 ignorados); "
    "<code>cargo clippy -p kentron_ffi --all-targets -- -D warnings</code> sem "
    "issues; <code>flutter analyze</code> limpo; <code>flutter test</code> "
    "1279 verdes (7 pulados); <code>stems_page_test.dart</code> 8 verdes e "
    "<code>backup_page_test.dart</code> 15 verdes (lixeira só em stems, "
    "confirmação, sucesso, cancelamento, erro e atualização de lista/total); "
    "bindings FRB 2.13.0 regenerados com <code>cargo fmt</code>.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Não há exportação/projeção de conteúdo de terceiro nesta entrega; a exclusão é local e não publica nada."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor/papéis (N/A). Nenhuma permissão Android/iOS nova; o app só apaga dentro da própria biblioteca."),
    ("3. IDOR / caminho", "<b>OK</b>", "<code>excluir_stem</code> valida com <code>caminho_seguro</code> e exige <code>stems/&lt;hash&gt;</code>; testes negativos cobrem <code>..</code>, absoluto, subpasta e categoria errada; symlink não é seguido (<code>remove_dir_all</code>)."),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo/token adicionado; o PDF e o código não contêm credencial. <code>gitleaks</code> segue no pre-push."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Nomes de stem vêm do catálogo e são exibidos em <code>Text</code>; não há XML/HTML montado. Erro do núcleo aparece em SnackBar e a lista local não é alterada."),
]
RECOMENDACOES = [
    ("P2", "—", "Se o usuário tiver muitos stems, a tela lista via <code>backupSelecionar</code> (que também lê metadados de áudio/obras); medir o tempo de abertura em biblioteca grande e, se pesar, expor uma listagem só de stems."),
    ("P3", "—", "Avaliar no futuro um botão de 'limpar todos os stems' com confirmação somada, mantendo a contenção por hash e a limpeza de mixdowns já provada."),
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
        p("Escopo: a entrega que permite apagar stems guardados — nova ponte <code>kentron_ffi::bridge::excluir_stem</code> em <code>bridge.rs</code>, a tela <code>StemsPage</code> (Ajustes > Acesso rápido), a lixeira por item na categoria Stems do <code>BackupPage</code> e as chaves ARB <code>stemsGerenciar*</code>. As cinco categorias foram mapeadas à stack local-first (sem servidor); os pontos abaixo foram verificados no código real, nos testes Rust/Flutter e no gate <code>tools/auditoria_seguranca.py</code>."),
        Paragraph("Resumo executivo", SECAO),
        Image(str(TMP / "rosca.png"), width=7.6 * cm, height=2.6 * cm),
        Image(str(TMP / "barras.png"), width=7.6 * cm, height=2.6 * cm),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta entrega")]]
            + [[chip(s), c("0"), c("—")] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> A nova função de exclusão é a única superfície de escrita nova e tem contenção por construção/teste (<code>caminho_seguro</code> + formato <code>stems/&lt;hash&gt;</code>); as telas só chamam essa função para itens de categoria stem e confirmam por item."),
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
        p("<b>Validação:</b> <code>cargo test -p kentron_ffi --lib excluir_stem</code> 4 verdes; <code>cargo test --workspace --lib</code> 762 verdes (3 ignorados); <code>cargo fmt --check</code> e <code>cargo clippy -p kentron_ffi --all-targets -- -D warnings</code> sem issues; <code>flutter analyze</code> limpo; <code>flutter test</code> 1279 verdes (7 pulados); <code>tools/auditoria_seguranca.py</code> sem bloqueios decidíveis; <code>check_arb.py</code> e <code>verificar_l10n.py --tudo</code> verdes. <b>Limites:</b> a validação é de núcleo + widget tests; o gesto real no aparelho fica para a prova manual do dono. A listagem usa o catálogo completo do Backup (P2 de desempenho em biblioteca grande)."),
        PageBreak(),
        Paragraph("ISSUES PARA O GITHUB", SECAO),
        Preformatted("Nenhum achado acionável nesta entrega.", ParagraphStyle("issue", parent=estilos["Code"], fontSize=8)),
    ]
    doc.build(h, onFirstPage=rodape_pg, onLaterPages=rodape_pg)
    conferir_pdf()
    print(f"ok: {SAIDA}")


if __name__ == "__main__":
    build()
