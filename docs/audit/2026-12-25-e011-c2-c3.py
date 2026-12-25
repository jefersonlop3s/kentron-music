#!/usr/bin/env python3
"""Auditoria da entrega E-011 C2/C3: revisão assistida de l10n e termo de uso v1.0."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-25-e011-c2-c3.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-011 C2/C3 — revisão assistida de l10n (pt-BR/en-US/es-419) e Termo de uso v1.0 sem revisão jurídica"
DATA = "2026-12-25"
RODAPE = "E-011 C2/C3 (2026-12-25)"
FORTES = [
    "<b>Sem superfície nova de código:</b> a entrega altera apenas 3 arquivos ARB (45 valores existentes), documentos legais, runbook e o próprio épico. Nenhuma linha de FFI, Rust, pipeline de exportação/projeção, tela, binding ou segredo foi tocada.",
    "<b>E-011 C2 registrado como aceite assistido, sem fraude de rótulo:</b> o runbook `2026-12-25-revisao-assistida-l10n.md` declara 610 chaves revisadas, 45 correções (43 em es, 2 em pt, 0 em en) e que não houve falante nativo em en-US/es-419; o aceite é a decisão registrada do responsável.",
    "<b>Paridade e placeholders provados sem tela nova:</b> `tools/check_arb.py` → `ok: 5 arquivos ARB consistentes`; `tools/verificar_l10n.py --tudo` → nenhuma string de interface fora do ARB; nenhuma chave criada/removida; os 121 `@descrição` de en ficaram intactos; as variantes pt_PT/es_ES não foram tocadas (18 avisos de radar, como antes).",
    "<b>Sem segredo novo:</b> o único contato no termo é `kentronapp@proton.me`, já público na Política de Privacidade; não há chave, token, senha ou dado de conta; `tools/auditoria_seguranca.py` não acusa segredo de alto sinal.",
    "<b>Termo alinhado ao produto real:</b> `docs/legal/termo-de-uso.md` v1.0 afirma pessoa física (Jeferson Lopes) e ausência de advogado; corrigiu as menções a conta/credenciais e servidor (§3.3, §11.2, §12.2) para o produto local-first observado na Política de Privacidade v1.1; preencheu retenção local, canal de titular e foro; manteve o escopo privado (§6), a não licença de obra de terceiro (§14) e a transcrição experimental (§7.6).",
    "<b>Validação local verde:</b> `flutter gen-l10n` (rc 0) em `packages/core_l10n`; `flutter analyze` no app → `No issues found!`; `flutter test` no app → 1328 passam, 7 pulados, 0 falham; `.harness/documentation.py check` → sem links quebrados; `.harness/verificar_refs.py` e `.harness/verificar_adr.py` → em dia.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Nenhuma via de publicação/exportação foi alterada; o termo §6 e §14 reforça que a licença não é concedida pelo app."),
    ("2. Permissão no cliente", "<b>N/A</b>", "O app não tem servidor nem conta; o termo v1.0 passou a dizer isso (§3.3) e removeu a menção obsoleta a credenciais de conta."),
    ("3. IDOR / acesso por caminho", "<b>N/A</b>", "Nenhum arquivo Rust/FFI foi alterado nesta entrega; a fronteira de caminho continua a auditada nas entregas anteriores."),
    ("4. Chaves expostas", "<b>OK</b>", "Nenhum segredo em ARB, runbook ou documentos legais; o e-mail de contato é público por desenho e já está na Política de Privacidade; varredura do gate sem achado de alto sinal."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Os valores alterados são strings estáticas de UI; placeholders e ICU preservados por `check_arb`; nenhuma tela, renderer ou interpolação nova nesta entrega."),
]
RECOMENDACOES = [
    ("P3", "revisão assistida ≠ falante nativo", "Antes de uso público, um falante nativo de en-US e de es-419 pode reabrir as 610 chaves no runbook e corrigir; o aceite assistido do responsável já está registrado e não deve ser apresentado como revisão nativa."),
    ("P3", "registro do aceite no app ainda não existe", "O §10.1 do termo promete registro local do aceite e da operação (data, modelo, escopo). Implementar E-008 F3 e o aceite explícito do termo antes de publicar o termo ou de declará-lo aceito no app; a promessa não pode anteceder o mecanismo."),
    ("P3", "termo sem revisão jurídica", "O Termo v1.0 registra que o responsável é pessoa física e não contratou advogado. A ausência de parecer é decisão informada; qualquer mudança material antes de publicar deve ser revista pelo responsável (ou por profissional habilitado, se contratado)."),
    ("P3", "aceite formal do texto e foro", "O texto v1.0 está redigido e com lacunas preenchidas; falta o aceite formal do responsável sobre a versão 1.0. A comarca foi escolhida como domicílio do responsável (genérica); se houver endereço/comarca específica, atualizar com data e registrar."),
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
        Paragraph("Escopo: revisão assistida das 610 chaves ARB novas desde `3249ec4` (pt-BR, en-US, es-419) e redação do Termo de uso v1.0 (pessoa física, sem advogado), com registros em `docs/epics/E-011-*`, `docs/legal/*` e `docs/runbooks/2026-12-25-revisao-assistida-l10n.md`. Categorias mapeadas à stack local-first, sem servidor, banco, ORM ou autenticação de servidor; não houve mudança de código executável, portanto as categorias de fronteira de publicação, IDOR e entrada em runtime são declaradas N/A, e a de chaves cobre docs/ARB/scripts.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são limites declarados (revisão assistida não é nativa; registro do aceite no app ainda pendente; termo sem revisão jurídica; confirmação do texto e da comarca), não vulnerabilidades exploradas.", body),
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
        Paragraph("Executado: `flutter gen-l10n` em `packages/core_l10n`; `python3 tools/check_arb.py` (5 ARB consistentes; 18 avisos de variante não bloqueantes); `python3 tools/verificar_l10n.py --tudo` (nenhuma string fora do ARB); `flutter analyze` (sem problemas); `flutter test` em `apps/kentron_app` (1328 passam, 7 pulados, 0 falham); `python3 .harness/documentation.py check`; `python3 .harness/verificar_refs.py`; `python3 .harness/verificar_adr.py`; conferência por script de 0 `cifra`/`cifras` isoladas nas 610 chaves novas de es, 0 `el/El app`, 0 imperativos formais listados. **Limites:** a revisão linguística é leitura assistida, não prova de naturalidade; não há falante nativo de en-US/es-419; o Termo v1.0 não foi revisado por advogado (decisão do responsável) nem aprovado formalmente nesta rodada; o registro do aceite no app (E-008 F3) está pendente e os docs centrais PENDING/CONCLUSION/CHANGELOG ficam para depois da sessão de E-016 que os edita.", body),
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
