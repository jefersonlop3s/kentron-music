#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Histórico de revisões da cifra: a ponte e os escritores**
(ADR-0040, fatia 2).

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-15-historico-de-revisoes-da-cifra.py

Saída: docs/audit/2026-12-15-historico-de-revisoes-da-cifra.pdf

Escopo: o módulo novo da ponte (`crates/kentron_ffi/src/revisoes.rs`: cinco funções públicas que recebem `id` e `rev`
e quatro tipos), os cinco escritores de cifra de `bridge.rs` que passaram a gravar pela operação única (colar e importar,
o texto do editor, o MusicXML, a cifra da análise e o ajuste da obra), a regra nova de restauração de uma obra com
histórico em `backup.rs`, e o núcleo (`notation_bundle`) no que a fatia 2 acrescentou. No app só mudou a origem que as
telas passam ao escritor. Ficam **fora**: as telas do histórico (fatia 3), a banda (fatia 4), a restauração
em aparelho novo de ponta a ponta (achado N-23), aparelhos físicos e a revisão nativa das traduções.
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
SAIDA = AQUI / "2026-12-15-historico-de-revisoes-da-cifra.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-15"
ESCOPO = "Histórico de revisões da cifra: a ponte e os escritores (ADR-0040, fatia 2)"
ESCOPO_RODAPE = "Histórico de revisões da cifra"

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
    "FFI_TOTAL": "176",
    "FFI_NOVOS": "28",
    "NUCLEO": "63",
    "DART": "703",
    "PULADOS": "5",
    "MUT_NUCLEO": "91",
    "MUT_PONTE": "51",
    "CUSTO": "313 obras de ~2 KB levam 14,5 ms para abrir sem histórico, 76 ms com 5 revisões por obra e 211 ms com 20 "
             "(14,6 vezes), e o disco vai de 0,8 a 16,4 MiB. É o pior caso (toda obra no limite) e <b>não é um celular</b>; "
             "cada escritor relê a biblioteca inteira, então cada salvar paga essa leitura.",
}

# Achado interno, corrigido antes de entregar: (id, severidade, onde, o que mudou e como foi provado)
CORRIGIDOS = [
    ("N-21", "média",
     "crates/kentron_ffi/src/backup.rs:782 (arquivo_do_historico) · :805 (aplicar)",
     "<b>Restaurar só parte de uma obra com histórico deixava a biblioteca inteira ilegível.</b> A restauração pergunta "
     "por <i>arquivo</i>, e agora <code>meta.json</code> (a lista das revisões e a que está em uso), <code>song.cho</code> "
     "(o texto dela) e <code>revisoes/*</code> só fazem sentido juntos. Medido por uma sonda antes de corrigir: com um backup de "
     "duas revisões e o aparelho já com a terceira, marcar só o <code>meta.json</code> produzia "
     "<i>song.cho is not the text of any revision</i> e, como a biblioteca é lida de uma vez "
     "(<code>bundle_store.rs</code>, <code>load_library</code>), <b>nenhuma obra abria</b>. <b>Agora:</b> marcar um dos "
     "três leva os que diferem dos outros, quando a obra tem histórico de qualquer um dos lados; partitura e tablaturas "
     "seguem por conta própria, e a obra sem histórico segue arquivo a arquivo como antes. <b>Provado:</b> oito testes "
     "novos (os dois sentidos do meta e do song.cho, histórico só no backup, só no aparelho, revisão adulterada, partitura "
     "que não vai junto, obra sem histórico) e oito mutações da regra, todas pegas por asserção."),
]

