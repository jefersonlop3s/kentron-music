#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega de separação de stems (2026-12-23).

Escopo: reamostragem polifásica/paralela (`resample.rs`, `stems_onnx.rs`),
progresso por etapas (`EventoProgresso`, `EtapaSeparacao`, `ProgressoStems`),
marcador de separação interrompida (`bridge.rs`, `pesos_do_separador.dart`,
`AudioImportPage`/`StudyPage`/`separacao_de_stems.dart`) e textos ARB.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit2/bin/python" docs/audit/2026-12-23-stems-reamostragem-etapas-e-marcador.py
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
SAIDA = AQUI / "2026-12-23-stems-reamostragem-etapas-e-marcador.pdf"
TMP = AQUI / "_tmp-audit-stems-2"
PROJETO = "Kentron Music Hub"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-23"
ESCOPO = "E-005: separação de stems — reamostragem polifásica, etapas e marcador de interrupção"
RODAPE = "Reamostragem, etapas e marcador de interrupção (2026-12-23)"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}
ACHADOS = []

FORTES = [
    "<b>Reamostragem otimizada sem mudar a fórmula:</b> "
    "<code>mir_engine::resample::reamostrar</code> pré-calcula a tabela de pesos por "
    "fase fracionária para a razão racional (147 fases em 48→44,1 kHz, limite 4096; "
    "acima disso cai em <code>reamostrar_direto</code>) e acumula em <code>f32</code> "
    "sobre amostras contíguas; o estéreo reamostra os dois canais em paralelo com "
    "<code>std::thread::scope</code>. O teste novo "
    "<code>tabela_polifasica_bate_com_a_referencia</code> compara com a fórmula "
    "<code>f64</code> de referência (diferença máxima &lt; 2e-4) e os testes "
    "existentes de amplitude, frequência, comprimento e anti-alias continuam verdes.",
    "<b>Etapas reais, não estimativa:</b> <code>EventoProgresso</code> "
    "(<code>Reamostrando</code>, <code>CarregandoModelo</code>, "
    "<code>Chunk{atual,total}</code>) é emitido nos pontos reais do pipeline; a ponte "
    "traduz para <code>EtapaSeparacao</code> e envia em <code>ProgressoStems.etapa</code> "
    "por <code>StreamSink</code>. A barra fica indeterminada só nas fases de preparação; "
    "vira determinada em <code>Separando</code>/<code>Concluida</code>, com porcentagem "
    "real dos chunks (clamp 0..1). O evento final mantém a garantia de trazer "
    "<code>stems</code> ou <code>erro</code>.",
    "<b>Marcador de tentativa interrompida contido e best-effort:</b> a ponte grava "
    "<code>&lt;base_dir&gt;/.separacao_em_andamento</code> (nome fixo, sem entrada "
    "do usuário) antes de chamar o separador e o remove no sucesso (inclusive cache "
    "miss) ou em erro capturado; a remoção só ocorre depois de o manifesto ser "
    "gravado no sucesso. Falhas de E/S do marcador são relatadas em stderr "
    "(<code>eprintln!</code>), nunca viram exceção que invalide a separação. O "
    "marcador não cria o diretório <code>stems/</code> antes de o hash/confiança dos "
    "pesos ser validado (teste de pesos errados continua sem cache).",
    "<b>Consumo único e aviso nas duas telas:</b> "
    "<code>consumirSeparacaoInterrompidaNaBiblioteca</code> lê e apaga "
    "<code>&lt;biblioteca&gt;/.separacao_em_andamento</code>, devolvendo <code>true</code> "
    "uma única vez; <code>AudioImportPage</code> e <code>StudyPage</code> chamam a "
    "verificação no primeiro frame e mostram o diálogo i18n. Falha de leitura do "
    "marcador (advisory) não derruba a tela; o caminho não abre nova permissão nem "
    "superfície de segredo.",
    "<b>Fronteira FFI revisada:</b> mudança limitada a enum/DTO tipado e callback "
    "interno; <code>base_dir</code>/<code>caminho</code> continuam com a mesma "
    "contenção (<code>hash_do_arquivo</code>, <code>stems/&lt;hash&gt;</code>, "
    "manifesto e <code>conferir_pesos</code>). Não há novo comando de rede, "
    "exportação ou projeção. O relatório não contém segredo nem dados do aparelho.",
    "<b>l10n e acessibilidade:</b> cinco chaves novas nos ARBs pt/en/es "
    "(Preparando, Lendo, Reamostrando, Carregando modelo, Interrompida) e a "
    "mensagem usa “O sistema encerrou o app”, neutra para Android/desktop; "
    "chaves de teste preservadas; <code>check_arb.py</code> e "
    "<code>verificar_l10n.py --tudo</code> verdes.",
    "<b>Provas:</b> <code>flutter analyze</code> sem issues; "
    "<code>flutter test</code> <b>1252 verdes (7 pulados)</b> — testes novos de "
    "etapas 0→Lendo→Reamostrando→Carregando→42%→84%→resultado, diálogo de "
    "interrupção em <code>AudioImportPage</code> e <code>StudyPage</code>, consumo "
    "único do marcador; <code>bridge_test.dart</code> valida "
    "<code>EtapaSeparacao</code>; <code>bridge.rs</code> cobre encaminhamento de "
    "eventos e criação/remoção do marcador em sucesso e falha; "
    "<code>mir_engine</code> resample <b>8</b>. No Motorola edge 50 neo físico "
    "(Android 16/API 36, USB, WAV de 20 s/4 chunks), a medição anterior com CPU "
    "foi 70,8 s totais (1º chunk em 39,3 s); a nova build fechou em <b>53,1 s</b> "
    "totais (preparação até iniciar o separador em 11,6 s; resamostragem ~0,21 s; "
    "carregamento do modelo ~10,7 s; 1º chunk concluído em 21,7 s; 4 chunks "
    "~10 s cada), com as etapas observadas na ordem e o marcador presente durante "
    "a corrida e ausente ao final. O aparelho foi restaurado (APK debug regular, "
    "<code>firstInstallTime</code> preservado, WAV/cache de teste removidos, "
    "<code>screen_off_timeout</code> em 30000 ms).",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A / OK</b>", "A entrega não publica nem projeta "
     "conteúdo de terceiro; não toca o portão <code>sheet::pode_publicar</code>. "
     "A separação continua local-first e o cache de stems permanece por hash."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor/papéis (N/A). Nenhuma "
     "permissão nova no manifesto; o marcador é um arquivo oculto no diretório "
     "privado da biblioteca do app e o aviso é só informativo, com botão "
     "<b>Entendi</b>."),
    ("3. IDOR / caminho", "<b>OK</b>", "O novo arquivo tem nome fixo "
     "<code>.separacao_em_andamento</code> dentro de <code>base_dir</code> "
     "(recebido pela ponte da biblioteca do app, não de texto do usuário); "
     "nenhum segmento de caminho novo vem do áudio ou da rede. O caminho de "
     "consumo no Dart é <code>&lt;biblioteca&gt;/.separacao_em_andamento</code>; "
     "a contenção existente de <code>base_dir</code>/<code>caminho</code> "
     "(<code>hash_do_arquivo</code>, <code>stems/&lt;hash&gt;</code>) não mudou."),
    ("4. Segredos", "<b>OK</b>", "Nenhum token/segredo novo; os dados do "
     "marcador são uma linha fixa; os testes e este PDF não contêm segredo nem "
     "dados pessoais do aparelho; gitleaks e o gate de segurança verdes."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Tipos fechados na ponte "
     "(<code>EtapaSeparacao</code>/<code>EventoProgresso</code>); porcentagem "
     "limitada a 0..1; erros do stream chegam como <code>erro</code> e mantêm o "
     "alerta explícito + erro inline; o marcador é advisory: falha de leitura ou "
     "remoção não derruba a tela e remoção no Rust é logada em stderr se falhar."),
]
RECOMENDACOES = [
    ("P1", "—", "Rodar um A/B de qualidade do resampler em áudio real 48 kHz "
     "(correlação/erro RMS por banda e audição) e repetir a medição física numa "
     "faixa longa (ex.: 315 s) para confirmar o ganho em produção; a tabela "
     "f32 já tem prova sintética de equivalência (&lt; 2e-4) contra a fórmula de "
     "referência."),
    ("P2", "—", "O maior custo restante da preparação é o carregamento/compilação "
     "do ORT (~10,7 s no aparelho). Próximo alvo: investigar reutilização de "
     "sessão/threads do ORT e cache de sessão, sem trocar o CPU EP."),
    ("P3", "—", "Se o marcador for adotado também no desktop, manter o texto "
     "neutro de plataforma e verificar que um crash/exceção não deixe falso "
     "positivo após separação concluída (a remoção já ocorre só após o "
     "manifesto)."),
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
            "O escopo é a entrega E-005 de 2026-12-23: reamostragem polifásica e "
            "paralela (<code>resample.rs</code>, <code>stems_onnx.rs</code>), progresso "
            "por etapas (<code>EventoProgresso</code>, <code>EtapaSeparacao</code>, "
            "<code>ProgressoStems</code>), marcador persistente de separação "
            "interrompida na ponte e nas telas (<code>bridge.rs</code>, "
            "<code>pesos_do_separador.dart</code>, "
            "<code>separacao_de_stems.dart</code>, "
            "<code>AudioImportPage</code>/<code>StudyPage</code>) e textos ARB. Todo "
            "ponto foi conferido no código real, nos testes e na execução no aparelho "
            "físico."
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
            "A reamostragem mantém a mesma fórmula matemática e ganhou tabela de "
            "fases/paralelismo; o progresso mostra etapas reais e chunks reais; o "
            "marcador fica contido em <code>base_dir</code>, é consumido uma vez e "
            "não altera a política de memória (ADR-0062). Os tempos melhoraram no "
            "aparelho físico: total 70,8 s → 53,1 s e primeiro chunk 39,3 s → "
            "21,7 s."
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
            "<b>Validação local:</b> <code>flutter analyze</code> sem issues; "
            "<code>flutter test</code> <b>1252 verdes (7 pulados)</b> (novos: etapas "
            "de preparação/porcentagem, diálogo de interrupção nas duas telas e "
            "consumo único do marcador; <code>bridge_test.dart</code> valida "
            "<code>EtapaSeparacao.preparando</code>/<code>concluida</code>); "
            "<code>cargo test --workspace --lib</code> verde (resample 8, "
            "<code>kentron_ffi</code> evento/marcador e regressão de pesos "
            "errados); <code>check_arb.py</code> e "
            "<code>verificar_l10n.py --tudo</code> verdes; "
            "<code>auditoria_seguranca.py</code> sem bloqueantes/avisos. "
            "<b>Aparelho físico (Motorola edge 50 neo, Android 16/API 36, USB):</b> "
            "teste temporário de integração com WAV de 20 s (48 kHz estéreo, "
            "4 chunks) e o modelo <code>htdemucs_6s.onnx</code> instalado: etapas "
            "observadas <code>preparando@0,01 s</code>, "
            "<code>decodificando@0,73 s</code>, "
            "<code>reamostrando@0,75 s</code>, "
            "<code>carregandoModelo@0,96 s</code>, "
            "<code>separando@0/@0,25/@0,50/@0,75/@1,00</code> em "
            "<code>11,6/21,7/32,6/42,7/52,9 s</code>, "
            "<code>concluida@53,0 s</code>; marcador existiu durante a separação "
            "e foi removido ao final. Antes (CPU EP, mesmo arquivo/modelo): "
            "70,8 s totais e 1º chunk em 39,3 s. Depois do teste o APK debug "
            "regular foi reinstalado com <code>firstInstallTime</code> "
            "preservado (2026-12-22 23:23:44), WAV/cache do teste removidos e "
            "<code>screen_off_timeout</code> restaurado para 30000 ms. "
            "<b>Limites declarados:</b> a medição física foi com WAV sintético de "
            "20 s (não uma música real longa); a qualidade do resampler em áudio "
            "real depende de A/B auditivo/espectral (P1); o carregamento do modelo "
            "segue como maior custo (P2)."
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
