#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega P3 de publicação na Google Play (2026-12-22).

Escopo: `.github/workflows/play-publish.yml`, `scripts/release/publicar_google_play.py`,
o ajuste de verificação de assinatura do AAB em `.github/workflows/release.yml` e
o runbook `docs/runbooks/publicar-google-play.md`. O ponto de auditoria é o
manuseio do token OIDC/WIF, permissões dos jobs, validação de tag/versão/pacote,
verificação de assinatura/checksum antes do envio e proteção contra publicação
acidental em produção.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-22-publicacao-google-play.py

Saída: docs/audit/2026-12-22-publicacao-google-play.pdf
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
SAIDA = AQUI / "2026-12-22-publicacao-google-play.pdf"
TMP = AQUI / "_tmp-audit-play"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-22"
ESCOPO = "R5/E-014 P3: envio manual do AAB à Google Play via WIF"
RODAPE = "Publicação Google Play R5/E-014 P3 (2026-12-22)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = []

FORTES = [
    "<b>WIF sem chave JSON e token de curta duração:</b> o job <code>publicar</code> usa "
    "<code>google-github-actions/auth@9f7340860df7cdfaba9f643d21e26ff0024a5e77</code> "
    "(v3.1.0 fixado por SHA) com <code>workload_identity_provider</code> e "
    "<code>service_account</code> vindos de variáveis do repositório, "
    "<code>token_format: access_token</code>, escopo único "
    "<code>https://www.googleapis.com/auth/androidpublisher</code> e "
    "<code>create_credentials_file: false</code>. Nenhum secret JSON é criado, baixado "
    "ou gravado; o token só existe em memória/ambiente do passo de envio.",
    "<b>Token nunca em argv nem em log:</b> o token vai para o script apenas por "
    "<code>GOOGLE_PLAY_ACCESS_TOKEN</code> no ambiente do processo; o script não o "
    "imprime, não o inclui em URL e não o passa em argumento. O teste com servidor HTTP "
    "falso confirmou que o token de teste não aparece em stdout nem stderr.",
    "<b>Separação de privilégios entre jobs:</b> <code>preparar</code> recebe "
    "<code>contents: write</code> apenas porque baixar asset de Release em rascunho exige "
    "escrita no conteúdo; ele não tem <code>id-token: write</code> nem fala com o Google. "
    "O job <code>publicar</code> tem <code>contents: read</code> e "
    "<code>id-token: write</code>, sem permissão de escrita no repositório. O artifact "
    "intermediário <code>play-aab</code> expira em 1 dia.",
    "<b>Integridade e assinatura antes do envio:</b> o workflow valida a tag "
    "(<code>vX.Y.Z[-pre]</code>, existente, ancestral de <code>origin/main</code> e igual "
    "à versão dos três manifestos), baixa o AAB e o <code>.sha256</code> do Release da tag, "
    "confere <code>sha256sum -c</code> e exige que o <code>jarsigner -verify</code> "
    "reporte <code>jar verified.</code>. Achado corrigido nesta entrega: "
    "<code>jarsigner -verify</code> sozinho retorna 0 para JAR/AAB não assinado; a "
    "verificação foi endurecida em <code>release.yml</code> e <code>play-publish.yml</code> "
    "e provada nos dois sentidos (AAB assinado passa, ZIP/AAB não assinado reprova).",
    "<b>Proteção contra envio errado:</b> o workflow confere que o provider tem formato de "
    "recurso WIF, que a conta de serviço é <code>*.iam.gserviceaccount.com</code> e que "
    "<code>ANDROID_PACKAGE_NAME</code> é igual ao <code>applicationId</code> lido do "
    "<code>build.gradle.kts</code>. O padrão é <code>track=internal</code> + "
    "<code>release_status=draft</code>; <code>track=production</code> + "
    "<code>completed</code> exige o input <code>confirm=PUBLICAR</code>. A tag e os "
    "inputs entram no script por variáveis de ambiente citadas.",
    "<b>Regras de faixa e recuperação:</b> o script cria um edit, envia o AAB por "
    "<code>uploadType=media</code>, lê a faixa, monta as releases (<code>draft</code> "
    "substitui rascunho anterior e preserva ativas; <code>completed</code> substitui "
    "ativas e preserva rascunhos), recusa <code>versionCode</code> duplicado ou menor "
    "que o máximo da faixa, atualiza a faixa, valida e commita; em qualquer erro tenta "
    "<code>DELETE</code> do edit. Notas têm limite de 500 caracteres validado antes da "
    "API; o idioma é validado por regex.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "Só <code>workflow_dispatch</code>; padrão "
     "rascunho na faixa interna; produção + completed exige <code>confirm=PUBLICAR</code>; "
     "o dono libera o rascunho no Play Console. Nada é publicado automaticamente por tag "
     "ou push."),
    ("2. Permissão no cliente", "<b>OK</b>", "WIF restrito ao repositório e à "
     "<code>refs/heads/main</code>; token OIDC de curta duração com escopo apenas "
     "<code>androidpublisher</code>; conta de serviço com permissões de app no Play "
     "Console (release/testing, sem Admin); job de publicação sem escrita no repositório; "
     "nenhum runner self-hosted."),
    ("3. IDOR / caminho", "<b>OK</b>", "A tag é validada por regex antes de compor o nome "
     "do asset; o AAB é lido de <code>dist/Kentron-${TAG}-android.aab</code>; o pacote é "
     "comparado ao <code>applicationId</code> do Gradle; o script só aceita "
     "<code>--track</code>/<code>--status</code> de listas fechadas; não há caminho vindo "
     "de input livre."),
    ("4. Segredos", "<b>OK</b>", "Sem chave JSON; token temporário só em variável de "
     "ambiente do processo filho, nunca em argv/log/URL; action de auth fixada por SHA; "
     "artifact com retenção de 1 dia; <code>gitleaks</code> e o gate de segurança verdes; "
     "o relatório não contém segredo."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Inputs <code>track</code>/"
     "<code>release_status</code> são <code>choice</code>; <code>notes</code> é validado "
     "em tamanho e idioma; <code>set -euo pipefail</code> nos passos shell; "
     "<code>argparse</code> e validações explícitas no script; erros HTTP mostram status e "
     "mensagem da API sem cabeçalhos/token."),
]

