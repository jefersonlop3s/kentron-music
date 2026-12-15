#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Enviar a cifra à banda** (ADR-0039).

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-15-enviar-a-cifra-a-banda.py

Saída: docs/audit/2026-12-15-enviar-a-cifra-a-banda.pdf

Escopo: a caixa de cifras da âncora e a conversa cifrada com ela (`cifras_da_banda.dart`, `pareamento_da_banda.dart`,
`transporte_da_banda.dart`), o aplicador que grava na biblioteca (`cifras_recebidas.dart`), o sincronizador e a função da
banda no app (`cifras_sincronizadas.dart`, `banda_no_app.dart`) e as telas (`enviar_a_banda.dart`, a leitura, o editor
da agenda e a tela Banda). **Esta entrega não muda o Rust nem a ponte** (`git diff main..HEAD -- crates` vazio). Ficam
**fora**: o Bluetooth, oito aparelhos físicos, o Wi-Fi com ponto de acesso, a câmera lendo o QR e a revisão nativa das
traduções; **e o aceite da ADR-0039 pelo dono, que segue pendente**.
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
SAIDA = AQUI / "2026-12-15-enviar-a-cifra-a-banda.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-15"
ESCOPO = "Enviar a cifra à banda (ADR-0039)"
ESCOPO_RODAPE = "Enviar a cifra à banda"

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
    "DART": "639",
    "PULADOS": "5",
    "NOVOS": "93",
    "MUT": "81",
}

# Achado interno, corrigido antes de entregar: (id, severidade, onde, o que mudou e como foi provado)
CORRIGIDOS = [
    ("N-16", "baixa",
     "cifras_da_banda.dart (CaixaDeCifras.id) · cifras_sincronizadas.dart (SincronizadorDeCifras)",
     "<b>Cursor preso numa caixa nova (fechado no desenho).</b> A numeração da caixa só cresce, "
     "mas quando o sucessor assume a banda a âncora nova tem <i>outra</i> caixa, vazia, com a numeração de volta em 1. "
     "O músico que guardou o cursor 50 pediria 'o que veio depois do 50' e <b>perderia em silêncio</b> tudo o que a caixa "
     "nova recebesse até passar de 50. <b>Agora:</b> cada caixa tem uma identidade, a lista a carrega, e o sincronizador, ao "
     "ver outra caixa, recomeça do zero (o que já entrou volta como 'igual'). <b>Provado:</b> um teste com a caixa trocada "
     "no meio e a mutação que desliga a comparação."),
]

# Em aberto: (id, severidade, onde, descrição)
ACHADOS = [
    ("N-17", "baixa", "cifras_da_banda.dart (CaixaDeCifras.guardar)",
     "<b>Um músico aprovado enche a caixa e expulsa o que os outros mandaram.</b> A caixa guarda no máximo 64 entradas e "
     "512 KiB e, ao passar, descarta as mais antigas; não há cota por autor. Quem já foi aprovado pelo líder manda 64 ids "
     "diferentes e as cifras dos outros saem antes de serem buscadas. <b>Condição:</b> um músico aprovado malicioso ou "
     "com o aparelho tomado. <b>Impacto:</b> perda de função (os outros reenviam), sem perda de dado nem de chave. O "
     "líder pode removê-lo."),
    ("N-18", "baixa", "cifras_recebidas.dart (AplicadorDeCifras._aplicarObra)",
     "<b>A obra nova de um músico entra sozinha na biblioteca de todos.</b> É o ponto 3 que a ADR-0039 deixa para o dono "
     "(entrar sozinha ou esperar um 'aceitar'). Hoje entra: o texto é validado (12 KiB, sem NUL, ChordPro que o núcleo "
     "aceita) e nunca troca uma obra que o aparelho já tem, mas o conteúdo indesejado ou sem licença que um membro "
     "mandar fica na biblioteca de todos, até 64 por caixa. Sair da banda não apaga o que já chegou. <b>Não executa "
     "nada:</b> é texto exibido como texto."),
    ("N-19", "informativa", "banda_no_app.dart (remover) · cifras_da_banda.dart",
     "<b>Remover um músico não tira da caixa o que ele mandou.</b> As entradas dele seguem sendo servidas a quem buscar, "
     "até a caixa girar ou a âncora reiniciar (a caixa é só de memória). Quem já aplicou já tem a cópia."),
    ("N-20", "informativa", "pareamento_da_banda.dart (modoDeCifra = 0xC1)",
     "<b>Análise de tráfego.</b> Quem escuta a rede local vê o byte de modo (0xC1), que vai sozinho num quadro, e o tamanho dos quadros: distingue uma "
     "conversa de cifras de uma de pareamento, e estima o tamanho da cifra. O conteúdo e o autor seguem cifrados "
     "por par. O modo de cópia que já existia tem o mesmo traço."),
]

