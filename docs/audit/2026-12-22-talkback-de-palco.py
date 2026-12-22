#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega E-006 F3.4 (2026-12-22).

Escopo: talkback em texto no protocolo da sessão (`sessao_mesh.dart`) e no
leitor (`song_reader_page.dart`), mais as chaves l10n. O caminho recebe texto
curto de outro nó da sessão (JSON/UDP): o ponto de auditoria é entrada sem
tratamento, autoridade da sessão e ausência de I/O/permissão/segredo novos.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-22-talkback-de-palco.py

Saída: docs/audit/2026-12-22-talkback-de-palco.pdf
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
SAIDA = AQUI / "2026-12-22-talkback-de-palco.pdf"
TMP = AQUI / "_tmp-audit-talkback"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-22"
ESCOPO = "E-006 F3.4: talkback em texto no protocolo da sessão e no leitor"
RODAPE = "Talkback de palco E-006 F3.4 (2026-12-22)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = []

FORTES = [
    "<b>Texto validado nas duas pontas:</b> <code>normalizarTalkback</code> exige 1–160 "
    "caracteres depois do <i>trim</i> e recusa caracteres de controle "
    "(<code>[\\x00-\\x1F\\x7F]</code>); <code>MensagemDeSessao.talkback</code> lança "
    "<code>ArgumentError</code> em valor inválido (sem fallback silencioso) e "
    "<code>decodificar</code> devolve <code>null</code> para tipo ausente, texto vazio, longo, "
    "com controle ou não textual.",
    "<b>Envio recusado antes de sair:</b> <code>PublicadorDeSessao.enviarTalkback</code> valida "
    "antes de incrementar o <code>seq</code>/enviar e devolve <code>false</code> quando não serve; "
    "o diálogo do leitor usa <code>maxLength: 160</code> e mantém o botão Enviar desabilitado sem "
    "texto válido.",
    "<b>Origem filtrada no seguidor:</b> <code>SeguidorDeSessao</code> ignora o próprio "
    "aparelho, mensagens de outra sessão e <code>seq</code> atrasado; ao trocar de sessão zera o "
    "talkback e o contador. O botão de composição só aparece com <code>_publicador != null</code> "
    "(líder); o seguidor só exibe.",
    "<b>Renderização sem interpretação:</b> o talkback aparece num widget <code>Text</code> "
    "simples, como uma linha, sem HTML/WebView/rich text, log ou persistência; o limite de 160 "
    "caracteres mantém o quadro UDP muito abaixo do teto de 16 KiB e não carrega cifra/letra.",
    "<b>Sem I/O, caminho, permissão ou segredo novos:</b> o protocolo usa o mesmo transporte de "
    "sessão da banda (pareado/cifrado pela camada <code>band_link</code>); não há arquivo, "
    "socket novo, exportação/projeção nem chave. O gate <code>auditoria_seguranca.py</code> deu "
    "0 bloqueantes e 0 avisos.",
    "<b>Provas:</b> <code>sessao_mesh_test</code> (round-trip, recusa de vazio/longo/controle/tipo "
    "e líder→seguidor com próprio/outra sessão/atrasado), <code>cues_na_leitura_test</code> "
    "(diálogo, botão desabilitado sem texto, envio e exibição no líder e no seguidor), "
    "<code>flutter test</code> 1211 verdes (6 pulados), <code>flutter analyze</code>, "
    "<code>check_arb</code>, <code>verificar_l10n</code>, refs/ADR verdes.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "Nenhuma exportação/projeção nova; o talkback é uma "
     "mensagem curta de texto na sessão local já existente, sem cifra, letra, áudio ou arquivo."),
    ("2. Permissão no cliente", "<b>OK</b>", "A composição só existe no publicador; o seguidor "
     "apenas exibe. A entrada/saída da rede da banda segue no transporte pareado/cifrado; o "
     "protocolo não abre papel novo (ver N-37 informativo sobre origem no JSON)."),
    ("3. IDOR / caminho", "<b>OK</b>", "Nenhum id vira caminho: o talkback não grava nem lê "
     "arquivo; o <code>seq</code> é só um inteiro de ordenação em memória."),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo, token ou log novo; o texto não é persistido "
     "nem escrito em disco; gitleaks e o gate de segurança seguem verdes."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Texto limitado a 160 caracteres, sem controles, "
     "validado no envio e no <code>decodificar</code> (pcte ilegível vira <code>null</code>); "
     "renderizado em <code>Text</code> simples."),
]