# Em aberto: (id, severidade, onde, descrição)
ACHADOS = [
    ("N-22", "baixa", "crates/notation_bundle/src/bundle_store.rs:1023 (load_library) · crates/kentron_ffi/src/backup.rs:622 (conferir)",
     "<b>Uma obra que o núcleo recusa derruba a leitura da biblioteca inteira, e o backup de outra pessoa pode trazer uma.</b> "
     "<code>load_library</code> aborta no primeiro bundle ilegível, e a conferência do backup valida caminho e hash, "
     "<b>não a coerência da obra</b> (um <code>song.cho</code> que não é texto de nenhuma revisão tem hash certo). "
     "<b>Verificado no código;</b> não montei um ZIP feito para isso. <b>Condição:</b> o músico restaura um backup que outra "
     "pessoa fez. <b>Impacto:</b> disponibilidade (a biblioteca não abre) sem perda de dado; apagar a pasta da obra conserta. "
     "Já existia para qualquer obra incoerente; o histórico dá mais um jeito de ela existir."),
    ("N-23", "baixa", "crates/kentron_ffi/src/backup.rs:71 (selecionar) · bridge.rs:4169 (backup_aplicar)",
     "<b>Restaurar num aparelho novo não recria o <code>library.json</code>.</b> O comentário do módulo diz que o backup leva "
     "o índice, mas o catálogo só lista as pastas das obras, a agenda e os stems, e a restauração não reindexa. Medido por uma "
     "sonda (depois removida): restaurar um backup num diretório novo deixa as obras no disco e "
     "<code>listar_biblioteca</code> devolve <i>missing file … library.json</i>. <b>Anterior a esta entrega</b> e fora do que "
     "ela mexeu; achado ao provar a restauração com histórico. <b>Impacto:</b> funcional (disponibilidade), não de "
     "confidencialidade nem de integridade; é o que a fatia 5 (o Backup leva e devolve o histórico) tem de fechar, "
     "junto com a decisão de reconstruir o índice a partir das pastas."),
    ("N-24", "informativa", "crates/kentron_ffi/src/revisoes.rs:21 (OrigemDaCifra) · :158 (origem_do_pedido)",
     "<b>A origem e o autor da revisão são o que o app declara, não o que alguém provou.</b> Na fatia 2 a ponte aceita "
     "<code>banda</code> como origem de quem chama, e nenhum escritor grava <code>autor</code> nem revisão pendente. Isso "
     "não decide nada ainda (a origem só rotula a lista), mas a fatia 4 vai usar a origem e o autor para a banda, e eles "
     "têm de vir da chave autenticada do par, nunca de um argumento da tela. Fica anotado para a fatia 4."),
]

FORTES = [
    "<b>O <code>id</code> é a primeira linha de cada função que o recebe.</b> As cinco funções novas do histórico "
    "(<code>revisoes.rs:275, 288, 310, 332, 355</code>) e os quatro escritores convertidos (<code>bridge.rs:895, 930, "
    "1531, 1556</code>) chamam <code>id_de_arquivo</code> antes de montar caminho. O teste monta uma <b>obra de verdade fora da biblioteca</b> "
    "(<code>scratch/fora</code>, com histórico) e chama as nove funções com <code>../fora</code>, <code>a/b</code>, "
    "<code>..</code>, <code>a\\b</code>, <code>c:x</code> e vazio: todas recusam, a obra de fora fica byte a byte igual e a "
    "biblioteca segue vazia. <b>Dois testes que antes só olhavam se 'algo existe fora' passavam com o guard removido</b>, porque nada "
    "existia lá; este tem o que ser alcançado, e as sete mutações do guard são pegas.",
    "<b>O <code>rev</code> nunca vira caminho.</b> Só se acha uma revisão que o histórico da obra já tem; o que parece caminho "
    "(<code>../../fora</code>, <code>a/b</code>, <code>..</code>, <code>revisoes/x</code>, vazio) é recusado nas quatro funções e a obra "
    "fica como estava (foto dos arquivos antes e depois). O nome do arquivo no disco é o hash do texto, e a leitura recusa "
    "o que não tem o hash do próprio nome. Não há mutação para isso, porque não há linha a desligar: é uma propriedade do desenho.",
    "<b>Gravar passa por um caminho só.</b> Os cinco escritores terminam em <code>gravar_a_cifra</code>; a ordem das regras "
    "(origem, cifra válida, primeira cifra, destino da gerada, índice) está num lugar e cada regra tem uma mutação pega. "
    "A cifra inválida não grava nada; um texto sem cifra numa obra sem cifra só muda os dados.",
    "<b>A cifra gerada nunca troca trabalho do músico sozinha.</b> Onde já há cifra de alguém, a gerada entra no histórico "
    "<i>guardada</i> e a em uso não muda (teste com a ponte real e as duas mutações do destino).",
    "<b>Remover a obra leva o histórico junto.</b> <code>remover_da_biblioteca</code> apaga a pasta inteira, "
    "<code>revisoes/</code> incluída (teste novo).",
    "<b>A restauração não olha fora da biblioteca por causa da regra nova.</b> O nome da obra vem de um caminho "
    "que o manifesto traz (e <code>caminho_seguro</code> já recusa <code>..</code> e caminho absoluto); o que a tela marca "
    "só conta se está no manifesto.",
    "<b>Sem segredo novo.</b> Nenhuma chave, token ou caminho do usuário entra no histórico, e o código novo não escreve em log "
    "(<code>revisoes.rs</code> sem <code>print</code>/<code>eprintln</code>). As revisões ficam no mesmo diretório privado da "
    "obra e não entram em exportação nem projeção: só <code>ler_revisao_da_cifra</code> devolve o texto de uma, a quem pediu.",
    "<b>Nada de formato novo para quem lê.</b> O <code>song.cho</code> segue sendo o texto da cifra em uso, byte a byte, então "
    "o leitor, a projeção e a exportação não mudam; a obra sem histórico segue gravada como antes.",
]

