#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega: Compartilhar agenda (E-012 B2).

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-21-agenda-pacote-e-tabela.py

Saída: docs/audit/2026-12-21-agenda-pacote-e-tabela.pdf

Escopo: `crates/kentron_ffi/src/agenda_pacote.rs` (pacote `.zip` do evento, manifesto `agenda.json`,
conferência e importação com conflito que pergunta, tabela agenda × cifra × playlist),
`crates/kentron_ffi/src/bridge.rs` (DTOs e funções novas da ponte), `crates/notation_bundle/src/bundle.rs`
(`Versao::sem_gravacao`), a tela Dart (`agenda_pacote_arquivo.dart`, `evento_da_agenda_page.dart`,
`importar_agenda_page.dart`, `agenda_page.dart`), os ARBs pt/en/es e os testes. Ficam fora: o backup
(formato e código inalterados, exceto visibilidade de helpers), a rede da banda (E-006), a projeção e os
stems.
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
SAIDA = AQUI / "2026-12-21-agenda-pacote-e-tabela.pdf"
TMP = AQUI / "_tmp-audit-agenda-pacote"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-21"
ESCOPO = (
    "Compartilhar agenda (E-012 B2): pacote .zip do evento, importação com conflito e "
    "tabela agenda × cifra × playlist"
)
RODAPE = "Compartilhar agenda (E-012 B2)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = [
    (
        "N-33",
        "informativa",
        "crates/kentron_ffi/src/agenda_pacote.rs:257 (criar) · apps/kentron_app/lib/src/stage/agenda_pacote_arquivo.dart:56",
        "<b>Cifras de obras protegidas saem do aparelho no pacote de agenda por ação explícita do usuário, "
        "sem o portão <code>sheet::pode_publicar</code>.</b> É a função declarada pelo dono (&quot;a agenda é "
        "feita para circular na banda&quot;), como o Backup já leva cifras; o pacote não leva áudio nem "
        "stems, não há publicação automática nem rede, e o usuário escolhe o destino e compartilha "
        "manualmente. A decisão de licença/redistribuição é de produto e vale para o Backup também; fica "
        "registrada para quando esse fluxo for revisto.",
    ),
    (
        "N-34",
        "informativa",
        "crates/kentron_ffi/src/agenda_pacote.rs:257 (criar) · crates/kentron_ffi/src/bridge.rs:4811",
        "<b><code>agenda_pacote_criar</code> escreve no <code>destino</code> recebido, sem contê-lo em "
        "<code>base_dir</code></b> — mesma superfície de <code>backup_criar</code>. O destino vem do diálogo "
        "nativo ou de <code>&lt;raiz do app&gt;/exports/</code>, nunca de entrada não confiável (o nome "
        "sugerido é slug do evento; o usuário escolhe o caminho). Se a ponte um dia for exposta a outro "
        "chamador, o destino deve ser validado; hoje o app é o único chamador.",
    ),
]

