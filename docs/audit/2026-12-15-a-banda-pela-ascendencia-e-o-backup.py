#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **A banda decide pela ascendência e o Backup devolve a biblioteca**
(ADR-0040, fatias 4 e 5).

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-15-a-banda-pela-ascendencia-e-o-backup.py

Saída: docs/audit/2026-12-15-a-banda-pela-ascendencia-e-o-backup.pdf

Escopo: duas funções novas da ponte (`receber_cifra_da_banda` e `manter_revisao_da_cifra`, em
`crates/kentron_ffi/src/revisoes.rs`), que recebem do transporte da banda um texto, um autor, um hash e um pai que
**não são de confiança**; a regra de classificação no núcleo (`SongBundle::receber_da_banda`, `Historico::limitar_pendentes`);
a restauração do Backup (`crates/kentron_ffi/src/backup.rs`: conferir cada obra do `.zip` antes de escrever e recriar o
`library.json`); e, no app, a opção de aceitar sozinha a atualização da banda. Ficam **fora**: o transporte cifrado em si
(já auditado nos relatórios da banda), aparelhos físicos e a revisão nativa das traduções.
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
SAIDA = AQUI / "2026-12-15-a-banda-pela-ascendencia-e-o-backup.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-15"
ESCOPO = "A banda decide pela ascendência e o Backup devolve a biblioteca (ADR-0040, fatias 4 e 5)"
ESCOPO_RODAPE = "A banda pela ascendência e o Backup"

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
    "FFI_TOTAL": "208",
    "FFI_BANDA": "17",
    "NUCLEO_REV": "87",
    "DART": "853",
    "PULADOS": "5",
    "MUT_RUST": "51",
    "MUT_DART": "78",
    "MUT_BACKUP": "26",
}

# Achado corrigido antes de entregar: (id, severidade, onde, o que mudou e como foi provado)
CORRIGIDOS = [
    ("N-23", "baixa", "crates/kentron_ffi/src/backup.rs (reindexar) · crates/notation_bundle/src/bundle_store.rs (read_library_ids, write_library_ids)",
     "<b>Restaurar num aparelho novo não recriava o <code>library.json</code>.</b> Achado da fatia 2, medido por uma sonda. "
     "<b>Agora:</b> depois de restaurar, o índice é recriado (soma as obras que abrem às que o aparelho já tinha; sem índice ou "
     "com índice ilegível, recria a partir das pastas), e a biblioteca abre mesmo quando nenhuma obra abriu (índice vazio, nunca "
     "ausente). <b>Provado</b> com a ponte de verdade: restaura num diretório novo e lista a biblioteca com o histórico."),
    ("N-22", "baixa", "crates/kentron_ffi/src/backup.rs (a_obra_abriria) · conferir e aplicar",
     "<b>Uma obra que o núcleo recusa derrubava a leitura da biblioteca inteira, e o backup de outra pessoa podia trazer uma.</b> "
     "<b>Agora:</b> cada obra tocada é conferida <i>como vai ficar</i> (o que o aparelho tem, com o que entra por cima, numa "
     "pasta temporária) antes de escrever; a que o núcleo não abriria <b>não é escrita</b>, é dita na prévia e no resultado, e "
     "as outras entram. A que já estava ruim no aparelho fica fora do índice e é dita. <b>Provado</b> por testes com a ponte "
     "real e pela bateria do Backup (26 mutações, todas pegas por asserção)."),
    ("N-24", "informativa", "crates/kentron_ffi/src/revisoes.rs (receber_cifra_da_banda · origem_do_pedido)",
     "<b>A origem e o autor da revisão da banda vinham do que a tela declarava.</b> <b>Agora:</b> a única função que grava com a "
     "origem <code>banda</code> é <code>receber_cifra_da_banda</code>, que fixa a origem e recebe o autor da <b>chave autenticada "
     "do par</b> (o transporte), com tamanho e caracteres conferidos; os escritores comuns <b>recusam</b> a origem "
     "<code>banda</code>. <b>Provado:</b> o teste do autor (vazio, comprido, com caractere de controle) e o de ponta a ponta "
     "sobre o transporte cifrado, em que a revisão chega com a chave do líder."),
    ("N-25", "baixa", "crates/kentron_ffi/src/revisoes.rs (receber_cifra_da_banda, o campo <code>em_uso</code>)",
     "<b>Achado interno ao escrever a bateria.</b> Numa obra de <i>antes</i> do histórico (sem revisão em uso gravada), "
     "receber o mesmo texto que ela já tem devolvia <i>já tinha</i> com <code>em_uso</code> falso; o app então pediria para "
     "<i>usar</i> uma revisão que não está no histórico. <b>Agora:</b> o texto que a obra tem <b>é</b> a em uso. "
     "<b>Provado</b> por um teste novo e por três mutações da expressão, todas pegas."),
]

