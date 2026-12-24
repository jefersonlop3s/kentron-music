#!/usr/bin/env python3
"""Auditoria da entrega: restaurar backup de arquivo local e restauração parcial por item."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-24-restaurar-backup-local-e-parcial.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "Backup: escolher .zip local, restaurar parcial por item e salvar cópia (ponte FFI + tela + ARBs)"
DATA = "2026-12-24"
RODAPE = "Restaurar backup local e parcial (2026-12-24)"
FORTES = [
    "<b>Seleção parcial não amplia a escrita:</b> `backup::aplicar_selecao(base_dir, arquivo, selecionar, substituir)` valida cada chave contra `previa.itens` (vazia → erro; chave desconhecida → erro), monta o conjunto de caminhos selecionados a partir do próprio manifesto e só escreve caminhos desse conjunto; `substituir` fora do recorte é ignorado. Testes Rust provam: seleção de `agenda:culto` escreve só `setlists/culto.json` (obra e stem ficam fora); obra não selecionada não é tocada mesmo com `obra-a/song.cho` em `substituir`; seleção vazia/desconhecida falha sem criar diretórios.",
    "<b>Contenção de caminhos preservada:</b> todo caminho de entrada continua passando por `caminho_seguro` (recusa absoluto, `..` e componentes não normais) dentro de `conferir`/`aplicar_selecao`; `extrair_verificado` confere tamanho declarado e sha256 durante a escrita; `itens_da_previa` agrupa por prefixo fixo (`obra:`, `agenda:`, `stem:`, `audio:`, fallback `arquivo:`) sem executar nem normalizar para fora de `base_dir`.",
    "<b>ZIP não confiável na rotulagem dos itens:</b> a leitura de `song.cho`/`setlists/<evento>.json` para o rótulo humano é limitada a 256 KiB (`Read::take`), usa UTF-8 tolerante (`from_utf8_lossy`) e cai no id/nome técnico em qualquer falha de entrada/parse; não há pânico nem alocação sem limite. O texto do backup é renderizado em `Text` do Flutter (sem interpolação HTML/XML).",
    "<b>Fronteira FFI:</b> `PreviaDaRestauracaoVista` ganhou `itens: Vec<ItemDaRestauracaoVisto>` e `backup_aplicar` aceita `selecionar: Option<Vec<String>>` (`None` mantém o comportamento de restaurar tudo). Bindings FRB 2.13.0 regenerados (Rust + Dart); `backup_real_test.dart` com cdylib real prova `previa.itens` (`obra:santo`, `obra:outra`), rótulos humanos e restauração só de `obra:santo` sem criar `outra`; `integration_test/backup_restauracao_plataforma_test.dart` (macOS, disco e FFI reais) prova o recorte parcial e a tela real com `BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora`.",
    "<b>Escolha local e cópia:</b> o seletor usa `file_selector` (pacote oficial do Flutter já usado em importações; SAF/document picker sem pedir permissão de armazenamento) e o `salvarCopia` usa `getSaveLocation` no desktop ou a folha `share_plus` no celular — nenhum caminho de escrita arbitrário: o destino é escolhido pelo usuário no diálogo/folha do sistema; o backup lido é o `.zip` escolhido pelo usuário, que passa pela validação normal de manifesto/hash. Em teste, os dois callbacks são injetados (hermético); falha vira SnackBar (fail-loud).",
    "<b>Descoberta e strings:</b> Ajustes ganha o tile **Restaurar backup** (`BackupPage(focarRestaurar: true)` põe a seção Restaurar antes da lista de inclusão); a lista mostra o caminho completo de cada backup (pedido do dono) e tem ação de salvar cópia; a prévia lista os itens com caixa de seleção, resume só o recorte marcado e filtra conflitos/obras recusadas. Textos novos em ARBs pt/en/es + override pt_PT (`ficheiro`); `check_arb` e `verificar_l10n --tudo` verdes, sem texto hardcoded.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Backup/restauração continua cópia dos dados do próprio usuário no aparelho; nenhuma publicação ou distribuição nova. Nome e textos seguem ADR-0034 (Backup/Restaurar; “Salvar cópia” sem “compartilhar acervo”)."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem permissão nova: seletor de arquivo do sistema (SAF/document picker) e folha de compartilhamento/salvar do sistema; nenhuma permissão de armazenamento ou contato adicionada."),
    ("3. IDOR / acesso por caminho", "<b>OK</b>", "Seleção é chave de item validada contra a prévia; escrita limitada a caminhos do manifesto do recorte escolhido; `caminho_seguro` + hash/tamanho continuam obrigatórios; testes negativos para seleção vazia/desconhecida e para item não selecionado com `substituir`."),
    ("4. Chaves expostas", "<b>OK</b>", "Nenhum segredo novo em código, ARB, docs ou testes; o caminho local escolhido é dado do usuário e não vai a log/rede; nada de chave/certificado."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "ZIP segue não confiável: manifesto/hash/tamanho (`conferir`), extração verificada, rótulo com leitura limitada e fallback; erros de arquivo/seleção/histórico aparecem ao usuário (SnackBar/estado), sem fallback silencioso."),
]
RECOMENDACOES = [
    ("P3", "toque humano no nativo vs E2E em emulador", "A tela e o fluxo local/parcial foram provados por widget test, teste real de ponte, integração macOS e, em 2026-12-24, `backup_restauracao_plataforma_test.dart` 2/2 no emulador Android `kentron` e 2/2 no simulador iOS (iPhone 18 Pro) com `BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora` (seletor injetado). O toque humano no seletor nativo/folha do sistema não é requisito de E2E (decisão do dono: emulador/simulador é o padrão; aparelho físico só para ação humana da qual o projeto dependa ou compatibilidade)."),
    ("P3", "recorte por item, não por arquivo interno", "A seleção parcial agrupa obra (meta/song/revisões/partitura/tabs), evento (`setlists/<id>.json` + `.revs`), stems e áudio por obra — coerente com o catálogo e com a integridade do histórico (ADR-0040). Restaurar um único arquivo interno de uma obra não é oferecido; se o produto precisar, é decisão/especificação nova."),
    ("P3", "cópia fora da pasta privada", "O backup continua nascendo em `<raiz do app>/backups/` (pasta privada). Cada item da lista mostra o caminho e oferece **Salvar cópia** (diálogo no desktop / folha do sistema no celular) para guardar o `.zip` em outro lugar; não há compartilhamento automático nem upload."),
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
        Paragraph("Escopo: nova seleção de itens na restauração (`ItemDaRestauracao`, `aplicar_selecao`, `backup_aplicar` com `selecionar`), leitura limitada de rótulos no ZIP, tela de Backup (seletor local, caminho na lista, caixas de seleção, salvar cópia, entrada própria em Ajustes) e ARBs. Categorias mapeadas à stack local-first (sem servidor, sem conta); verificação no código real, testes Rust/Dart/ponte/integração e leitura das superfícies de I/O.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")], [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são limites de produto/prova declarados (seletor nativo em aparelho físico, granularidade por item, cópia manual fora da pasta privada), não vulnerabilidades exploradas.", body),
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
        Paragraph("Executado: `cargo test -p kentron_ffi --lib` (307 verdes, 1 ignorado), `cargo clippy -p kentron_ffi --all-targets -- -D warnings`, `cargo fmt --all -- --check`; bindings FRB 2.13.0 regenerados; `flutter analyze` limpo; `flutter test` (1317 verdes, 7 pulados; `backup_page_test.dart` 22 verdes, `backup_real_test.dart` 3, `ajustes_page_test.dart` com o tile); `integration_test/backup_restauracao_plataforma_test.dart` no macOS 2/2 (`BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora`, com tela real e FFI/disco reais); `check_arb.py`, `verificar_l10n.py --tudo`, `verificar_refs.py`, `verificar_adr.py` e `tools/auditoria_seguranca.py` verdes. **E2E em emulador/simulador (2026-12-24):** o mesmo teste de integração passou 2/2 no AVD Android `kentron` (API 36) e 2/2 no simulador iOS iPhone 18 Pro (iOS 27.2), além do macOS 2/2; dispositivos encerrados. O toque humano no seletor nativo/folha do sistema não é requisito de E2E — aparelho físico fica para ação humana dependente ou compatibilidade (lição em `AGENTS.md`/skills).", body),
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