FORTES = [
    "<b>O autor é a chave autenticada, não uma alegação.</b> O pedido chega selado pela chave do par e a âncora o abre "
    "com <code>abrir</code>; o autor que a caixa guarda é o membro que selou. Um teste com a ponte real confere, do lado do líder, "
    "que a cifra do músico traz a chave dele.",
    "<b>Quem não é membro não fala com a caixa.</b> A conexão do intruso é fechada sem resposta e conta para a quarentena "
    "(8 falhas na janela de 60 s põem o endereço em quarentena por 60 s); o músico removido recebe <code>ErroDePareamento</code> e a caixa não muda. "
    "Os dois estão em <code>cifras_pela_ancora_test.dart</code>, com soquete TCP de verdade.",
    "<b>O limite vale nas duas pontas.</b> O membro recusa localmente o que a caixa recusaria (o texto grande demais nem abre a conexão); "
    "a âncora recusa de novo se o membro não recusou; o aparelho que recebe confere mais uma vez. O texto vai até 12 KiB e o "
    "pior formato dele no quadro da conversa (aspas e quebras dobram no JSON) tem de caber em 15 KiB. Id fora de "
    "<code>^[A-Za-z0-9][A-Za-z0-9._-]{0,95}$</code> (<code>../fora</code>, <code>/</code>, <code>.oculto</code>, com espaço) é recusado antes de tocar o disco: testado com a ponte real.",
    "<b>Nada é trocado em silêncio.</b> Obra igual não faz nada; obra diferente fica retida e a biblioteca não é tocada; "
    "evento com outro conteúdo para o mesmo id também fica retido. Há teste para cada um e mutação para cada regra.",
    "<b>O portão de publicação segue fechado na cópia que chega.</b> A cifra de escopo <code>grupo</code> recebida mantém a origem "
    "e o escopo byte a byte, e <code>podePublicar</code> continua a recusando (<code>cifras_recebidas_test.dart</code>, núcleo real). O escopo "
    "<code>grupo</code> quer dizer 'privado do grupo', e a banda é o grupo.",
    "<b>Sem segredo novo.</b> A caixa guarda só a chave <i>pública</i> do autor; as linhas que a entrega adicionou em <code>apps/kentron_app/lib</code> "
    "não têm <code>print</code> nem <code>debugPrint</code>; nenhuma função nova na ponte (<code>git diff main..HEAD -- crates</code> vazio).",
    "<b>O evento é lido com rigor.</b> O <code>id</code> do texto tem de ser o da entrada, o conteúdo tem de ser um objeto JSON, e um evento "
    "que aponta para obra de id estranho é recusado antes de qualquer gravação; o que aponta para obra que falta espera, não grava pela metade.",
    "<b>Backup e Restaurar ficaram como estavam</b> (pedido do dono): nenhum arquivo de código deles mudou; a ADR-0034 ganhou só uma nota que remete à ADR-0039. O envio é uma função à parte.",
]

