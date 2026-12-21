#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Stems em tempo real: reamostragem do estéreo 48 kHz, revisão 3 do pipeline e exclusão/re-separação do cache**.

Rode num venv isolado (reportlab + matplotlib + pymupdf):

    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-21-stems-revisao-3-e-exclusao.py

Saída: docs/audit/2026-12-21-stems-revisao-3-e-exclusao.pdf

Escopo: o fix de `preparar_audio` em `crates/mir_engine/src/stems_onnx.rs`, a subida de `REVISAO_PIPELINE`
para 3, a chave do mixdown em `crates/mir_engine/src/mixdown.rs`, a função nova da ponte
`excluir_stems(base_dir, caminho_audio)` em `crates/kentron_ffi/src/bridge.rs` e a limpeza do diretório
ao refazer em `separar_com_separador`; no app, os botões de excluir/re-separar no Estudo e na importação.
Ficam de fora o modelo ONNX e seus pesos (inalterados), o motor de análise e a cifra.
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
SAIDA = AQUI / "2026-12-21-stems-revisao-3-e-exclusao.pdf"
TMP = AQUI / "_tmp-audit-stems"
PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-21"
ESCOPO = "Stems em tempo real: estéreo 48 kHz reamostrado, revisão 3 do pipeline e exclusão/re-separação do cache"
ESCOPO_RODAPE = "Stems: estéreo 48 kHz, revisão 3 e exclusão"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
}

