#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Compasso: prévia com click, seletor de seis compassos e registro local das escolhas**.

Rode num venv isolado (só `reportlab`, e `pymupdf` para conferir o texto):

    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-19-compasso-previa-e-registro.py

Saída: docs/audit/2026-12-19-compasso-previa-e-registro.pdf

Escopo: uma função nova da ponte (`previa_de_compasso`, em `crates/kentron_ffi/src/bridge.rs`), que lê um áudio
escolhido pelo usuário e grava um WAV em `<base_dir>/previas/<id>.wav`; quatro campos numéricos novos no DTO
`CompassoResumo` (`margem`, `confianca`, `margem_dobra`, `inicio_s`); o registro local opt-in das escolhas de compasso
(`apps/kentron_app/lib/src/stage/registro_de_compasso.dart`, arquivo `<raiz>/feedback/compasso.jsonl`); e o seletor de seis
compassos. Ficam **fora**: o motor de leitura (`mir_engine` não foi tocado), o som no aparelho e a revisão nativa das traduções.
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.pdfbase.pdfmetrics import stringWidth
from reportlab.platypus import PageBreak, Paragraph, Preformatted, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-19-compasso-previa-e-registro.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-19"
ESCOPO = "Compasso: prévia com click, seletor de seis compassos e registro local das escolhas"
ESCOPO_RODAPE = "Compasso: prévia e registro"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
    "ponto forte": "#059669",
    "retratado": "#7C3AED",
}

