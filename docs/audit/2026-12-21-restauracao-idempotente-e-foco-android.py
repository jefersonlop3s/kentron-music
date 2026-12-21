#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega: restauração idempotente do backup e foco de escuta que não trava no Android.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-21-restauracao-idempotente-e-foco-android.py

Saída: docs/audit/2026-12-21-restauracao-idempotente-e-foco-android.pdf

Escopo: `crates/kentron_ffi/src/backup.rs` (`aplicar`: religar o áudio de todas as obras com
`audio/<obra>/` no manifesto, não só as escritas agora), `apps/kentron_app/lib/src/stage/player_engine.dart`
(`JustAudioEngine.tocar`: não esperar o future de `just_audio.play()`, que só completa ao pausar/terminar),
o teste de integração `integration_test/seis_obras_com_stems_plataforma_test.dart` e o ajuste do
`integration_test/estudo_audio_plataforma_test.dart`. Ficam fora: o modelo ONNX, a análise, a cifra,
os bindings FFI (nenhuma função/campo novo) e o backup em si (formato inalterado).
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
SAIDA = AQUI / "2026-12-21-restauracao-idempotente-e-foco-android.pdf"
TMP = AQUI / "_tmp-audit-restauracao"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-21"
ESCOPO = (
    "Restauração idempotente do backup (religar áudio de toda obra do manifesto) e "
    "foco de escuta no Android (tocar não espera o fim da música)"
)
RODAPE = "Restauração idempotente e foco Android"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

ACHADOS = [
    (
        "N-32",
        "informativa",
        "crates/kentron_ffi/src/bridge.rs (excluir_stems) · crates/mir_engine/src/mixdown.rs",
        "<b>(Da entrega anterior, ainda aberto) Mixdowns antigos continuam no disco local</b> como arquivos "
        "órfãos de <code>&lt;biblioteca&gt;/mixdown/</code>: a chave agora inclui a revisão do pipeline, então "
        "não são servidos, mas não há índice para apagá-los junto com os stems. É áudio derivado do próprio "
        "usuário, no aparelho dele, sem publicação nem rede. <b>Sem mudança nesta entrega</b>; os arquivos "
        "antigos do Motorola continuam locais e inertes.",
    ),
]

FORTES = [
    "<b>A ampliação do relink não abre caminho:</b> em <code>backup.rs::aplicar</code>, a lista de obras "
    "vem dos itens <code>audio/&lt;obra&gt;/…</code> do manifesto. Todo item do manifesto já passou por "
    "<code>caminho_seguro</code> em <code>conferir</code> (que recusa caminho absoluto e qualquer componente "
    "<code>..</code> ou raiz) antes de qualquer escrita; <code>obras</code> é apenas o primeiro componente "
    "depois de <code>audio/</code>.",
    "<b>O relink só aceita o áudio certo:</b> <code>religar_audio</code> procura um arquivo em "
    "<code>&lt;base&gt;/audio/&lt;obra&gt;/</code> cujo sha256 é o hash declarado na gravação; hash diferente é "
    "ignorado e a obra entra em <code>nao_religados</code>. O novo caminho que vai para o <code>meta.json</code> "
    "é sempre dentro da biblioteca restaurada; nada lê ou escreve fora de <code>base_dir</code>.",
    "<b>Regressão funcional fechada com teste nos dois sentidos:</b> restaurar o mesmo backup com o áudio "
    "igual e o <code>meta.json</code> em conflito substituído deixava o meta apontando o caminho de origem; "
    "agora o relink roda para todo áudio do manifesto. O teste estendido "
    "<code>backup_leva_o_audio_e_a_restauracao_religa_pelo_hash</code> prova a reaplicação; a mutação que "
    "volta a olhar só <code>resultado.escritos</code> reprova (confirmado em 2026-12-21).",
    "<b>O <code>tocar()</code> não prende mais a troca de foco:</b> o contrato do <code>just_audio</code> diz "
    "que <code>play()</code> completa ao pausar/terminar; aguardá-lo mantinha <code>_trocandoFoco</code> preso e "
    "desabilitava o seletor no Android. <code>JustAudioEngine.tocar()</code> inicia o play e trata o future "
    "longo em segundo plano, reportando erro ao Flutter em vez de engolir. A prova física no Android mede "
    "<b>3 ms</b> para retornar <code>tocar()</code> num WAV de 1,5 s (a posição avança 904 ms em 900 ms); o "
    "teste novo exige retorno &lt; 1000 ms e a posição &gt; 0, então o código antigo reprovaria.",
    "<b>Sem nova superfície de segurança:</b> nenhuma função da ponte, campo DTO, binding FRB, rota, "
    "permite ou segredo foi criado. A mudança na ponte é interna a <code>backup::aplicar</code>; o app "
    "continua local-first, sem rede nesse caminho, e a publicação/projeção não é tocada.",
    "<b>Falha é ruidosa:</b> erro de hash, arquivo ausente ou corrupção do ZIP continuam virando erro/lista "
    "de recusadas visível; o backup é conferido antes de escrever e a aplicação não usa fallback silencioso.",
    "<b>Sem segredo novo:</b> nenhuma chave/token entrou em código, teste, ARB, script ou documento; os "
    "hashes de áudio e do modelo são identificadores públicos locais.",
]

CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "Nada novo é publicado/exportado; backup e stems continuam locais ao aparelho."),
    ("2. Permissão no cliente", "<b>N/A</b>", "Não há papéis nem servidor; o próprio usuário decide restaurar/substituir."),
    (
        "3. IDOR / caminho",
        "<b>OK</b>",
        "Todo caminho do manifesto passa por <code>caminho_seguro</code> antes de escrita/relink; "
        "<code>religar_audio</code> só usa arquivo cujo sha256 confere com a gravação e escreve dentro de "
        "<code>base_dir/audio/&lt;obra&gt;</code>.",
    ),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo; sem log novo; sha256 de áudio/modelo já existiam."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "ZIP/manifesto são entrada não confiável e seguem validados "
     "(esquema, tamanho, hash, caminho); o reparo de player apenas reporta erros ao Flutter, sem HTML/XML."),
]

RECOMENDACOES = [
    ("P3", "N-32", "Opcional: limpar mixdowns órfãos por gravação ao excluir/re-separar (já registrado na entrega anterior)."),
]

ISSUES = [
    (
        "1",
        "[Segurança] Limpar mixdowns órfãos por gravação (N-32, da entrega anterior)",
        "security, severidade:informativa",
        "O cache <biblioteca>/mixdown/ guarda mixdowns antigos que não são mais servidos pela chave com revisão.",
        "crates/mir_engine/src/mixdown.rs (chave_do_mixdown) · crates/kentron_ffi/src/bridge.rs (excluir_stems)",
        "Áudio derivado do usuário ocupa disco local até limpeza manual; sem exposição externa.",
        "Manter um índice por hash do áudio ou apagar os mixdowns da gravação ao excluir os stems.",
        ["Nenhum mixdown antigo é servido (já provado pela chave com revisão).", "Se houver limpeza, teste não apaga mixdown de outra gravação."],
    )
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
        plt.xticks(fontsize=8, rotation=10)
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
    grafico([("cache local (N-32)", len(ACHADOS))], "Achados por categoria", "barras", TMP / "barras.png", ["#374151"])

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
            "Esta entrega valida no <b>Motorola edge 50 neo</b> (Android 16, API 36) o relato do dono de que "
            "não era possível ouvir stems no smartphone. O diagnóstico achou o dado ausente/inválido (só "
            "Ousado Amor tinha áudio, com manifesto de stems sem revisão; Essência e Galileu eram cartões sem "
            "gravação) e, ao transferir seis obras com stems revisão 3 pelo Backup, a prova física revelou dois "
            "defeitos reais de código, ambos corrigidos: <b>(1)</b> reaplicar o backup com o áudio igual e o "
            "<code>meta.json</code> em conflito substituído deixava a gravação apontando o caminho de origem, "
            "porque o relink só olhava itens escritos agora; <b>(2)</b> <code>JustAudioEngine.tocar()</code> "
            "aguardava o future de <code>just_audio.play()</code>, que só completa ao pausar/terminar, travando "
            "a troca de foco/<code>_trocandoFoco</code> no Android. <b>Toca a ponte FFI</b> internamente "
            "(<code>backup::aplicar</code>) e o engine Dart; a auditoria foi completa. As cinco categorias "
            "foram mapeadas à stack local-first: publicação, papéis (N/A), acesso por caminho/id, segredos e "
            "entrada/saída. Todo achado foi conferido no código; a correção do relink foi provada nos dois "
            "sentidos por mutação, e o conjunto inteiro foi validado no aparelho físico."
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
            "<b>Nenhum achado crítico, alto, médio ou baixo.</b> Fica o informativo já aberto N-32 (mixdowns "
            "órfãos locais); nenhum achado de segurança novo. Os dois defeitos corrigidos e provados são "
            "funcionais: restauração repetida e início de reprodução no Android."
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
            "<b>Local:</b> <code>cargo fmt --check</code>, <code>cargo clippy --workspace --all-targets -D "
            "warnings</code>, <code>cargo test --workspace</code> <b>1017 verdes (4 ignorados)</b>, "
            "<code>flutter analyze</code> limpo, <code>flutter test</code> <b>1118 verdes (6 pulados)</b>. "
            "<b>Sentido negativo do backup:</b> com o relink restrito a <code>resultado.escritos</code> "
            "(código antigo), o teste estendido reprova com <code>religados: []</code> em vez de "
            "<code>[\"obra-a\"]</code>; restaurado e verde depois. <b>Aparelho físico (Motorola edge 50 neo, "
            "Android 16, API 36, depuração sem fio por proxy local Perl):</b> APK debug arm64 instalado com "
            "<code>-r</code> (lastUpdateTime 2026-12-21 05:34:07; firstInstallTime 2026-12-20 09:03:54 "
            "preservado). <code>integration_test/estudo_audio_plataforma_test.dart</code> passou: "
            "<code>ms_do_tocar=3</code>, posição 904 ms após 900 ms (o código antigo aguardava ~1500 ms do WAV "
            "de 1,5 s; o teste agora exige &lt; 1000 ms). <code>integration_test/"
            "seis_obras_com_stems_plataforma_test.dart</code> passou: restauração real do backup "
            "(primeira aplicação: 67 itens, 61 novos, 4 iguais, 2 conflitos, 0 corrompidos; 63 escritos, "
            "6 áudios religados, 4 obras indexadas, 0 recusadas), depois 6 obras + Ousado Amor (<code>EXTRA_ID"
            "</code>) com 4 focos cada = <b>28/28</b> mixdowns no player real com posição ~1196–1200 ms e "
            "troca de foco da tela gravada em <code>ajustes.json</code> para Bateria, Baixo, Teclado e Voz. "
            "Antes da restauração o próprio teste registrou o relato: Ousado com "
            "<code>tem_audio=true stems_validos=false</code>, Essência e Galileu sem gravação (o telefone "
            "realmente não tinha stems válidos). O arquivo de backup de 1,8 GB foi removido do aparelho depois "
            "da validação; os seis WAV de stems por obra, os seis MP3 de áudio, a cifra e as análises (BPM) "
            "ficaram na Biblioteca do celular, com o app regular aberto na Biblioteca mostrando 7 músicas. "
            "<b>Não provado:</b> iOS físico, APK release e a audição humana subjetiva (as posições e os "
            "stem/mix foram medidos por correlação e player, não ouvidos pelo agente)."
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