RECOMENDACOES = [
    ("P1", "N-23 · N-22", "Fatia 5: o Backup devolver a biblioteca de verdade (reconstruir o índice a partir das pastas) e "
     "conferir que cada obra do ZIP abre antes de gravar."),
    ("P2", "N-24", "Fatia 4: a origem <code>banda</code> e o autor vêm da chave autenticada do par, e a ponte não aceita "
     "essa origem como argumento solto da tela."),
    ("P3", "—", "A fatia 3 (as telas) mostrar a decisão ao músico: hoje o escritor devolve se a cifra ficou em uso ou "
     "guardada ao lado, mas as mensagens do app ainda dizem 'salva'."),
]

ISSUES = [
    ("1", "[Segurança] O Backup devolver a biblioteca: recriar o índice e conferir a coerência de cada obra (N-22, N-23)",
     "security, severidade:baixa",
     "Restaurar num aparelho novo deixa as obras no disco sem o library.json e a listagem falha; e o "
     "backup de outra pessoa pode trazer uma obra que o núcleo recusa, o que derruba a leitura da biblioteca inteira.",
     "crates/kentron_ffi/src/backup.rs (selecionar, conferir, aplicar) · crates/notation_bundle/src/bundle_store.rs (load_library)",
     "A restauração não entrega uma biblioteca usável num aparelho novo; um ZIP malformado tira a biblioteca do ar até apagar a pasta.",
     "Reconstruir o índice a partir das pastas ao restaurar (decisão: mesclar ou substituir) e abrir cada obra do ZIP antes "
     "de gravar, tratando a que não abre como corrompida.",
     ["Restaurar num diretório novo e listar a biblioteca devolve as obras do backup.",
      "Um backup com uma obra incoerente é recusado na conferência, sem escrever nada.",
      "Testes com a ponte real e mutação para as duas regras."]),
    ("2", "[Segurança] A origem e o autor da revisão da banda virem da chave autenticada (N-24)",
     "security, severidade:informativa",
     "A ponte aceita a origem que a tela declara; para a banda ela tem de ser a do par autenticado.",
     "crates/kentron_ffi/src/revisoes.rs (OrigemDaCifra, origem_do_pedido)",
     "Uma tela (ou um erro) poderia rotular como da banda uma revisão que não veio dela.",
     "Na fatia 4, o escritor da banda recebe o par do transporte e grava origem e autor a partir dele.",
     ["A revisão da banda traz o autor da chave que assinou.", "Chamar o escritor comum com origem banda é recusado."]),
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
            "Esta entrega liga os escritores de cifra do app ao histórico de revisões que o núcleo ganhou na fatia 1: "
            "colar, importar, salvar do editor, importar MusicXML e gerar da análise passam a guardar a cifra como revisão "
            "(e a anterior fica), e cinco funções novas da ponte listam, leem, voltam, fixam e apagam revisões. "
            "<b>Toca a ponte FFI</b>, então a auditoria é completa. A stack é local-first, sem servidor; as cinco categorias "
            "foram mapeadas assim: <b>(1)</b> fronteira de publicação (o histórico é privado da obra e não sai pela "
            "exportação, projeção ou banda nesta fatia), <b>(2)</b> papéis (não há), <b>(3)</b> acesso por caminho/id (o "
            "<code>id</code> e o <code>rev</code> chegam da tela e uma obra tem arquivos por revisão), <b>(4)</b> segredos, "
            "<b>(5)</b> entrada sem tratamento (o texto da cifra, o ZIP de backup). Todo achado foi conferido no código; "
            "o que cabia foi provado por um teste que reprova com a regra desligada."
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
            "<b>Nenhum achado crítico ou alto.</b> O que mais preocupa numa ponte que recebe um id e monta caminho está "
            "fechado e provado (o id é a primeira linha de cada função, com uma obra de verdade fora da biblioteca como "
            "alvo). Uma <b>falha de severidade média foi achada e corrigida antes de entregar</b> (N-21): restaurar só "
            "parte de uma obra com histórico deixava a biblioteca inteira sem abrir. Os dois achados de baixa severidade "
            "são anteriores à entrega e ficam para a fatia 5 (o Backup não recria o índice num aparelho novo, N-23, e não "
            "confere a coerência de uma obra antes de gravá-la, N-22); o informativo (N-24) é uma exigência para a fatia 4. "
            "<b>Não provado:</b> a ordem da gravação contra um corte no meio da escrita, o custo com uma "
            "biblioteca de verdade, aparelhos físicos."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>OK</b>"),
                 c("O histórico fica na pasta da obra e só <code>ler_revisao_da_cifra</code> devolve um texto, a quem pediu. "
                   "Exportação e projeção leem o <code>song.cho</code>, que não mudou. A banda ainda não vê o histórico (fatia 4).")],
                [c("2. Permissão no cliente"), c("<b>N/A</b>"),
                 c("Não há papéis no app local; <b>reavaliar na fatia 4</b>, quando a origem e o autor da banda passarem a "
                   "importar (N-24).")],
                [c("3. IDOR / caminho"), c("<b>OK</b>"),
                 c("Nove funções conferidas (cinco novas e quatro escritores convertidos), todas com "
                   "<code>id_de_arquivo</code> antes de montar caminho; <code>rev</code> nunca vira caminho. Provado com uma "
                   "obra real fora da biblioteca e sete mutações do guard.")],
                [c("4. Segredos"), c("<b>OK</b>"),
                 c("Sem chave, token nem log novo. O autor da revisão é um texto curto que quem chama informa; nenhum "
                   "escritor da fatia 2 grava um.")],
                [c("5. Entrada sem tratamento"), c("<b>OK, com N-22</b>"),
                 c("O texto da cifra passa pelo parser do núcleo antes de qualquer gravação (inválido não grava nada); o hash "
                   "do texto de cada revisão é conferido na leitura. O ZIP de backup segue com caminho e hash conferidos; "
                   "a coerência da obra que ele traz não é (N-22).")],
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
            f"<code>kentron_ffi</code> tem <b>{N['FFI_TOTAL']}</b> testes na biblioteca (<b>{N['FFI_NOVOS']}</b> novos nesta "
            f"entrega, com a ponte real e uma biblioteca temporária), o núcleo <b>{N['NUCLEO']}</b> no arquivo do histórico, e "
            f"o app <b>{N['DART']}</b> (mais {N['PULADOS']} opt-in de telas em retrato, pulados como antes); três deles "
            "carregam o <code>cdylib</code> de verdade. <code>flutter analyze</code> sem achados. <b>Mutações:</b> "
            f"<b>{N['MUT_NUCLEO']}</b> no núcleo (<code>tools/mutacoes_revisoes_da_cifra.py</code>) e <b>{N['MUT_PONTE']}</b> na ponte e na "
            "restauração (<code>tools/mutacoes_escritores_de_cifra.py</code>); cada uma desliga uma regra, roda os testes e exige "
            "reprovação por asserção (erro de compilação não conta), com o arquivo restaurado por hash e a suíte verde depois. "
            "<b>A bateria também errou, e foi corrigida:</b> a primeira rodada da ponte terminou 'vermelha depois de restaurar', "
            "porque a mutação que tira o guard faz o escritor gravar fora da biblioteca de teste e o resíduo ficou no temporário "
            "da máquina, reprovando o teste seguinte; cada rodada passou a ter o próprio diretório temporário. A bateria do núcleo "
            "deixou escapar cinco mutações na rodada de 91 (a troca no lugar perdia origem, hora, autor, rótulo e pai sem que "
            "nenhum teste notasse); o teste foi fortalecido e as cinco passaram a ser pegas. "
            f"<b>Custo de abrir a biblioteca</b> (medido, SSD com cache quente, não um celular): {N['CUSTO']}"
        ),
        Paragraph("Em aparelho (simulador, emulador e físico)", SECAO),
        p(
            "<b>Não rodou nesta entrega.</b> Nenhum simulador, emulador ou aparelho foi ligado: a função é de ponte e de disco, e o "
            "que a cobre são os testes com a ponte real e o <code>cdylib</code>. O que o músico vê ainda não mudou (as telas "
            "são a fatia 3)."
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