estilos = getSampleStyleSheet()
TITULO = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=17, leading=21)
SUBTITULO = ParagraphStyle("subtitulo", parent=estilos["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
SECAO = ParagraphStyle("secao", parent=estilos["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
CORPO = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
CELULA = ParagraphStyle("celula", parent=estilos["BodyText"], fontSize=8.5, leading=11)
CELULA_B = ParagraphStyle("celula_b", parent=CELULA, fontName="Helvetica-Bold", textColor=colors.white)
# `leftIndent=0`: o `Code` do reportlab recua 36 pt e as linhas de 98 caracteres passariam da margem.
ISSUE = ParagraphStyle("issue", parent=estilos["Code"], fontSize=7.8, leading=10, leftIndent=0)


def p(t: str) -> Paragraph:
    return Paragraph(t, CORPO)


def c(t: str) -> Paragraph:
    return Paragraph(t, CELULA)


def cb(t: str) -> Paragraph:
    return Paragraph(t, CELULA_B)


def chip(sev: str) -> Paragraph:
    return Paragraph(f'<font color="{COR[sev]}"><b>{sev.upper()}</b></font>', CELULA)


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



# Números que só se sabem depois dos portões; o gerador recusa rodar com marcador solto.
N = {
    "FFI_TOTAL": "229",
    "RUST_TOTAL": "819",
    "DART": "1023",
    "PULADOS": "6",
    "MUT_REGISTRO": "25",
    "MUT_PREVIA": "17",
}

# Achado corrigido antes de entregar: (id, severidade, onde, o que mudou e como foi provado)
CORRIGIDOS = [
    ("—", "informativa", "—",
     "Nenhum achado de segurança foi corrigido nesta entrega: nada do que já existia foi encontrado em falta. Os dois escapes "
     "das baterias de mutação (uma mutação que não compilava e um teste cujo dado era sempre zero) eram falhas do <b>teste</b>, "
     "não do código, e foram fechados antes de entregar."),
]

# Em aberto: (id, severidade, onde, descrição)
ACHADOS = [
    ("N-29", "informativa", "crates/kentron_ffi/src/bridge.rs (previa_de_compasso) · apps/kentron_app/lib/src/stage/previa_de_compasso.dart",
     "<b>A prévia deixa no disco até 30 s do áudio do usuário misturados com o click.</b> O arquivo é "
     "<code>&lt;base&gt;/previas/previa.wav</code>, regravado a cada uso e nunca apagado. <b>Não sai do aparelho:</b> a pasta "
     "<code>previas/</code> não tem <code>meta.json</code> nem <code>song.cho</code>, então o Backup não a considera obra "
     "(<code>backup.rs</code>, <code>selecionar</code>), e nada a publica nem a projeta. <b>Impacto:</b> um trecho de música de "
     "terceiros fica no disco local do próprio usuário (a regra do projeto é que conteúdo de terceiro não sai do dispositivo; "
     "ele não sai). Não apaguei ao fechar a tela."),
    ("N-30", "informativa", "apps/kentron_app/lib/src/stage/registro_de_compasso.dart",
     "<b>O registro de escolhas guarda o hash do áudio</b> (sha256 do arquivo). É um identificador estável da gravação, mas fica "
     "só neste aparelho, <b>desligado por padrão</b>, sem nome nem caminho do arquivo, fora da biblioteca (o Backup não o leva), "
     "sem rede, e o usuário o apaga em Ajustes. O hash é o que liga a decisão à análise; sem ele a linha perde o sentido."),
    ("N-31", "informativa", "crates/kentron_ffi/src/bridge.rs (previa_de_compasso)",
     "<b>O caminho do áudio de entrada não é contido numa pasta</b>: a função lê o arquivo que o app manda. É o mesmo padrão de "
     "<code>cifra_com_grade</code> e da análise (o caminho vem do seletor de arquivos do próprio usuário). O que é <b>escrito</b> "
     "é contido: o <code>id</code> passa por <code>id_de_arquivo</code> na primeira linha e o destino é sempre "
     "<code>&lt;base_dir&gt;/previas/&lt;id&gt;.wav</code>."),
]

FORTES = [
    "<b>O <code>id</code> é a primeira linha de <code>previa_de_compasso</code></b> (<code>id_de_arquivo</code>); o teste chama a "
    "função com <code>../fora</code> e confere que recusa, e a mutação que tira essa linha é pega por asserção.",
    "<b>A prévia usa a mesma conta da grade que a cifra terá</b> (<code>barra_do_compasso</code>, compartilhada com "
    "<code>forcar_compasso</code>): não há duas fórmulas que possam divergir. Compasso inválido, numerador zero, andamento "
    "ausente, início depois do fim e arquivo ausente recusam, cada um com teste.",
    "<b>O motor não foi tocado</b>: <code>git diff main -- crates/mir_engine</code> vazio. Os compassos novos do seletor "
    "(<code>2/4</code>, <code>5/4</code>, <code>12/8</code>) só valem como <b>escolha do músico</b>, pelo caminho que já existia "
    "(<code>forcar_compasso</code>); a leitura automática não muda.",
    "<b>O registro é opt-in e local por construção</b>: desligado por padrão (mutação pega), sem rede, sem nome nem caminho do "
    "arquivo (teste lê o texto gravado), fora da biblioteca, apagável, e falha de disco devolve falso em vez de estourar ou "
    "derrubar a geração da cifra.",
    "<b>Sem segredo novo.</b> Nenhuma chave, token ou credencial entra no código, nos testes ou no registro.",
]

RECOMENDACOES = [
    ("P1", "N-29", "Apagar <code>previas/previa.wav</code> ao parar a prévia e ao fechar a tela, se o app for a um aparelho compartilhado."),
    ("P2", "N-30", "Se um dia o registro sair do aparelho (exportar para calibrar), pedir consentimento próprio e trocar o hash por um identificador sem ligação com o arquivo."),
    ("P3", "N-31", "Manter o padrão: o caminho de entrada vem sempre do seletor de arquivos; não aceitar caminho de fonte externa."),
]

ISSUES = [
    ("1", "[Segurança] Apagar o arquivo da prévia do compasso ao parar e ao fechar a tela (N-29)",
     "security, severidade:informativa",
     "A prévia deixa até 30 s do áudio do usuário em <base>/previas/previa.wav, sem apagar.",
     "crates/kentron_ffi/src/bridge.rs (previa_de_compasso) · apps/kentron_app/lib/src/stage/previa_de_compasso.dart",
     "Um trecho de música de terceiros permanece no disco local até a próxima prévia.",
     "Apagar o arquivo ao parar a prévia e ao descartar a tela.",
     ["Depois de parar, o arquivo não existe.", "Teste com a ponte real e mutação para a remoção."]),
]


def _checar_rodape() -> None:
    texto = f"{TITULO_RELATORIO} · {ESCOPO_RODAPE}"
    largura = stringWidth(texto, "Helvetica", 7.5)
    disponivel = A4[0] - 4 * cm - stringWidth("página 99", "Helvetica", 7.5) - 12
    assert largura <= disponivel, f"rodapé de {largura:.0f} pt não cabe em {disponivel:.0f} pt"


def _conferir_pdf() -> None:
    """O `Paragraph` do reportlab não lê markdown: acento grave e tag crua aparecem no papel."""
    try:
        import pymupdf  # existe só no venv de auditoria que o instalou
    except ImportError:
        print("aviso: sem pymupdf; o texto do PDF não foi conferido")
        return
    texto = "".join(pagina.get_text() for pagina in pymupdf.open(SAIDA))
    for residuo in ("`", "<b>", "</b>", "<i>", "</i>", "<code>", "</code>", "@@"):
        assert residuo not in texto, f"resíduo de marcação no PDF: {residuo!r}"


def build() -> None:
    _checar_rodape()
    soltos = [k for k, v in N.items() if "@@" in v]
    assert not soltos, f"números sem preencher: {soltos}"
    doc = SimpleDocTemplate(
        str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm,
        title=f"{TITULO_RELATORIO} — {ESCOPO}", author=PROJETO,
    )

    def rodape(canvas, d):
        canvas.saveState()
        canvas.setFont("Helvetica", 7.5)
        canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO_RELATORIO} · {ESCOPO_RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    por_sev: dict[str, int] = {}
    for _, sev, _, _ in ACHADOS:
        por_sev[sev] = por_sev.get(sev, 0) + 1
    corrigidos: dict[str, int] = {}
    for _, sev, _, _ in CORRIGIDOS:
        corrigidos[sev] = corrigidos.get(sev, 0) + 1

    h = [
        Paragraph(TITULO_RELATORIO, TITULO),
        Paragraph(f"{ESCOPO} · {DATA}", SUBTITULO),
        Spacer(1, 8),
        Paragraph("Escopo e nota metodológica", SECAO),
        p(
            "Esta entrega fecha o que sobrou do compasso na tela de importação: o seletor passa a oferecer <code>2/4</code>, "
            "<code>3/4</code>, <code>4/4</code>, <code>5/4</code>, <code>6/8</code> e <code>12/8</code>; cada alternativa do cartão "
            "ganha uma <b>prévia com o click</b>; e um <b>registro local opt-in</b> guarda o que o motor mostrou e o que o músico "
            "escolheu. <b>Toca a ponte FFI</b> (uma função nova que lê um áudio e grava um WAV), então a auditoria é completa. A stack é "
            "local-first, sem servidor; as cinco categorias foram mapeadas assim: <b>(1)</b> fronteira de publicação (nada novo sai "
            "do aparelho: a prévia e o registro são locais e o Backup não os leva), <b>(2)</b> papéis (não há; N/A), <b>(3)</b> acesso "
            "por caminho/id (<code>previa_de_compasso</code>), <b>(4)</b> segredos, <b>(5)</b> entrada sem tratamento (o nome do "
            "compasso, o andamento, o início e o <code>id</code>). Todo achado foi conferido no código; o que cabia foi provado por um teste "
            "que reprova com a regra desligada."
        ),
        Paragraph("Resumo executivo", SECAO),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta entrega")]]
            + [[chip(s), c(str(por_sev.get(s, 0))), c("0")]
               for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p(
            "<b>Nenhum achado crítico, alto, médio ou baixo.</b> Ficam três informativos, todos locais ao aparelho do próprio usuário. "
            "<b>Não provado:</b> o som no aparelho (o <code>just_audio</code> real não foi aberto), a aparência da seção em Ajustes e dos "
            "botões de ouvir, e o limite de 30 s da duração da prévia (a função o aplica, mas nenhum teste o exercita)."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>OK</b>"),
                 c("Nada novo é publicado ou projetado. <code>previas/</code> e <code>feedback/</code> ficam fora do que o Backup considera obra.")],
                [c("2. Permissão no cliente"), c("<b>N/A</b>"),
                 c("Não há papéis no app local; a prévia e o registro são do próprio usuário.")],
                [c("3. IDOR / caminho"), c("<b>OK, com N-31</b>"),
                 c("<code>id_de_arquivo</code> na primeira linha da função nova, com teste de <code>../fora</code> e mutação pega; "
                   "o destino é sempre <code>&lt;base_dir&gt;/previas/&lt;id&gt;.wav</code>.")],
                [c("4. Segredos"), c("<b>OK</b>"),
                 c("Sem chave, token nem log novo. O hash do áudio no registro não é segredo (N-30).")],
                [c("5. Entrada sem tratamento"), c("<b>OK</b>"),
                 c("Compasso: dois inteiros positivos ou recusa. Andamento zero ou negativo: recusa. Início além do fim: recusa. "
                   "Duração presa a 1–30 s.")],
            ],
            [3.6 * cm, 3.0 * cm, 10.4 * cm],
        ),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Corrigido nesta entrega", SECAO),
        tabela(
            [[cb("id"), cb("era"), cb("onde"), cb("o que mudou e como foi provado")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in CORRIGIDOS],
            [1.4 * cm, 2.2 * cm, 3.6 * cm, 9.8 * cm],
        ),
        Paragraph("Achados em aberto", SECAO),
        tabela(
            [[cb("id"), cb("severidade"), cb("arquivo:linha"), cb("descrição")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in ACHADOS],
            [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm],
        ),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela(
            [[cb("prioridade"), cb("achado"), cb("ação")]] + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 3.0 * cm, 12.0 * cm],
        ),
        Paragraph("Método e evidência", SECAO),
        p(
            f"<code>kentron_ffi</code> tem <b>{N['FFI_TOTAL']}</b> testes na biblioteca e o conjunto Rust (<code>kentron_ffi</code>, "
            f"<code>mir_engine</code>, <code>notation_bundle</code>) <b>{N['RUST_TOTAL']}</b>, todos verdes; o app tem <b>{N['DART']}</b> "
            f"(mais {N['PULADOS']} opt-in de telas em retrato, pulados como antes). <code>flutter analyze</code> sem achados. <b>Mutações:</b> "
            f"<b>{N['MUT_REGISTRO']}</b> no registro (<code>tools/mutacoes_registro_de_compasso.py</code>) e <b>{N['MUT_PREVIA']}</b> na prévia e "
            "no seletor (<code>tools/mutacoes_previa_de_compasso.py</code>); cada uma desliga uma regra, roda os testes e exige "
            "reprovação por asserção (erro de compilação não conta), com o arquivo restaurado por hash e a suíte verde depois. "
            "O wasm foi reconstruído e a prova de fumaça em Chromium (<code>scripts/e2e-web.sh</code>) passou com <code>falhas: []</code>."
        ),
        Paragraph("Em aparelho (simulador, emulador e físico)", SECAO),
        p(
            "<b>Não rodou nesta entrega.</b> Nenhum simulador, emulador ou aparelho foi ligado. A prévia é provada pelo conteúdo do WAV "
            "(onde há tique em 3/4, 6/8 e 12/8) e pela fiação da tela com um dublê do tocador; <b>ninguém ouviu</b> o resultado."
        ),
        PageBreak(),
        Paragraph("ISSUES PARA O GITHUB", SECAO),
    ]
    for n, titulo, labels, problema, evid, impacto, correcao, criterios in ISSUES:
        corpo = (
            f"--- ISSUE {n} ---\nTítulo: {titulo}\nLabels: {labels}\n\n"
            f"Problema: {problema}\nEvidência: {evid}\nImpacto: {impacto}\nCorreção: {correcao}\n"
            "Critérios de aceite:\n" + "\n".join(f"- [ ] {k}" for k in criterios) + f"\n--- FIM ISSUE {n} ---"
        )
        h.append(Preformatted(_quebrar(corpo, 98), ISSUE))
        if n != ISSUES[-1][0]:
            h.append(Spacer(1, 8))
    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    _conferir_pdf()
    print(f"ok: {SAIDA}")


def _quebrar(texto: str, largura: int) -> str:
    saida = []
    for linha in texto.split("\n"):
        while len(linha) > largura:
            corte = linha.rfind(" ", 0, largura)
            corte = corte if corte > 0 else largura
            saida.append(linha[:corte])
            linha = "  " + linha[corte:].lstrip()
        saida.append(linha)
    return "\n".join(saida)


if __name__ == "__main__":
    build()
