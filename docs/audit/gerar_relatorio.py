#!/usr/bin/env python3
"""Gera o relatório de auditoria de segurança em PDF (skill `auditoria-de-seguranca`).

Não instala nada globalmente: rode num venv isolado.

    python3 -m venv /tmp/venv-audit
    /tmp/venv-audit/bin/pip install reportlab matplotlib
    /tmp/venv-audit/bin/python docs/audit/gerar_relatorio.py

Saída: docs/audit/relatorio-auditoria-seguranca.pdf (A4, margens ~2 cm,
cabeçalho/rodapé com nome e número de página). Os achados e os pontos fortes
abaixo são o **registro da auditoria** — edite-os ao refazer a revisão.
"""

from __future__ import annotations

import os
from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (
    HRFlowable,
    Image,
    PageBreak,
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "relatorio-auditoria-seguranca.pdf"

PROJETO = "Kentron Music Hub"
DATA = "2026-12-01"
ESCOPO = "Workspace Rust (crates/), app Flutter (apps/kentron_app), ferramentas Python (tools/, scripts/) da main local."
METODO = (
    "Stack detectada: Rust + Flutter + Python, aplicativo <b>local-first</b> — sem servidor, "
    "sem banco, sem ORM e sem autenticação de servidor. As cinco categorias do roteiro foram "
    "mapeadas assim: <b>(1) isolamento de inquilino/dono</b> → fronteira de publicação "
    "(o portão <font face='Courier'>sheet::pode_publicar</font> e a regra &quot;conteúdo de terceiro "
    "não sai do dispositivo&quot;); <b>(2) permissão no cliente</b> → não se aplica hoje (sem servidor "
    "nem papéis); <b>(3) IDOR</b> → acesso por caminho/id na ponte FFI "
    "(<font face='Courier'>crates/kentron_ffi</font>), a superfície exposta; <b>(4) chaves expostas</b> → "
    "código, bundle, docs e scripts; <b>(5) entrada sem tratamento</b> → injeção na saída "
    "(XML OpenLyrics, ChordPro, base64 de URL)."
)

CORES = {
    "critica": "#B91C1C",
    "alta": "#EA580C",
    "media": "#D97706",
    "baixa": "#2563EB",
    "forte": "#059669",
}

# --- Registro da auditoria ---------------------------------------------------
ACHADOS = [
    {
        "id": 1,
        "severidade": "alta",
        "categoria": "Acesso por ID (IDOR desta stack)",
        "arquivo": "crates/kentron_ffi/src/bridge.rs:372, 417, 476",
        "evidencia": "salvar_na_biblioteca → path.join(&id); carregar_da_biblioteca → path.join(&id); "
        "remover_da_biblioteca → std::fs::remove_dir_all(path.join(&id))",
        "descricao": "As funções de biblioteca da ponte constroem caminho com o `id` recebido SEM o "
        "guard `id_de_arquivo` que as funções de agenda (salvar_evento_agenda, repetir_ultimo_evento) "
        "usam. `SongId::new` só recusa id vazio — não recusa `..`, `/` nem `\\`.",
        "exploravel": "Um bundle importado/restaurado cujo `library.json` declare `id` com `..` faz o "
        "app passar esse id de volta à ponte: `salvar_na_biblioteca` escreve fora do diretório-base e "
        "`remover_da_biblioteca` executa `remove_dir_all` num caminho arbitrário (deleção destrutiva).",
        "condicao": "Requer um `library.json` forjado (bundle compartilhado) ou qualquer chamador que "
        "passe id não sanitizado; a UI atual slugifica o título, mas a ponte é a fronteira e não valida.",
        "correcao": "Extrair a validação de nome de arquivo (o `id_de_arquivo` da agenda) para um "
        "helper único e aplicá-la às três funções de biblioteca; teste de contenção no crate.",
    },
]

PONTOS_FORTES = [
    "As funções de agenda da ponte validam o id contra `..`, `/` e `\\` (`id_de_arquivo`) — o guard existe e é o modelo a estender.",
    "O portão de publicação `sheet::pode_publicar` é chamado antes de gerar o link de projeção (`projection_link.dart`, `song_reader_page.dart`) — obra protegida não circula.",
    "A exportação OpenLyrics escapa o texto do usuário (`notation_bundle/src/openlyrics.rs`).",
    "Nenhum segredo de alto sinal no código, bundle, docs ou scripts (o gate confere; o gitleaks cobre o push).",
    "Sem servidor/banco/ORM: as categorias de RLS e de autorização de servidor não se aplicam — declarado, não forçado.",
]

RECOMENDACOES = [
    ("P1", "Aplicar o guard de contenção (`id_de_arquivo`) às funções de biblioteca da ponte e provar com teste de `..`."),
    ("P2", "Estender o gate `tools/auditoria_seguranca.py` a um teste que exercite `salvar/carregar/remover` com id malicioso (hoje é inventário + radar)."),
    ("P3", "Ao entrar a E-006 (identidade/trust), reavaliar a categoria 2 (permissão no cliente) — hoje N/A."),
]


def _grafico(
    dados: list[tuple[str, int]], titulo: str, tipo: str, destino: Path, cores: list[str] | None = None
) -> None:
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    rotulos = [r for r, _ in dados if _ > 0]
    valores = [v for _, v in dados if v > 0]
    paleta = cores if cores is not None else ["#2563EB"] * len(valores)
    plt.figure(figsize=(7.2, 3.2), dpi=150)
    if not valores:
        plt.text(0.5, 0.5, "sem achados", ha="center", va="center", fontsize=13, color="#6b7280")
        plt.axis("off")
    elif tipo == "rosca":
        plt.pie(
            valores,
            labels=[f"{r} ({v})" for r, v in zip(rotulos, valores)],
            colors=paleta,
            autopct="%1.0f%%",
            startangle=90,
            wedgeprops={"width": 0.42},
            textprops={"fontsize": 9},
        )
    else:
        plt.bar(rotulos, valores, color=paleta)
        plt.xticks(fontsize=9, rotation=15, ha="right")
    plt.title(titulo, fontsize=11)
    plt.tight_layout()
    plt.savefig(destino)
    plt.close()


def _cabecalho_rodape(canvas, doc) -> None:
    canvas.saveState()
    canvas.setFont("Helvetica", 8)
    canvas.setFillColor(colors.HexColor("#6b7280"))
    canvas.drawString(2 * cm, A4[1] - 1.2 * cm, f"Relatório de Auditoria de Segurança — {PROJETO}")
    canvas.drawRightString(A4[0] - 2 * cm, A4[1] - 1.2 * cm, DATA)
    canvas.drawCentredString(A4[0] / 2, 1.1 * cm, f"página {doc.page}")
    canvas.restoreState()


def main() -> int:
    estilos = getSampleStyleSheet()
    h1 = ParagraphStyle("h1", parent=estilos["Title"], fontSize=22, spaceAfter=6)
    h2 = ParagraphStyle("h2", parent=estilos["Heading2"], fontSize=13, spaceBefore=10, spaceAfter=4, textColor=colors.HexColor("#111827"))
    corpo = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
    mono = ParagraphStyle("mono", parent=corpo, fontName="Courier", fontSize=8)

    por_sev = {s: sum(1 for a in ACHADOS if a["severidade"] == s) for s in ("critica", "alta", "media", "baixa")}
    por_cat: dict[str, int] = {}
    for a in ACHADOS:
        por_cat[a["categoria"]] = por_cat.get(a["categoria"], 0) + 1

    tmp = AQUI / "_tmp"
    tmp.mkdir(exist_ok=True)
    (tmp / "rosca.png").unlink(missing_ok=True)
    (tmp / "barras.png").unlink(missing_ok=True)
    _grafico(
        [(s, por_sev[s]) for s in ("critica", "alta", "media", "baixa")],
        "Achados por severidade",
        "rosca",
        tmp / "rosca.png",
        cores=[CORES[s] for s in ("critica", "alta", "media", "baixa") if por_sev[s] > 0],
    )
    _grafico(
        list(por_cat.items()),
        "Achados por categoria",
        "barras",
        tmp / "barras.png",
        cores=["#374151"] * len(por_cat),
    )

    story = []
    # (a) Capa
    story += [
        Spacer(1, 2.5 * cm),
        Paragraph("Relatório de Auditoria de Segurança", h1),
        Paragraph(f"— {PROJETO}", h1),
        Spacer(1, 0.5 * cm),
        Paragraph(f"<b>Data:</b> {DATA}", corpo),
        Paragraph(f"<b>Escopo:</b> {ESCOPO}", corpo),
        Spacer(1, 0.3 * cm),
        Paragraph("<b>Nota metodológica.</b>", h2),
        Paragraph(METODO, corpo),
        PageBreak(),
    ]
    # (b) Resumo executivo
    story += [Paragraph("Resumo executivo", h2)]
    total = len(ACHADOS)
    resumo = [["Severidade", "Qtde"]] + [[s.capitalize(), str(por_sev[s])] for s in ("critica", "alta", "media", "baixa")]
    resumo.append(["Total", str(total)])
    t = Table(resumo, colWidths=[5 * cm, 3 * cm])
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#e5e7eb")),
        ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#d1d5db")),
        ("FONTSIZE", (0, 0), (-1, -1), 9),
        ("BACKGROUND", (0, len(resumo) - 1), (-1, len(resumo) - 1), colors.HexColor("#f3f4f6")),
    ]))
    story += [t, Spacer(1, 0.4 * cm), Image(str(tmp / "rosca.png"), width=16 * cm, height=7 * cm)]
    story += [Image(str(tmp / "barras.png"), width=16 * cm, height=6 * cm), PageBreak()]
    # (c) Pontos fortes e fracos
    story += [Paragraph("Pontos fortes (verificado)", h2)]
    for p in PONTOS_FORTES:
        story.append(Paragraph(f"• {p}", corpo))
    story += [Paragraph("Pontos fracos (risco central)", h2)]
    for a in ACHADOS:
        story.append(Paragraph(f"• {a['categoria']} — {a['descricao']}", corpo))
    story.append(PageBreak())
    # (d) Achados
    story += [Paragraph("Achados detalhados", h2)]
    linhas = [["Severidade", "Arquivo:linha", "Descrição"]]
    for a in ACHADOS:
        linhas.append([a["severidade"].upper(), a["arquivo"], Paragraph(a["descricao"], corpo)])
    t = Table(linhas, colWidths=[2.2 * cm, 5 * cm, 8.6 * cm])
    estilo = [
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#e5e7eb")),
        ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#d1d5db")),
        ("FONTSIZE", (0, 0), (-1, -1), 8),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
    ]
    for i, a in enumerate(ACHADOS, 1):
        estilo.append(("TEXTCOLOR", (0, i), (0, i), colors.HexColor(CORES[a["severidade"]])))
        estilo.append(("FONTNAME", (0, i), (0, i), "Helvetica-Bold"))
    t.setStyle(TableStyle(estilo))
    story += [t, Spacer(1, 0.3 * cm)]
    # (e) Recomendações
    story += [Paragraph("Recomendações priorizadas", h2)]
    for pri, txt in RECOMENDACOES:
        story.append(Paragraph(f"<b>{pri}</b> — {txt}", corpo))
    story.append(PageBreak())
    # (f) Issues
    story += [Paragraph("ISSUES PARA O GITHUB", h2)]
    for a in ACHADOS:
        story.append(Paragraph(f"--- ISSUE {a['id']} ---", mono))
        bloco = f"""Título: [Segurança] Ponte não valida o id na construção de caminho (path traversal)
Labels: security, alta

Problema: {a['descricao']}
Por que é explorável: {a['exploravel']}
Condição de explorabilidade: {a['condicao']}
Evidência: {a['arquivo']} — {a['evidencia']}
Impacto: escrita e deleção de arquivos/diretórios fora do diretório-base da biblioteca.
Sugestão de correção: {a['correcao']}
Critérios de aceite:
  [ ] `salvar_na_biblioteca`, `carregar_da_biblioteca` e `remover_da_biblioteca` rejeitam id com `..`, `/` ou `\\`.
  [ ] Teste no crate prova a recusa e prova que um id legítimo continua passando.
  [ ] O guard é compartilhado com as funções de agenda (um só helper)."""
        story.append(Paragraph(bloco.replace("\n", "<br/>"), mono))
        story.append(Paragraph("--- FIM ISSUE " + str(a["id"]) + " ---", mono))
        story.append(Spacer(1, 0.3 * cm))

    doc = SimpleDocTemplate(
        str(SAIDA),
        pagesize=A4,
        leftMargin=2 * cm,
        rightMargin=2 * cm,
        topMargin=2 * cm,
        bottomMargin=2 * cm,
        title=f"Relatório de Auditoria de Segurança — {PROJETO}",
    )
    doc.build(story, onFirstPage=_cabecalho_rodape, onLaterPages=_cabecalho_rodape)
    for nome in ("rosca.png", "barras.png"):
        (tmp / nome).unlink(missing_ok=True)
    tmp.rmdir()
    print(f"✅ relatório gerado: {SAIDA}")
    return 0


if __name__ == "__main__":
    os.environ.setdefault("MPLCONFIGDIR", "/tmp/mplconfig")
    raise SystemExit(main())