# Em aberto: (id, severidade, onde, descrição)
ACHADOS = [
    ("N-26", "baixa", "apps/kentron_app/lib/src/stage/cifras_recebidas.dart (_aceitaSozinha) · crates/notation_bundle/src/bundle.rs (sozinha)",
     "<b>Com a opção ligada, qualquer membro pareado que conheça a revisão em uso põe a cifra dele em uso sem perguntar.</b> "
     "A opção \u201caceitar sozinha a atualização da banda\u201d (ponto 5 da ADR-0040) vale para a cifra que declara como pai "
     "a revisão em uso; o hash da em uso é conhecido de quem a recebeu da banda. <b>Condições:</b> a opção é do músico e vem "
     "<b>desligada</b>; o remetente é um par já autenticado e aprovado. <b>Limite:</b> só vale para atualização, nunca para "
     "outro caminho (provado por teste e mutação); a cifra anterior fica no histórico, com o autor da mudança, e volta com um "
     "toque. <b>Impacto:</b> integridade do que o músico vê, dentro da banda que ele escolheu confiar. Não há papel no app "
     "que separe líder de músico para esta regra; reavaliar quando a E-006 definir o papel de quem pode mandar cifra."),
    ("N-27", "informativa", "crates/notation_bundle/src/revisao.rs (limitar_pendentes) · LIMITE_DE_PENDENTES = 8",
     "<b>O teto de oito pendentes por obra descarta a mais antiga que o músico ainda não decidiu.</b> Um par que manda nove "
     "textos diferentes empurra para fora as ofertas antigas dos outros. É o preço de impedir o crescimento sem limite do disco "
     "por um par com a chave da banda. <b>Poupa:</b> a revisão em uso e as fixadas (provado por mutação). Não há cota "
     "por autor nem limite de obras novas por par (já registrados como N-17 e N-19 do pareamento)."),
    ("N-28", "informativa", "crates/kentron_ffi/src/backup.rs:212 · :1004",
     "<b>As pastas temporárias de conferência têm nome previsível</b> (<code>kentron-confere-&lt;pid&gt;-&lt;n&gt;</code>) "
     "dentro do diretório temporário do sistema. Em celular o diretório é privado do app; num desktop com diretório temporário "
     "compartilhado, outro usuário poderia antecipar o nome. A pasta é apagada antes e depois de cada uso. "
     "<b>Não explorado:</b> não montei o cenário; o padrão já existia para a extração do Backup."),
]

