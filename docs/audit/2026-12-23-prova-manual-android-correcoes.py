#!/usr/bin/env python3
"""Auditoria da prova manual Android: picker de contato e abertura externa de .ics (correções)."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-23-prova-manual-android-correcoes.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "Prova manual no Motorola edge 50 neo: picker de contato sem READ_CONTACTS e abertura externa de .ics"
DATA = "2026-12-23"
RODAPE = "Prova manual Android e correções do picker/.ics (2026-12-23)"
FORTES = [
    "<b>Picker de contato:</b> corrigido para consultar somente o URI devolvido pelo picker (permissão temporária dele). O app continua sem READ_CONTACTS e não varre a agenda; nome + telefone escolhido entram no diálogo, e-mails/outros telefones ficam para edição manual. Provado no aparelho com contato real (Elisete da Silva / +5511997599011) após a correção.",
    "<b>Abertura externa de .ics:</b> MainActivity lê o URI em VIEW/SEND com limite de 8 MiB e UTF-8; o texto passa pelo marcador e pelas validações do núcleo (agenda_ics_importar) antes de gravar. Cold start abre direto a Agenda com o resultado; onNewIntent avisa o Dart pelo canal kentron/nativo e a Agenda nova consome/importa. Sem permissão nova, sem OAuth, sem rede.",
    "<b>Recusa de terceiro:</b> .ics do Google Calendar sem X-KENTRON-AGENDA:1/X-KENTRON-SCHEMA:1 foi recusado com a mensagem do núcleo, sem gravar evento nem contato.",
    "<b>Opt-in de contatos:</b> exportar .ics sem a opção gera metadados com contatos:[]; com a opção inclui os contatos escolhidos; o aviso de visibilidade aparece no diálogo. Nenhum segredo/credencial viaja no arquivo.",
    "<b>Calendário Android:</b> ACTION_INSERT abriu o calendário com título/data/horário/descrição (link + Kentron Music Hub) e o evento de teste foi descartado sem salvar; sem permissão nova no app.",
    "<b>Provas:</b> flutter analyze limpo; flutter test 1292 verdes (7 pulados, +1 teste icsInicial); gate-apk-debug.sh verde com o Kotlin corrigido; Rust inalterado (789 verdes/3 ignorados); APK reinstalado com adb install -r preservando firstInstallTime e screen_off_timeout=1800000 ms; dados de teste removidos do aparelho.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Sem publicação/projeção; `.ics` continua local e por ação do usuário."),
    ("2. Permissão no cliente", "<b>OK</b>", "Android não declara READ_CONTACTS nem permissão de calendário no app; picker devolve só o URI escolhido; ACTION_INSERT é executado pelo app de calendário. iOS declara usos no Info.plist e pede acesso no momento do uso."),
    ("3. IDOR / caminho", "<b>OK</b>", "Android lê o URI concedido com limite de 8 MiB; id do evento validado por id_de_arquivo antes de gravar; nada recebe caminho arbitrário do usuário. O arquivo do teste de cold/warm start ficou no diretório privado do app."),
    ("4. Segredos", "<b>OK</b>", "Sem token/credencial novo; votos ainda não trafegam em claro; log/PDF/teste sem segredo; dados de teste removidos."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "`.ics` não confiável passa pelo parser limitado do núcleo; conteúdo Android é dado local; sem HTML/XML montado; falhas aparecem na tela."),
]
CORRIGIDOS = [
    ("A-1", "Médio (corrigido)", "MainActivity.kt (onActivityResult)", "Primeira versão consultava Phone.CONTENT_URI/Email.CONTENT_URI depois do picker e recebia SecurityException (requires READ_CONTACTS). Corrigido para consultar só o URI concedido pelo picker; prova no aparelho após reinstalação."),
    ("A-2", "Baixo (corrigido)", "main.dart / agenda_page.dart / MainActivity.kt", "Abrir .ics externamente (ACTION_VIEW/SEND) não importava nem avisava com o app aberto: só a AgendaPage consumia. Corrigido com consumo no cold start (AgendaPage icsInicial) e aviso icsRecebido no onNewIntent; cold e warm start provados no aparelho."),
]
RECOMENDACOES = [
    ("P2", "—", "Provar build iOS/simulador e (quando o dono quiser) iPhone físico; iOS físico segue fora por decisão anterior."),
    ("P2", "—", "Implementar a fatia E-006 do transporte Noise XX entre membros, prazo/quórum em rede, cópia do estado aos 2 substitutos e tela/FFI da votação (ADR-0069), com auditoria própria antes de produção."),
    ("P3", "A-limite", "Picker Android sem READ_CONTACTS traz só nome + telefone escolhido (e-mails/outros telefones são digitados manualmente). Mantido por privacidade; se o dono quiser os demais campos, decidir em ADR (permissão ampla × edição manual)."),
]


def build():
    est = getSampleStyleSheet()
    ts = ParagraphStyle("t", parent=est["Title"], fontSize=17, leading=21)
    ss = ParagraphStyle("s", parent=est["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
    sec = ParagraphStyle("sec", parent=est["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
    body = ParagraphStyle("b", parent=est["BodyText"], fontSize=9.5, leading=13)
    cell = ParagraphStyle("c", parent=est["BodyText"], fontSize=8.5, leading=11)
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
        Paragraph("Escopo: prova manual no Motorola edge 50 neo (Android 16) da entrega ADR-0067/0068/0069 e auditoria das duas correções feitas a partir dos defeitos encontrados (picker de contato e abertura externa de `.ics`). Categorias mapeadas à stack local-first; verificação no código real, testes, build Android e uso no aparelho.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph({"média": "1", "baixa": "1"}.get(s, "—"), cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")], [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado em aberto.</b> Os dois achados encontrados na primeira passada no aparelho foram corrigidos e provados; a recomendação P3 registra o limite de privacidade do picker (nome + telefone escolhido).", body),
        Paragraph("As cinco categorias", sec),
        tab([[Paragraph("categoria", cellb), Paragraph("veredito", cellb), Paragraph("evidência", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in CATEGORIAS], [3.4 * cm, 2.4 * cm, 11.2 * cm]),
        Paragraph("Pontos fortes", sec),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, body))
    h += [
        Paragraph("Achados corrigidos nesta rodada", sec),
        tab([[Paragraph("id", cellb), Paragraph("severidade", cellb), Paragraph("arquivo", cellb), Paragraph("descrição", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell), Paragraph(d, cell)] for a, b, c, d in CORRIGIDOS], [1.2 * cm, 2.8 * cm, 3.6 * cm, 9.4 * cm]),
        Paragraph("Achados em aberto", sec),
        tab([[Paragraph("id", cellb), Paragraph("severidade", cellb), Paragraph("arquivo:linha", cellb), Paragraph("descrição", cellb)]], [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm]),
        Paragraph("Recomendações priorizadas", sec),
        tab([[Paragraph("prioridade", cellb), Paragraph("achado", cellb), Paragraph("ação", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in RECOMENDACOES], [2.0 * cm, 2.2 * cm, 12.8 * cm]),
        Paragraph("Método e evidência", sec),
        Paragraph("Executado no Motorola edge 50 neo (serial 0088871620, Android 16): adb install -r do APK debug arm64 (firstInstallTime preservado, lastUpdateTime atualizado, screen_off_timeout=1800000 ms inalterado, biblioteca preservada); roteiro manual de comunidade/formação/vínculo, agenda com hora/links/âncora/substituto, exportar `.ics` sem/com contatos, importar `.ics` marcado, recusar `.ics` de terceiro, adicionar ao calendário (descartado) e abrir `.ics` direto em cold e warm start; dados de teste removidos. Automatizado: flutter analyze, flutter test 1292 verdes (7 pulados), gate-apk-debug.sh, check_arb/verificar_l10n/verificar_adr/verificar_refs, auditoria_seguranca --entrega. Limites: iOS sem build/prova (fora por decisão anterior); votação de emergência sem transporte/UI (fatia E-006).", body),
    ]
    doc = SimpleDocTemplate(str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm, title=f"{TITULO} — {ESCOPO}", author="Kentron Music Hub")

    def rodape(canvas, d):
        canvas.saveState(); canvas.setFont("Helvetica", 7.5); canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO} · {RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    print("ok:", SAIDA)


if __name__ == "__main__":
    build()
