#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Integração do descritor de material**.

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-13-integracao-material.py

Saída: docs/audit/2026-12-13-integracao-material.pdf

Escopo: a nova superfície FFI `classificar_material` (commit `4eacf10`), os dois
ONNX empacotados como assets e o botão **Identificar instrumento** no import.
A mudança toca a ponte FFI, por isso entra na regra de auditoria por entrega.
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-13-integracao-material.pdf"

PROJETO = "Kentron Music Hub"
DATA = "2026-12-13"
ESCOPO = "Integração do descritor de material (FFI + assets + tela de import)"
COMMIT = "4eacf10"

estilos = getSampleStyleSheet()
TITULO = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=17, leading=21)
SUBTITULO = ParagraphStyle(
    "subtitulo", parent=estilos["Normal"], fontSize=10, textColor=colors.HexColor("#555555")
)
SECAO = ParagraphStyle("secao", parent=estilos["Heading2"], fontSize=12, spaceBefore=12)
CORPO = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
CELULA = ParagraphStyle("celula", parent=estilos["BodyText"], fontSize=8.5, leading=11)
CELULA_B = ParagraphStyle("celula_b", parent=CELULA, fontName="Helvetica-Bold")


def p(texto: str) -> Paragraph:
    return Paragraph(texto, CORPO)


def c(texto: str) -> Paragraph:
    return Paragraph(texto, CELULA)


def cb(texto: str) -> Paragraph:
    return Paragraph(texto, CELULA_B)


def tabela(linhas: list[list[Paragraph]], larguras: list[float]) -> Table:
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


def build() -> None:
    doc = SimpleDocTemplate(
        str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm,
        topMargin=2 * cm, bottomMargin=2 * cm,
        title=f"Auditoria de segurança — {ESCOPO}",
        author=PROJETO,
    )
    historia = [
        Paragraph("Auditoria de segurança por entrega", TITULO),
        Paragraph(f"{PROJETO} · {DATA} · commit <b>{COMMIT}</b>", SUBTITULO),
        Spacer(1, 8),
        Paragraph(ESCOPO, SECAO),
        p(
            "A entrega integra os dois ONNX do descritor de material ao app "
            "(<b>piano-first</b> 4.259.265 bytes e <b>4 classes</b> 5.380.580 bytes) e "
            "adiciona a função de ponte <b>classificar_material</b>. O áudio vem do "
            "arquivo escolhido pelo usuário; os pesos vêm dos assets empacotados "
            "(licença proprietária, <code>models/LICENSE</code>). O botão "
            "<b>Identificar instrumento</b> mostra piano, violão ou guitarra elétrica, "
            "com abstenção."
        ),
        Paragraph("Superfície nova", SECAO),
        tabela(
            [
                [cb("item"), cb("o que faz"), cb("lê/escreve")],
                [
                    c("<code>classificar_material(caminho, modelo_piano, modelo_quatro)</code>"),
                    c("Decodifica o áudio, extrai as 50 features por nota, roda os dois ONNX "
                      "em memória e devolve o resumo público (enum)."),
                    c("lê o arquivo escolhido; não escreve nada; modelos em memória"),
                ],
                [
                    c("<code>assets/models/*.onnx</code>"),
                    c("Pesos próprios empacotados; carregados por <code>rootBundle</code> e "
                      "enviados à ponte."),
                    c("assets do bundle; sem rede"),
                ],
                [
                    c("tela de import"),
                    c("Botão sob demanda; mostra o rótulo público e, na abstenção, duas "
                      "hipóteses (nomes, sem porcentagem)."),
                    c("UI; sem persistência de áudio"),
                ],
            ],
            [5.2 * cm, 8.2 * cm, 3.6 * cm],
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [
                    c("1. Inquilino/dono"),
                    c("<b>N/A</b>"),
                    c("Não há fronteira de publicação nova: a saída é enum de instrumento "
                      "(piano/violão/guitarra/indefinido), não conteúdo de obra."),
                ],
                [
                    c("2. Permissão no cliente"),
                    c("<b>N/A</b>"),
                    c("Local-first; sem servidor, papéis ou sessão remota nesta entrega."),
                ],
                [
                    c("3. IDOR / caminho"),
                    c("<b>OK</b>"),
                    c("O caminho vem do seletor do sistema operacional; não é concatenado a "
                      "base-dir nem usado para listar. É leitura; a função não grava. "
                      "Entrada inválida falha alto em <code>decode::abrir</code>."),
                ],
                [
                    c("4. Segredos"),
                    c("<b>OK</b>"),
                    c("Nenhuma chave nova; os pesos proprietários não são segredo. "
                      "gitleaks, trivy e semgrep verdes no pre-push; nenhum segredo no diff."),
                ],
                [
                    c("5. Input sem tratamento"),
                    c("<b>OK</b>"),
                    c("Áudio é entrada não confiável: o decodificador e o ORT devolvem erro; "
                      "a saída é enum Rust, sem HTML/XML/ChordPro; não há resultado parcial."),
                ],
            ],
            [4.0 * cm, 1.9 * cm, 11.1 * cm],
        ),
        Paragraph("Método", SECAO),
        p(
            "Revisão manual do diff de <code>crates/kentron_ffi/src/bridge.rs</code>, "
            "do módulo de features e da tela; execução de "
            "<code>tools/auditoria_seguranca.py</code>; gates do pre-push "
            "(<b>gitleaks</b>, <b>trivy</b>, <b>semgrep</b>, <b>segurança</b>) e do "
            "<code>ci-local.sh</code>; teste de integração que carrega os pesos "
            "empacotados e roda a pipeline com áudio sintético."
        ),
        Paragraph("Achados", SECAO),
        p(
            "<b>Nenhum bloqueante.</b> Uma melhoria de <b>baixo risco</b>, não pendência: "
            "o sha256 dos assets está no <code>models/MANIFEST.toml</code> e confere com "
            "os arquivos (verificado: <code>fa3c3bed…</code> e <code>beb52940…</code>), "
            "mas não é reconferido em tempo de execução. A assinatura do bundle da "
            "plataforma é o controle; se o app passar a baixar o peso, o hash do "
            "MANIFEST deve ser conferido antes de carregar — hoje não há download."
        ),
        p(
            "Ponto positivo: a classificação é <b>local</b>, sem rede; o resultado é um "
            "<b>enum</b>; a abstenção e os candidatos evitam rótulo único em caso "
            "ambíguo; os dados de treino não acompanham os pesos."
        ),
        Paragraph("Conclusão", SECAO),
        p(
            "Entrega <b>aprovada</b> sob a ótica decidível e de julgamento registrada. "
            "A superfície nova não amplia escrita, listagem, rede ou segredo; o caminho "
            "é o escolhido pelo usuário e a leitura falha alto. O relatório fica em "
            "<code>docs/audit/</code> como registro da entrega."
        ),
    ]
    doc.build(historia)
    print(f"ok: {SAIDA}")


if __name__ == "__main__":
    build()