FORTES = [
    "<b>O <code>id</code> é a primeira linha das duas funções novas da ponte</b> (<code>revisoes.rs:423</code> e "
    "<code>:488</code>, <code>id_de_arquivo</code>); o teste chama as duas com <code>../fora</code>, <code>a/b</code>, "
    "<code>..</code> e vazio e confere que nada é gravado.",
    "<b>Nada que a banda declara é confiado.</b> O hash é recalculado do texto; se o declarado não bate, o pai não vale; o pai "
    "que não tem a forma de um hash (64 hexadecimais minúsculos) ou é a própria revisão é ignorado; sem pai declarado a revisão "
    "fica sem pai (nunca herda a em uso). No lado do app o mesmo filtro corta o que viaja, e o hash e o pai nem entram nas listas "
    "de itens, só no pedido do conteúdo. Cada regra tem mutação pega por asserção.",
    "<b>Receber nunca perde nada do músico.</b> A revisão da banda entra <i>pendente</i>; a em uso só muda por toque do "
    "músico ou, com a opção ligada (desligada por padrão), numa atualização que parte dela. Receber de novo o que já está no "
    "histórico não regrava a obra (o histórico é comparado antes e depois).",
    "<b>O autor é a chave autenticada do par</b>, com tamanho e caractere de controle conferidos na ponte; a tela não escolhe.",
    "<b>A restauração não escreve o que o núcleo não abriria</b>, e extrai cada arquivo com o hash do manifesto conferido "
    "(<code>extrair_verificado</code>) e o caminho passando por <code>caminho_seguro</code> (sem <code>..</code> nem caminho absoluto).",
    "<b>Sem segredo novo.</b> Nenhuma chave nem token entra no histórico, no log ou nos testes; o autor é o identificador público "
    "do par, não o segredo dele.",
]

RECOMENDACOES = [
    ("P1", "N-26", "Quando a E-006 definir quem pode mandar cifra à banda, restringir o \u201caceitar sozinha\u201d a esse papel."),
    ("P2", "N-27", "Cota de pendentes por autor, em vez de só por obra (junto com N-17 e N-19 do pareamento)."),
    ("P3", "N-28", "Criar as pastas temporárias com nome aleatório (e permissão só do dono) se o app for a um desktop com "
     "diretório temporário compartilhado."),
]