RECOMENDACOES = [
    ("P1 (dono)", "—", "Rodar o workflow uma vez com <code>track=internal</code> e "
     "<code>release_status=draft</code> para validar o WIF e as permissões reais; a "
     "release fica em rascunho no Play Console para revisão antes de liberar aos "
     "testadores."),
    ("P2 (dono)", "—", "Manter as permissões do app no Play Console no mínimo necessário "
     "(Ver informações do app, Editar e excluir apps em rascunho, Liberar apps para as "
     "faixas de teste); permissões herdadas de conta (Política/Links diretos) não são "
     "necessárias para o upload e podem ser ajustadas no nível da conta se desejado."),
    ("P2 (dono)", "—", "Antes de produção, concluir declarações de conteúdo/privacidade e "
     "a primeira liberação exigida pelo Play Console; para <code>production</code> + "
     "<code>completed</code>, usar <code>confirm=PUBLICAR</code> conscientemente."),
    ("P3", "—", "Evoluir para App Store/TestFlight e F-Droid/Flatpak só quando houver "
     "conta/certificados; manter o padrão rascunho e a separação de jobs."),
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
            "O escopo é a entrega <b>R5/E-014 P3 — publicação na Google Play</b>: "
            "<code>.github/workflows/play-publish.yml</code>, "
            "<code>scripts/release/publicar_google_play.py</code>, o endurecimento da "
            "verificação de assinatura do AAB em <code>.github/workflows/release.yml</code> "
            "e o runbook <code>docs/runbooks/publicar-google-play.md</code>. O ponto de "
            "auditoria é o manuseio do token OIDC/WIF, permissões dos jobs, validação de "
            "tag/versão/pacote, integridade/assinatura antes do envio e proteção contra "
            "publicação acidental. Todo ponto foi conferido no código real e nos testes "
            "executados."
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
            "upload é manual, usa token OIDC de curta duração com escopo "
            "<code>androidpublisher</code>, sem chave JSON, e o padrão é rascunho na faixa "
            "interna. A verificação de assinatura do AAB foi corrigida para exigir "
            "<code>jar verified.</code> (o <code>jarsigner -verify</code> sozinho não "
            "reprova arquivo não assinado)."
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
            "<b>Validação:</b> <code>actionlint</code> verde em "
            "<code>release.yml</code> e <code>play-publish.yml</code>; "
            "<code>python3 -m py_compile scripts/release/publicar_google_play.py</code> "
            "verde; teste com servidor HTTP falso cobriu fluxo draft em faixa vazia (AAB "
            "exato e token ausente de stdout/stderr), merge draft/completed, "
            "<code>versionCode</code> duplicado com <code>DELETE</code>, HTTP 403 com "
            "<code>DELETE</code>, token ausente e notas &gt; 500 antes da API; "
            "verificação de assinatura provada nos dois sentidos (AAB assinado passa, "
            "ZIP/AAB não assinado reprova); <code>verificar_refs.py</code>, "
            "<code>documentation.py check</code> e "
            "<code>auditoria_seguranca.py --entrega</code> verdes. <b>Execução real:</b> "
            "os runs <code>51194842995</code> e <code>51195451041</code> falharam porque "
            "a faixa <code>internal</code> já tinha rascunho <code>versionCode 1</code>; o "
            "script passou a permitir que <code>draft</code> substitua rascunho de mesmo "
            "código. O run <code>51196023580</code> ficou verde e commitou o AAB assinado "
            "como rascunho <code>versionCode 1</code> na faixa <code>internal</code> do "
            "pacote <code>com.kentron.kentron_app</code>. <b>Limites declarados:</b> nada "
            "foi liberado a testadores; revisão/liberação no Play Console, declarações de "
            "conteúdo/privacidade/termo e App Store/F-Droid seguem com o dono."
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
