#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega: várias bandas e corais por músico (ADR-0063).

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-21-varias-bandas-por-musico.py

Saída: docs/audit/2026-12-21-varias-bandas-por-musico.pdf

Escopo: `crates/band_link/src/{banda,host,autoridade}.rs` (limites do coral, guarda de
id de aparelho repetido e cópia de 16 KiB), `apps/kentron_app/lib/src/stage/{cofre_da_banda,
bandas_no_app,banda_no_app,banda_page,enviar_a_banda,aviso_da_cifra}.dart`, `main.dart` e os
ARBs pt/en/es. Ficam fora: o protocolo do fio da ADR-0037 (não mudou), a biblioteca, o Backup,
o pacote de agenda (E-012 B2) e a prova em aparelho físico (depende do dono/segundo aparelho).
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
SAIDA = AQUI / "2026-12-21-varias-bandas-por-musico.pdf"
TMP = AQUI / "_tmp-audit-bandas"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-21"
ESCOPO = "Várias bandas e corais por músico (ADR-0063): vínculo por grupo, cofre/índice, transporte e cifras por grupo"
RODAPE = "Várias bandas e corais (ADR-0063)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = [
    (
        "N-35",
        "informativa",
        "apps/kentron_app/lib/src/stage/bandas_no_app.dart:709 (esquecer) · cofre_da_banda.dart:30 (CofreDeSegredos)",
        "<b>Com o índice ilegível, «esquecer» apaga o índice e o estado legado, mas não consegue "
        "enumerar os <code>estado.&lt;banda_id&gt;</code> que ficaram no cofre.</b> O contrato "
        "<code>CofreDeSegredos</code> só tem ler/gravar/apagar por chave; sem listar, o app não sabe "
        "quais blobs cifrados de vínculos antigos apagar. Os blobs continuam no cofre do sistema "
        "(Keychain/Keystore), não são lidos pelo app e não vazam para arquivo/log; o índice ilegível "
        "não é sobrescrito e o usuário precisa de «esquecer» para recomeçar. O resíduo é de higiene "
        "do cofre, não de acesso: quem já lê o cofre do sistema lê os segredos de qualquer forma.",
    ),
]

