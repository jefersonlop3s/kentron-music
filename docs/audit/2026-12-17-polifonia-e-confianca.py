#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega R4 — notação polifônica e confiança.

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-17-polifonia-e-confianca.py

Saída: docs/audit/2026-12-17-polifonia-e-confianca.pdf

Escopo: as funções novas da ponte FFI `notacao_polifonica_da_analise`,
`informacoes_peso_polifonico` e `instalar_peso_polifonico` (e os campos novos de
`NotacaoResumo`) em `crates/kentron_ffi/src/bridge.rs`, o downloader Dart
`pesos_da_polifonia.dart`, o botão/estados novos da `ScorePage`, e os bindings
FRB regenerados. Ficam fora: a qualidade/acurácia do modelo (medida separada
nos gabaritos de amostras), a calibração probabilística da confiança e a
distribuição do binário no aparelho (download oficial com hash).
"""

from __future__ import annotations

from pathlib import Path

from reportlab.graphics.shapes import Drawing, Rect, String, Wedge
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-17-polifonia-e-confianca.pdf"

PROJETO = "Kentron Music Hub"
DATA = "2026-12-17"
ESCOPO = "R4 — notação polifônica na ponte/ScorePage e peso Basic Pitch"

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

N = {
    "FFI": "211 (1 ignorado)",
    "MIR": "319 (2 ignorados)",
    "APP": "861 verdes (5 pulados antigos)",
    "APP_NOVOS": "6 (3 de tela, 1 da ponte real, 2 do downloader)",
}

FORTES = [
    "O caminho do peso é fixo sob a biblioteca do app (`<base_dir>/modelos/basic_pitch/nmp.onnx`); o chamador não escolhe nome nem destino e não há `id` usado para montar caminho.",
    "A integridade é decidida no Rust antes de carregar o ONNX: `conferir_peso_polifonico` exige o arquivo e o sha256 aprovado (`2c3c1d14…a0ec`, 230.444 bytes); hash errado/truncado é recusado e não promove nada.",
    "`instalar_peso_polifonico` copia para um `.novo` no diretório de destino e promove por `rename` no mesmo sistema de arquivos; nunca existe `nmp.onnx` pela metade e a origem só é apagada depois da promoção.",
    "O downloader Dart reusa o mecanismo já auditado do separador (Range/`.part`, URL oficial pinada no commit, timeout de stream do `HttpClient`, remoção do parcial se o Rust recusar o hash); a tela não decide validade nem interpreta o arquivo.",
    "`notacao_polifonica_da_analise` só lê o áudio escolhido (`is_file` + decodificador existente), confere o peso, roda a inferência em CPU (arena/memory pattern desligados) e devolve DTO em memória; sem escrita fora do cache de notação e sem rede na inferência.",
    "Abstenção alta e explícita: sem peso, hash errado, sem grade contínua confiável, zero notas ou densidade > 10 notas/s, a ponte devolve erro legível e a `ScorePage` mostra a mensagem traduzida — sem fallback silencioso nem pauta inventada.",
    "O renderer é Canvas nativo (`TextPainter`), não há HTML/WebView/JavaScript; título, notas e contagem de baixa confiança são desenhados como dado. As strings novas (6 chaves) nasceram nos três ARBs e os gates de l10n/ARB estão verdes.",
    "Nenhum segredo novo; o único hash é o sha256 público do modelo no `models/MANIFEST.toml`, e o gate `tools/auditoria_seguranca.py` não acusa bloqueante nem aviso.",
]

ACHADOS = [
    (
        "N-1",
        "informativa",
        "bridge.rs (caminho_do_peso_polifonico, informacoes_peso_polifonico, instalar_peso_polifonico)",
        "A base do peso vem de `base_dir` (string recebida da ponte) e é concatenada sem canonicalização/checagem de `..`, o que repete o padrão já existente dos pesos do separador (`caminho_dos_pesos`). "
        "Hoje `base_dir` é o diretório da biblioteca escolhido pelo app, não um valor do usuário; explorar exigiria um chamador FFI arbitrário. "
        "A contenção de nome de arquivo (`id_de_arquivo`) continua nas funções de biblioteca/agenda; este é um caminho fixo de modelo, não um id. "
        "Registrado como consistência/defesa em profundidade, não bloqueia esta entrega.",
    ),
]

RECOMENDACOES = [
    ("P2", "N-1", "Centralizar a resolução de `base_dir` num helper que canôniza/valida o diretório da biblioteca e reusar nos pesos do separador e no peso polifônico."),
    ("P3", "—", "Manter a calibração por nota e o golden de notas em performance real/mix como dependência separada; nenhuma probabilidade calibrada sai desta entrega."),
]

ISSUES = [
    # N-1 é informativa e não acionável no estado atual; não há issue de segurança aberta.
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


def grafico_severidade() -> Drawing:
    d = Drawing(440, 115)
    dados = [("informativa", 1, "#6B7280")]
    x = 10
    total = sum(v for _, v, _ in dados) or 1
    angulo = 0.0
    for _, valor, cor in dados:
        extensao = 360.0 * valor / total
        d.add(Wedge(55, 55, 42, angulo, angulo + extensao, radius1=20, fillColor=colors.HexColor(cor), strokeColor=colors.white))
        angulo += extensao
    d.add(String(55, 20, "0 acionáveis", textAnchor="middle", fontSize=8))
    d.add(String(120, 88, "Achados por severidade (total 1)", fontSize=10, fontName="Helvetica-Bold"))
    d.add(String(120, 65, "crítica 0 · alta 0 · média 0 · baixa 0", fontSize=8.5))
    d.add(String(120, 45, "informativa 1 (N-1, defesa em profundidade)", fontSize=8.5))
    return d


def grafico_categoria() -> Drawing:
    d = Drawing(440, 120)
    cats = [("1 dono/publicação", 0), ("2 permissão", 0), ("3 ponte/IDOR", 1), ("4 segredos", 0), ("5 saída", 0)]
    x0 = 20
    passo = 78
    base = 22
    altura_max = 65
    d.add(String(20, 104, "Achados por categoria (5 categorias da skill)", fontSize=10, fontName="Helvetica-Bold"))
    for i, (nome, valor) in enumerate(cats):
        x = x0 + i * passo
        h = max(2, altura_max * valor / 1)
        d.add(Rect(x, base, 34, h, fillColor=colors.HexColor("#2563EB"), strokeColor=colors.white))
        d.add(String(x + 17, base + h + 4, str(valor), textAnchor="middle", fontSize=8, fontName="Helvetica-Bold"))
        d.add(String(x + 17, base - 12, nome.split()[0], textAnchor="middle", fontSize=8))
        d.add(String(x + 17, base - 22, nome.split(maxsplit=1)[1] if " " in nome else "", textAnchor="middle", fontSize=6.5))
    return d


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
            "Entrega do R4 de 2026-12-17: a ponte FFI ganhou a transcrição polifônica "
            "(<code>notacao_polifonica_da_analise</code>) e o ciclo de vida do peso Basic Pitch "
            "(<code>informacoes_peso_polifonico</code>/<code>instalar_peso_polifonico</code>); a "
            "<code>ScorePage</code> ganhou o botão de partitura polifônica e o contador de notas de baixa "
            "confiança. A auditoria segue as cinco categorias adaptadas à stack local-first: (1) "
            "inquilino/dono → fronteira de publicação; (2) permissão no cliente; (3) acesso por caminho/id "
            "na ponte (IDOR); (4) segredos; (5) entrada sem tratamento na saída."
        ),
        Paragraph("Resumo executivo", SECAO),
        p(
            "Total: <b>0 críticas, 0 altas, 0 médias, 0 baixas e 1 informativa</b>. "
            "A única observação (N-1) é de defesa em profundidade na resolução de <code>base_dir</code>, "
            "consistente com o padrão já usado nos pesos do separador; não há achado acionável."
        ),
        grafico_severidade(),
        grafico_categoria(),
        Paragraph("Checklist das cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [
                    c("1. Inquilino/dono"),
                    c("<b>OK</b>"),
                    c(
                        "A partitura polifônica fica no aparelho; não passa por exportação/projeção nem por "
                        "<code>sheet::pode_publicar</code> (não publica letra de terceiro). O peso é dado de modelo "
                        "público com licença Apache-2.0 registrada no MANIFEST."
                    ),
                ],
                [
                    c("2. Permissão no cliente"),
                    c("<b>N/A</b>"),
                    c("Não há servidor nem papéis; reavaliar com a E-006."),
                ],
                [
                    c("3. IDOR (ponte)"),
                    c("<b>OK c/ N-1</b>"),
                    c(
                        "O peso vive em caminho fixo sob <code>base_dir</code> (sem nome/id vindo do usuário); "
                        "<code>notacao_polifonica_da_analise</code> lê o áudio escolhido (<code>is_file</code>) e não "
                        "apaga nem move arquivos. <code>instalar_peso_polifonico</code> só promove origem com o sha256 "
                        "aprovado e apaga a origem depois do rename. N-1 registra a falta de canonicalização de "
                        "<code>base_dir</code>, igual ao padrão do separador."
                    ),
                ],
                [
                    c("4. Segredos"),
                    c("<b>OK</b>"),
                    c(
                        "Nenhuma chave/senha/URL secreta nova; o sha256 do modelo é público e está no MANIFEST e "
                        "em <code>pitch_polifonico</code>. O gate <code>tools/auditoria_seguranca.py</code> não acusa "
                        "bloqueante nem aviso."
                    ),
                ],
                [
                    c("5. Entrada sem tratamento"),
                    c("<b>OK</b>"),
                    c(
                        "O renderer desenha texto em Canvas nativo (<code>TextPainter</code>), sem HTML/XML/JS "
                        "interpolado. O arquivo ONNX é validado por completo (sha256/tamanho) antes de carregar; "
                        "erros de inferência/grade viram abstenção legível. As strings novas estão nos três ARBs."
                    ),
                ],
            ],
            [3.0 * cm, 2.1 * cm, 11.9 * cm],
        ),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Achados", SECAO),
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
        Paragraph("ISSUES PARA O GITHUB", SECAO),
        p(
            "Nenhuma issue acionável nesta entrega: os achados são 0 crítico/alto/médio/baixo e 1 informativa "
            "(N-1), registrada acima e na recomendação P2."
        ),
        Paragraph("Validação executada", SECAO),
        p(
            f"<code>cargo test -p kentron_ffi</code> = <b>{N['FFI']}</b>; "
            f"<code>cargo test -p mir_engine</code> = <b>{N['MIR']}</b>; "
            f"<code>flutter test</code> = {N['APP']}; {N['APP_NOVOS']} testes novos; "
            "<code>flutter analyze</code>, <code>clippy -D warnings</code>, <code>fmt --check</code>, "
            "<code>check_arb.py</code>, <code>verificar_l10n.py</code>, <code>verificar_refs.py</code>, "
            "<code>verificar_adr.py</code> e <code>documentation.py check</code> limpos. "
            "A qualidade do modelo (F1 0,843–0,900 nos gabaritos de amostras com ataque 0,75) e a confiança por ataque "
            "(LOO AUC 0,825; skill +0,27; flag <0,80, sem probabilidade calibrada) foram medidas à parte e constam do insight de 2026-12-17."
        ),
        Paragraph("Fora de escopo declarado", SECAO),
        p(
            "Não entram: acurácia de notas em performance real/mix (sem gabarito), calibração probabilística "
            "da confiança, prova em aparelho físico e hospedagem do peso (o download é da origem oficial pinada "
            "com hash; nada de peso no git)."
        ),
    ]
    doc = SimpleDocTemplate(
        str(SAIDA),
        pagesize=A4,
        leftMargin=2 * cm,
        rightMargin=2 * cm,
        topMargin=2 * cm,
        bottomMargin=2 * cm,
        title="Auditoria de segurança — R4 notação polifônica e confiança",
        author="Kentron Music Hub",
    )
    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    assert SAIDA.stat().st_size > 1000
    print(f"ok: {SAIDA}")
    return 0


if __name__ == "__main__":
    raise SystemExit(build())
