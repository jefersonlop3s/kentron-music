#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega de separação de stems (2026-12-23).

Escopo: progresso real da separação (`separar_stems_com_progresso`,
`ProgressoStems`), leitura Android de memória (`MainActivity.kt` /
`ActivityManager.MemoryInfo` / canal `kentron/memoria` / `avaliar_memoria`),
diálogos de confirmação/informação/falha e testes de emulador com RAM variável.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-23-separacao-stems-progresso-memoria.py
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
SAIDA = AQUI / "2026-12-23-separacao-stems-progresso-memoria.pdf"
TMP = AQUI / "_tmp-audit-stems"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-23"
ESCOPO = "E-005: separação de stems — progresso real, memória Android e alertas"
RODAPE = "Separação de stems: progresso e memória (2026-12-23)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}
ACHADOS = []

FORTES = [
    "<b>Progresso é real, não cronômetro:</b> "
    "<code>stems_onnx::separar_para_diretorio_estereo_com_progresso</code> chama o "
    "callback com <code>(0, n_chunks)</code> e depois de cada chunk concluído; a "
    "ponte converte para <code>fracao = atual / total</code> (clamp 0..1) em "
    "<code>separar_stems_com_progresso</code>. A tela mostra barra determinada e "
    "porcentagem; não há estimativa por duração.",
    "<b>Contrato de stream fechado e com resultado/erro:</b> "
    "<code>ProgressoStems</code> só carrega <code>stems</code> no evento final de "
    "sucesso (inclusive cache hit) ou <code>erro</code> no final de falha; a tela "
    "trata evento <code>erro</code>, exceção da stream e stream que termina sem "
    "resultado, sempre mostrando o alerta explícito e o erro inline.",
    "<b>Memória não bloqueia (ADR-0062 preservada):</b> a política continua em "
    "<code>mir_engine::memoria::avaliar</code> (4 GiB recomendados, "
    "<code>pode == false</code> só avisa). Abaixo do recomendado a tela pede "
    "confirmação <b>Tentar mesmo assim</b>; cancelar não chama o motor. A ponte "
    "<code>separar_stems</code> não consulta <code>pode</code>.",
    "<b>Leitura Android oficial com fallback seguro:</b> "
    "<code>MainActivity.kt</code> expõe <code>ActivityManager.MemoryInfo</code> "
    "(<code>availMem</code>, <code>totalMem</code>, <code>threshold</code>, "
    "<code>lowMemory</code>, <code>memoryClass</code>, "
    "<code>largeMemoryClass</code>, <code>lowRamDevice</code>) no canal "
    "<code>kentron/memoria</code>; os dados são só leitura, sem permissão nova. "
    "<code>diagnosticoDeMemoriaDoAparelho</code> usa <code>availMem</code> via "
    "<code>avaliar_memoria(disponivel_bytes)</code> e cai no "
    "<code>/proc/meminfo</code> da ponte se o canal não responder.",
    "<b>Sem nova superfície de segredo nem de arquivo:</b> o canal expõe "
    "números de memória do sistema, não identificadores de usuário; o novo "
    "stream só transporta <code>u32</code> de progresso e o <code>Stems</code> "
    "já existente; a contenção de <code>base_dir</code>/<code>caminho</code> e o "
    "cache por hash da ADR-0028/0029 não mudaram. O relatório não contém "
    "segredo nem dados do aparelho.",
    "<b>Textos e acessibilidade:</b> todas as strings novas estão nos ARBs "
    "pt/en/es (título, corpo do <code>(i)</code>, confirmação, alerta, "
    "porcentagem); o ícone tem tooltip e chaves de teste; o diálogo de falha "
    "tem botão <b>Entendi</b>. <code>check_arb.py</code> e "
    "<code>verificar_l10n.py --tudo</code> verdes.",
    "<b>Provas:</b> <code>flutter analyze</code> sem issues; "
    "<code>flutter test</code> 1242 verdes (7 pulados), incluindo progresso "
    "0→42→84→resultado, <code>(i)</code>, confirmação/cancelamento e falha por "
    "exceção e por evento; <code>bridge_test</code> real cobre "
    "<code>separar_stems_com_progresso</code> e <code>avaliar_memoria</code>; "
    "<code>cargo test -p mir_engine stems_onnx</code> 7 e "
    "<code>kentron_ffi separar</code> 3; "
    "<code>integration_test/memoria_android_test.dart</code> passou em AVD "
    "Android 16 arm64 com 2 GiB (avail 0,90 GiB, <code>pode=false</code>), 4 GiB "
    "(1,81 GiB, <code>pode=false</code>) e 8 GiB (5,78 GiB, <code>pode=true</code>); "
    "AVD encerrado ao final.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A / OK</b>", "A entrega não publica nem projeta "
     "conteúdo de terceiro; não toca o portão <code>sheet::pode_publicar</code>. "
     "A única ação externa é a separação local no aparelho; o menu de importação "
     "de stems do computador continua separado."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor/papéis (N/A). O canal "
     "Android só lê <code>ActivityManager.MemoryInfo</code>; nenhuma permissão "
     "nova no manifesto. O diálogo de confirmação mantém o usuário no controle."),
    ("3. IDOR / caminho", "<b>OK</b>", "A ponte mantém <code>id_de_arquivo</code> e "
     "a contenção de <code>base_dir</code>; o novo stream não recebe caminho além "
     "de <code>base_dir</code>/<code>caminho</code> já validados por "
     "<code>separar_stems</code>; o callback só transporta dois inteiros."),
    ("4. Segredos", "<b>OK</b>", "Nenhum token/segredo novo. O canal expõe "
     "memória do sistema; os testes não imprimem dados sensíveis; gitleaks e o "
     "gate de segurança verdes; o PDF não contém segredo."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "O stream do Dart e o canal Android "
     "tratam nulo, exceção e ausência de resultado; a porcentagem é limitada a "
     "0..100; <code>ProgressoStems</code> é DTO tipado; textos vêm do ARB; o "
     "alerta de falha não engole erro."),
]

