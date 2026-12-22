#!/usr/bin/env python3
"""Relatório da auditoria de segurança das entregas recentes (2026-12-22).

Escopo: E-006 F1.1/F1.2/F3.2/F3.3/F4.1/F4.4 (setlist operacional, leitura,
monitor de projeção, cues/ACK, telemetria FOH), E-007 A2 (idioma/adaptador/
obra original e fluxo Nova versão), E-012 B1 (visão "você toca" e filtro) e
S2/F3.1 (portão de deriva). Toca a ponte FFI (`definir_campos_da_obra`,
`DadosDaObra`, `language`), projeção/palco e persistência de metadados.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-22-entregas-palco-acervo.py

Saída: docs/audit/2026-12-22-entregas-palco-acervo.pdf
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
SAIDA = AQUI / "2026-12-22-entregas-palco-acervo.pdf"
TMP = AQUI / "_tmp-audit-palco"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-22"
ESCOPO = "Entregas recentes de palco, acervo e agenda: E-006 F1/F3.2/F3.3/F4, E-007 A2, E-012 B1 e S2/F3.1"
RODAPE = "Palco, acervo e agenda (2026-12-22)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = []

FORTES = [
    "<b>Ponte FFI contida no id:</b> a nova <code>definir_campos_da_obra</code> e a leitura "
    "<code>dados_da_obra</code> validam o <code>id</code> com <code>id_de_arquivo</code> antes de "
    "montar o caminho do bundle; nenhum dos campos novos (<code>language</code>, "
    "<code>adaptador</code>, <code>obra_original</code>) vira nome de arquivo ou caminho.",
    "<b>Metadado em uma linha (N-36 endurecido):</b> os campos novos passam por "
    "<code>metadado_em_linha</code> (controle/quebra de linha vira espaço) antes de entrar no "
    "<code>Song</code>; o fluxo Dart <b>Nova versão</b> aplica a mesma regra em título, idioma e "
    "adaptador. O teste Rust grava <code>en\n{title: Hack}</code> e prova que o ChordPro relido "
    "tem uma única diretiva <code>{title:</code> e o valor em linha.",
    "<b>Pacote de agenda com campos novos validados pelo modelo:</b> <code>capo</code>, "
    "<code>bpm</code>, <code>compasso</code>, <code>medley</code> e <code>nota_transicao</code> "
    "entram com <code>serde(default)</code> e passam por <code>com_capo</code>/<code>com_bpm</code>/"
    "<code>com_compasso</code> (faixa e formato validados; valor inválido é ignorado, não "
    "persistido); não há caminho novo vindo do ZIP.",
    "<b>Cues com enum fechado e ACK separado:</b> <code>MensagemDeSessao.decodificar</code> aceita "
    "<code>cue</code> só se <code>TipoDeCue.porCodigo</code> reconhecer o código (os 7 do enum), "
    "exige <code>semitons</code>/<code>bpm</code> inteiros quando presentes e ignora o resto; "
    "<code>seq</code> de cue e <code>ack_cue</code> são separados do ACK de estado. O botão de "
    "disparo só existe com <code>_publicador != null</code>; o seguidor só responde ACK.",
    "<b>Projeção e FOH sem I/O nem rede novos:</b> o monitor lê <code>SongDetail</code>/"
    "<code>SessaoDePalco</code> locais; <code>FohTelemetria</code> é modelo em memória (sem arquivo, "
    "socket ou permissão), com <code>lufs == null</code> como abstenção explícita e sem inventar "
    "medição.",
    "<b>Fluxo de obra derivada:</b> a Biblioteca copia o ChordPro com <code>CifraEditavel</code>, "
    "gera o id por <code>slugDeCifra</code>/<code>idUnicoDeCifra</code> e grava por "
    "<code>salvarNaBiblioteca</code> (que valida <code>id_de_arquivo</code>); só texto, sem áudio, "
    "sem segredo e sem tocar a obra original.",
    "<b>Sem segredo novo e sem publicação nova:</b> os campos novos são metadados locais; a "
    "projeção por URL, o pacote de agenda e o Backup não mudaram; F4.2 bilíngue foi migrada para "
    "E-013 (pós-V1). O gate <code>tools/auditoria_seguranca.py</code> deu 0 bloqueantes e 0 avisos.",
    "<b>Provas:</b> <code>cargo test --workspace</code> verde (<code>kentron_ffi</code> 273 verdes, "
    "1 ignorado), <code>flutter test</code> 1196 verdes (6 pulados), <code>flutter analyze</code>/"
    "clippy/fmt limpos, <code>check_arb</code>/<code>verificar_l10n</code>/refs/ADR verdes; testes "
    "novos cobrem cue/ACK, telemetria FOH com abstenção, leitura de capo/BPM/compasso, obra derivada "
    "e metadados em linha.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "Nenhuma exportação/projeção nova: obra derivada e "
     "metadados ficam na biblioteca local; o monitor de projeção lê estado local; a projeção por "
     "URL e o portão de publicação não mudaram."),
    ("2. Permissão no cliente", "<b>OK / N/A</b>", "Não há servidor; o disparo de cue na tela só "
     "aparece para o publicador (<code>_publicador</code>) e a autoridade/pareamento seguem no "
     "transporte/band_link; o seguidor só responde ACK. A telemetria FOH é local."),
    ("3. IDOR / caminho", "<b>OK</b>", "<code>definir_campos_da_obra</code> e <code>dados_da_obra</code> "
     "usam <code>id_de_arquivo</code>; o id da nova versão é slug/único e <code>salvarNaBiblioteca</code> "
     "valida o id; campos do pacote de agenda não viram caminho."),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo, token ou log novo; metadados e cues não guardam "
     "credencial; o gitleaks e o gate de segurança seguem verdes."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Cue em enum fechado com tipos checados; metadados "
     "novos em linha única (quebra/controle viram espaço); JSON/serde do pacote e ChordPro "
     "escapado pelo writer; a UI só usa widgets de texto."),
]

RECOMENDACOES = [
    ("P3", "—", "Quando <code>editar_obra</code> for tocado de novo, aplicar o mesmo "
     "<code>metadado_em_linha</code> aos campos antigos (título/artista/álbum) por consistência; o "
     "caminho novo já está coberto."),
    ("P3", "—", "As provas físicas (F4.1/F3.2/F4.4) e a captura real de áudio no palco seguem "
     "pendentes de aparelho/rede; não há achado de segurança nesta entrega."),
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
            "O escopo são as entregas recentes de <b>palco, acervo e agenda</b>: E-006 F1.1/F1.2 "
            "(setlist operacional, leitura de capo/BPM/compasso, transposição pelo círculo de "
            "quintas), F3.2/F3.3/F4.1/F4.4 (cues com ACK, regência/failover, monitor de projeção, "
            "telemetria FOH), E-007 A2 (idioma/adaptador/obra original e fluxo Nova versão), "
            "E-012 B1 (visão “você toca” e filtro) e S2/F3.1 (portão de deriva). Toca a <b>ponte "
            "FFI</b> (<code>definir_campos_da_obra</code>, <code>DadosDaObra</code>, campos "
            "<code>language</code>), a projeção/palco e a persistência de metadados. As cinco "
            "categorias foram mapeadas à stack local-first: <b>(1) publicação</b> → nenhuma "
            "exportação nova; <b>(2) permissão no cliente</b> → sem servidor, publicador/segredo "
            "seguem no transporte e o disparo de cue só existe para o publicador; <b>(3) IDOR</b> "
            "→ todo id de obra passa por <code>id_de_arquivo</code>/slug único; <b>(4) segredos</b> "
            "→ nenhum novo; <b>(5) entrada sem tratamento</b> → cue em enum fechado, metadados em "
            "linha única e JSON estrito. Todo achado foi conferido no código real."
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
            "<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> A revisão "
            "encontrou uma fraqueza de robustez nos metadados novos (quebra de linha poderia virar "
            "diretiva ChordPro) e ela foi <b>endurecida na própria entrega</b> com "
            "<code>metadado_em_linha</code> no Rust e a mesma regra no fluxo Dart; o teste de "
            "regressão grava uma tentativa de injeção e confere que o arquivo relido tem uma única "
            "diretiva <code>{title:</code>. O id da ponte é contido, o cue é enum fechado e não há "
            "segredo, caminho, permissão ou publicação novos."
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
            "<b>Núcleo Rust:</b> <code>cargo test --workspace</code> verde (<code>kentron_ffi</code> "
            "273 verdes, 1 ignorado), com <code>campos_da_versao_guardam_idioma_adaptador_e_obra_original</code> "
            "(inclui a tentativa de quebra de linha), o round-trip do pacote de agenda e os testes de "
            "<code>stage_clock</code> (19 unitários + 5 do binário). <b>App:</b> <code>flutter test</code> "
            "<b>1196 verdes (6 pulados)</b>, com <code>cues_na_leitura_test.dart</code>, "
            "<code>sessao_mesh_test.dart</code> (cue/ACK), <code>monitor_de_projecao_page_test.dart</code> "
            "(telemetria FOH com abstenção), <code>leitura_do_evento_test.dart</code> (capo/BPM/compasso), "
            "<code>library_page_test.dart</code> (obra derivada) e <code>evento_da_agenda_page_test.dart</code> "
            "(“você toca”); <code>flutter analyze</code>, <code>check_arb.py</code>, "
            "<code>verificar_l10n.py</code>, <code>verificar_refs.py</code> e <code>verificar_adr.py</code> "
            "verdes; <code>tools/auditoria_seguranca.py</code> com 0 bloqueantes e 0 avisos. <b>Limites "
            "declarados:</b> provas físicas de F4.1/F3.2/F4.4, captura real de áudio no palco e as "
            "redes do ensaio (S2) seguem dependentes do dono/aparelho; F4.2 bilíngue foi migrada para "
            "E-013 (pós-V1) e está fora desta entrega."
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
