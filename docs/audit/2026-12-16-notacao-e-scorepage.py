#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **R4 C — notação e ScorePage**.

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-16-notacao-e-scorepage.py

Saída: docs/audit/2026-12-16-notacao-e-scorepage.pdf

Escopo: a função nova da ponte FFI `notacao_da_analise(caminho, titulo)` e seus
DTOs (`NotacaoResumo`, `CompassoNotacao`, `EventoNotacao`, `NotaNotacao`) em
`crates/kentron_ffi/src/bridge.rs`, os bindings regerados em
`apps/kentron_app/lib/src/rust/`, e as telas novas `score_page.dart` /
`score_renderer.dart` (renderer nativo em Canvas). Ficam **fora**: o modelo de
notação e os escritores MusicXML/GPIF do corte B (já auditados no próprio
corte), a mudança de layout do renderer em si, e o rastreador de pitch
polifônico / pesos ONNX, que **não entraram** nesta entrega (pauta registrada no
PENDING).
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-16-notacao-e-scorepage.pdf"

PROJETO = "Kentron Music Hub"
DATA = "2026-12-16"
ESCOPO = "R4 C — notação da análise (FFI) e renderer na ScorePage"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
    "ponto forte": "#059669",
}

estilos = getSampleStyleSheet()
TITULO = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=17, leading=21)
SUBTITULO = ParagraphStyle(
    "subtitulo", parent=estilos["Normal"], fontSize=10, textColor=colors.HexColor("#555555")
)
SECAO = ParagraphStyle("secao", parent=estilos["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
CORPO = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
CELULA = ParagraphStyle("celula", parent=estilos["BodyText"], fontSize=8.5, leading=11)
CELULA_B = ParagraphStyle("celula_b", parent=CELULA, fontName="Helvetica-Bold", textColor=colors.white)

# Números medidos nesta entrega (preenchidos na rodada final de validação).
N = {
    "FFI": "176",
    "MIR": "237",
    "MIR_INT": "3 (novos em tests/notacao_tests.rs)",
    "NOTACAO": "222",
    "APP_NOVOS": "9",
    "APP": "712",
    "PULADOS": "5",
}

FORTES = [
    "O novo `notacao_da_analise` só lê o caminho escolhido pelo usuário: valida `is_file`, decodifica com o Symphonia já usado por `analisar_audio` e não escreve nem apaga nada no disco.",
    "A notação devolvida pela ponte é validada antes de sair pelo domínio (`Partitura::validar`): título, fórmula convencional, afinação ordenada, corda/traste que fecham o MIDI e evento que não passa do compasso.",
    "A `ScorePage` desenha com `CustomPainter`/`TextPainter` (Canvas nativo do Flutter): não há HTML, WebView, JavaScript nem interpolação de string em marcação; título, acorde e número de traste são texto desenhado como dado.",
    "Sem grade confiável o motor abstém e a função devolve erro; a tela mostra a abstenção e não desenha pauta — não há fallback silencioso.",
    "Toda string de interface nova nasceu nos três ARBs (`score*`); o gate de l10n não achou literal hardcoded nos arquivos novos e o `check_arb.py` está verde.",
    "Nenhum segredo novo, nenhuma nova dependência Dart/Rust, nenhuma chamada de rede; o renderer é offline e funciona em mobile/desktop/web.",
]

ACHADOS = [
    (
        "N-1",
        "informativa",
        "bridge.rs (notacao_da_analise) · score_page.dart",
        "A ScorePage reanalisa o áudio a cada abertura da tela (sem cache): custo de CPU, não de segurança. "
        "O caminho do arquivo escolhido pelo usuário aparece na mensagem de erro da ponte, exibida só localmente "
        "e sem log/rede. Registrado como observação de custo/UX; não bloqueia.",
    ),
]

RECOMENDACOES = [
    ("P2", "N-1", "Se a reanálise incomodar em uso real, cachear a notação por hash da entrada (padrão de `analises/<sha256>.json`)."),
    ("P3", "—", "Manter o rastreador de pitch polifônico/pesos ONNX fora da ponte até existir ADR/peso declarado no `models/MANIFEST.toml`."),
]


def p(t: str) -> Paragraph:
    return Paragraph(t, CORPO)


def c(t: str) -> Paragraph:
    return Paragraph(t, CELULA)


def cb(t: str) -> Paragraph:
    return Paragraph(t, CELULA_B)


def chip(sev: str) -> Paragraph:
    return Paragraph(f'<font color="{COR[sev]}"><b>{sev.upper()}</b></font>', CELULA)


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


def rodape(canvas, doc):
    canvas.saveState()
    canvas.setFont("Helvetica", 8)
    canvas.setFillColor(colors.HexColor("#666666"))
    canvas.drawString(2 * cm, 1.2 * cm, f"{PROJETO} · {ESCOPO} · {DATA}")
    canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {doc.page}")
    canvas.restoreState()


def build() -> int:
    h = [
        Paragraph("Relatório de Auditoria de Segurança — Kentron Music Hub", TITULO),
        Paragraph(f"{ESCOPO} · {DATA}", SUBTITULO),
        Spacer(1, 8),
        Paragraph("Escopo e método", SECAO),
        p(
            "Entrega do corte C do R4: a ponte ganhou <code>notacao_da_analise(caminho, titulo)</code> "
            "e os DTOs da notação; a <code>ScorePage</code> passou a desenhar partitura (clave de fá, "
            "compassos, acordes e linha do baixo) e tablatura (corda/traste) com <code>CustomPainter</code>. "
            "A auditoria segue as cinco categorias adaptadas à stack local-first: (1) inquilino/dono "
            "(fronteira de publicação), (2) permissão no cliente, (3) acesso por caminho/id na ponte (IDOR), "
            "(4) segredos, (5) entrada sem tratamento na saída."
        ),
        Paragraph("Checklist das cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [
                    c("1. Inquilino/dono"),
                    c("<b>OK</b>"),
                    c(
                        "Nenhuma exportação/projeção nova; a notação fica no aparelho e não passa por "
                        "<code>sheet::pode_publicar</code> (não é publicação de letra)."
                    ),
                ],
                [
                    c("2. Permissão no cliente"),
                    c("<b>N/A</b>"),
                    c("Não há servidor nem papéis; reavaliar com o E-006."),
                ],
                [
                    c("3. IDOR (ponte)"),
                    c("<b>OK</b>"),
                    c(
                        "A função recebe um caminho de áudio já escolhido pelo usuário: exige <code>is_file</code>, "
                        "abre com o decodificador existente e só devolve DTO em memória — não grava nem remove arquivos "
                        "e não constrói caminho a partir de id. Sem contenção nova necessária; o guard <code>id_de_arquivo</code> "
                        "continua no inventário para as funções de biblioteca/agenda."
                    ),
                ],
                [
                    c("4. Segredos"),
                    c("<b>OK</b>"),
                    c(
                        "Nenhuma chave, senha ou URL nova; o gate <code>tools/auditoria_seguranca.py</code> não acusa "
                        "bloqueante. O código novo não escreve log e o app não abre rede para desenhar."
                    ),
                ],
                [
                    c("5. Entrada sem tratamento"),
                    c("<b>OK</b>"),
                    c(
                        "O renderer não monta HTML/XML/JS: desenha texto com <code>TextPainter</code> no Canvas. "
                        "O modelo é validado no domínio (<code>Partitura::validar</code>) antes da ponte; o JSON do "
                        "DTO não é interpolado em markup. Strings de UI vêm dos ARBs (gate de l10n verde)."
                    ),
                ],
            ],
            [3.0 * cm, 2.2 * cm, 11.8 * cm],
        ),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Achados em aberto", SECAO),
        tabela(
            [[cb("id"), cb("severidade"), cb("onde"), cb("observação")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in ACHADOS],
            [1.3 * cm, 2.4 * cm, 3.6 * cm, 9.7 * cm],
        ),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela(
            [[cb("prioridade"), cb("achado"), cb("ação")]]
            + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 1.8 * cm, 13.2 * cm],
        ),
        Paragraph("Validação executada", SECAO),
        p(
            f"<code>cargo test -p kentron_ffi</code> = <b>{N['FFI']}</b> verdes; "
            f"<code>cargo test -p mir_engine</code> = <b>{N['MIR']}</b> na unidade + integração "
            f"({N['MIR_INT']}); <code>cargo test -p notation_bundle</code> = <b>{N['NOTACAO']}</b>; "
            f"<code>flutter test</code> = <b>{N['APP']}</b> verdes ({N['PULADOS']} pulados antigos), com "
            f"<b>{N['APP_NOVOS']}</b> testes novos (7 de tela em <code>score_page_test.dart</code> e 2 pela "
            "ponte real em <code>score_bridge_test.dart</code>, com WAV sintético gerado no teste); "
            "<code>flutter analyze</code> sem achados; <code>clippy -D warnings</code>, <code>fmt --check</code>, "
            "gate de l10n, <code>check_arb.py</code> e <code>verificar_refs.py</code> verdes."
        ),
        Paragraph("Fora de escopo declarado", SECAO),
        p(
            "Não entrou o rastreador de pitch polifônico nem peso ONNX para partitura completa: o corte C desenha "
            "a notação que o corte B produz (cifra com grade + linha do baixo em tablatura). Não houve prova em "
            "aparelho físico nesta rodada; a validação é a suíte Flutter + os testes pela ponte real (cdylib)."
        ),
    ]
    doc = SimpleDocTemplate(
        str(SAIDA),
        pagesize=A4,
        leftMargin=2 * cm,
        rightMargin=2 * cm,
        topMargin=2 * cm,
        bottomMargin=2 * cm,
        title="Auditoria de segurança — R4 C notação e ScorePage",
        author="Kentron Music Hub",
    )
    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    assert SAIDA.stat().st_size > 1000
    print(f"ok: {SAIDA}")
    return 0


if __name__ == "__main__":
    raise SystemExit(build())
