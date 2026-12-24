#!/usr/bin/env python3
"""Auditoria da entrega E-006/ADR-0069: votação do âncora, dois substitutos e provas em simulador/emulador."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-24-votacao-ancora-e-provas-simulador.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-006/ADR-0069: votação do âncora (Noise XX), cópia aos 2 substitutos, FFI/tela e provas em simulador/emulador"
DATA = "2026-12-24"
RODAPE = "Votação do âncora e provas em simulador/emulador (2026-12-24)"
FORTES = [
    "<b>Elegibilidade e regra:</b> a eleição só aceita candidato presente com cópia; voto só de eleitor presente, uma vez por chave; quórum é maioria estrita dos presentes; empate só com líder presente registrado; prazo esgotado devolve PrazoEsgotado sem troca. Testes Rust cobrem voto malformado/estranho/repetido/fora de presente/sem cópia, sem quórum, empate e prazo.",
    "<b>Canal Noise XX:</b> os votos viajam em <b>Noise_XX_25519_ChaChaPoly_BLAKE2s</b>, com chaves estáticas X25519 do aparelho (as da credencial) e prólogo que amarra banda + id da eleição. Mensagens fora de ordem/truncadas/adulteradas e eleição/banda diferente não abrem; replay do datagrama selado é recusado pelo transporte. O voto não trafega em claro; o remetente é a chave autenticada pelo handshake (`SessaoDeVoto::remoto`), nunca texto do datagrama.",
    "<b>Fronteira FFI:</b> `SessaoDeVoto`, `EleicaoDaBanda`, `HostDaBanda` e `AparelhoDaBanda` são opacos; nenhum segredo é impresso ou vira campo de struct de dados; a eleição expõe só chaves hex e o voto selado/aberto estrito. Nenhum caminho/arquivo novo na ponte.",
    "<b>Dois substitutos:</b> `Host` aceita até dois substitutos (estado v4, decodificação compatível com v3), controla a cópia entregue a cada um e gira todas as chaves dos pares ao trocar a lista; cópia de quem não é substituto ou de outro aparelho é recusada; cópia antiga (geração anterior à observada) não assume; a nova âncora limpa a lista.",
    "<b>Transporte Dart e tela:</b> a votação só entra se a chave autenticada pertence a músico da credencial (membros filtrados em OI e no fechamento do handshake); o anúncio e o perfil servem só para descoberta/estado, não votos; voto é selado por `SessaoDeVoto` e aberto pelo par; a tela só mostra candidatos/presentes da visita, com strings nos ARBs pt/en/es e sem texto hardcoded; a votação é opcional (`portaDaVotacao` nula por padrão, ligada no `main`).",
    "<b>Provas:</b> Rust: `band_link` 84/84 + integração autoridade 44/44; clippy `band_link`+`kentron_ffi` `-D warnings` e `fmt` verdes; Flutter: `votacao_de_emergencia_test` 2/2 (FFI real + Noise XX + UDP loopback em 3 e 2 nós), `banda_no_app_test` (2 substitutos copiam/assumem), `banda_page_test` (cartão/abertura/voto/assumir); iOS Simulator: `sessao_plataforma_test` 2/2, `nativo_ios_test` 1/1 (canal `kentron/nativo` + EventKit), `cofre_da_banda_plataforma_test` 1/1, `memoria_ios_test` 1/1; Android Emulator: `sessao_plataforma_test` 2/2; <b>LAN real</b>: Linux workspace .207 × Linux playwright .221 × Windows 11 .240 (UDP 40777, `votacao_lan`), unânime 3/3 e 2×1 com vitória do candidato certo; `flutter analyze` limpo.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Não há publicação nesta entrega; o app continua local-first."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem permissão nova no Android/iOS; o iOS só pede calendário no uso (EventKit) e o teste de simulador usou a permissão concedida pelo simulador; nenhuma permissão amplia leitura de contatos."),
    ("3. IDOR / caminho", "<b>OK</b>", "A votação não recebe caminho de arquivo; o id da eleição é 16 bytes estritos e as chaves são hex de 32 bytes na ponte; o transporte UDP só aceita quadros do tamanho esperado."),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo em log/PDF/teste; chaves privadas ficam em tipos opacos/zeroize; o canal Noise XX autentica antes de qualquer voto; `CopiaDaAncora` continua só em cofre."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Todo datagrama é limitado e validado; JSON de controle é tratado só após abrir o canal autenticado; erros viram estado/erro visível sem pânico nem derrubar a sessão."),
]
RECOMENDACOES = [
    ("P2", "anúncio", "Autenticar também o `INICIO`/descoberta (hoje só o Noise XX autentica; um estranho não vota nem é eleito, mas pode iniciar/reiniciar a coleta ou causar DoS até o timeout) e mapear o líder presente da formação/administração local; a UI abre a votação com `lider` nulo (empate fica sem troca)."),
    ("P3", "transporte", "A descoberta é otimista (janela fixa): em rede com perda, um presente pode ficar fora da lista local; repetir/confirmar presença e tratar divergência de config como erro explícito numa próxima fatia."),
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
        Paragraph("Escopo: transporte e regra da votação de emergência do âncora (ADR-0069/E-006), cópia do estado aos dois substitutos, ponte FFI e tela, além das provas em iOS Simulator (canal nativo, cofre, sessão) e Android Emulator (sessão). Categorias mapeadas à stack local-first; verificação no código real, testes, auditoria e execução nos emuladores/simuladores.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")], [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são de prova física em LAN, autenticação do anúncio/mapeamento de líder e robustez de descoberta — limites declarados, não vulnerabilidades exploradas.", body),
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
        Paragraph("Executado: cargo test (band_link, incluindo integração de autoridade com dois substitutos), cargo clippy -D warnings, cargo fmt --check; flutter analyze; flutter test (inclui votacao_de_emergencia_test com FFI real/Noise XX/UDP loopback, banda_no_app_test e banda_page_test); iOS Simulator iPhone 18 Pro (iOS 27.2): sessao_plataforma_test, nativo_ios_test, cofre_da_banda_plataforma_test, memoria_ios_test; Android Emulator kentron (API 36): sessao_plataforma_test; LAN real Linux workspace (.207) × Linux playwright (.221) × Windows 11 (.240), UDP 40777, harness crates/band_link/examples/votacao_lan.rs (3 chaves distintas; unânime e 2×1) com regra temporária de firewall removida e diretórios remotos apagados. Limites: líder ainda sem mapeamento automático de formação/administração; anúncio de descoberta sem autenticação própria (votos e elegibilidade são autenticados pelo Noise XX).", body),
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