RECOMENDACOES = [
    ("P1", "—", "A leitura de memória já foi medida no aparelho físico (2,51 GiB "
     "disponíveis, pode=false); falta provar nele a separação real com os 136 MB "
     "do modelo, observando pico de PSS/LMK e a porcentagem de chunks — o "
     "aparelho tem 2,5 GiB livres, abaixo dos 4 GiB recomendados."),
    ("P2", "—", "Se o Android matar o processo durante a separação, o app não "
     "consegue mostrar o alerta naquela execução; avaliar um marcador local "
     "(por hash) para avisar na próxima abertura que a tentativa anterior foi "
     "interrompida — hoje o limite está declarado."),
    ("P2", "—", "Otimização do working set do modelo (buffers/streaming, "
     "quantização, SCNet/modo leve) só com A/B de qualidade e medição de PSS; "
     "não baixar o aviso de 4 GiB sem medição."),
    ("P3", "—", "Manter a coerência entre <code>availMem</code> do Android e "
     "<code>mir_engine::memoria</code> numa função só; se o canal mudar, "
     "atualizar o teste de integração e o fallback."),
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
    grafico([(s, sev[s]) for s in COR], "Achados em aberto por severidade", "rosca", TMP / "rosca.png", [COR[s] for s in COR])
    grafico([], "Achados por categoria", "barras", TMP / "barras.png", [])

    doc = SimpleDocTemplate(
        str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm,
        topMargin=2 * cm, bottomMargin=2 * cm, title=f"{TITULO} — {ESCOPO}", author=PROJETO,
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
            "O escopo é a entrega E-005/ADR-0062 Emenda 1: progresso real por "
            "chunks na separação de stems (<code>stems_onnx.rs</code>, "
            "<code>bridge.rs</code>, bindings FRB), <code>ProgressoDaSeparacao</code> "
            "e diálogos em <code>separacao_de_stems.dart</code>, "
            "<code>AudioImportPage</code>/<code>StudyPage</code>, leitura Android "
            "de memória (<code>MainActivity.kt</code>, "
            "<code>pesos_do_separador.dart</code>) e textos ARB. Todo ponto foi "
            "conferido no código real e nos testes/execuções de emulador."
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
            "<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> "
            "A porcentagem vem dos chunks reais do separador; a memória só avisa e "
            "pede confirmação explícita quando abaixo de 4 GiB; falhas mostram "
            "alerta e erro inline; o Android lê <code>availMem</code> oficial sem "
            "permissão nova. A prova em aparelho físico e a otimização do working "
            "set seguem declaradas como limites."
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
            "<b>Validação:</b> <code>flutter analyze</code> sem issues; "
            "<code>flutter test</code> 1242 verdes (7 pulados); "
            "<code>flutter test test/bridge_test.dart</code> 34 verdes (cdylib "
            "real, inclui <code>separar_stems_com_progresso</code> e "
            "<code>avaliar_memoria</code>); <code>cargo test -p mir_engine "
            "stems_onnx</code> 7 e <code>kentron_ffi separar</code> 3; "
            "<code>check_arb.py</code> e <code>verificar_l10n.py --tudo</code> "
            "verdes; <code>integration_test/memoria_android_test.dart</code> "
            "passou em AVD Android 16 arm64 com 2048 MB (avail 0,90 GiB, "
            "pode=false), 4096 MB (1,81 GiB, pode=false) e 8192 MB (5,78 GiB, "
            "pode=true), e no Motorola edge 50 neo físico (Android 16/API 36, "
            "USB): <code>availMem=2.699.235.328 B</code> (2,51 GiB), "
            "<code>pode=false</code>, com motivo e números; "
            "<code>screen_off_timeout</code> restaurado para 30000 ms e APK "
            "debug regular reinstalado preservando <code>firstInstallTime</code> "
            "e dados. AVD encerrado (<code>adb devices</code> sem emulador). "
            "<b>Limites declarados:</b> a separação real com o modelo não foi "
            "rodada no aparelho físico (2,5 GiB &lt; 4 GiB) nem no emulador; "
            "a otimização do working set não foi feita."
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