FORTES = [
    "<b>O ZIP e o manifesto são entrada não confiável e são contidos:</b> <code>ler_manifesto</code> exige "
    "<code>agenda.json</code> com <code>formato == &quot;kentron-agenda&quot;</code> e esquema &le; 1 (um "
    "backup, que usa <code>manifest.json</code>, é recusado como agenda e vice-versa); "
    "<code>validar_manifesto</code> valida o id do evento, de cada execução e de cada obra com "
    "<code>id_de_arquivo</code> (recusa vazio, <code>..</code>, <code>/</code>, <code>\\</code> e "
    "<code>:</code>), recusa ids/arquivos repetidos e exige hash sha256 de 64 hex minúsculos.",
    "<b>Caminho de arquivo do pacote não escapa da obra nem do diretório:</b> <code>caminho_da_obra</code> "
    "exige o prefixo <code>cifras/&lt;id&gt;/</code> e passa o resto por <code>caminho_seguro</code> "
    "(recusa caminho absoluto, raiz e <code>..</code>); a extração acontece numa pasta temporária com nome "
    "de 16 bytes aleatórios (<code>getrandom</code>), limpa no <code>Drop</code>; a substituição renomeia a "
    "pasta antiga para dentro dessa temporária e restaura em erro.",
    "<b>Tamanho e conteúdo são conferidos antes de escrever:</b> <code>ler_entrada_verificada</code> lê no "
    "máximo <code>bytes</code> declarado (64 MiB por arquivo, 256 MiB no total), compara tamanho e sha256 "
    "e só então o bundle é aberto por <code>load_bundle</code> (que valida <code>meta.json</code>, "
    "<code>song.cho</code> e o histórico). Pacote corrompido, obra que não abre ou obra faltante "
    "desabilitam o botão e <code>aplicar</code> recusa tudo sem escrever nada.",
    "<b>Conflito nunca sobrescreve sozinho:</b> obra igual é comparada pelo conteúdo da cifra (todos os "
    "arquivos menos <code>meta.json</code>, então gravação local não vira conflito falso); conflito de obra "
    "ou de evento só é trocado com a chave explícita <code>obra:&lt;id&gt;</code> ou "
    "<code>evento:&lt;id&gt;</code> em <code>substituir</code>, e essas chaves são conferidas contra os ids "
    "do manifesto (não viram caminho). O evento recebido é validado contra a biblioteca que resultará das "
    "decisões antes de qualquer escrita; o <code>.revs</code> local continua e a abertura seguinte o "
    "sincroniza (ADR-0043).",
    "<b>A gravação local é preservada na substituição:</b> o pacote normaliza o <code>meta.json</code> sem "
    "<code>gravacao</code> (<code>Versao::sem_gravacao</code>) e não leva áudio; ao substituir uma obra "
    "local, o <code>meta.json</code> novo só recebe de volta a gravação local cujo arquivo existe e cujo "
    "sha256 confere com o hash declarado — o caminho do pacote nunca é reutilizado.",
    "<b>A tabela não abre superfície nova:</b> <code>tabela_da_agenda</code> valida o <code>evento_id</code> "
    "com <code>id_de_arquivo</code>, só lê a biblioteca e a agenda e devolve dados já existentes (título, "
    "tom do evento, tom original, se a cifra está presente, se o arquivo de gravação existe e os "
    "<code>audio_*</code> do metadado). O botão &quot;Ouvir&quot; usa o mesmo <code>escolherOndeOuvir</code> "
    "já existente, com abertura externa e busca como plano B.",
    "<b>Sem segredo novo e sem rede:</b> o pacote é um arquivo local; nenhuma chave, token ou dependência "
    "nova entrou. As únicas mudanças no backup/domínio foram visibilidade (<code>pub(crate)</code>) de "
    "<code>caminho_seguro</code>/<code>copiar_pasta</code> e <code>Versao::sem_gravacao</code>.",
    "<b>Fail-loud e testes nos dois sentidos:</b> o módulo <code>agenda_pacote</code> tem 11 testes "
    "(ida e volta em biblioteca nova, reimportação igual, conflito mantido/trocado, pacote corrompido, "
    "caminho suspeito, obra que não abre, obra faltante, backup recusado como agenda, tabela e id com "
    "caminho); a ponte tem 2 testes de integração com o <code>cdylib</code> real e as telas têm 12 testes "
    "novos/ajustados. O gate de l10n e o <code>check_arb</code> cobrem os textos novos em pt/en/es.",
]

