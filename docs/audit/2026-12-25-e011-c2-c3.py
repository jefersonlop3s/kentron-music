#!/usr/bin/env python3
"""Auditoria da entrega E-011 C2/C3: revisão assistida de l10n e C3 dispensado (só contato)."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-25-e011-c2-c3.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-011 C2/C3 — revisão assistida de l10n (pt-BR/en-US/es-419) e C3 dispensado: contato mínimo (só e-mail), sem termo de uso"
DATA = "2026-12-25"
RODAPE = "E-011 C2/C3 (2026-12-25)"
FORTES = [
    "<b>Sem superfície nova de código:</b> a entrega altera apenas 3 arquivos ARB (45 valores existentes) e documentos. Nenhuma linha de FFI, Rust, pipeline de exportação/projeção, tela, binding ou segredo foi tocada.",
    "<b>E-011 C2 registrado como aceite assistido, sem fraude de rótulo:</b> o runbook `2026-12-25-revisao-assistida-l10n.md` declara 610 chaves revisadas, 45 correções (43 em es, 2 em pt, 0 em en) e que não houve falante nativo em en-US/es-419; o aceite é a decisão registrada do responsável.",
    "<b>E-011 C3 dispensado por decisão do responsável:</b> `docs/legal/termo-de-uso.md` virou uma página mínima de contato (somente `kentronapp@proton.me`; o caminho é mantido por compatibilidade histórica). Não há cláusulas contratuais, declarações de usuário, aceite de termo ou promessa de registro legal a implementar; a responsabilidade é a do dono do repositório e da publicação na loja, conforme registrado em `docs/legal/README.md`.",
    "<b>Sem segredo novo:</b> o único dado de contato é `kentronapp@proton.me`, já público na Política de Privacidade v1.1; não há chave, token, senha ou dado de conta; `tools/auditoria_seguranca.py` não acusa segredo de alto sinal.",
    "<b>Paridade e placeholders preservados:</b> `tools/check_arb.py` → `ok: 5 arquivos ARB consistentes`; `tools/verificar_l10n.py --tudo` → nenhuma string de interface fora do ARB; nenhuma chave criada/removida; as variantes pt_PT/es_ES não foram tocadas (18 avisos de radar, como antes).",
    "<b>Validação local verde:</b> `flutter gen-l10n` (rc 0) em `packages/core_l10n`; `flutter analyze` no app → `No issues found!`; `flutter test` no app → 1328 passam, 7 pulados, 0 falham; `.harness/documentation.py check` → sem links quebrados; `.harness/verificar_refs.py` e `.harness/verificar_adr.py` → em dia.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Nenhuma via de publicação/exportação foi alterada; a Política de Privacidade permanece como única peça legal mantida."),
    ("2. Permissão no cliente", "<b>N/A</b>", "O app não tem servidor nem conta; o termo de uso foi removido (C3 dispensado), restando só o contato em `docs/legal/`."),
    ("3. IDOR / acesso por caminho", "<b>N/A</b>", "Nenhum arquivo Rust/FFI foi alterado nesta entrega; a fronteira de caminho continua a auditada nas entregas anteriores."),
    ("4. Chaves expostas", "<b>OK</b>", "Nenhum segredo em ARB, runbook ou documentos legais; o e-mail de contato é público por desenho e já está na Política de Privacidade; varredura do gate sem achado de alto sinal."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Os valores alterados são strings estáticas de UI; placeholders e ICU preservados por `check_arb`; nenhuma tela, renderer ou interpolação nova nesta entrega."),
]
RECOMENDACOES = [
    ("P3", "revisão assistida ≠ falante nativo", "Antes de uso público, um falante nativo de en-US e de es-419 pode reabrir as 610 chaves no runbook e corrigir; o aceite assistido do responsável já está registrado e não deve ser apresentado como revisão nativa."),
    ("P3", "sem termo de uso", "A ausência de termo de uso foi decidida pelo responsável em 2026-12-25; não reintroduzir cláusulas ou página de aceite sem nova decisão. A Política de Privacidade (LGPD/loja) continua sendo o documento legal mantido."),
    ("P3", "E-008 F3 sem aceite de termo", "O registro do aceite do termo deixou de existir com a dispensa do C3; E-008 F3 mantém apenas o aviso experimental, o tempo declarado e a conferência humana."),
    ("P3", "registros centrais retidos", "`docs/PENDING.md`, `docs/CONCLUSION.md` e `CHANGELOG.md` não foram atualizados porque a sessão de E-016 está editando esses três arquivos; ao liberar, registrar a dispensa do termo e o aceite assistido do C2 (o quadro tem a nota)."),
]


def build():
    es = getSampleStyleSheet()
    ts = ParagraphStyle("t", parent=es["Title"], fontSize=17, leading=21)
    ss = ParagraphStyle("s", parent=es["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
    sec = ParagraphStyle("sec", parent=es["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
    body = ParagraphStyle("b", parent=es["BodyText"], fontSize=9.5, leading=13)
    cell = ParagraphStyle("c", parent=es["BodyText"], fontSize=8.5, leading=11)
    cellb = ParagraphStyle("cb", parent=cell, fontName="Helvetica-Bold", textColor=colors.white)

    def tab(rows, widths):
        t = Table(rows, colWidths=widths, repeatRows=1)
        t.setStyle(TableStyle([
            ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#1f3a5f")),
            ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
            ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#b0b0b0")),
            ("VALIGN", (0, 0), (-1, -1), "TOP"),
            ("LEFTPADDING", (0, 0), (-1, -1), 5), ("RIGHTPADDING", (0, 0), (-1, -1), 5),
            ("TOPPADDING", (0, 0), (-1, -1), 3), ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
            ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f4f6f9")]),
        ]))
        return t

    h = [
        Spacer(1, 1.2 * cm), Paragraph(TITULO, ts), Paragraph(f"{ESCOPO} · {DATA}", ss), Spacer(1, 6),
        Paragraph("Escopo e nota metodológica", sec),
        Paragraph("Escopo: revisão assistida das 610 chaves ARB novas desde `3249ec4` (pt-BR, en-US, es-419) e a decisão do responsável de dispensar o C3 (sem termo de uso; `docs/legal/termo-de-uso.md` reduzido a contato e registros em `docs/epics/E-011-*`, `docs/epics/E-008-*`, `docs/legal/README.md`, `docs/README.md` e no runbook `2026-12-25-revisao-assistida-l10n.md`). Categorias mapeadas à stack local-first, sem servidor, banco, ORM ou autenticação de servidor; não houve mudança de código executável, portanto as categorias de fronteira de publicação, IDOR e entrada em runtime são declaradas N/A, e a de chaves cobre docs/ARB/scripts.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são limites declarados (revisão assistida não é nativa; ausência de termo é decisão do responsável; E-008 F3 perdeu a dependência de aceite; registros centrais retidos por edição concorrente), não vulnerabilidades exploradas.", body),
        Paragraph("As cinco categorias", sec),
        tab([[Paragraph("categoria", cellb), Paragraph("veredito", cellb), Paragraph("evidência", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in CATEGORIAS], [3.4 * cm, 2.2 * cm, 11.4 * cm]),
        Paragraph("Pontos fortes", sec),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, body))
    h += [
        Paragraph("Achados em aberto", sec),
        tab([[Paragraph("id", cellb), Paragraph("severidade", cellb), Paragraph("arquivo:linha", cellb), Paragraph("descrição", cellb)]],
            [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm]),
        Paragraph("Recomendações priorizadas", sec),
        tab([[Paragraph("prioridade", cellb), Paragraph("achado", cellb), Paragraph("ação", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in RECOMENDACOES], [2.0 * cm, 2.6 * cm, 12.4 * cm]),
        Paragraph("Método e evidência", sec),
        Paragraph("Executado: `flutter gen-l10n` em `packages/core_l10n`; `python3 tools/check_arb.py` (5 ARB consistentes; 18 avisos de variante não bloqueantes); `python3 tools/verificar_l10n.py --tudo` (nenhuma string fora do ARB); `flutter analyze` (sem problemas); `flutter test` em `apps/kentron_app` (1328 passam, 7 pulados, 0 falham); `python3 .harness/documentation.py check`; `python3 .harness/verificar_refs.py`; `python3 .harness/verificar_adr.py`; `python3 tools/auditoria_seguranca.py --entrega`; conferência por script de 0 `cifra`/`cifras` isoladas nas 610 chaves novas de es, 0 `el/El app`, 0 imperativos formais listados. **Limites:** a revisão linguística é leitura assistida, não prova de naturalidade; não há falante nativo de en-US/es-419; o Termo de uso foi dispensado pelo responsável (sem cláusulas, sem parecer jurídico); o registro do aceite do termo não existe mais (E-008 F3 perdeu essa dependência); `docs/PENDING.md`, `docs/CONCLUSION.md` e `CHANGELOG.md` ficam para depois da sessão de E-016 que os edita.", body),
    ]

    doc = SimpleDocTemplate(str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm,
                            title=f"{TITULO} — {ESCOPO}", author="Kentron Music Hub")

    def rodape(canvas, d):
        canvas.saveState(); canvas.setFont("Helvetica", 7.5); canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO} · {RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    print("ok:", SAIDA)


if __name__ == "__main__":
    build()