FORTES = [
    "<b>O <code>banda_id</code> é validado antes de virar chave ou caminho:</b> "
    "<code>VinculoDaBanda.idValido</code> exige exatamente 32 hex minúsculos; o índice "
    "(<code>IndiceDeBandas.decodificar</code>) recusa id fora disso, vínculo duplicado, ativo fora "
    "da lista, <code>tipo</code>/<code>papel</code> desconhecidos, nome vazio e mais de 32 "
    "vínculos; o QR (<code>lerConvite</code>) e o estado (<code>HostDaBanda</code>/"
    "<code>FiliacaoDaBanda</code>) passam pelo mesmo <code>idValido</code>. A chave do cofre é "
    "<code>estado.&lt;id&gt;</code> e a caixa é <code>.bandas/&lt;id&gt;/caixa.json</code> — "
    "nenhum nome vem do usuário nem do QR sem essa checagem.",
    "<b>O índice não guarda segredo:</b> só <code>banda_id</code>, nome, tipo, papel e "
    "<code>visto_em</code>; o estado (host ou filiação, com as chaves) continua no cofre do "
    "sistema, em <code>estado.&lt;id&gt;</code>, no mesmo formato do <code>BandaGuardada</code> "
    "anterior. Nada novo vai para arquivo, preferência, log ou mensagem de erro.",
    "<b>Migração e sobrescrita:</b> o índice é decodificado <b>antes</b> de qualquer limpeza do "
    "estado legado; a migração grava <code>estado.&lt;id&gt;</code>, depois o índice, e só então "
    "apaga <code>estado</code>; se <code>estado.&lt;id&gt;</code> já existe com outro conteúdo, "
    "recusa em vez de sobrescrever; ao criar/entrar, <code>conferirVinculoNovo</code> recusa id "
    "já presente no índice ou estado já guardado, e o gerenciador serializa criar/entrar/remover "
    "numa fila exclusiva. O índice ilegível não é sobrescrito: criar/entrar recusam com "
    "<code>ErroDeCofre</code> até o usuário esquecer.",
    "<b>Falha de um vínculo não derruba os outros:</b> cada vínculo é um <code>BandaNoApp</code> "
    "com o seu estado, transporte, sessão, geração e sucessão; o <code>restaurar</code> isola o "
    "erro por vínculo (um <code>estado.&lt;id&gt;</code> corrompido vira erro do grupo e os "
    "demais abrem); sair, ser removido, ser superado, encerrar e assumir apagam/atualizam só o "
    "estado e a caixa daquele <code>banda_id</code>. Se o cofre recusar o apagamento, o índice "
    "mantém o vínculo e a tela mostra a falha, em vez de deixar um segredo órfão fora do índice.",
    "<b>Isolamento de sessão/caixa entre grupos:</b> o protocolo do fio da ADR-0037 não mudou: "
    "o <code>banda_id</code> no prólogo Noise e no cabeçalho da sessão já separa bandas "
    "(<code>OutraBanda</code>), e cada vínculo tem a sua chave por par, o seu <code>Host</code>/"
    "<code>Filiacao</code> e a sua caixa em pasta própria; o grupo ativo comanda o palco e o "
    "envio só lê o transporte dele. A cifra recebida de A é aplicada ao acervo local (ADR-0040) "
    "e só sai para B por ação explícita do músico; não há transferência automática entre caixas.",
    "<b>Escala do coral sem estourar os limites:</b> <code>MEMBROS_MAX</code> 32→96, "
    "<code>PENDENTES_MAX</code> 8→16, <code>TENTATIVAS_MAX</code> 64→256, "
    "<code>ANDAMENTO_MAX</code> 16→32 e <code>COPIA_MAX</code> 8→16 KiB. Medido em teste: "
    "credencial de 96 membros com nome máximo <b>7.300 bytes</b> (5.299 com nomes curtos), estado "
    "do host <b>10.428 bytes</b> — cabem no quadro TCP de 16 KiB e na cópia de 16 KiB. O teto "
    "continua sendo <code>u8</code> (96 &lt; 255) e a credencial recusa chave repetida e id de "
    "aparelho de 64 bits repetido (<code>Host::aprovar</code> também recusa), fechando o único "
    "id truncado do protocolo.",
    "<b>Sem superfície nova na ponte FFI:</b> nenhuma função nova em <code>crates/kentron_ffi</code> "
    "e nenhum binding novo; o app usa <code>HostDaBanda.bandaId()</code>, "
    "<code>FiliacaoDaBanda.bandaId()</code> e <code>lerConvite</code> que já existiam. O índice e "
    "a caixa são Dart sobre o cofre/arquivo do app; a validação de id é Dart e Rust.",
    "<b>Testes nos dois sentidos:</b> 11 testes reais em <code>bandas_no_app_test.dart</code> "
    "(dois grupos com o mesmo nome e ids distintos; âncora de A e membro de B; vínculo repetido "
    "recusado sem sobrescrever; migração de banda + caixa legada; índice corrompido e recusa de "
    "sobrescrever + esquecer; caixa por grupo; cifra de A para B; remoção isolada; sucessão em A "
    "com B intacto; teto de 32; vínculo corrompido isolado), 12 em <code>cofre_da_banda_test.dart</code>, "
    "3 de tela em <code>bandas_page_test.dart</code>, 1 de envio a vários grupos em "
    "<code>enviar_a_banda_test.dart</code>, além dos testes novos em <code>band_link</code> "
    "(96 membros, id repetido, ids distintos). <code>flutter test</code> 1170 verdes (6 pulados), "
    "<code>cargo test --workspace</code> verde e <code>flutter analyze</code>/clippy/fmt limpos.",
]

