#!/usr/bin/env python3
"""Auditoria da entrega: comunidade local, formações e .ics Kentron (ADR-0067/0068)."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Image, PageBreak, Paragraph, Preformatted, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-23-comunidade-ics-calendario.pdf"
TMP = AQUI / "_tmp-audit-comunidade"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-23"
ESCOPO = "E-012 / ADR-0067 e ADR-0068: comunidade local, formações, .ics Kentron e calendário"
RODAPE = "Comunidade, .ics e calendário (2026-12-23)"
COR = {"crítica": "#B91C1C", "alta": "#EA580C", "média": "#D97706", "baixa": "#2563EB", "informativa": "#6B7280"}
FORTES = [
    "<b>Fronteira de dados:</b> a comunidade vive em <code>&lt;base_dir&gt;/comunidade.json</code> (arquivo fixo; escrita atômica com temporário na mesma pasta). Não há caminho de arquivo vindo do usuário na nova FFI; nomes/contatos são validados e aparados, aparelho exige 64 hex e pertence a uma única pessoa, a última administradora não pode sair/ficar sem permissão.",
    "<b>Sem segredos ou rede:</b> contatos são copiados do picker e guardados só no aparelho; o <code>.ics</code> inclui contatos apenas com opt-in explícito e nunca inclui chaves de aparelho, credenciais ou tokens. Nenhum acesso de rede foi adicionado.",
    "<b>Importação de <code>.ics</code> não confiável:</b> exige <code>X-KENTRON-AGENDA:1</code>/<code>X-KENTRON-SCHEMA:1</code>; limite de 8 MiB; parsing ASCII-safe de data/hora (sem pânico em UTF-8 malicioso); metadados JSON validados/delimitados; conflito de evento/obra ou hash de cifra divergente recusa sem sobrescrever; <code>id_de_arquivo</code> valida o id antes de gravar.",
    "<b>Metadados e marca:</b> <code>DESCRIPTION</code> recebe o bloco versionado só com <code>song_id</code>/título/sha256 de cifra e áudio/tom e contatos escolhidos; o SQL/HTML/XML não existe nesta saída e o texto continua escapado pelo RFC 5545. O marcador é identificação de formato, não autenticação — o parser valida limites e conflitos.",
    "<b>Dispositivo/âncora e administração:</b> vínculo local <code>aparelho → pessoa</code> (N:1, sem compartilhar aparelho entre pessoas) e administrador nunca zero são aplicados no núcleo com testes negativos. O âncora/substitutos do evento são designações locais; a votação de emergência fica declarada dependente da autoridade/sessão da E-006 (não implementada nesta fatia).",
    "<b>Android nativo:</b> picker de contato usa <code>ACTION_PICK</code> e consulta só o contato escolhido; calendário usa <code>ACTION_INSERT</code> (o usuário confirma no app de calendário), sem OAuth e sem nova permissão de contatos/calendário. Erros são propagados ao Dart (sem fallback silencioso).",
    "<b>Textos via ARB:</b> novas chaves pt/en/es com placeholders no template <code>en</code>; <code>check_arb.py</code>/<code>verificar_l10n.py --tudo</code> verdes.",
    "<b>Provas:</b> <code>cargo test --workspace --lib</code> 784 verdes (3 ignorados); <code>kentron_ffi</code> 299 verdes (1 ignorado) com 6 testes da comunidade, 15 de <code>agenda_ics</code> (marcador, marca, metadados, links, recusa sem marcador/corrompido) e Ponte; <code>cargo clippy -p kentron_ffi --all-targets -- -D warnings</code> e <code>cargo fmt --check</code> verdes; <code>flutter analyze</code> limpo; <code>flutter test</code> 1291 verdes (7 pulados) incluindo o teste real da ponte (comunidade, formações, vínculo, <code>.ics</code> com contatos e importação em biblioteca nova).",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Não há publicação/projeção de terceiros; exportar <code>.ics</code> é local e por ação do usuário."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor/papéis (N/A). Nenhuma permissão Android/iOS nova foi declarada; calendário usa ACTION_INSERT e contato usa picker do sistema."),
    ("3. IDOR / caminho", "<b>OK</b>", "Novo arquivo é nome fixo <code>comunidade.json</code>; importação de <code>.ics</code> valida id com <code>id_de_arquivo</code> e cifra/hash; nenhum caminho vem da entrada."),
    ("4. Segredos", "<b>OK</b>", "Contatos ficam no aparelho; <code>.ics</code> só leva contatos com opt-in explícito e nunca chaves/credenciais. Sem segredo no repositório/PDF."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "JSON/ICS validados com limite de tamanho, ASCII-safe em data/hora, bloco de metadados delimitado e recusa em conflito/hash divergente; não há HTML/XML montado."),
]
RECOMENDACOES = [
    ("P2", "—", "Implementar contatos/calendário nativos no iOS e o handler Android de <code>ACTION_VIEW</code>/compartilhamento para abrir <code>.ics</code> direto no Kentron; hoje o iOS usa o fluxo de arquivo/erro explícito e o Android importa pelo seletor de arquivos."),
    ("P2", "—", "Votação de emergência do âncora (quórum, empate, prazo e votos autenticados) quando a sessão/autoridade da E-006 estiver disponível; a designação local de âncora e até 2 substitutos já está no modelo/tela."),
    ("P3", "—", "Contatos exportados no <code>.ics</code> ficam visíveis na descrição; manter o opt-in e o aviso. Futuro: provedores OAuth Google/Apple/Microsoft como adaptador opcional."),
]


def P(t, st):
    return Paragraph(t, st)


def build():
    TMP.mkdir(exist_ok=True)
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, ax = plt.subplots(figsize=(6.4, 1.4), dpi=150)
    ax.text(0.5, 0.5, "sem achados", ha="center", va="center", fontsize=12, color="#6b7280")
    ax.axis("off")
    fig.tight_layout(); fig.savefig(TMP / "g.png"); plt.close(fig)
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

    doc = SimpleDocTemplate(str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm, title=f"{TITULO} — {ESCOPO}", author="Kentron Music Hub")

    def rodape(canvas, d):
        canvas.saveState(); canvas.setFont("Helvetica", 7.5); canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO} · {RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    hist = [
        Spacer(1, 1.2 * cm), P(TITULO, ts), P(f"{ESCOPO} · {DATA}", ss), Spacer(1, 6),
        P("Escopo e nota metodológica", sec),
        P("Escopo: a fatia local de ADR-0067 (comunidade/pessoas, contatos, dispositivos, formações, administração e designação de âncora/substitutos no evento), ADR-0068 (marcador e metadados Kentron no <code>.ics</code>, links, leitura/importação, opt-in de contatos, marca) e integração Android (picker de contato e inserir evento no calendário via intents). Mapeamento local-first; verificações no código real, testes Rust/Flutter/Ponte e gate de segurança.", body),
        P("Resumo executivo", sec), Image(str(TMP / "g.png"), width=7.6 * cm, height=1.7 * cm),
        tab([[P("severidade", cellb), P("em aberto", cellb), P("corrigidos", cellb)]] +
            [[P(s.upper(), cell), P("0", cell), P("—", cell)] for s in COR], [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        P("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são de continuidade de plataforma (iOS/nativo e votação E-006), não vulnerabilidades verificadas.", body),
        P("As cinco categorias", sec),
        tab([[P("categoria", cellb), P("veredito", cellb), P("evidência", cellb)]] +
            [[P(a, cell), P(b, cell), P(c, cell)] for a, b, c in CATEGORIAS], [3.4 * cm, 2.4 * cm, 11.2 * cm]),
        P("Pontos fortes", sec),
    ]
    for f in FORTES:
        hist.append(Paragraph("• " + f, body))
    hist += [
        P("Achados em aberto", sec),
        tab([[P("id", cellb), P("severidade", cellb), P("arquivo:linha", cellb), P("descrição", cellb)]], [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm]),
        P("Recomendações priorizadas", sec),
        tab([[P("prioridade", cellb), P("achado", cellb), P("ação", cellb)]] +
            [[P(a, cell), P(b, cell), P(c, cell)] for a, b, c in RECOMENDACOES], [2.0 * cm, 3.0 * cm, 12.0 * cm]),
        P("Método e evidência", sec),
        P("Validação executada: <code>cargo test --workspace --lib</code> (band_link 76, kentron_ffi 299/1 ignorado, mir_engine 291/2 ignorados, notation_bundle 99, stage_clock 19 = 784 verdes); clippy/fmt; <code>flutter analyze</code>; <code>flutter test</code> 1291 verdes (7 pulados); <code>check_arb</code>/<code>verificar_l10n --tudo</code>; <code>verificar_adr</code>/<code>verificar_refs</code>; <code>auditoria_seguranca.py --entrega</code>. Limites declarados: iOS nativo e handler Android de abrir <code>.ics</code> compartilhado não entraram; votação de emergência do âncora aguarda E-006; a prova manual no aparelho fica com o dono.", body),
        PageBreak(), P("ISSUES PARA O GITHUB", sec),
        Preformatted("Nenhum achado acionável nesta entrega.", ParagraphStyle("i", parent=est["Code"], fontSize=8)),
    ]
    doc.build(hist, onFirstPage=rodape, onLaterPages=rodape)
    print("ok:", SAIDA)


if __name__ == "__main__":
    build()
