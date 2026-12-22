#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega R5/E-014 P2 (2026-12-22).

Escopo: assinatura Android por secrets (`build.gradle.kts`, workflow, APK/AAB,
`build-android-appbundle.sh`) e assinatura Windows via SignPath Foundation
(`release.yml`, `docs/code-signing-policy.md`, `kentron.iss`, runbook). O ponto
de auditoria é o manuseio de segredos/chaves, permissões do workflow, supply
chain do SignPath e verificação de assinatura antes de publicar o artefato.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-22-assinatura-android-e-signpath.py

Saída: docs/audit/2026-12-22-assinatura-android-e-signpath.pdf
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
SAIDA = AQUI / "2026-12-22-assinatura-android-e-signpath.pdf"
TMP = AQUI / "_tmp-audit-signing"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-22"
ESCOPO = "R5/E-014 P2: assinatura Android por secrets e Windows pelo SignPath Foundation"
RODAPE = "Assinatura Android e SignPath Windows R5/E-014 P2 (2026-12-22)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = []

FORTES = [
    "<b>Android — segredo só em ambiente e limpo no fim:</b> o workflow falha alto se "
    "faltar algum dos quatro secrets (<code>ANDROID_KEYSTORE_BASE64</code>, "
    "<code>ANDROID_KEYSTORE_PASSWORD</code>, <code>ANDROID_KEY_ALIAS</code>, "
    "<code>ANDROID_KEY_PASSWORD</code>); decodifica o keystore em "
    "<code>$RUNNER_TEMP/kentron-android-upload.jks</code> com <code>chmod 600</code> e "
    "<code>trap 'rm -f' EXIT</code>, exporta só as variáveis <code>KENTRON_ANDROID_*</code> "
    "lidas pelo Gradle e remove os secrets originais do ambiente antes do build. O base64 "
    "entra no <code>base64 -d</code> por STDIN (não em argv).",
    "<b>Android — falha alta sem fallback silencioso:</b> <code>build.gradle.kts</code> "
    "recusa configuração parcial, recusa release sem as quatro variáveis e só aceita a "
    "chave de debug com <code>KENTRON_ANDROID_ALLOW_DEBUG_SIGNING=1</code> explícito (não "
    "usado pelo workflow). Os scripts <code>build-android-apk.sh</code> e "
    "<code>build-android-appbundle.sh</code> geram APK e AAB; o workflow verifica com "
    "<code>apksigner verify</code> e <code>jarsigner -verify</code> antes de publicar no "
    "rascunho com <code>.sha256</code>. Teste local com keystore temporário produziu APK "
    "(57 MB) e AAB (51 MB) assinados e verificados.",
    "<b>SignPath — artefato temporário e verificação antes de publicar:</b> com "
    "<code>SIGNPATH_ENABLED=true</code>, o instalador sem assinatura é enviado como "
    "<code>windows-installer-unsigned</code> (retenção 1 dia, nome fixo "
    "<code>KentronSetup.exe</code>) e submetido a "
    "<code>signpath/github-action-submit-signing-request@v3</code> (<code>f6fab66…</code> "
    "fixado por SHA), aguardando aprovação manual (3300 s). Só depois de "
    "<code>Get-AuthenticodeSignature</code> retornar <code>Valid</code> o instalador "
    "assinado é renomeado e enviado ao rascunho; qualquer status diferente reprova o job.",
    "<b>SignPath — permissões e configuração explícita:</b> o job de build recebe apenas "
    "<code>contents: write</code> e <code>actions: read</code> (o connector lê o artefato "
    "do próprio workflow com o <code>GITHUB_TOKEN</code> de curta duração); nenhuma chave "
    "privada de assinatura existe no repositório. <code>SIGNPATH_ENABLED</code> é validado "
    "como <code>true</code>/<code>false</code> (outro valor reprova); com <code>true</code>, "
    "faltar <code>SIGNPATH_API_TOKEN</code>, <code>SIGNPATH_ORGANIZATION_ID</code>, "
    "<code>SIGNPATH_PROJECT_SLUG</code> ou <code>SIGNPATH_SIGNING_POLICY_SLUG</code> reprova "
    "antes de assinar. O certificado fica em nome da SignPath Foundation e a política "
    "pública declara isso; o release continua rascunho e cada assinatura é aprovada à mão.",
    "<b>Documentação e metadata:</b> <code>docs/code-signing-policy.md</code> contém a frase "
    "obrigatória, papéis (<code>@jefersonlop3s</code>), processo e privacidade; README e "
    "notas de release apontam para ela. <code>kentron.iss</code> define "
    "<code>VersionInfoCompany/Description/ProductName/ProductVersion</code> para as "
    "restrições de metadata do SignPath. Nenhum binário local é enviado ao SignPath.",
    "<b>Apple e lojas não ampliam a superfície:</b> Mac/iOS seguem sem assinatura por "
    "decisão do dono (alpha com bypass no Mac; iOS mantido para assinatura futura); nenhum "
    "segredo Apple novo, nenhuma publicação em loja e nenhum runner self-hosted entram "
    "nesta entrega. <b>Provas:</b> <code>actionlint</code> verde; "
    "<code>gate-apk-debug.sh</code> verde; release sem env falha com a mensagem esperada; "
    "APK/AAB com keystore temporário verificados; <code>verificar_refs.py</code>, "
    "<code>verificar_adr.py</code> e <code>auditoria_seguranca.py --entrega</code> verdes.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "Workflow só por <code>workflow_dispatch</code>, "
     "tag validada na main; Release permanece rascunho; nada é enviado a loja; o pedido "
     "SignPath é aprovado manualmente pelo dono e o instalador assinado substitui o "
     "sem assinatura apenas no rascunho."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor; <code>actions: read</code> só no "
     "job de build para o connector; o token SignPath é de um CI user com papel Submitter; "
     "secrets Android são do repositório (blast radius menor que org); nenhum self-hosted."),
    ("3. IDOR / caminho", "<b>OK</b>", "Keystore em caminho fixo em <code>$RUNNER_TEMP</code>; "
     "artefato SignPath com nome fixo <code>KentronSetup.exe</code>; nome final usa a tag "
     "já validada por regex/git; nenhuma entrada do usuário vira path ou comando."),
    ("4. Segredos", "<b>OK</b>", "Valores só em <code>secrets.*</code>/variáveis de ambiente; "
     "keystore temporário com chmod 600 e remoção por trap; secrets Android removidos do "
     "ambiente antes do Gradle; nada impresso em log; gitleaks e o gate de segurança verdes; "
     "política de code signing não contém segredo."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Checagem de variáveis vazias, "
     "<code>set -euo pipefail</code> na decodificação, <code>throw</code> no PowerShell para "
     "configuração/assinatura inválida e validação de <code>SIGNPATH_ENABLED</code>; o "
     "artefato só é publicado após <code>Get-AuthenticodeSignature == Valid</code>."),
]

