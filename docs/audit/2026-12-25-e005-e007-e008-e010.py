#!/usr/bin/env python3
"""Auditoria da entrega: E-005 true peak, E-007 link→identidade, E-008 -tp, E-010 smoke Windows."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-25-e005-e007-e008-e010.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-005 pico verdadeiro/dBTP, E-007 link→identidade (API oficial + chave por ambiente), E-008 parâmetro -tp e E-010 smoke do instalador Windows"
DATA = "2026-12-25"
RODAPE = "E-005/E-007/E-008/E-010 (2026-12-25)"
FORTES = [
    "<b>E-007 — chave fora do repositório e sem vazamento em erro:</b> o módulo `identidade_do_link.dart` lê a chave só de `KENTRON_YOUTUBE_API_KEY` (ou parâmetro injetado no teste) e falha alto quando ausente, sem chamar a rede; a URL da YouTube Data API v3 só é montada com o endpoint oficial (ou endpoint local injetado no teste); erro HTTP só expõe a mensagem da API depois de sanitizar a chave (`replaceAll(chave, '***')`); o cliente real tem `followRedirects = false` para um 3xx não levar a chave na query a outro host; o teste com servidor HTTP local prova 403 com a chave no corpo sem vazá-la.",
    "<b>E-007 — parser sem superfície de rede e sem áudio:</b> `analisarLinkDeMusica` é puro, aceita apenas http/https de hosts YouTube reconhecidos e id de vídeo com 11 caracteres `[A-Za-z0-9_-]`; playlist, host estranho, esquema não HTTP e id inválido são recusados; não baixa áudio (ADR-0013). A chave não aparece em log, exceção ou fixture (testes usam `chave-de-teste-nao-real`).",
    "<b>E-008 — `-tp` validado/normalizado:</b> `argumentosDoWhisper` só adiciona `-tp` quando chamado explicitamente (default atual preservado), rejeita NaN/infinito e valores fora de [0, 1] com `ArgumentError`, e normaliza `-0.0` para `0.0` para o argv nunca carregar um token com cara de flag; caminhos de áudio/modelo já iam absolutos (guard existente contra injeção de argumento).",
    "<b>E-005 — campo novo da ponte compatível com análise antiga:</b> `DynamicsResumo.pico_verdadeiro_dbfs` é `Option<f32>` com `serde(default)`: análise salva antes do campo abre como `None` (não inventa 0 dBTP); o pico verdadeiro é estimado no núcleo (4× sinc × Blackman, 33 taps/fase) e os stems reutilizam `analisar_para_stem` sem o custo; bindings FRB 2.13.0 regenerados; teste Rust cobre senoide fs/4 com fase 45° (−4,95 dBFS amostra × −1,94 dBTP) e a ponte afirma `Some` ≥ pico de amostra.",
    "<b>E-010 — smoke do instalador Windows sem segredo e limpo:</b> `smoke-instalador.ps1` recebe o caminho do instalador, confere sha256 e versão, instala silencioso, exige processo vivo por 8 s e desinstala no `finally`; o ativo `v0.1.0-alpha.2` (sha256 `a46bac81…`) foi executado na VM `windows11` via Terminal.app (shell do agente sem LAN): instalação 0, versão `0.1.0-alpha.2+2`, vivo 8 s, desinstalação 0, `LEFTOVER=0`, instalador/script temporários removidos. Sem Authenticode (SignPath é P2 do dono) e sem inspeção visual por SSH — limites declarados no runbook.",
    "<b>Sem superfície de tela nova nesta entrega:</b> conforme coordenação com a sessão do E-016 (padrão de UX), esta sessão não criou/alterou telas, ARBs ou `docs/epics/E-016-*`/ADRs; o serviço de link e o dBTP ficam prontos para a apresentação seguir a skill `padrao-de-ux`.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Nenhuma publicação nova; link→identidade só consulta metadados da API oficial e não baixa nem distribui áudio (ADR-0013)."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem permissão nova: HTTP de saída é `dart:io HttpClient` do cliente; Windows smoke usa PowerShell/Inno na VM de build; nada no app Android/iOS."),
    ("3. IDOR / acesso por caminho", "<b>OK</b>", "Sem função nova que escreva em caminho vindo de entrada; E-005 só estende DTO de dinâmica; parser E-007 não toca disco; smoke Windows opera em caminho local resolvido por `Resolve-Path`."),
    ("4. Chaves expostas", "<b>OK</b>", "Chave da API só por ambiente, nunca em código/fixture/log/commit; mensagem de erro sanitizada; `followRedirects=false`; testes sem chave real; relatório não imprime segredo."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Link/JSON/duração validados com erro legível; campos da API ausentes ou inválidos falham alto; `-tp` valida faixa/NaN; análise antiga sem o campo novo desserializa como `None`; script Windows usa `ErrorActionPreference=Stop` e cleanup em `finally`."),
]
RECOMENDACOES = [
    ("P3", "link ao vivo com a chave do dono", "Os testes usam servidor HTTP local real e chave fictícia; a primeira chamada à YouTube Data API v3 com a chave do dono em ambiente deve ser feita antes de prometer quota/uso (credencial fica no ambiente, nunca no repositório). A tela de colar/importar link e a playlist local aguardam a skill `padrao-de-ux`/E-016."),
    ("P3", "pico verdadeiro é estimador", "A sobreamostragem 4× com sinc × Blackman de 33 taps/fase foi validada em senoide fs/4 fase 45° (−1,94 dBTP) e em senoide grave; não é um medidor certificado ITU/EBU e o custo em áudio longo no aparelho não foi medido. Se o relatório passar a exibir dBTP na tela, validar contra medidor de referência e medir o tempo no aparelho."),
    ("P3", "Windows: Authenticode e visual", "O instalador do rascunho não tem Authenticode (P2/E-014 via SignPath, credenciais do dono) e o smoke por SSH não inspeciona a janela; conferência visual/RDP e a formalização (emenda ADR-0015) seguem com o dono. W2/W3 do E-010 dependem de ADR-0018/ADR-0055."),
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
        Paragraph("Escopo: campo `pico_verdadeiro_dbfs` em `Dynamics`/`DynamicsResumo` (FFI + bindings), `identidade_do_link.dart` (parser YouTube + YouTube Data API v3 com chave por ambiente e cliente injetável), parâmetro opcional `temperaturaDePrompt` em `argumentosDoWhisper`/`transcricao_experimental.dart`, `smoke-instalador.ps1` + runbook do instalador alpha.2, epics e auditoria. Categorias mapeadas à stack local-first (sem servidor, sem conta); verificação no código real, testes Rust/Dart, servidor HTTP local real e VM Windows.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")], [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são limites declarados (chave real do dono para a primeira chamada ao vivo, estimador de dBTP não certificado, Authenticode/visual do Windows e decisões de W2/W3), não vulnerabilidades exploradas.", body),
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
        Paragraph("Executado: `cargo test -p mir_engine --lib` (294 verdes, 2 ignorados; `dynamics` 3/3), `cargo test -p kentron_ffi --lib` (307 verdes, 1 ignorado), clippy/fmt; bindings FRB 2.13.0 regenerados; `flutter analyze` limpo; `flutter test test/identidade_do_link_test.dart test/transcricao_experimental_test.dart` (47 verdes; servidor HTTP local real, chave fictícia) e suíte Flutter completa; `smoke-instalador.ps1` executado na VM `windows11` contra o ativo `v0.1.0-alpha.2` (sha256 `a46bac81…`, instalação/desinstalação exit 0, processo vivo 8 s, `LEFTOVER=0`); `check_arb`/`verificar_l10n --tudo`/`verificar_refs`/`verificar_adr` verdes; `tools/auditoria_seguranca.py --entrega` verde. **Limites:** chamada ao vivo à API do YouTube com a chave real não foi feita nesta sessão; o `-tp 0.4` foi exposto como candidato, sem mudar o default; a janela do app no Windows não foi inspecionada visualmente por SSH e o instalador não tem Authenticode; nenhuma tela nova foi criada (aguarda o padrão de UX do E-016).", body),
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