CATEGORIAS = [
    (
        "1. Publicação (dono)",
        "<b>OK</b>",
        "Nenhuma exportação/projeção nova: a cifra enviada a um ou mais grupos continua indo para a "
        "caixa cifrada da âncora daquele grupo (ADR-0039), com os mesmos limites e cota por autor; "
        "o pacote de agenda (E-012 B2) e o Backup não foram alterados.",
    ),
    (
        "2. Permissão no cliente",
        "<b>OK / N/A</b>",
        "Não há servidor; os papéis locais (âncora/membro) e a autoridade continuam decididos no "
        "<code>band_link</code> por vínculo (o gerenciador só isola estados). A UI não decide "
        "quem pode aprovar/remover/conduzir; o grupo ativo só escolhe qual transporte o palco lê.",
    ),
    (
        "3. IDOR / caminho",
        "<b>OK</b>",
        "O <code>banda_id</code> usado em <code>estado.&lt;id&gt;</code> e em "
        "<code>.bandas/&lt;id&gt;/caixa.json</code> é validado por 32 hex minúsculos; o índice é "
        "decodificado de forma estrita; a caixa antiga migra copiando para o caminho novo e "
        "apagando a antiga; nenhuma função nova de I/O na ponte.",
    ),
    (
        "4. Segredos",
        "<b>OK</b>",
        "O índice não guarda segredo; o estado continua só no cofre do sistema; a migração apaga o "
        "<code>estado</code> legado depois de gravar o novo; a falha de apagamento mantém o vínculo "
        "no índice. Resíduo informativo N-35: sem listar chaves no cofre, «esquecer» com índice "
        "ilegível não apaga blobs <code>estado.*</code> antigos.",
    ),
    (
        "5. Entrada sem tratamento",
        "<b>OK</b>",
        "Índice e estado passam por JSON estrito com tipos/limites; nomes de grupo e tipo viram "
        "texto em widgets (sem HTML/XML/URL); o QR e a credencial continuam validados no Rust; "
        "o <code>tipo</code> é só rótulo local e não vai no fio.",
    ),
]

RECOMENDACOES = [
    (
        "P3",
        "N-35",
        "Se o cofre ganhar enumeração de chaves, purgar os <code>estado.&lt;id&gt;</code> que não "
        "estão no índice ao «esquecer» um índice ilegível; até lá, o resíduo é só higiene do cofre.",
    ),
    (
        "P3",
        "—",
        "Medir no aparelho físico (cofre do sistema) o tempo de ler/gravar o estado de 96 membros e "
        "provar duas bandas na LAN com o dono; a medição desta entrega é de tamanho e de tempo no "
        "Mac (debug).",
    ),
]

