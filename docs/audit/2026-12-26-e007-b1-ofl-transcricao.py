#!/usr/bin/env python3
"""Auditoria da entrega: E-007 B1 UI/playlist, OFL das fontes, flake da banda e sonda da transcrição."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-26-e007-b1-ofl-transcricao.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-007 B1 (Referências por link + playlist local), OFL das fontes no app, flake de banda e sonda do GAP da transcrição"
DATA = "2026-12-26"
RODAPE = "E-007 B1 / OFL / flake / transcrição (2026-12-26)"
FORTES = [
    "<b>Sem download nem conteúdo de terceiro:</b> a tela nova só resolve metadados pela API oficial do YouTube e guarda uma referência local (`referencias.json`); não baixa áudio, não grava letra/cifra e abre o link fora do app pelo caminho existente (`url_launcher`). Nenhuma mudança em exportação/projeção ou na ponte FFI.",
    "<b>Entrada e persistência falham alto:</b> `analisarLinkDeMusica` só aceita http/https do YouTube e id de 11 caracteres; `resolverIdentidadeDoLink` continua com chave só de ambiente (`KENTRON_YOUTUBE_API_KEY`), sem redirecionamento (`followRedirects=false`) e erro sanitizado; `referencias_de_musica.dart` valida provedor/id/título/artista/duração/fonte/URL/item e lança `FormatException` em arquivo ou item inválido, em vez de devolver lista vazia silenciosa.",
    "<b>Sem segredo novo:</b> nenhuma chave, token ou credencial aparece no código, ARB, testes, documentação ou PDF; os testes de UI usam resolvedor falso e a persistência real é testada em diretório temporário; a chave real do dono não foi exercitada.",
    "<b>OFL das fontes cumprida por mecanismo:</b> `assets/fonts/OFL.txt` entrou como asset do `pubspec.yaml`, `registrarLicencasDoApp()` o registra no `LicenseRegistry` (uma vez por processo) e `Ajustes → Sobre → Licenças de terceiros` abre `showLicensePage` com nome e versão. O teste lê o asset pelo `rootBundle` e confirma o texto OFL e a idempotência.",
    "<b>UX conferida na medida do padrão:</b> `ReferenciasPorLinkPage` tem nome de tela, ação com verbo, estado vazio, erros com `FraseDeErro`/`avisarErro` (texto técnico recolhido), remoção com Desfazer e alvos de 48 px; cena nova em `medicoes/ux/telas_da_casa_test.dart` medida nas quatro larguras (393×851, 375×667, tablet e 1440×900), fotos dos dois celulares conferidas sem corte.",
    "<b>Teste de reabertura da banda estável:</b> o teste de `banda_no_app_test.dart` espera o papel voltar do cofre (`limiteDaRedeDeTeste`); 5/5 execuções isoladas passam e a mutação que tira `_papel = PapelNaBanda.membro` em `_abrirMembro` reprova em 15 s com a razão esperada.",
    "<b>GAP da transcrição sem mudança arriscada:</b> a sonda de 2026-12-26 está documentada e nenhum código foi alterado; `-tp 0.4` no arquivo inteiro e a releitura da janela/pedaços de *Depois da Guerra* produzem laços, então a hipótese foi registrada e mantida fora do app.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>OK</b>", "Nenhuma via de publicação/exportação foi tocada. A tela de referências só persiste metadados locais e abre o link no app oficial/navegador; o áudio nunca é baixado (ADR-0013)."),
    ("2. Permissão no cliente", "<b>N/A</b>", "O app segue sem servidor/conta; a tela nova só chama a API oficial já existente no desktop. `showLicensePage` lê asset do próprio bundle; nenhuma permissão nova."),
    ("3. IDOR / acesso por caminho", "<b>OK</b>", "A persistência usa um único caminho fixo `<raizDoApp>/referencias.json`; não recebe caminho do usuário nem id do link para montar arquivo. Nenhuma função da ponte FFI foi alterada."),
    ("4. Chaves expostas", "<b>OK</b>", "Chave da API continua só em `KENTRON_YOUTUBE_API_KEY`; testes usam resolvedor falso; nenhum segredo novo no diff, ARB, testes ou PDF; o gate de segurança não aponta alto sinal."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Link é validado pelo parser; JSON local é validado campo a campo e falha alto; mensagem de falha da API é sanitizada pelo resolvedor; erros na tela ficam em `FraseDeErro` com detalhe recolhido; sem HTML/DOM."),
]
RECOMENDACOES = [
    ("P3", "chamada ao vivo à API oficial", "Os testes usam servidor HTTP local e resolvedor falso; com a `KENTRON_YOUTUBE_API_KEY` real do dono, fazer uma chamada de vídeo para confirmar quota/resposta no ambiente antes de prometer a função — a chave nunca entra no repositório."),
    ("P3", "playlist remota/Spotify", "A entrega é a lista local de referências (piso sem teto da ADR-0013); criar playlist no YouTube exigiria OAuth e Spotify segue adiado por decisão do dono. Não reintroduzir download de áudio."),
    ("P3", "OFL não conferida em pacote de release", "O asset e o `LicenseRegistry` estão provados em teste; a próxima build de pacote (APK/IPA/instalador) deve ser aberta em Ajustes → Licenças de terceiros para confirmar a OFL no artefato distribuído."),
    ("P3", "flake residual sob suíte cheia", "Na primeira rodada completa de 2026-12-26 o teste de reabertura passou; um outro teste do mesmo arquivo (`quem não foi designado não tem cópia e não assume`) falhou uma vez e passou isolado; a segunda rodada completa passou 1650 testes (7 pulados). Sem stack preservado; investigar se repetir."),
    ("P3", "GAP da transcrição segue aberto", "Depois da Guerra, tempo no aparelho e união mix ∪ MIMO continuam sem solução segura de código; exigem decisão de modelo/VAD, medição em aparelho e/ou material. Nada de código novo foi adotado nesta rodada."),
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
        Paragraph("Escopo: `ReferenciasPorLinkPage`, `referencias_de_musica.dart`, entrada na Biblioteca, licença OFL das fontes (`licencas.dart`, `pubspec.yaml`, Ajustes → Licenças), correção do teste de reabertura da banda e registro da sonda de transcrição. Categorias mapeadas à stack local-first, sem servidor, banco, ORM nem autenticação de servidor; revisão no código real, testes Flutter e medição de UX.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são limites declarados (chamada ao vivo com a chave do dono, playlist remota/Spotify, conferência da OFL em pacote de release, flake residual e decisões da transcrição), não vulnerabilidades exploradas.", body),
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
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in RECOMENDACOES], [2.0 * cm, 2.6 * cm, 12.4 * cm]),
        Paragraph("Método e evidência", sec),
        Paragraph("Executado: `flutter analyze` em `apps/kentron_app` (sem problemas); `flutter test` completo (segunda rodada: **1650 passam, 7 pulados, 0 falham**; a primeira teve 1 falha intermitente em outro teste de banda, registrada em PENDING); os arquivos novos/alterados `referencias_de_musica_test` (9), `referencias_por_link_page_test` (7), `licencas_test` (2), `ajustes_page_test` e `banda_no_app_test` passam; `flutter test medicoes/ux/telas_da_casa_test.dart --plain-name referencias` (4 cenas, fotos em 393×851 e 375×667 conferidas); `flutter gen-l10n`; `python3 tools/check_arb.py`; `python3 tools/verificar_l10n.py --tudo`; `python3 .harness/documentation.py check`; `python3 .harness/verificar_refs.py`; `python3 .harness/verificar_adr.py`; `python3 tools/auditoria_seguranca.py --entrega`. **Limites:** chave real do dono não usada; playlist remota/OAuth não implementada; OFL não reconferida em artefato de release; sonda da transcrição foi só medição, sem mudança de código; um flake residual em outro teste de banda foi observado uma vez na primeira suíte completa e não se repetiu na segunda.", body),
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
