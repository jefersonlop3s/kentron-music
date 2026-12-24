#!/usr/bin/env python3
"""Auditoria da entrega: INICIO autenticado, líder presente e descoberta resiliente (E-006)."""
from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-24-autenticacao-inicio-e-lider-presente.pdf"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-006: anúncio INICIO autenticado por Noise XX, líder presente da formação e descoberta sob perda"
DATA = "2026-12-24"
RODAPE = "INICIO autenticado e líder presente (2026-12-24)"
FORTES = [
    "<b>Aceite do anúncio por mão de Noise XX:</b> `VotacaoDeEmergencia` guarda o `INICIO` como candidato (`_autenticada=false`); `vista.aberta` só fica verdadeira depois que um Noise XX completa com o membro **no endereço/porta de origem do INICIO** e a chave estática autenticada pertence à credencial de músico não-host (`_aoPronto`). Um soquete estranho não promove o candidato; o teste `INICIO de estranho não abre votação` prova que o forjado não abre (`vista.aberta=false`, `lider=null`) e que, após o anúncio real de A, os dois autenticam e elegem.",
    "<b>Expiração e reentrada:</b> candidato não autenticado expira em `validadeDoInicio` (padrão `janelaDeColeta + 3 s`; o teste usa 350 ms), `_resetarTentativa` limpa id/pares/votos/estado sem fechar o soquete e o próximo anúncio legítimo é aceito; repetições de `INICIO` não trocam líder/prazo já aceitos e só reenviam OI.",
    "<b>Líder presente (ADR-0070 6B):</b> `liderPresenteDaFormacao` usa apenas leitura local de `comunidade.json` (sem escrita nem saída), cruza `MembroVisto` não-host com `VinculoDispositivo` e `Pessoa.lider`/`administrador`; só devolve chave se houver **exatamente um** presente marcado (zero, dois ou vínculo ausente → `null`). A chave do líder ainda é validada pelo núcleo (`Eleicao::nova` exige líder presente) e `desempatar` só aceita controle de `par.chave == _liderEfetivo`.",
    "<b>Descoberta sob perda:</b> o abertor reanuncia `INICIO` a cada 3 tiques de OI (~540 ms); `_montarEleicao` é reconstruída quando presentes/candidatos mudam (sem desfazer resultado já resolvido), reaplicando voto próprio e votos recebidos; o teste de membro atrasado prova que A/B (com 2 presentes) reconstroem com C (3 presentes/candidatos) e apuram B com 3 votos.",
    "<b>Provas:</b> `votacao_de_emergencia_test.dart` 4/4 (3 nós, sem quórum/prazo, INICIO forjado rejeitado, membro atrasado/3 nós), `lider_da_formacao_test.dart` 5/5 (único líder, administrador, dois marcados → null, host ignorado, sem vínculo → null), `banda_no_app_test.dart` 36/36 (inclui abrir votação resolvendo `vista.lider` pela comunidade real), suíte Flutter completa **1310 verdes (7 pulados)**, `flutter analyze` limpo; sem mudança na ponte FFI nem nos arquivos de segredo.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Não há publicação/exportação nesta entrega; só o protocolo local de votação e a resolução local do líder."),
    ("2. Permissão no cliente", "<b>N/A</b>", "Sem permissão nova; a comunidade local e o cofre continuam com o mesmo acesso."),
    ("3. IDOR / caminho", "<b>OK</b>", "Sem novo caminho de arquivo na ponte; `liderPresenteDaFormacao` lê em memória listas já carregadas por `listarComunidade` (que valida base_dir). Nenhuma escrita. A chave do líder é pública e precisa existir no quadro de presentes/candidatos do núcleo (`Eleicao::nova`)."),
    ("4. Segredos", "<b>OK</b>", "Nenhum segredo novo em código/log/teste; `INICIO` carrega chave pública/secundos, sem segredo; o Noise XX continua com as chaves estáticas do aparelho e a expiração não loga material privado."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "Payload de `INICIO` é limitado (tamanho mínimo, segundos uint32, líder 32 bytes só com flag 1); candidato forjado expira; JSON de perfil/controle só é aceito em par pronto e é tratado; erro de comunidade ilegível falha alto (`ErroDePareamento`), não escolhe líder silencioso."),
]
RECOMENDACOES = [
    ("P3", "INICIO sem assinatura própria", "O anúncio é um convite: só é aceito após Noise XX com o membro na origem. Um estranho ainda pode causar tentativas transitórias (e flood até expirar) sem eleger nem votar; se virar alvo, adicionar rate-limit por origem ou selo assinado (exige chave de assinatura na credencial — ADR própria)."),
    ("P3", "perda UDP real e eleições simultâneas", "O teste cobre chegada atrasada; não houve injeção de perda UDP nem duas eleições simultâneas (a primeira autenticada vence). Medir/reforçar numa próxima fatia, junto com a liderança plural da ADR-0038."),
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
        Paragraph("Escopo: endurecimento do protocolo do alpha da E-006 no controlador Dart — aceite do anúncio INICIO condicionado a Noise XX com o membro origem, resolução local do líder presente pela comunidade (ADR-0070 6B) e reanúncio/reconstrução da eleição. Relatório baseado em leitura do código real e testes; nenhuma mudança na ponte FFI.", body),
        Paragraph("Resumo executivo", sec),
        tab([[Paragraph("severidade", cellb), Paragraph("em aberto", cellb), Paragraph("corrigidos", cellb)]] +
            [[Paragraph(s.upper(), cell), Paragraph("0", cell), Paragraph("—", cell)] for s in ("crítica", "alta", "média", "baixa", "informativa")], [5 * cm, 3 * cm, 6 * cm]),
        Spacer(1, 6),
        Paragraph("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> As recomendações são limites declarados do alpha (convite ainda sem assinatura própria; perda real de UDP/simultaneidade a medir; liderança plural ADR-0038), não vulnerabilidades exploradas.", body),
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
            [[Paragraph(a, cell), Paragraph(b, cell), Paragraph(c, cell)] for a, b, c in RECOMENDACOES], [2.0 * cm, 3.2 * cm, 11.8 * cm]),
        Paragraph("Método e evidência", sec),
        Paragraph("Executado: `flutter analyze` limpo; `flutter test test/votacao_de_emergencia_test.dart test/lider_da_formacao_test.dart` 9/9 + `banda_no_app_test.dart` 36/36; revisão do fechamento do handshake (`_aoPronto`), expiração (`_resetarTentativa`), reconstrução (`_montarEleicao`), desempate (`_liderEfetivo`) e resolução local do líder (`BandaNoApp._liderPresenteNaFormacao`). Nota: o `INICIO` não ganhou assinatura própria; a autenticação é o Noise XX com o membro na origem, e por isso um estranho não abre a eleição (teste do soquete forjado).", body),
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
