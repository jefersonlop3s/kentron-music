#!/usr/bin/env python3
"""Auditoria da entrega: handler Android de .ics, canal nativo iOS e ADR-0069 (votação)."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-23-ics-handler-ios-e-votacao.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-006/E-012: Android .ics (ACTION_VIEW/SEND), iOS contatos/calendário e votação do âncora (ADR-0069)"
DATA = "2026-12-23"
RODAPE = "Handler .ics Android, iOS nativo e ADR-0069 (2026-12-23)"
FORTES = [
    "<b>Android .ics:</b> MainActivity só lê conteúdo em VIEW/SEND, com limite de 8 MiB e codificação UTF-8; o conteúdo ainda passa pelo marcador e pelas validações de limite/UTF-8/JSON/hash do núcleo (agenda_ics_importar), que recusa conflito ou hash divergente sem sobrescrever. Sem permissão nova e sem caminho arbitrário gravado.",
    "<b>iOS nativo:</b> CNContactPickerViewController devolve só o contato escolhido (sem varrer a agenda); EventKit usa requestFullAccessToEvents/requestAccess e salva localmente, sem OAuth/rede. Textos de uso de contatos/calendário no Info.plist; erro/recusa propaga ao Dart.",
    "<b>Votação (ADR-0069):</b> motor puro em band_link::votacao recusa voto malformado (tamanho/magia estritos), eleitor fora dos presentes, candidato sem cópia/fora dos presentes, eleição diferente e voto repetido; quórum = maioria estrita dos presentes; empate só com líder presente registrado; sem líder/quórum não há troca. Nenhum voto em claro no modelo; transporte será Noise XX autenticado pela chave X25519 da credencial (fatia E-006).",
    "<b>Sem segredo/rede:</b> nenhum token/credencial novo; canais nativos não abrem sockets; a votação não adiciona rede ao núcleo puro.",
    "<b>Provas:</b> cargo test --workspace --lib 789 verdes (3 ignorados; band_link 81 com 5 de votacao); clippy band_link+kentron_ffi -D warnings e fmt verdes; flutter analyze limpo; flutter test 1291 verdes (7 pulados); APK debug arm64 com o Kotlin novo compilado; check_arb/verificar_l10n/verificar_adr/verificar_refs e auditoria_seguranca --entrega verdes.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Sem publicação/projeção; `.ics` continua local e por ação do usuário."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor/papéis (N/A). Android sem permissão nova (intents); iOS declara contatos/calendário no Info.plist e pede acesso no momento do uso."),
    ("3. IDOR / caminho", "<b>OK</b>", "Android lê o URI concedido pelo sistema com limite de 8 MiB; o id do evento é validado por id_de_arquivo no núcleo antes de gravar; nada novo recebe caminho do usuário."),
    ("4. Segredos", "<b>OK</b>", "Sem token/credencial novo; votos ainda não trafegam em claro; teste/PDF sem segredo."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "`.ics` não confiável passa pelo parser limitado e ASCII-safe; conteúdo iOS/Android é dado local; sem HTML/XML montado."),
]
RECOMENDACOES = [
    ("P2", "—", "Provar o handler Android com `adb shell am start -a android.intent.action.VIEW ...` e um `.ics` real compartilhado no aparelho físico; provar iOS no simulador/físico (fora por decisão anterior)."),
    ("P2", "—", "Implementar a fatia E-006 do transporte Noise XX entre membros, prazo/quórum em rede, cópia do estado aos 2 substitutos e tela/FFI da votação, com testes negativos de replay/forjado/cópia velha e auditoria própria antes de produção."),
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
        Paragraph("Escopo: conclusão dos residuais das ADRs 0067/0068 — handler Android de `.ics` compartilhado (ACTION_VIEW/SEND) e consumo na Agenda, canal nativo iOS (contatos e calendário) e ADR-0069/motor puro da votação de emergência do âncora. Categorias mapeadas à stack local-first; verificação no código real, testes e build Android.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")], [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são de prova física/continuação da fatia E-006 (transporte/cópia/tela da votação) e não vulnerabilidades verificadas.", body),
        Paragraph("As cinco categorias", sec),
        tab([[Paragraph("categoria", cellb), Paragraph("veredito", cellb), Paragraph("evidência", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in CATEGORIAS], [3.4 * cm, 2.4 * cm, 11.2 * cm]),
        Paragraph("Pontos fortes", sec),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, body))
    h += [
        Paragraph("Achados em aberto", sec),
        tab([[Paragraph("id", cellb), Paragraph("severidade", cellb), Paragraph("arquivo:linha", cellb), Paragraph("descrição", cellb)]], [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm]),
        Paragraph("Recomendações priorizadas", sec),
        tab([[Paragraph("prioridade", cellb), Paragraph("achado", cellb), Paragraph("ação", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in RECOMENDACOES], [2.0 * cm, 3.0 * cm, 12.0 * cm]),
        Paragraph("Método e evidência", sec),
        Paragraph("Executado: cargo test --workspace --lib (band_link 81, kentron_ffi 299/1 ignorado, mir_engine 291/2 ignorados, notation_bundle 99, stage_clock 19 = 789 verdes), clippy/fmt, flutter analyze, flutter test 1291 verdes (7 pulados), check_arb/verificar_l10n --tudo, verificar_adr/verificar_refs, gate-apk-debug.sh (Kotlin novo compilado) e auditoria_seguranca --entrega. Limites: iOS verificado só por swiftc -parse (sem build/prova); Android e votação sem prova física/rede; adb vazio.", body),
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
