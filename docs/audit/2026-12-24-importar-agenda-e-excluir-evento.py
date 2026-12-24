#!/usr/bin/env python3
"""Auditoria da entrega: importar agenda visível/instruções + remover evento (ponte FFI e tela)."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-24-importar-agenda-e-excluir-evento.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "Importar agenda visível/com instruções de importação e excluir evento (ponte FFI + tela)"
DATA = "2026-12-24"
RODAPE = "Importar agenda e excluir evento (2026-12-24)"
FORTES = [
    "<b>Contenção do novo caminho de remoção:</b> `remover_evento_agenda(base_dir, id)` aplica `id_de_arquivo` (recusa vazio, `.`, `..`, `/`, `\\` e `:`) e `SetlistId::new` antes de montar o caminho; só remove `<base_dir>/setlists/<id>.json` com `is_file()`. Testes Rust provam que ids `../fora`, `a/b`, `a\\b`, `a:b`, `.` e `..` são recusados sem apagar nada, que o arquivo fora de `setlists/` permanece e que só o evento escolhido sai (o outro evento, `library.json` e as obras ficam).",
    "<b>Fronteira FFI:</b> a nova função da ponte só recebe `base_dir` e `id` (strings), não trafega segredo nem cria tipo de dados novo; a documentação da função declara o contrato e os erros; bindings FRB 2.13.0 regenerados (Rust + Dart) e `bridge_test.dart` prova o caminho real com o cdylib: remoção do evento, preservação do outro evento e da obra, recusa de `../` e erro explícito para evento já removido.",
    "<b>Exclusão pela tela:</b> `EventoDaAgendaPage` ganhou o botão `Excluir evento` com confirmação (`AlertDialog`: Cancelar/Excluir); o callback é injetável (teste de tela prova cancelar sem chamar o núcleo, confirmar chamando com `baseDir`/`eventoId` e voltando à lista, e erro do núcleo exibido sem fechar a página). Strings novas nos ARBs pt/en/es (e overrides pt_PT onde a forma local pede `ficheiro`), sem texto hardcoded.",
    "<b>Importação para quem recebe:</b> o caminho já existente (`Agenda → Importar agenda` → seletor de `.zip`/`.ics` → `ImportarAgendaPage`) ganhou botão visível com rótulo na agenda vazia (com a dica de importar `.zip`/`.ics`) e acima da lista quando há eventos; o ícone da barra permanece. O compartilhamento do `.zip` agora leva também o texto `agendaShareImportHint` (pt/en/es) dizendo ao destinatário exatamente onde tocar. Nenhum novo caminho de arquivo/UI abre entrada sem validação: o pacote continua passando por `conferir` (manifesto, hashes, conflitos) antes de aplicar.",
    "<b>Provas:</b> `cargo test -p kentron_ffi --lib removing_an_event` 2/2; `flutter test test/agenda_page_test.dart test/evento_da_agenda_page_test.dart test/bridge_test.dart` 70/70; `flutter analyze` limpo; `check_arb.py` e `verificar_l10n.py --tudo` verdes; `integration_test/agenda_excluir_plataforma_test.dart` passou no macOS (UI real + FFI real); o Motorola estava desconectado quando do teste físico (não executado; teste permanece para o próximo aparelho conectado).",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Não há publicação nesta entrega; a agenda e o pacote continuam locais. O texto de instrução de importação vai só no compartilhamento manual do `.zip`."),
    ("2. Permissão no cliente", "<b>N/A</b>", "Nenhuma permissão nova no Android/iOS; exclusão/importação usam o seletor e o armazenamento locais já existentes."),
    ("3. IDOR / acesso por caminho", "<b>OK</b>", "`remover_evento_agenda` valida o `id` com `id_de_arquivo` + `SetlistId` e só apaga `setlists/<id>.json` (teste negativo para `..`, `/`, `\\`, `:`, `.`, vazio e pasta ausente; arquivo fora de `setlists/` intacto). A importação de `.zip` continua exigindo manifesto/arquivo conferidos por `agenda_pacote`."),
    ("4. Chaves expostas", "<b>OK</b>", "Nenhum segredo novo em código, docs, ARB ou testes; a nova função não recebe nem devolve segredo."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Id da tela vem do próprio evento lido do núcleo; texto novo só nos ARBs; erros de remoção/importação aparecem em SnackBar/estado de erro (fail-loud), sem pânico nem fallback silencioso."),
]
RECOMENDACOES = [
    ("P3", "abertura direta de .zip", "O `.zip` recebido por aplicativo de mensagens ainda não é oferecido ao sistema como `ACTION_VIEW` para abrir direto no app; o destinatário usa `Agenda › Importar agenda` (agora visível e indicado no texto compartilhado). Registrado como limite de produto, sem exposição de segurança."),
    ("P3", "desfazer exclusão", "A exclusão de evento é imediata após a confirmação (sem lixeira/desfazer); se o produto precisar, implementar lixeira com retenção e teste de restauração."),
]


def build():
    est = getSampleStyleSheet()
    ts = ParagraphStyle("t", parent=est["Title"], fontSize=17, leading=21)
    ss = ParagraphStyle("s", parent=est["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
    sec = ParagraphStyle("sec", parent=est["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
    body = ParagraphStyle("b", parent=est["BodyText"], fontSize=9.5, leading=13)
    cell = ParagraphStyle("c", parent=est["BodyText"], fontSize=8.5, leading=11)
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
        Paragraph("Escopo: nova função da ponte `remover_evento_agenda`, botão/confirmacão de excluir evento no detalhe da agenda, botão visível de importar agenda (vazio e lista) e texto de instrução no compartilhamento do `.zip`. Categorias mapeadas à stack local-first (sem servidor, sem conta); verificação no código real, testes Rust/Dart e revisão de documentação.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")], [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são limites de produto declarados (abrir .zip direto pelo sistema e desfazer exclusão), não vulnerabilidades exploradas.", body),
        Paragraph("As cinco categorias", sec),
        tab([[Paragraph("categoria", cellb), Paragraph("veredito", cellb), Paragraph("evidência", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in CATEGORIAS], [3.4 * cm, 2.4 * cm, 11.2 * cm]),
        Paragraph("Pontos fortes", sec),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, body))
    h += [
        Paragraph("Achados em aberto", sec),
        tab([[Paragraph("id", cellb), Paragraph("severidade", cellb), Paragraph("arquivo:linha", cellb), Paragraph("descrição", cellb)]], [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm]),
        Paragraph("Recomendações priorizadas", sec),
        tab([[Paragraph("prioridade", cellb), Paragraph("achado", cellb), Paragraph("ação", cellb)]] +
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in RECOMENDACOES], [2.0 * cm, 2.2 * cm, 12.8 * cm]),
        Paragraph("Método e evidência", sec),
        Paragraph("Executado: `cargo test -p kentron_ffi --lib removing_an_event` (2/2), `cargo clippy -p kentron_ffi --all-targets -- -D warnings`, `cargo fmt --all -- --check`; bindings FRB 2.13.0 regenerados; `flutter analyze` limpo; `flutter test test/agenda_page_test.dart test/evento_da_agenda_page_test.dart test/bridge_test.dart` (70 verdes) e suíte Flutter completa **1302 verdes (7 pulados)**; `check_arb.py`, `verificar_l10n.py --tudo`, `verificar_refs.py` e `verificar_adr.py`; integração real `integration_test/agenda_excluir_plataforma_test.dart` no macOS; teste físico Android não executado nesta rodada porque o Motorola não estava conectado (adb devices vazio).", body),
    ]
    doc = SimpleDocTemplate(str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm, title=f"{TITULO} — {ESCOPO}", author="Kentron Music Hub")

    def rodape(canvas, d):
        canvas.saveState(); canvas.setFont("Helvetica", 7.5); canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO} · {RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    print("ok:", SAIDA)


if __name__ == "__main__":
    build()