estilos = getSampleStyleSheet()
TITULO = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=17, leading=21)
SUBTITULO = ParagraphStyle(
    "subtitulo", parent=estilos["Normal"], fontSize=10, textColor=colors.HexColor("#555555")
)
SECAO = ParagraphStyle("secao", parent=estilos["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
CORPO = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
CELULA = ParagraphStyle("celula", parent=estilos["BodyText"], fontSize=8.5, leading=11)
CELULA_B = ParagraphStyle(
    "celula_b", parent=CELULA, fontName="Helvetica-Bold", textColor=colors.white
)
ISSUE = ParagraphStyle("issue", parent=estilos["Code"], fontSize=7.8, leading=10, leftIndent=0)

# Achado em aberto: (id, severidade, onde, descrição)
ACHADOS = [
    (
        "N-32",
        "informativa",
        "crates/kentron_ffi/src/bridge.rs (excluir_stems) · crates/mir_engine/src/mixdown.rs (chave_do_mixdown) · "
        "apps/kentron_app/lib/src/stage/{audio_import_page.dart,study_page.dart}",
        "<b>Mixdowns antigos ficam no disco como arquivos órfãos.</b> A chave do mixdown agora inclui a revisão "
        "do pipeline (3), então os arquivos de <code>&lt;biblioteca&gt;/mixdown/&lt;chave&gt;.wav</code> gerados "
        "com os stems lentos <b>não são mais servidos</b>; porém <code>excluir_stems</code> apaga apenas "
        "<code>&lt;biblioteca&gt;/stems/&lt;hash&gt;/</code> e não sabe quais chaves antigas de mixdown "
        "pertenciam àquela gravação. Eles continuam no disco local do próprio usuário, sem publicação, sem "
        "índice e sem rede; o custo é espaço em disco e um trecho de áudio derivado que permanece até limpeza "
        "manual. <b>Não sai do dispositivo:</b> <code>mixdown/</code> não tem manifesto de obra nem entra no "
        "Backup (mesmo padrão de <code>previas/</code>).",
    ),
]

FORTES = [
    "<b>O alvo da exclusão é derivado do conteúdo, não do caminho</b>: <code>excluir_stems</code> calcula "
    "<code>hash_do_arquivo</code> (SHA-256 hexadecimal de 64 caracteres) e monta sempre "
    "<code>&lt;base_dir&gt;/stems/&lt;hash&gt;</code>; nenhum segmento vindo do chamador entra no caminho. "
    "O teste <code>excluir_stems_so_apaga_o_cache_da_propria_gravacao</code> confirma que o vizinho em "
    "<code>stems/</code> fica intacto e que um caminho inexistente devolve erro sem apagar nada. "
    "Mutação: remover a montagem por hash reprova a asserção.",
    "<b>O refazer limpa o diretório da gravação antes de separar</b> (<code>separar_com_separador</code>): "
    "derivados antigos (<code>teclado.wav</code>, <code>cordas.wav</code>, <code>*_presenca.wav</code>) não "
    "sobrevivem junto com stems novos; o teste <code>excluir_stems_remove_o_cache_e_permite_separar_de_novo</code> "
    "cobre o fluxo completo.",
    "<b>Mixdown não mistura revisões</b>: <code>chave_do_mixdown</code> inclui "
    "<code>stems_onnx::REVISAO_PIPELINE</code> e o teste <code>a_chave_do_mixdown_carrega_a_revisao_do_pipeline</code> "
    "fixa o formato; um arquivo antigo não pode ser servido para stems novos.",
    "<b>Nada novo sai do aparelho</b>: a entrega não cria rede, exportação, projeção nem chave; o modelo ONNX "
    "e seus hashes públicos não mudaram. As ações de excluir/re-separar são locais e confirmadas por diálogo; "
    "se o músico está ouvindo um foco, a tela volta para a mix antes de apagar os stems.",
    "<b>Falha é ruidosa</b>: erro de leitura do áudio ou de remoção do diretório vira <code>Err</code> legível e "
    "aparece na tela; não há fallback silencioso que apague outra pasta ou finja sucesso. A cifra, a análise e a "
    "mix original não são tocadas por <code>excluir_stems</code>.",
    "<b>Sem segredo novo</b>: nenhuma chave, token ou credencial entra no código, nos testes, nos ARBs ou nos "
    "documentos; o texto de UI novo vive nos três ARBs (pt/en/es) e os bindings FRB 2.13.0 foram regenerados.",
]

RECOMENDACOES = [
    (
        "P3",
        "N-32",
        "Opcional: ao excluir/re-separar, limpar também mixdowns órfãos da gravação (ou registrar a chave por áudio "
        "num índice) para não deixar áudio derivado ocupando disco indefinidamente.",
    ),
]

ISSUES = [
    (
        "1",
        "[Segurança] Limpar mixdowns órfãos ao excluir ou refazer os stems (N-32)",
        "security, severidade:informativa",
        "A chave do mixdown mudou com a revisão 3 e os arquivos antigos de <biblioteca>/mixdown/ deixam de ser servidos, "
        "mas continuam no disco local.",
        "crates/kentron_ffi/src/bridge.rs (excluir_stems, mixar_stems) · crates/mir_engine/src/mixdown.rs "
        "(chave_do_mixdown) · apps/kentron_app/lib/src/stage/audio_import_page.dart · study_page.dart",
        "Áudio derivado do usuário ocupa disco até limpeza manual; é local, sem publicação, sem índice e sem rede.",
        "Opcionalmente mapear mixdowns por hash do áudio e apagá-los ao excluir os stems, ou oferecer limpeza de órfãos.",
        [
            "Nenhum mixdown antigo é servido depois de excluir/re-separar (já coberto pela chave por revisão).",
            "Se houver limpeza, teste que não apaga mixdown de outra gravação.",
        ],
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
                (
                    "ROWBACKGROUNDS",
                    (0, 1),
                    (-1, -1),
                    [colors.white, colors.HexColor("#f4f6f9")],
                ),
            ]
        )
    )
    return t


def _grafico(
    dados: list[tuple[str, int]], titulo: str, tipo: str, destino: Path, cores: list[str]
) -> None:
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    rotulos = [r for r, v in dados if v > 0]
    valores = [v for _, v in dados if v > 0]
    plt.figure(figsize=(6.4, 2.6), dpi=150)
    if not valores:
        plt.text(0.5, 0.5, "sem achados", ha="center", va="center", fontsize=12, color="#6b7280")
        plt.axis("off")
    elif tipo == "rosca":
        plt.pie(
            valores,
            labels=[f"{r} ({v})" for r, v in zip(rotulos, valores)],
            colors=[cores[i] for i, (_, v) in enumerate(dados) if v > 0],
            autopct="%1.0f%%",
            startangle=90,
            wedgeprops={"width": 0.42},
            textprops={"fontsize": 8},
        )
    else:
        plt.bar(rotulos, valores, color="#374151")
        plt.xticks(fontsize=8)
    plt.title(titulo, fontsize=10)
    plt.tight_layout()
    plt.savefig(destino)
    plt.close()


def _checar_rodape() -> None:
    texto = f"{TITULO_RELATORIO} · {ESCOPO_RODAPE}"
    largura = stringWidth(texto, "Helvetica", 7.5)
    disponivel = A4[0] - 4 * cm - stringWidth("página 99", "Helvetica", 7.5) - 12
    assert largura <= disponivel, f"rodapé de {largura:.0f} pt não cabe em {disponivel:.0f} pt"


def _conferir_pdf() -> None:
    try:
        import pymupdf
    except ImportError:
        print("aviso: sem pymupdf; o texto do PDF não foi conferido")
        return
    texto = "".join(pagina.get_text() for pagina in pymupdf.open(SAIDA))
    for residuo in ("`", "<b>", "</b>", "<i>", "</i>", "<code>", "</code>", "@@"):
        assert residuo not in texto, f"resíduo de marcação no PDF: {residuo!r}"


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


def build() -> None:
    _checar_rodape()
    TMP.mkdir(exist_ok=True)
    por_sev = {s: sum(1 for _, sev, _, _ in ACHADOS if sev == s) for s in COR}
    por_cat = {"cache local (resíduo)": len(ACHADOS)}
    _grafico(
        [(s, por_sev[s]) for s in COR],
        "Achados em aberto por severidade",
        "rosca",
        TMP / "rosca.png",
        [COR[s] for s in COR],
    )
    _grafico(
        list(por_cat.items()),
        "Achados por categoria",
        "barras",
        TMP / "barras.png",
        ["#374151"],
    )

    doc = SimpleDocTemplate(
        str(SAIDA),
        pagesize=A4,
        leftMargin=2 * cm,
        rightMargin=2 * cm,
        topMargin=2 * cm,
        bottomMargin=2 * cm,
        title=f"{TITULO_RELATORIO} — {ESCOPO}",
        author=PROJETO,
    )

    def rodape(canvas, d):
        canvas.saveState()
        canvas.setFont("Helvetica", 7.5)
        canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO_RELATORIO} · {ESCOPO_RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    h = [
        Spacer(1, 1.2 * cm),
        Paragraph(TITULO_RELATORIO, TITULO),
        Paragraph(f"{ESCOPO} · {DATA}", SUBTITULO),
        Spacer(1, 6),
        Paragraph("Escopo e nota metodológica", SECAO),
        p(
            "Esta entrega corrige a <b>lentidão das stems em relação à mix</b> (o estéreo de 48 kHz ia cru para "
            "o modelo de 44,1 kHz) e acrescenta a ação de <b>excluir stems e separar novamente</b>. <b>Toca a ponte "
            "FFI</b> (função nova <code>excluir_stems</code> que remove um diretório de cache) e muda onde o áudio "
            "derivado é lido e apagado, então a auditoria é completa. A stack é local-first, sem servidor: "
            "<b>(1)</b> isolamento/publicação — nada novo sai do aparelho; <b>(2)</b> permissão no cliente — não há "
            "papéis, N/A; <b>(3)</b> acesso por caminho/id — o alvo de exclusão vem do SHA-256 do conteúdo; "
            "<b>(4)</b> segredos — nenhum novo; <b>(5)</b> entrada sem tratamento — erros viram texto na tela, "
            "sem HTML nem caminho vindo do usuário no alvo da deleção. Todo achado foi conferido no código; "
            "o que cabia foi provado por teste, inclusive no sentido negativo."
        ),
        Paragraph("Resumo executivo", SECAO),
        Image(str(TMP / "rosca.png"), width=8.2 * cm, height=3.4 * cm),
        Image(str(TMP / "barras.png"), width=8.2 * cm, height=3.4 * cm),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta entrega")]]
            + [[chip(s), c(str(por_sev[s])), c("0")] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p(
            "<b>Nenhum achado crítico, alto, médio ou baixo.</b> Fica um informativo (N-32): mixdowns antigos "
            "deixam de ser servidos pela chave nova, mas continuam no disco local do usuário. <b>Não provado nesta "
            "entrega:</b> o som no aparelho (a prova no Mac foi por correlação dos WAVs; o Motorola não estava "
            "acessível por depuração Wi-Fi no momento do fechamento)."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [
                    c("1. Publicação (dono)"),
                    c("<b>OK</b>"),
                    c(
                        "Nada novo é publicado/exportado. <code>excluir_stems</code> só apaga "
                        "<code>stems/&lt;hash&gt;/</code>; mixdowns órfãos ficam locais (N-32)."
                    ),
                ],
                [
                    c("2. Permissão no cliente"),
                    c("<b>N/A</b>"),
                    c("Não há papéis nem servidor; as ações são do próprio usuário com confirmação."),
                ],
                [
                    c("3. IDOR / caminho"),
                    c("<b>OK</b>"),
                    c(
                        "<code>hash_do_arquivo</code> devolve SHA-256 hexadecimal; o destino é sempre "
                        "<code>&lt;base_dir&gt;/stems/&lt;hash&gt;</code>. Teste de contenção e erro de caminho "
                        "inexistente."
                    ),
                ],
                [
                    c("4. Segredos"),
                    c("<b>OK</b>"),
                    c("Sem chave, token ou log novo; shas públicos do modelo permanecem os mesmos."),
                ],
                [
                    c("5. Entrada sem tratamento"),
                    c("<b>OK</b>"),
                    c(
                        "Erros de disco/leitura voltam como <code>Err</code> legível e aparecem em texto na tela; "
                        "não há HTML nem injeção na saída. ARBs pt/en/es."
                    ),
                ],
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
            [[cb("id"), cb("severidade"), cb("onde"), cb("o que foi feito")]]
            + [
                [
                    c("—"),
                    c("—"),
                    c("—"),
                    c(
                        "Nenhum achado de segurança corrigido: a revisão não encontrou falha de contenção, segredo "
                        "ou injeção. O defeito funcional corrigido (stem lenta) e a revisão 3 do cache estão no "
                        "CHANGELOG/CONCLUSION, não são achados de segurança."
                    ),
                ]
            ],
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
            [[cb("prioridade"), cb("achado"), cb("ação")]]
            + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 3.0 * cm, 12.0 * cm],
        ),
        Paragraph("Método e evidência", SECAO),
        p(
            "<b>Provas executadas:</b> <code>mir_engine</code> <code>stems_onnx</code> <b>7</b> (unitário do burst "
            "em 0,30/0,70 s e ponta a ponta com ONNX), <code>mixdown</code> <b>6</b> (chave inclui a revisão); "
            "<code>kentron_ffi</code> <b>247 verdes (1 ignorado)</b>, incluindo "
            "<code>excluir_stems_remove_o_cache_e_permite_separar_de_novo</code> e "
            "<code>excluir_stems_so_apaga_o_cache_da_propria_gravacao</code>; <code>flutter analyze</code> limpo; "
            "<code>flutter test</code> <b>1118 verdes (6 pulados)</b>; <code>cargo fmt --check</code>, "
            "<code>cargo clippy --workspace --all-targets -D warnings</code>, <code>check_arb.py</code>, "
            "<code>verificar_l10n.py --tudo</code>, <code>verificar_refs.py</code> e <code>documentation.py check</code> "
            "verdes. <b>Prova real do fix:</b> trecho de 9 s de 48 kHz separado com <code>mir --stems onnx</code> "
            "(5,9 s); a soma dos stems correlaciona <b>0,997–0,998</b> com o mix no tempo real em 0,5/2/4/7 s "
            "(antes do fix: ~0 no tempo real e 0,998 no índice de 48 kHz, isto é, 8,84% mais lenta). Na gravação "
            "inteira de Ousado Amor (703,776 s, 31 036 521 quadros, 308,9 s de separação), o envelope RMS do mix × "
            "soma dos stems tem melhor defasagem <b>0 ms</b> em 10/60/300/600/680 s, sem o atraso de 8,84%. "
            "<b>Sentido negativo:</b> com a reamostragem dos canais desligada por mutação, o teste unitário reprova "
            "com o sintoma esperado (saída de 48 000 em vez de 44 100 amostras). <b>No aparelho:</b> desktop "
            "reconstruído e relançado; APK debug arm64 construído; instalação no Motorola ficou pendente porque a "
            "porta de depuração Wi-Fi recusou conexão no momento do fechamento (sem alteração de dados)."
        ),
        PageBreak(),
        Paragraph("ISSUES PARA O GITHUB", SECAO),
    ]
    for n, titulo, labels, problema, evid, impacto, correcao, criterios in ISSUES:
        corpo = (
            f"--- ISSUE {n} ---\nTítulo: {titulo}\nLabels: {labels}\n\n"
            f"Problema: {problema}\nEvidência: {evid}\nImpacto: {impacto}\nCorreção: {correcao}\n"
            "Critérios de aceite:\n"
            + "\n".join(f"- [ ] {k}" for k in criterios)
            + f"\n--- FIM ISSUE {n} ---"
        )
        h.append(Preformatted(_quebrar(corpo, 98), ISSUE))
    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    _conferir_pdf()
    print(f"ok: {SAIDA}")


if __name__ == "__main__":
    build()
