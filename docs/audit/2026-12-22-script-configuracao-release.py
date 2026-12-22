#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega de automação de configuração (2026-12-22).

Escopo: `scripts/configurar-release.sh` (secrets Android via STDIN/keytool e setup
de Workload Identity Federation do Google Play), runbooks atualizados e o estado
resultante no repositório/GCP. O ponto de auditoria é o manuseio de segredos,
a ausência de chave JSON de longa duração, o escopo do provider OIDC e as
permissões/condições aplicadas.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-22-script-configuracao-release.py

Saída: docs/audit/2026-12-22-script-configuracao-release.pdf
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
SAIDA = AQUI / "2026-12-22-script-configuracao-release.pdf"
TMP = AQUI / "_tmp-audit-config"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-22"
ESCOPO = "R5/E-014: script de configuração de release (secrets Android e WIF Google Play)"
RODAPE = "Script de configuração de release (2026-12-22)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = []

FORTES = [
    "<b>Android — segredo nunca em argv nem em arquivo temporário:</b> "
    "<code>scripts/configurar-release.sh android</code> lê o keystore e as senhas de "
    "<code>~/.kentron/</code>, valida o arquivo e o alias com <code>keytool</code> usando "
    "<code>-storepass:env</code>/<code>-keypass:env</code> (o valor não entra na linha de "
    "comando), confere o round-trip base64 por pipe e envia cada secret ao "
    "<code>gh secret set</code> pelo STDIN. O script não usa <code>set -x</code> e não "
    "imprime valores; o <code>--dry-run</code> só mostra nomes de secrets e caminhos.",
    "<b>Android — falha alta antes de gravar:</b> arquivos ausentes/vazios, senha só com "
    "quebras de linha, alias vazio, keystore que não abre no <code>keytool</code>, senha da "
    "chave inválida ou round-trip base64 divergente interrompem o script com erro explícito "
    "antes de qualquer <code>gh secret set</code>. O script avisa se os arquivos locais não "
    "estão com permissão 600/400.",
    "<b>Android — variável de pacote corrigida:</b> a variável "
    "<code>ANDROID_PACKAGE_NAME</code> estava com valor placeholder igual ao nome; o script "
    "passou a garantir <code>com.kentron.kentron_app</code> e o <code>status</code> alerta "
    "para qualquer variável cujo valor seja igual ao nome.",
    "<b>Google Play — WIF sem chave JSON de longa duração:</b> "
    "<code>scripts/configurar-release.sh google-wif</code> não cria nem baixa chave de "
    "conta de serviço; ativa <code>iamcredentials</code>, <code>sts</code> e "
    "<code>androidpublisher</code>, cria/atualiza pool e provider OIDC do GitHub Actions, "
    "concede <code>roles/iam.workloadIdentityUser</code> ao <code>principalSet</code> do "
    "repositório, grava as variáveis não-secretas <code>GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER</code> "
    "e <code>GOOGLE_PLAY_SERVICE_ACCOUNT</code> e remove o secret JSON legado se existir. "
    "O script apenas avisa (sem imprimir segredo) se houver chaves de usuário antigas na "
    "conta de serviço.",
    "<b>Google Play — condição de menor privilégio no provider:</b> o provider OIDC "
    "<code>github</code> no pool <code>github-actions</code> só aceita tokens com "
    "<code>assertion.repository == 'jefersonlop3s/kentron-music'</code> e "
    "<code>assertion.ref == 'refs/heads/main'</code>; o mapeamento inclui "
    "<code>attribute.repository</code>, <code>attribute.ref</code> e "
    "<code>attribute.actor</code>, e a conta de serviço só recebe o papel de Workload "
    "Identity User para o <code>principalSet</code> desse repositório. O recurso do provider "
    "foi conferido em <code>ACTIVE</code>.",
    "<b>Idempotência e observabilidade sem segredo:</b> o script pode ser reexecutado "
    "(segunda execução atualizou o provider e o binding sem duplicar); o subcomando "
    "<code>status</code> mostra apenas nomes de secrets, variáveis não-secretas e o estado "
    "do provider. <code>--dry-run</code> não grava secrets, variáveis nem recursos no GCP. "
    "<b>Provas:</b> <code>shellcheck</code> e <code>bash -n</code> verdes; teste hermético "
    "com <code>gh</code> falso confirmou por hash/tamanho que os quatro valores chegam "
    "idênticos aos arquivos e que nenhum segredo aparece na saída; execuções reais de "
    "<code>android</code> e <code>google-wif</code> concluídas; "
    "<code>verificar_refs.py</code>, <code>verificar_adr.py</code> e "
    "<code>auditoria_seguranca.py --entrega</code> verdes.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "O script só configura credenciais; não publica "
     "release nem envia artefato a loja. O provider WIF é restrito ao repositório e à "
     "<code>main</code>; o convite da conta de serviço no Play Console continua manual e "
     "o upload do AAB à Play segue fora do workflow (P3, disparo manual)."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor. A conta de serviço recebe "
     "apenas <code>roles/iam.workloadIdentityUser</code> para o <code>principalSet</code> "
     "do repositório; o GitHub só obtém token OIDC de curta duração em jobs com "
     "<code>id-token: write</code> (documentado para o job P3). Nenhum runner self-hosted."),
    ("3. IDOR / caminho", "<b>OK</b>", "Os caminhos locais padrão ficam em "
     "<code>~/.kentron/</code> e podem ser sobrescritos por variável de ambiente do dono; "
     "não há entrada de usuário externo. O nome do provider e as variáveis GitHub são "
     "derivados de constantes/repo validado, não de texto livre."),
    ("4. Segredos", "<b>OK</b>", "Valores Android só em arquivos locais 600 e no STDIN do "
     "<code>gh</code>; <code>keytool</code> recebe senha por variável de ambiente do filho; "
     "nenhum arquivo temporário de segredo; nenhuma chave JSON do Google; o secret legado "
     "<code>GOOGLE_PLAY_SERVICE_ACCOUNT_JSON</code> está ausente; gitleaks e o gate de "
     "segurança verdes."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Argumentos são uma lista fechada "
     "(<code>android</code>, <code>google-wif</code>, <code>status</code>); "
     "<code>set -euo pipefail</code>; validações explícitas de arquivos, alias, "
     "<code>keytool</code>, round-trip base64, autenticação <code>gh</code>/<code>gcloud</code> "
     "e projeto/conta de serviço antes de qualquer mutação."),
]

