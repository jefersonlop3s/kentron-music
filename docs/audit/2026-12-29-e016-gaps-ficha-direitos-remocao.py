#!/usr/bin/env python3
"""Auditoria da entrega: os dois GAPs de produto do E-016 (ficha de direitos e remoção em evento passado)."""
from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-29-e016-gaps-ficha-direitos-remocao.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-016 · GAPs de produto: ficha de direitos da música e remoção de música só em evento passado"
DATA = "2026-12-29"
RODAPE = "E-016 GAPs · ficha de direitos e remoção em evento passado (2026-12-29)"
FORTES = [
    "<b>Fronteira de publicação preservada:</b> a ficha de direitos fica em `<id>/ficha_direitos.json` no aparelho, ao lado do bundle; não entra em pacote de agenda, projeção, OpenLyrics ou link público. O veredito continua sendo do motor (`mir_engine::lyrics::veredito_pd`), sem texto de licença inventado pela tela.",
    "<b>IDOR contido nos caminhos novos e alterados:</b> `ler_ficha_de_direitos`/`salvar_ficha_de_direitos` passam por `id_de_arquivo` na ponte e por guard equivalente no módulo do motor; testes negativos cobrem `<vazio>`, `..`, `../fora`, `a/b`, `a\\b` e `a:b`. `remover_da_biblioteca` já passava por `id_de_arquivo` antes de montar o caminho; a data de hoje é validada como `AAAA-MM-DD` e não vira caminho.",
    "<b>Escrita atômica e leitura fail-loud:</b> a ficha usa arquivo temporário + `rename`; ficha vazia apaga o arquivo; JSON corrompido falha com erro legível (não vira 'sem ficha'); versão desconhecida recusa em vez de ignorar.",
    "<b>Integridade da agenda preservada na remoção:</b> `remover_da_biblioteca` só libera evento estritamente anterior à data informada; evento de hoje, futuro ou sem data continua bloqueando e é nomeado. Antes de mover o bundle para `.removidas`, o núcleo grava nas execuções passadas o título e o tom (tom declarado no evento tem prioridade; senão o `{key}` da cifra); o evento passa a ler o título guardado e o relatório de uso continua contando a obra.",
    "<b>Sem segredo novo:</b> nenhuma chave, token ou credencial foi adicionada em código, ARBs, testes, docs ou PDF; o gate de segurança local não acusa segredo de alto sinal.",
    "<b>Entrada sem tratamento:</b> os campos da ficha são limpos nas pontas, validados como anos 1–9999 e gravados por `serde_json`; o título guardado no evento é texto JSON e é exibido como `Text`, nunca concatenado em XML/HTML/ChordPro. Nenhuma escrita em caminho derivado de texto livre.",
    "<b>Testes nos dois sentidos:</b> Rust (`notation_bundle`, `mir_engine`, `kentron_ffi` — 863 testes de lib + 283 de integração de `notation_bundle` + 2 de `uso`) e Flutter (1.953 passam, 7 pulados) verdes; `remover` tem casos para passado, hoje, futuro, sem data e sem `hoje`; a ficha tem casos de roundtrip, vazia, corrompida e ID inválido; a tela tem testes de salvar, falha, voltar e 375×667 com texto 200%.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "Nenhuma via de publicação/exportação/projeção foi tocada. A ficha não sai do aparelho e o evento passado com obra removida continua legível localmente; gerar pacote de agenda com obra removida falha alto porque não há cifra para viajar no `.zip`."),
    ("2. Permissão no cliente", "<b>N/A</b>", "O app segue sem servidor, conta ou papéis; a ficha é dado local do dono do aparelho. Reavaliar quando a E-006 expuser papéis/sessão."),
    ("3. IDOR / acesso por caminho", "<b>OK</b>", "Toda função nova recebe `base_dir` + `id` e passa por `id_de_arquivo`/`id_seguro`; os testes de contenção e de `..` estão em `mir_engine::ficha_direitos` e no `bridge_test`. A data de hoje só é comparada como ISO válida; o título guardado não é usado como caminho."),
    ("4. Chaves expostas", "<b>OK</b>", "Nenhum segredo novo no diff, ARBs, testes, docs ou PDF; `tools/auditoria_seguranca.py` sem bloqueio; a ficha não grava token nem credencial."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Campos de ficha validados e persistidos como JSON; a tela usa widgets de texto e não HTML; o título guardado é texto estruturado e não entra em XML/HTML/ChordPro; erros técnicos ficam recolhidos em `AreaDeErro`."),
]
RECOMENDACOES = [
    ("P3", "pacote de agenda com obra removida", "`agenda_pacote::criar` continua recusando evento passado cuja obra saiu da biblioteca, pois não há cifra para enviar no ZIP. Se o dono quiser compartilhar o histórico desse evento, decidir se o pacote leva só o título/tom guardados (sem cifra) ou se compartilhar só eventos com todas as obras."),
    ("P3", "validação em aparelho", "A ficha e a remoção foram provadas em testes herméticos, Rust e Flutter; falta o dono tocar no aparelho (emulador/simulador ou físico) para conferir o fluxo visual e o comportamento de remoção com dados reais."),
    ("P3", "ficha semi-preenchida", "O resultado fica `Indeterminado` quando falta autor, ano da obra, fonte ou ano de falecimento; a tela não impede salvar parcial de propósito. Se o dono preferir bloquear o salvamento até todos os campos, é emenda de produto na ADR-0012."),
]


def build():
    es = getSampleStyleSheet()
    ts = ParagraphStyle("t", parent=es["Title"], fontSize=17, leading=21)
    ss = ParagraphStyle("s", parent=es["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
    sec = ParagraphStyle("sec", parent=es["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
    body = ParagraphStyle("b", parent=es["BodyText"], fontSize=9.5, leading=13)
    cell = ParagraphStyle("c", parent=es["BodyText"], fontSize=8.5, leading=11)
    cellb = ParagraphStyle("cb", parent=cell, fontName="Helvetica-Bold", textColor=colors.white)

    def tab(rows, widths):
        t = Table(rows, colWidths=widths, repeatRows=1)
        t.setStyle(TableStyle([
            ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#1f3a5f")),
            ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
            ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#b0b0b0")),
            ("VALIGN", (0, 0), (-1, -1), "TOP"),
            ("LEFTPADDING", (0, 0), (-1, -1), 5), ("RIGHTPADDING", (0, 0), (-1, -1), 5),
            ("TOPPADDING", (0, 0), (-1, -1), 3), ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
            ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f4f6f9")]),
        ]))
        return t

    h = [
        Spacer(1, 1.2 * cm), Paragraph(TITULO, ts), Paragraph(f"{ESCOPO} · {DATA}", ss), Spacer(1, 6),
        Paragraph("Escopo e nota metodológica", sec),
        Paragraph("Escopo: os dois GAPs de produto do E-016 na branch `opencode/e016-gaps-produto` (worktree `app-music-wt-e016-gaps`): ficha de direitos da música preenchida no aparelho (`ficha_de_direitos.rs` no motor e na ponte, `ficha_de_direitos_page.dart`, `uso_page.dart`) e remoção de música citada só em evento passado (snapshot de título/tom na execução da agenda, `remover_da_biblioteca` com data de hoje, `library_page.dart`). Categorias mapeadas à stack local-first, sem servidor, banco, ORM nem autenticação de servidor; revisão no código real, testes Rust/Flutter e leitura dos caminhos da ponte.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são limites declarados (pacote de agenda com obra removida, prova manual no aparelho e política de ficha parcial), não vulnerabilidades exploradas.", body),
        Paragraph("As cinco categorias", sec),
        tab([[Paragraph("categoria", cellb), Paragraph("veredito", cellb), Paragraph("evidência", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in CATEGORIAS], [3.4 * cm, 2.2 * cm, 11.4 * cm]),
        Paragraph("Pontos fortes", sec),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, body))
    h += [
        Paragraph("Achados em aberto", sec),
        tab([[Paragraph("id", cellb), Paragraph("severidade", cellb), Paragraph("arquivo:linha", cellb), Paragraph("descrição", cellb)]],
            [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm]),
        Paragraph("Recomendações priorizadas", sec),
        tab([[Paragraph("prioridade", cellb), Paragraph("achado", cellb), Paragraph("ação", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in RECOMENDACOES], [2.2 * cm, 3.4 * cm, 11.4 * cm]),
        Paragraph("Método e evidência", sec),
        Paragraph("Executado: `cargo test -p notation_bundle -p mir_engine -p kentron_ffi --lib` (**863 passam, 4 ignorados**); `cargo test -p notation_bundle --tests` (**283 passam**); `cargo test -p mir_engine --test uso` (**2 passam**); `flutter analyze` em `apps/kentron_app` (sem problemas); `flutter test` completo (**1954 passam, 7 pulados**); `flutter test medicoes/ux` (cenas novas de ficha de direitos em 393×851, 375×667, 360×640 e 200%); `flutter gen-l10n`; `python3 tools/check_arb.py`; `python3 tools/verificar_l10n.py --arquivo` nos arquivos alterados; `python3 .harness/verificar_refs.py`; `python3 .harness/verificar_adr.py`; `python3 tools/auditoria_seguranca.py --entrega`. **Limites:** a branch ainda não foi integrada à `main` nem testada no aparelho do dono; o pacote de agenda de evento passado com obra removida falha alto; a validação de ficha é para o Brasil (regra única do motor).", body),
    ]

    doc = SimpleDocTemplate(str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm,
                            title=f"{TITULO} — {ESCOPO}", author="Kentron Music Hub")

    def rodape(canvas, d):
        canvas.saveState(); canvas.setFont("Helvetica", 7.5); canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO} · {RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    print("ok:", SAIDA)


if __name__ == "__main__":
    build()
