#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Backup e Restauração**.

Rode num venv isolado (só `reportlab`):

    python3 -m venv /tmp/venv-audit
    /tmp/venv-audit/bin/pip install reportlab
    /tmp/venv-audit/bin/python docs/audit/2026-12-11-backup-e-restauracao.py

Saída: docs/audit/2026-12-11-backup-e-restauracao.pdf

Escopo: a ADR-0034 (backup por seleção, ZIP64, restauração com conflito) e a
superfície FFI nova (`backup_selecionar`, `backup_criar`, `backup_conferir`,
`backup_aplicar`). O relatório de 2026-12-01 (IDOR de biblioteca) continua em
`relatorio-auditoria-seguranca.pdf` — este é o registro desta entrega.
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (
    PageBreak,
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-11-backup-e-restauracao.pdf"

PROJETO = "Kentron Music Hub"
DATA = "2026-12-11"
ESCOPO = (
    "Entrega Backup e Restauração (ADR-0034): núcleo <font face='Courier'>backup.rs</font>, "
    "quatro funções novas na ponte (<font face='Courier'>backup_selecionar|criar|conferir|aplicar</font>), "
    "tela <font face='Courier'>backup_page.dart</font> e extração de ZIP não confiável."
)
METODO = (
    "Stack <b>local-first</b>: Rust, Flutter e Python — sem servidor, banco, ORM ou autenticação de "
    "servidor. As cinco categorias: <b>(1) inquilino/dono</b> → o backup grava no diretório privado do "
    "app e a restauração só escreve dentro da biblioteca; <b>(2) permissão no cliente</b> → não se "
    "aplica (sem papéis nem servidor); <b>(3) IDOR</b> → o ZIP é a entrada nova e não confiável: caminho "
    "de cada entrada é validado antes de qualquer escrita; <b>(4) chaves expostas</b> → "
    "<font face='Courier'>tools/auditoria_seguranca.py</font> (bloqueantes: 0; avisos: 0) e gitleaks no "
    "push; <b>(5) entrada sem tratamento</b> → ZIP forjado/corrompido, tamanho divergente e schema "
    "desconhecido. O decidível está no gate; o julgamento, abaixo."
)

ACHADOS = [
    {
        "id": 1,
        "severidade": "media",
        "categoria": "Entrada sem tratamento — ZIP que expande além do declarado",
        "arquivo": "crates/kentron_ffi/src/backup.rs (conferir, extrair_verificado)",
        "descricao": (
            "A primeira versão conferia o sha256, mas não o <b>tamanho</b>: um ZIP hostil poderia "
            "declarar 1 byte no manifesto e expandir para gigabytes, enchendo o disco antes de o hash "
            "falhar."
        ),
        "correcao": (
            "O manifesto declara <font face='Courier'>bytes</font> por entrada. <font face='Courier'>conferir</font> "
            "compara o tamanho lido com o declarado (divergência = corrompido) e "
            "<font face='Courier'>extrair_verificado</font> aborta e apaga o parcial ao passar do limite."
        ),
        "teste": "tamanho_maior_que_o_declarado_e_corrompido (e backup_corrompido_nao_e_aplicado).",
        "status": "CORRIGIDO nesta entrega",
    },
]

PONTOS_FORTES = [
    "O caminho de cada entrada é validado (`caminho_seguro`): recusa absoluto, `..`, prefixo e raiz — o teste `caminho_que_sai_da_biblioteca_e_recusado` prova a recusa.",
    "O hash é conferido <b>durante</b> a extração; conteúdo divergente é descartado e vira erro, nunca arquivo parcial.",
    "Backup corrompido não é aplicado: a conferência é feita antes e a aplicação recusa (fail-loud), em vez de restaurar meia biblioteca.",
    "O conflito pergunta: sem decisão explícita, a versão local é preservada (`conflito_pergunta_e_so_substitui_quando_marcado`).",
    "A gravação restaurada é religada pelo <b>sha256</b> (ADR-0025), não pelo nome; hash diferente não religa.",
    "O schema do manifesto é limitado (`esquema > 1` é recusado) e o ZIP sem `manifest.json` não é aceito como backup.",
    "Nenhum segredo de alto sinal: o gate de segurança rodou com 0 bloqueantes e 0 avisos; o gitleaks cobre o push.",
]

RESIDUAIS = [
    "`conferir` descomprime cada entrada para conferir o hash: um ZIP hostil custa CPU e leitura, mas <b>não escreve no disco</b> (a escrita só acontece em `aplicar`, com o limite de tamanho).",
    "O backup não é criptografado por padrão — decisão declarada na ADR-0034 (senha esquecida = backup perdido); criptografia entra só como opção explícita.",
    "A restauração lista a pasta do app (`<raiz>/backups/`); o seletor nativo de arquivo não existe ainda, então o usuário copia o `.zip` para lá (documentado na tela).",
    "Categoria 2 (permissão no cliente) segue N/A: sem servidor e sem papéis; reavaliar com a sessão ao vivo/identidade.",
]

RECOMENDACOES = [
    ("P1", "Ao entrar a sessão ao vivo (E-006), reavaliar a categoria 2 e o escopo do backup de escala."),
    ("P2", "Se o seletor nativo de arquivo entrar, provar que ele também alimenta `conferir` (o caminho vem de fora e passa pelo mesmo guard)."),
    ("P3", "Criptografia opcional do ZIP: tratar como decisão de produto com aviso explícito de perda sem senha."),
]


def _cabecalho_rodape(canvas, doc) -> None:
    canvas.saveState()
    canvas.setFont("Helvetica", 8)
    canvas.setFillColor(colors.HexColor("#6b7280"))
    canvas.drawString(2 * cm, A4[1] - 1.2 * cm, f"Auditoria de Segurança — {PROJETO}")
    canvas.drawRightString(A4[0] - 2 * cm, A4[1] - 1.2 * cm, DATA)
    canvas.drawCentredString(A4[0] / 2, 1.1 * cm, f"página {doc.page}")
    canvas.restoreState()


def main() -> int:
    estilos = getSampleStyleSheet()
    h1 = ParagraphStyle("h1", parent=estilos["Title"], fontSize=21, spaceAfter=6)
    h2 = ParagraphStyle(
        "h2",
        parent=estilos["Heading2"],
        fontSize=13,
        spaceBefore=10,
        spaceAfter=4,
        textColor=colors.HexColor("#111827"),
    )
    corpo = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
    mono = ParagraphStyle("mono", parent=corpo, fontName="Courier", fontSize=8)

    story = [
        Spacer(1, 2 * cm),
        Paragraph("Relatório de Auditoria de Segurança", h1),
        Paragraph(f"— {PROJETO}", h1),
        Spacer(1, 0.4 * cm),
        Paragraph(f"<b>Data:</b> {DATA}", corpo),
        Paragraph(f"<b>Entrega:</b> {ESCOPO}", corpo),
        Spacer(1, 0.3 * cm),
        Paragraph("<b>Nota metodológica.</b>", h2),
        Paragraph(METODO, corpo),
        PageBreak(),
    ]

    story += [Paragraph("Resumo executivo", h2)]
    resumo = [
        ["Item", "Resultado"],
        ["Achados bloqueantes", "0"],
        ["Achados corrigidos nesta entrega", str(len(ACHADOS))],
        ["Segredos de alto sinal", "0 (gate) e 0 avisos"],
        ["Superfície FFI nova", "4 funções; entrada = ZIP do usuário"],
    ]
    t = Table(resumo, colWidths=[9 * cm, 7 * cm])
    t.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#e5e7eb")),
                ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#d1d5db")),
                ("FONTSIZE", (0, 0), (-1, -1), 9),
            ]
        )
    )
    story += [t, Spacer(1, 0.4 * cm)]

    story += [Paragraph("Achados", h2)]
    linhas = [["Severidade", "Categoria", "Descrição", "Status"]]
    for a in ACHADOS:
        linhas.append(
            [
                a["severidade"].upper(),
                Paragraph(a["categoria"], corpo),
                Paragraph(a["descricao"] + "<br/><b>Correção:</b> " + a["correcao"], corpo),
                Paragraph(a["status"] + "<br/><i>" + a["teste"] + "</i>", corpo),
            ]
        )
    t = Table(linhas, colWidths=[2.0 * cm, 3.8 * cm, 6.8 * cm, 3.4 * cm])
    t.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#e5e7eb")),
                ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#d1d5db")),
                ("FONTSIZE", (0, 0), (-1, -1), 8),
                ("VALIGN", (0, 0), (-1, -1), "TOP"),
            ]
        )
    )
    story += [t, Spacer(1, 0.4 * cm)]

    story += [Paragraph("Pontos fortes (verificado)", h2)]
    for ponto in PONTOS_FORTES:
        story.append(Paragraph(f"• {ponto}", corpo))

    story += [Paragraph("Riscos residuais (declarados)", h2)]
    for risco in RESIDUAIS:
        story.append(Paragraph(f"• {risco}", corpo))

    story += [Paragraph("Recomendações priorizadas", h2)]
    for pri, texto in RECOMENDACOES:
        story.append(Paragraph(f"<b>{pri}</b> — {texto}", corpo))

    story += [PageBreak(), Paragraph("ISSUES PARA O GITHUB", h2)]
    for a in ACHADOS:
        bloco = f"""Título: [Segurança] Backup: entrada de ZIP sem limite de expansão
Labels: security, media, backup

Problema: {a['descricao']}
Evidência: {a['arquivo']}
Correção: {a['correcao']}
Teste: {a['teste']}
Status: {a['status']}"""
        story.append(Paragraph(bloco.replace("\n", "<br/>"), mono))
    story.append(
        Paragraph(
            "Nenhuma issue aberta nesta entrega: o único achado foi corrigido antes do push.",
            corpo,
        )
    )

    doc = SimpleDocTemplate(
        str(SAIDA),
        pagesize=A4,
        leftMargin=2 * cm,
        rightMargin=2 * cm,
        topMargin=2 * cm,
        bottomMargin=2 * cm,
        title=f"Auditoria de Segurança — {PROJETO} — {DATA}",
    )
    doc.build(story, onFirstPage=_cabecalho_rodape, onLaterPages=_cabecalho_rodape)
    print(f"ok: {SAIDA}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