ISSUES = [
    ("1", "[Segurança] Restringir o aceitar-sozinha da atualização da banda ao papel que pode mandar cifra (N-26)",
     "security, severidade:baixa",
     "Com a opção ligada, a cifra de qualquer par que declare como pai a revisão em uso passa a ser a em uso sem pergunta.",
     "apps/kentron_app/lib/src/stage/cifras_recebidas.dart (_aceitaSozinha) · crates/notation_bundle/src/bundle.rs (sozinha)",
     "Um membro pareado muda a cifra que o músico vê, sem confirmação, enquanto a opção estiver ligada.",
     "Quando houver papel de líder (E-006), a opção vale só para atualizações vindas de quem o tem.",
     ["A atualização de um par sem o papel continua perguntando, com a opção ligada.",
      "Teste com a ponte real e mutação para a condição do papel."]),
    ("2", "[Segurança] Cota de pendentes por autor (N-27)",
     "security, severidade:informativa",
     "O teto de oito é por obra: um par pode expulsar as ofertas antigas dos outros.",
     "crates/notation_bundle/src/revisao.rs (limitar_pendentes)",
     "Ofertas não decididas de outros membros somem em silêncio.",
     "Limitar por autor e preservar ao menos uma pendente de cada.",
     ["Um par que manda nove textos não expulsa a pendente de outro autor.", "Teste e mutação do corte por autor."]),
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
            "Esta entrega fecha a ADR-0040. <b>Banda (fatia 4):</b> o envio de uma cifra passa a levar o hash da revisão e o do pai; "
            "quem recebe põe a revisão no histórico em todos os casos e decide pela ascendência (já tinha, atualização da minha, "
            "outro caminho), em vez de comparar texto e criar uma cópia. <b>Backup (fatia 5):</b> restaurar recria o "
            "<code>library.json</code> e confere cada obra do <code>.zip</code> antes de escrever. <b>Toca a ponte FFI e a restauração "
            "de arquivos de terceiros</b>, então a auditoria é completa. A stack é local-first, sem servidor; as cinco categorias foram "
            "mapeadas assim: <b>(1)</b> fronteira de publicação (o histórico segue privado da obra; só a revisão mandada, o hash e o "
            "pai saem para a banda, nunca o histórico), <b>(2)</b> papéis (não há; reavaliar na E-006, N-26), <b>(3)</b> acesso por "
            "caminho/id (as duas funções novas e a extração do ZIP), <b>(4)</b> segredos, <b>(5)</b> entrada sem tratamento (o texto, "
            "o autor, o hash e o pai que a banda manda; o ZIP do Backup). Todo achado foi conferido no código; o que cabia foi provado "
            "por um teste que reprova com a regra desligada."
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
            "<b>Nenhum achado crítico, alto ou médio.</b> Fecham-se aqui os três que a fatia 2 deixou (N-22, N-23 e N-24) e um "
            "achado interno desta entrega (N-25). Ficam em aberto uma baixa e duas informativas, todas dentro da banda que o músico "
            "escolheu confiar e nenhuma com perda do que o músico escreveu. <b>Não provado:</b> a ordem da gravação contra um corte no "
            "meio da escrita, aparelhos físicos, o transporte com mais de dois aparelhos, e o caminho real do arquivo de ajustes "
            "(a opção de aceitar sozinha é provada por injeção; o arquivo é provado pelos testes do auxiliar)."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>OK</b>"),
                 c("O envio acrescenta dois campos (<code>hash</code>, <code>pai</code>), só para obras e só com a forma de uma "
                   "revisão; o histórico não viaja. A obra que o aparelho recebe só passa pelo portão de sempre.")],
                [c("2. Permissão no cliente"), c("<b>N/A, com N-26</b>"),
                 c("Não há papéis no app local. A opção de aceitar sozinha é a única regra que depende de quem manda; fica anotada.")],
                [c("3. IDOR / caminho"), c("<b>OK</b>"),
                 c("<code>id_de_arquivo</code> na primeira linha das duas funções novas, com teste de id que sai da biblioteca; "
                   "a extração do Backup passa por <code>caminho_seguro</code> e confere o hash do manifesto.")],
                [c("4. Segredos"), c("<b>OK</b>"),
                 c("Sem chave, token nem log novo. O autor é o identificador público do par.")],
                [c("5. Entrada sem tratamento"), c("<b>OK, com N-27 e N-28</b>"),
                 c("Texto: passa pelo parser antes de gravar. Autor: tamanho e controle conferidos. Hash e pai: recalculados e filtrados. "
                   "ZIP: cada obra conferida como ficaria antes de escrever.")],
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
            f"<code>kentron_ffi</code> tem <b>{N['FFI_TOTAL']}</b> testes na biblioteca (<b>{N['FFI_BANDA']}</b> deles na recepção "
            f"da banda, com a ponte real e uma biblioteca temporária), o núcleo <b>{N['NUCLEO_REV']}</b> no arquivo do histórico, e o app "
            f"<b>{N['DART']}</b> (mais {N['PULADOS']} opt-in de telas em retrato, pulados como antes), incluindo o transporte cifrado "
            "de ponta a ponta em que a revisão chega com a chave do líder. <code>flutter analyze</code> sem achados. <b>Mutações:</b> "
            f"<b>{N['MUT_RUST']}</b> no núcleo e na ponte (<code>tools/mutacoes_banda_pela_ascendencia.py</code>), "
            f"<b>{N['MUT_DART']}</b> no app (<code>tools/mutacoes_banda_pela_ascendencia_dart.py</code>) e <b>{N['MUT_BACKUP']}</b> no Backup "
            "(<code>tools/mutacoes_backup_e_indice.py</code>); cada uma desliga uma regra, roda os testes e exige reprovação por asserção "
            "(erro de compilação não conta), com o arquivo restaurado por hash e a suíte verde depois."
        ),
        Paragraph("Em aparelho (simulador, emulador e físico)", SECAO),
        p(
            "<b>Não rodou nesta entrega.</b> Nenhum simulador, emulador ou aparelho foi ligado: o que decide é ponte, disco e transporte, "
            "cobertos por testes com a ponte real e o <code>cdylib</code>. A aparência das telas novas não foi vista num aparelho."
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