RECOMENDACOES = [
    ("P1 (dono)", "—", "No Play Console, convidar "
     "<code>kentron-play-publisher@kentron-music.iam.gserviceaccount.com</code> em "
     "Usuários e permissões com permissão de release e, se solicitado, vincular o projeto "
     "<code>kentron-music</code> em API access."),
    ("P2 (dono)", "—", "Revogar no Google Cloud qualquer chave JSON de usuário que ainda "
     "exista na conta de serviço (o script avisa a quantidade); com WIF não é necessário "
     "baixar nem guardar chave."),
    ("P2 (dono)", "—", "Corrigir ou remover as variáveis <code>APPLE_APP_ID</code> e "
     "<code>WINDOWS_APP_ID</code>, que ainda têm valor placeholder igual ao nome e não são "
     "usadas pelo workflow; manter <code>ANDROID_PACKAGE_NAME=com.kentron.kentron_app</code>."),
    ("P3", "—", "No job manual de upload à Play, usar <code>permissions: id-token: write</code> "
     "e <code>contents: read</code>, <code>google-github-actions/auth</code> fixado por SHA "
     "com as variáveis <code>GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER</code>/"
     "<code>GOOGLE_PLAY_SERVICE_ACCOUNT</code>, sem recriar o secret JSON."),
    ("P2 (dono)", "—", "SignPath segue pendente de publicar release pública, aplicar no "
     "SignPath Foundation, instalar o GitHub App e aprovar o primeiro pedido; manter "
     "<code>SIGNPATH_ENABLED</code> ausente/false até lá."),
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
            "O escopo é a entrega de automação de configuração do release: "
            "<code>scripts/configurar-release.sh</code> (subcomandos <code>android</code>, "
            "<code>google-wif</code> e <code>status</code>), "
            "<code>docs/runbooks/assinar-release-android.md</code>, "
            "<code>docs/runbooks/configurar-wif-google-play.md</code> e o estado aplicado no "
            "repositório GitHub e no projeto GCP <code>kentron-music</code>. O ponto de "
            "auditoria é o manuseio de segredos, a ausência de chave JSON de longa duração, "
            "o escopo do provider OIDC e as permissões/condições aplicadas. Todo ponto foi "
            "conferido no código real e nos comandos executados."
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
            "<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> Os "
            "secrets Android são enviados por STDIN ao <code>gh</code> e validados antes por "
            "<code>keytool</code> com senha por ambiente; o WIF foi configurado sem chave "
            "JSON, com provider restrito ao repositório e à <code>main</code>. Ficam "
            "pendentes apenas ações manuais do dono (convite da conta de serviço no Play "
            "Console, eventuais chaves antigas e SignPath) e o job de upload do AAB (P3)."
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
            "<b>Validação:</b> <code>shellcheck scripts/configurar-release.sh</code> e "
            "<code>bash -n</code> verdes; <code>--dry-run android</code> validou o keystore "
            "com <code>keytool</code> e o round-trip base64 sem gravar; <code>--dry-run "
            "google-wif</code> mostrou os comandos sem mutar; teste hermético com "
            "<code>gh</code> falso confirmou por hash/tamanho os quatro valores e a variável "
            "do pacote, sem segredo na saída; casos negativos (sem comando, comando inválido, "
            "keystore ausente, senha errada) reprovaram com erro explícito; execuções reais "
            "de <code>android</code> e <code>google-wif</code> concluídas e a segunda "
            "execução de <code>google-wif</code> confirmou idempotência; "
            "<code>scripts/configurar-release.sh status</code> confirmou os secrets e as "
            "variáveis sem exibir valores; <code>verificar_refs.py</code>, "
            "<code>verificar_adr.py</code> e <code>auditoria_seguranca.py --entrega</code> "
            "verdes. <b>Limites declarados:</b> o convite da conta de serviço no Play Console "
            "não tem API e segue manual; o job de upload do AAB à Play (P3) ainda não existe; "
            "o SignPath segue aguardando aplicação/aprovação do dono; "
            "<code>APPLE_APP_ID</code> e <code>WINDOWS_APP_ID</code> ainda têm placeholder e "
            "não são usados pelo workflow."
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