RECOMENDACOES = [
    ("P1", "ADR-0039", "O dono decide os cinco pontos da ADR (entre eles N-18: entrar sozinha ou 'aceitar') antes de qualquer testador."),
    ("P2", "N-17 · N-19", "Cota por autor na caixa e limpeza das entradas de quem é removido."),
    ("P3", "N-4", "Provar o enviar à banda em aparelhos físicos (iOS e Android), com a banda inteira."),
    ("P3", "N-20", "Aceitar, ou preencher os quadros até um tamanho fixo se o dono quiser esconder o tamanho da cifra."),
]

ISSUES = [
    ("1", "[Segurança] Cota por autor na caixa de cifras e limpeza ao remover um músico (N-17, N-19)",
     "security, severidade:baixa",
     "Um músico aprovado enche a caixa (64 entradas) e expulsa as dos outros; remover o músico não tira o que ele mandou da caixa.",
     "apps/kentron_app/lib/src/stage/cifras_da_banda.dart (CaixaDeCifras.guardar) · banda_no_app.dart (remover)",
     "Perda de função para os outros músicos e conteúdo de quem foi removido ainda servido, até a caixa girar.",
     "Limitar a fração da caixa por autor e apagar as entradas do autor quando o líder o remove.",
     ["Um autor não ocupa mais do que a sua cota.", "Remover o músico apaga as entradas dele da caixa.",
      "Testes com a ponte real e mutação para as duas regras."]),
    ("2", "[Segurança] Decidir se a obra nova entra sozinha na biblioteca de todos (N-18)",
     "security, severidade:baixa",
     "A obra nova de um músico aprovado entra na biblioteca de todos sem pedir; sair da banda não apaga o que chegou.",
     "apps/kentron_app/lib/src/stage/cifras_recebidas.dart (_aplicarObra)",
     "Conteúdo indesejado ou sem licença fica na biblioteca de todos, até 64 por caixa.",
     "O dono decide entre entrar sozinha e esperar um 'aceitar' por obra; se for 'aceitar', a obra nova passa a ficar retida como a diferente.",
     ["Decisão registrada na ADR-0039.", "Se 'aceitar': a obra nova só entra depois do toque do músico, com teste."]),
    ("3", "[Segurança] Provar o enviar à banda em aparelhos físicos",
     "security, severidade:informativa",
     "A prova é de testes com a ponte real e soquetes no loopback; falta aparelho físico, Wi-Fi com ponto de acesso e a banda inteira.",
     "apps/kentron_app/lib/src/stage/cifras_sincronizadas.dart · enviar_a_banda.dart",
     "O comportamento entre aparelhos reais, com latência e perda, segue sem prova.",
     "Rodar o roteiro do ensaio (docs/runbooks/2026-12-15-ensaio-do-alpha-da-banda.md), linhas 5 e 6.",
     ["Cifra e evento enviados chegam em iOS e Android.", "A cifra retida não é trocada em aparelho real."]),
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
            "Esta entrega deixa um músico mandar uma cifra, ou um evento com as cifras dele, aos outros músicos da banda: "
            "uma caixa na memória da âncora, a conversa cifrada do par com ela, o aplicador que grava na biblioteca de "
            "quem recebe, o sincronizador e as telas. <b>Não muda o Rust nem a ponte.</b> A stack é local-first, sem "
            "servidor; as cinco categorias foram mapeadas assim: <b>(1)</b> fronteira de publicação (a cifra com letra "
            "circula entre aparelhos), <b>(2)</b> papéis (quem fala com a caixa), <b>(3)</b> acesso por caminho/id (o "
            "id da obra vira nome de pasta), <b>(4)</b> segredos, <b>(5)</b> entrada sem tratamento (o texto e o JSON "
            "que vêm de outro músico). Todo achado foi conferido no código; o que cabia foi provado por um teste que "
            "reprova com a regra desligada. <b>A ADR-0039 está proposta e o dono ainda não a aceitou:</b> este "
            "relatório audita o que foi construído, não decide a postura."
        ),
        Paragraph("Resumo executivo", SECAO),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta entrega")]]
            + [[chip(s), c(str(por_sev.get(s, 0))), c(str(corrigidos.get(s, 0)))]
               for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p(
            "<b>Nenhum achado crítico, alto ou médio.</b> O desenho resiste ao que mais preocupa numa função assim: o "
            "autor é a chave autenticada (não dá para forjar o remetente), quem não é membro não fala com a caixa, o "
            "limite vale nas duas pontas, o id nunca vira caminho fora da pasta e o aparelho nunca troca em silêncio o que "
            "já tem. Os dois achados de severidade baixa dependem de um <b>músico já aprovado pelo líder</b>: ele "
            "enche a caixa e expulsa as cifras dos outros (N-17), e a obra nova que ele manda entra na biblioteca de "
            "todos sem pedir (N-18, que é o ponto 3 da ADR e do dono). Um achado do próprio desenho (o cursor preso numa "
            "caixa nova) foi corrigido antes de entregar. <b>Não provado:</b> aparelho físico, Wi-Fi com ponto de "
            "acesso e a banda inteira; o aceite do dono."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>OK, com N-18</b>"),
                 c("O conteúdo circula só na banda fechada, por ato do músico, e o portão de publicação pública segue "
                   "fechado na cópia recebida (teste com o núcleo real). O Backup e o Restaurar não mudaram. A mudança "
                   "de postura em relação à ADR-0034 é da ADR-0039, ainda sem aceite.")],
                [c("2. Permissão no cliente"), c("<b>OK, com N-17 e N-19</b>"),
                 c("Só membro aprovado fala com a caixa; o autor é a chave autenticada; a âncora decide, não a tela. "
                   "Qualquer membro pode enviar (ponto 4 da ADR; a ADR-0038 pode restringir depois).")],
                [c("3. IDOR / caminho"), c("<b>OK</b>"),
                 c("Nenhuma função nova na ponte. O id é validado pela caixa, de novo pelo aparelho que recebe, e pelo "
                   "núcleo; barra, ponto na frente e espaço nunca chegam ao disco (teste com a ponte real).")],
                [c("4. Segredos"), c("<b>OK</b>"),
                 c("A caixa guarda só a chave pública do autor; o código novo não escreve em log; as chaves seguem no cofre do sistema.")],
                [c("5. Entrada sem tratamento"), c("<b>OK</b>"),
                 c("Texto de até 12 KiB, sem NUL e que o núcleo aceita como ChordPro (senão nada é criado); JSON do "
                   "evento com <code>id</code> e forma conferidos; a tela mostra o texto como texto. Não há saída nova: a cifra recebida é uma obra "
                   "da biblioteca como as outras e a exportação segue o caminho que já tinha (<b>não reauditado aqui</b>).")],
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
            f"Testes novos desta entrega: <b>{N['NOVOS']}</b>, com a ponte real, soquetes TCP de verdade no loopback e uma "
            f"biblioteca temporária; o app tem <b>{N['DART']}</b> testes no total (mais {N['PULADOS']} opt-in de telas em "
            "retrato, pulados como antes). <code>flutter analyze</code> sem achados; o gate de l10n e o de referências "
            f"em dia. <b>{N['MUT']} mutações novas</b> (<code>tools/mutacoes_transporte_da_banda.py</code>, grupos "
            "<code>cifras</code>, <code>recebidas</code>, <code>sincronizadas</code> e <code>envio_telas</code>): cada "
            "uma desliga uma regra, roda os testes e exige reprovação por asserção (erro de compilação não conta), com "
            "o arquivo restaurado por hash; todas pegas na rodada final. Três mutações não compilaram na primeira rodada e foram "
            "refeitas até reprovar por asserção. Os testes de duas pontas usam o aparelho do líder e o do músico dentro do "
            "mesmo processo, em loopback."
        ),
        Paragraph("Em aparelho (simulador, emulador e físico)", SECAO),
        p(
            "<b>Não rodou nesta entrega.</b> Nenhum simulador, emulador ou aparelho físico foi ligado: o que cobre a função "
            "são os testes com a ponte real e os soquetes no loopback. O roteiro do ensaio "
            "(<code>docs/runbooks/2026-12-15-ensaio-do-alpha-da-banda.md</code>) tem as linhas 5 e 6 para isso."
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