CATEGORIAS = [
    (
        "1. Publicação (dono)",
        "<b>NOTA</b>",
        "O pacote leva as cifras do evento (texto) por ação explícita do usuário, sem áudio/stems, sem rede "
        "e sem publicação automática; o portão <code>pode_publicar</code> não é chamado (N-33).",
    ),
    ("2. Permissão no cliente", "<b>N/A</b>", "Não há papéis nem servidor; o próprio usuário decide importar/substituir (o conflito pergunta)."),
    (
        "3. IDOR / caminho",
        "<b>OK</b>",
        "Id do evento, das obras e das execuções passa por <code>id_de_arquivo</code>; arquivo do ZIP exige "
        "prefixo <code>cifras/&lt;id&gt;/</code> e <code>caminho_seguro</code>; extração em temp entrópica; "
        "chaves de <code>substituir</code> só valem para ids do manifesto; <code>destino</code> é escolhido "
        "pelo app (N-34).",
    ),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo novo em código, testes, ARBs, docs ou scripts; o gitleaks cobre o push."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "ZIP/manifesto são validados (formato, esquema, tamanho, hash, caminho, bundle); "
     "os textos vão para widgets como dados (sem HTML/XML); o link do metadado abre externo por toque, como já ocorria."),
]

RECOMENDACOES = [
    ("P3", "N-33", "Registrar a decisão de licença/redistribuição do pacote de agenda junto com a do Backup quando esse fluxo for revisto."),
    ("P3", "N-34", "Se a ponte ganhar outro chamador, validar o <code>destino</code> de <code>agenda_pacote_criar</code> (e de <code>backup_criar</code>) contra um diretório permitido."),
]