ISSUES = [
    (
        "1",
        "[Segurança] Higiene do cofre: estado.* órfão ao esquecer um índice ilegível (N-35, informativa)",
        "security, severidade:informativa",
        "Com o índice de bandas ilegível, «esquecer» apaga o índice e o estado legado, mas o "
        "contrato CofreDeSegredos não permite listar as chaves estado.<banda_id> antigas; os blobs "
        "cifrados ficam no cofre do sistema sem serem lidos pelo app.",
        "apps/kentron_app/lib/src/stage/bandas_no_app.dart:709 (esquecer) · cofre_da_banda.dart:30",
        "Resíduo de higiene no cofre do sistema; não há acesso novo (o app não lê os blobs órfãos e "
        "quem já lê o cofre lê qualquer segredo dele).",
        "Quando o cofre expuser listagem de chaves, apagar no «esquecer» os estado.<id> fora do "
        "índice (ou manter um índice de recuperação).",
        [
            "O contrato de cofre tem operação de listar chaves (ou equivalente) sem expor valores.",
            "«Esquecer» com índice ilegível remove os estado.* que não estão em índice nenhum.",
            "Teste de cofre em memória prova a limpeza e que um estado de outro app/versão não é tocado.",
        ],
    ),
]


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
            "A entrega é o <b>várias bandas e corais por músico</b> (ADR-0063): limites do coral "
            "no <code>band_link</code>, guarda de id de aparelho repetido, índice de vínculos no "
            "cofre do sistema (<code>kentron.banda.indice</code> + <code>estado.&lt;banda_id&gt;</code>), "
            "migração do estado legado, <code>BandasNoApp</code> com um <code>BandaNoApp</code> por "
            "vínculo e grupo ativo, caixa de cifras por grupo, envio a um ou mais grupos e a tela "
            "«Minhas bandas e corais». Toca o <b>cofre</b>, o <b>pareamento/transporte</b> e o "
            "<b>envio de cifras</b> (sem função nova na ponte FFI e sem mudar o protocolo do fio da "
            "ADR-0037). As cinco categorias foram mapeadas à stack local-first: <b>(1) publicação</b> "
            "→ nenhuma exportação nova, só caixa cifrada por grupo; <b>(2) permissão no cliente</b> "
            "→ papéis e autoridade seguem decididos no Rust por vínculo; <b>(3) IDOR</b> → "
            "<code>banda_id</code> validado (32 hex) antes de virar chave/caminho; <b>(4) segredos</b> "
            "→ índice sem segredo, estado só no cofre, migração apaga o legado; <b>(5) entrada sem "
            "tratamento</b> → JSON estrito do índice/estado e texto em widgets. Todo achado foi "
            "conferido no código real; a entrega foi provada com testes reais de loopback e de tela."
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
            "<b>Nenhum achado crítico, alto, médio ou baixo.</b> Há <b>1 informativo</b> (N-35): "
            "com o índice ilegível, «esquecer» não consegue enumerar os blobs cifrados "
            "<code>estado.*</code> antigos no cofre do sistema, porque o contrato do cofre não lista "
            "chaves; os blobs não são lidos pelo app e não vão para arquivo/log. O índice não guarda "
            "segredo, o <code>banda_id</code> é validado antes de virar chave/caminho, a migração "
            "decodifica o índice antes de apagar o legado, e a falha de apagamento mantém o vínculo "
            "no índice em vez de deixá-lo órfão fora dele."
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
            "<b>Núcleo Rust:</b> <code>cargo test --workspace</code> verde; <code>band_link</code> "
            "com 76 + 43 + 34 testes, incluindo <code>estado_de_96_membros_cabe_na_copia_e_na_credencial</code>, "
            "<code>credencial_de_96_membros_cabe_e_volta</code>, <code>id_de_aparelho_repetido_e_detectado</code> "
            "e <code>bandas_criadas_por_usuarios_diferentes_tem_ids_distintos_e_o_aparelho_fica_nas_duas</code>. "
            "<b>App:</b> <code>flutter test</code> <b>1170 verdes (6 pulados)</b>, com "
            "<code>bandas_no_app_test.dart</code> (11), <code>cofre_da_banda_test.dart</code> (12), "
            "<code>bandas_page_test.dart</code> (3) e <code>enviar_a_banda_test.dart</code> (+1 de envio "
            "a vários grupos); <code>flutter analyze</code>, <code>check_arb.py</code> e "
            "<code>verificar_l10n.py --tudo</code> verdes. <b>Limites:</b> a prova em aparelho físico "
            "(medição do cofre do sistema com 96 membros e duas bandas reais na LAN) depende do dono e "
            "de um segundo aparelho; nesta entrega foram medidos os tamanhos (7.300/10.428 bytes) e o "
            "tempo de codificar/ler/assinar/verificar no Mac em debug. <b>Fora do escopo:</b> o "
            "protocolo do fio (ADR-0037), a biblioteca, o Backup, o pacote de agenda e a projeção não "
            "mudaram."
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