RECOMENDACOES = [
    ("P3", "N-37", "Se o transporte da sessão deixar de ser pareado/cifrado, autenticar o "
     "remetente do <code>talkback</code> como já se faz para o ACK; hoje a autoridade vem do "
     "transporte da banda."),
    ("P3", "—", "Saída física a in-ear/FOH e prova em aparelhos seguem dependentes do dono e "
     "ficam fora desta entrega local."),
]

ACHADOS = [
    ("N-37", "informativa", "sessao_mesh.dart (_aoReceber)",
     "O seguidor filtra sessão, próprio aparelho e seq, mas não compara o <code>device</code> "
     "do talkback com o líder atual; como em cue/estado, a origem confiável é o transporte "
     "pareado/cifrado da banda. Informativo, sem ação nesta entrega."),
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
            "O escopo é a entrega <b>E-006 F3.4 — talkback</b>: o tipo de mensagem "
            "<code>talkback</code> no protocolo JSON da sessão (<code>sessao_mesh.dart</code>), o "
            "botão/diálogo do líder e a exibição no leitor (<code>song_reader_page.dart</code>) "
            "e as quatro chaves l10n. O caminho recebe <b>texto curto de outro nó da sessão</b> "
            "(JSON sobre o transporte pareado/cifrado da banda). As cinco categorias foram "
            "mapeadas à stack local-first: <b>(1) publicação</b> → nenhuma exportação nova; "
            "<b>(2) permissão</b> → composição só no publicador, origem no transporte da banda; "
            "<b>(3) IDOR/caminho</b> → nenhum arquivo/path; <b>(4) segredos</b> → nenhum novo; "
            "<b>(5) entrada sem tratamento</b> → limite de 160, sem controle, JSON estrito e "
            "<code>Text</code> simples. Todo ponto foi conferido no código real."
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
            "<b>Nenhum achado crítico, alto, médio ou baixo; 1 informativo (N-37).</b> O "
            "talkback nasce validado no envio (1–160 caracteres, sem controles), é revalidado no "
            "<code>decodificar</code> (inválido vira <code>null</code>), só é composto pelo "
            "publicador e é renderizado como <code>Text</code> simples. Não há arquivo, caminho, "
            "permissão, segredo, exportação ou projeção novos; o resíduo N-37 registra que a "
            "origem do <code>device</code> continua sendo o transporte pareado/cifrado da banda, "
            "como nos demais tipos do protocolo."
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
            "<b>App:</b> <code>flutter test</code> <b>1211 verdes (6 pulados)</b>, incluindo "
            "<code>sessao_mesh_test.dart</code> (talkback: round-trip, recusa de vazio/longo/"
            "controle/tipo e líder→seguidor sem aceitar o próprio, outra sessão ou seq atrasado) e "
            "<code>cues_na_leitura_test.dart</code> (diálogo com envio desabilitado sem texto, "
            "envio e exibição no líder e no seguidor); <code>flutter analyze</code> limpo; "
            "<code>check_arb.py</code>, <code>verificar_l10n.py</code>, "
            "<code>verificar_refs.py</code>, <code>verificar_adr.py</code> e "
            "<code>tools/auditoria_seguranca.py</code> verdes. <b>Limites declarados:</b> o "
            "talkback é texto dentro do app (sem áudio nem saída física a in-ear/FOH); a prova em "
            "aparelhos e a saída física seguem com o dono/rede."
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