ISSUES = [
    (
        "1",
        "[Segurança] Revisar a licença/redistribuição do pacote de agenda (N-33, informativa)",
        "security, severidade:informativa",
        "O pacote de agenda leva as cifras (texto) de obras do evento para fora do aparelho por ação explícita "
        "do usuário, sem passar pelo portão sheet::pode_publicar; é a função declarada pelo dono e "
        "não há rede nem publicação automática.",
        "crates/kentron_ffi/src/agenda_pacote.rs:257 (criar) · apps/kentron_app/lib/src/stage/agenda_pacote_arquivo.dart:56",
        "Cifra de obra protegida pode circular fora do app por escolha do usuário; sem exposição automática e "
        "sem áudio/stems no pacote.",
        "Nenhuma correção nesta entrega (decisão de produto). Quando o fluxo de licença/redistribuição for "
        "revisto, decidir se o pacote precisa de aviso/portão próprio, junto com o Backup.",
        [
            "A decisão está registrada no relatório e no PENDING/insight do compartilhar agenda.",
            "Se houver portão no futuro, teste negativo: obra protegida bloqueia o pacote e obra pública/declarada passa.",
        ],
    ),
    (
        "2",
        "[Segurança] Validar o destino de exportação se a ponte ganhar outro chamador (N-34, informativa)",
        "security, severidade:informativa",
        "agenda_pacote_criar escreve no destino recebido sem contê-lo em "
        "base_dir, como backup_criar; hoje o app é o único chamador e o destino vem "
        "do diálogo do usuário ou de <raiz>/exports/.",
        "crates/kentron_ffi/src/agenda_pacote.rs:257 · crates/kentron_ffi/src/bridge.rs:4811",
        "Um chamador não confiável da ponte poderia escrever um ZIP fora do diretório permitido; não há entrada "
        "não confiável hoje.",
        "Se a ponte for exposta a outro chamador, validar destino contra um diretório permitido "
        "(exportação e backup juntos).",
        [
            "Teste de contenção para destino fora do diretório permitido (quando a regra existir).",
            "O caminho feliz do diálogo nativo e de exports/ continua funcionando.",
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
    grafico([(s, sev[s]) for s in COR], "Achados em aberto por severidade", "rosca", TMP / "rosca.png", [COR[s] for s in COR])
    grafico([("N-33", 1), ("N-34", 1)], "Achados por categoria", "barras", TMP / "barras.png", ["#374151", "#374151"])

    doc = SimpleDocTemplate(
        str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm,
        topMargin=2 * cm, bottomMargin=2 * cm,
        title=f"{TITULO} — {ESCOPO}", author=PROJETO,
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
            "A entrega é o <b>E-012 B2 — Compartilhar agenda</b>: um pacote <code>.zip</code> de <b>um "
            "evento</b> (ordem, tons do culto, escala, cifras e links de áudio do metadado) para a banda, a "
            "importação que adiciona evento e obras faltantes com <b>conflito que pergunta</b>, e a "
            "<b>tabela agenda × cifra × playlist</b> na tela do evento. Toca a <b>ponte FFI</b> "
            "(<code>crates/kentron_ffi/src/agenda_pacote.rs</code> e novas funções/DTOs em "
            "<code>bridge.rs</code>), a <b>exportação</b> (o pacote é um arquivo novo, distinto do Backup: "
            "manifesto <code>agenda.json</code> e nenhum áudio/stem) e o app. As cinco categorias foram "
            "mapeadas à stack local-first: <b>(1) publicação</b> → o pacote leva cifras por ação explícita "
            "do usuário (N-33, informativo); <b>(2) permissão no cliente</b> → N/A (sem papéis/servidor); "
            "<b>(3) IDOR</b> → caminho/id no ZIP e na ponte (validados, N-34 informativo sobre o destino de "
            "exportação); <b>(4) segredos</b> → nenhum novo; <b>(5) entrada sem tratamento</b> → o ZIP e o "
            "manifesto são entrada não confiável (hash, tamanho, esquema, caminho e bundle validados). Todo "
            "achado foi conferido no código; o pacote e a importação foram provados com o <code>cdylib</code> "
            "real e o sistema de arquivos real."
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
            "<b>Nenhum achado crítico, alto, médio ou baixo.</b> Dois informativos novos: N-33 (o pacote leva "
            "cifras por ação explícita do usuário, sem o portão de publicação — decisão de produto do dono, "
            "como no Backup) e N-34 (o destino da exportação é escolhido pelo app, como em "
            "<code>backup_criar</code>). O N-32 (mixdowns órfãos locais) da entrega anterior segue aberto e "
            "não mudou nesta entrega."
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
            "<b>Local:</b> <code>cargo fmt --all -- --check</code>; <code>cargo clippy -p kentron_ffi -p "
            "notation_bundle --all-targets -- -D warnings</code>; <code>cargo test -p kentron_ffi -p "
            "notation_bundle</code> <b>526 verdes (1 ignorado)</b>, com os <b>11</b> testes do módulo "
            "<code>agenda_pacote</code>; <code>flutter analyze</code> limpo; <code>flutter test</code> "
            "<b>1132 verdes (6 pulados)</b>, incluindo os testes novos de <code>agenda_page</code>, "
            "<code>evento_da_agenda_page</code>, <code>importar_agenda_page</code> e os dois de integração "
            "real em <code>bridge_test.dart</code> (criação do pacote, conferência, importação em biblioteca "
            "nova, reimportação idempotente, conflito mantido/trocado e tabela); <code>python3 "
            "tools/check_arb.py</code> verde (5 arquivos) e <code>tools/verificar_l10n.py</code> sem achado "
            "nos arquivos novos; <code>tools/auditoria_seguranca.py --entrega</code> verde. "
            "<b>Contenção e conteúdo:</b> os testes do módulo cobrem pacote corrompido (hash divergente), "
            "caminho suspeito no manifesto, obra que não abre, obra faltante e Backup recusado como agenda; "
            "o caminho seguro e o tamanho declarado são conferidos antes de qualquer escrita. "
            "<b>Não provado:</b> aparelho físico (o pacote é local e a UI foi provada em widget test); "
            "OAuth de Spotify/Deezer (fora do escopo: só link, decisão de 2026-12-10)."
        ),
        PageBreak(),
        Paragraph("ISSUES PARA O GITHUB", SECAO),
    ]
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