RECOMENDACOES = [
    ("P2 (dono)", "—", "Criar os quatro repository secrets Android com os valores da org "
     "(nomes exatos mapeados no workflow) e rodar <code>platforms=android</code> para "
     "substituir o APK debug do rascunho por APK+AAB assinados."),
    ("P2 (dono)", "—", "Publicar uma release que cumpra a condição Released (o rascunho não "
     "conta), aplicar em signpath.org/apply, instalar o SignPath GitHub App, configurar "
     "vars/secrets e aprovar o primeiro pedido; verificar com Get-AuthenticodeSignature."),
    ("P3", "—", "Rotacionar o token do CI user se houver suspeita; remover o artefato "
     "temporário (expira em 1 dia); atualizar a política/README após a primeira release "
     "assinada; reavaliar elegibilidade se o projeto mudar de licença/modelo."),
]

ACHADOS = []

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
            "O escopo é a entrega <b>R5/E-014 P2 — assinatura</b>: Android por secrets "
            "(<code>apps/kentron_app/android/app/build.gradle.kts</code>, "
            "<code>.github/workflows/release.yml</code>, <code>scripts/build-android-apk.sh</code> "
            "e <code>scripts/build-android-appbundle.sh</code>) e Windows pelo SignPath "
            "Foundation (<code>docs/code-signing-policy.md</code>, "
            "<code>.github/workflows/release.yml</code>, "
            "<code>apps/kentron_app/windows/installer/kentron.iss</code> e "
            "<code>docs/runbooks/2026-12-22-signpath-windows.md</code>). O ponto de auditoria "
            "é o manuseio de segredos e chaves, permissões do workflow, supply chain do "
            "SignPath e a verificação de assinatura antes de publicar. Apple/macOS/iOS "
            "ficaram fora por decisão do dono. Todo ponto foi conferido no código real."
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
            "<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> O "
            "keystore Android vive só em <code>$RUNNER_TEMP</code> por segundos, com chmod "
            "600 e remoção por trap; o Gradle falha alto sem ele; a assinatura Windows usa "
            "certificado da SignPath Foundation no HSM deles, com aprovação manual e "
            "verificação <code>Get-AuthenticodeSignature == Valid</code> antes do rascunho. "
            "Falta apenas a configuração/aplicação do dono (secrets Android, SignPath)."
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
            "<b>Validação:</b> <code>actionlint</code> verde; <code>shellcheck scripts/*.sh</code> "
            "verde; <code>scripts/gate-apk-debug.sh</code> verde; <code>flutter build apk "
            "--release</code> sem variáveis falha com a mensagem explícita; com keystore "
            "temporário local (fora do repositório), <code>build-android-apk.sh</code> e "
            "<code>build-android-appbundle.sh</code> geraram APK (57 MB) e AAB (51 MB) "
            "assinados e conferidos por <code>apksigner verify</code>/<code>jarsigner "
            "-verify</code>; <code>tools/verificar_versao.py</code>, "
            "<code>verificar_refs.py</code>, <code>verificar_adr.py</code> e "
            "<code>auditoria_seguranca.py --entrega</code> verdes. <b>Limites declarados:</b> "
            "os secrets Android ainda não estão no repositório e o SignPath ainda não foi "
            "aplicado/aprovado; o caminho Windows assinado só roda no primeiro dispatch com "
            "<code>SIGNPATH_ENABLED=true</code> e após aprovação manual; Mac/iOS seguem sem "
            "assinatura por decisão do dono."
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
