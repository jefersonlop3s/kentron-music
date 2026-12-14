#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Núcleo do pareamento da banda** (`band_link`).

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-14-pareamento-da-banda.py

Saída: docs/audit/2026-12-14-pareamento-da-banda.pdf

Escopo: o crate `crates/band_link` (ADR-0037, E-006 F5.11/F5.12): convite por QR, handshake
Noise XK, aprovação do líder, credencial assinada, sair/remover e sessão AEAD com **chave por
par** host–membro (emenda 1 da ADR-0037, aceita pelo dono em 2026-12-14; a primeira versão do
relatório, de antes da emenda, achou o A-1 — este texto é a reauditoria). É código que **toca segredos** (chaves de aparelho, da banda e de sessão), por isso entra
na regra de auditoria por entrega. A ponte FFI, o transporte, a tela e o Bluetooth **ainda não
existem** e ficam fora deste relatório.
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import PageBreak, Paragraph, Preformatted, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-14-pareamento-da-banda.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-14"
ESCOPO = "Núcleo do pareamento da banda (crate band_link) — reauditoria após a emenda 1"
ESCOPO_RODAPE = "Pareamento da banda (band_link) · reauditoria após a emenda 1"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
    "ponto forte": "#059669",
}

estilos = getSampleStyleSheet()
TITULO = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=17, leading=21)
SUBTITULO = ParagraphStyle("subtitulo", parent=estilos["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
SECAO = ParagraphStyle("secao", parent=estilos["Heading2"], fontSize=12, spaceBefore=12)
CORPO = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
CELULA = ParagraphStyle("celula", parent=estilos["BodyText"], fontSize=8.5, leading=11)
CELULA_B = ParagraphStyle("celula_b", parent=CELULA, fontName="Helvetica-Bold", textColor=colors.white)
# `leftIndent=0`: o `Code` do reportlab recua 36 pt e as linhas de 98 caracteres passariam da margem.
ISSUE = ParagraphStyle("issue", parent=estilos["Code"], fontSize=7.8, leading=10, leftIndent=0)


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
                ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f4f6f9")]),
            ]
        )
    )
    return t


# Corrigido nesta reauditoria: (id, severidade que tinha, onde estava, o que mudou)
CORRIGIDOS = [
    ("A-1", "média", "sessao.rs (versão anterior) · host.rs:175-193",
     "<b>O remetente era uma alegação dentro da banda</b> (chave de época única para todos os membros). A "
     "<b>emenda 1</b> trocou a chave de grupo por uma chave <b>por par</b> host–membro: aleatória (256 bits), "
     "entregue dentro do canal Noise da aprovação e nova a cada aprovação. O host acha o membro pelo remetente "
     "do cabeçalho e decifra <b>com a chave do par daquele membro</b>; o músico só aceita o host como remetente. "
     "Provado: membro que sela como o líder ou como outro membro não decifra no destino "
     "(<code>um_membro_nao_se_passa_por_outro_diante_do_host</code>, <code>cada_membro_so_ouve_e_so_fala_com_a_"
     "chave_do_proprio_par</code>, <code>um_membro_nao_fala_como_o_lider_nem_como_outro_membro</code>); o teste "
     "do limite conhecido foi removido."),
]

# (id, severidade, arquivo:linha, descrição) — o que segue aberto
ACHADOS = [
    ("A-2", "baixa", "host.rs:27-31",
     "<b>O convite é um portador.</b> Quem fotografou o QR dentro da validade pode abrir até 64 handshakes e ocupar "
     "a fila de 8 pedidos, negando o serviço a quem quer entrar. Não entra sem aprovação. Mitigado por validade "
     "curta (padrão 10 min), por limites e por o líder poder gerar outro convite (derruba os handshakes em curso)."),
    ("A-3", "baixa", "host.rs:66",
     "<b>O nome do pedido é livre.</b> Só o código de 4 dígitos amarra o pedido ao aparelho de quem pede. Se o "
     "líder aprovar pelo nome, sem comparar o código, aceita qualquer portador do QR. Controle é de interface "
     "(F5.13): código em destaque, comparação explícita, contagem de pedidos."),
    ("A-4", "baixa", "sessao.rs:233-282",
     "<b>A janela anti-repetição fica na memória.</b> Depois de reiniciar o app, um datagrama capturado da mesma "
     "execução do par pode ser repetido uma vez. A segunda barreira é o <code>seq</code> do app (ADR-0035). "
     "Persistir o maior contador por par/execução fecha a lacuna."),
    ("A-5", "informativa", "host.rs:511 · musico.rs:76",
     "<b><code>codificar()</code> entrega segredo em claro ao chamador</b> (chave privada do aparelho, semente da "
     "banda e <b>a chave de cada par</b>, até 32, no host; a chave do par na filiação). O crate não faz I/O "
     "(0 usos de <code>std::fs/net/process</code>), mas a camada que guarda precisa usar o cofre do sistema, e "
     "os <code>Vec&lt;u8&gt;</code> intermediários não são zerados (o <code>Segredo</code> é). Vazar o cofre do "
     "host expõe todas as chaves de par — o mesmo cofre já guardava a semente da banda."),
    ("A-6", "informativa", "protocolo.rs:30",
     "<b>O tamanho da mensagem 1 distingue ingresso de renovação/saída</b> para um observador passivo. Sem "
     "conteúdo; só revela a intenção. Aceito."),
    ("A-7", "informativa", "sessao.rs:109-140",
     "<b>Sem sigilo de encaminhamento enquanto o par existir.</b> A chave do par vale até o membro sair ou ser "
     "removido (a renovação devolve a mesma chave); aparelho comprometido lê o que o host mandou a ele e fala "
     "como ele — só ele, não os outros. O tráfego é posição/ACK, sem conteúdo de obra. Girar a chave do par na "
     "renovação fica como melhoria."),
    ("A-8", "informativa", "identidade.rs:30",
     "<b>Um único <code>expect</code> em caminho de produção</b>, sobre a constante do nome do protocolo Noise "
     "(provada por toda a suíte, pois todo handshake a usa). O resto do crate devolve erro: 0 "
     "<code>unwrap/expect/panic</code> fora de testes além deste."),
    ("A-9", "informativa", "—",
     "<b>Escopo.</b> Só o núcleo Rust foi auditado. Ponte FFI, transporte UDP, telas, cofre do sistema, permissões "
     "de câmera/rede local e Bluetooth ainda não existem e exigem relatório próprio quando existirem."),
    ("A-10", "informativa", "host.rs:160-193",
     "<b>A sessão por par só viaja em unicast.</b> Um datagrama é selado para um membro; o transporte que cair no "
     "broadcast (a descoberta da ADR-0035) não pode levar estado cifrado. Falha fechada — ninguém abre o que não "
     "é seu —, mas é <b>requisito do transporte (F5.14)</b>: semear os pares no pareamento e deixar o broadcast só "
     "para descobrir, sem segredo. Consequência de desenho aceita na emenda 1: a troca de líder passa a exigir "
     "novo pareamento (v1.1, P8)."),
]

FORTES = [
    "<code>unsafe_code = forbid</code> no workspace; o crate não toca disco, rede, relógio nem processo (recebe "
    "<code>agora</code> e bytes do chamador).",
    "Noise <code>XK_25519_ChaChaPoly_BLAKE2s</code> sem alterar o padrão (snow 0.10.3 fixado); o músico só fala "
    "com quem tem a chave do host do QR; o prólogo amarra o handshake à banda.",
    "Sessão XChaCha20-Poly1305 com cabeçalho autenticado; resposta conhecida do fio conferida por implementação "
    "independente (HChaCha20 + ChaCha20-Poly1305 de outra biblioteca, validada antes contra o vetor do rascunho IETF).",
    "Janela anti-repetição só é tocada depois do AEAD passar: quem não tem a chave não envenena o estado.",
    "<b>Chave por par (emenda 1):</b> aleatória (256 bits), entregue dentro do canal Noise — <b>não derivada</b> do "
    "hash do handshake, que um observador passivo também calcula — e nova a cada aprovação. O host atribui o "
    "remetente pela chave do par; o músico só aceita o host. Um membro não fala como o líder nem como outro membro.",
    "Os dois sentidos do par usam a mesma chave, mas com ids de remetente diferentes no nonce de 24 bytes "
    "(remetente, execução e contador); o receptor confere o remetente <b>antes</b> de decifrar.",
    "Remover apaga a chave do par e o estado volátil; os outros membros não trocam nada e seguem na sessão. O "
    "estado do host só se codifica se todo músico tem chave (teste com chave faltando).",
    "Token do convite comparado em tempo constante (<code>subtle</code>); 128 bits; convite vence, é único por banda "
    "e some do host ao encerrar.",
    "O pedido só existe para o líder depois da mensagem 3; recusa não grava nada; tudo o que pode falhar em "
    "aprovar e remover vem <b>antes</b> de mexer na lista (contador no teto recusa sem mudar nada).",
    "Músico não confia na resposta: confere banda, host do QR, presença na lista, assinatura e que a lista "
    "não regride; resposta de outro tipo que o pedido é recusada; a filiação só sela para o aparelho que está "
    "na lista.",
    "Parsers estritos (tamanhos, versão, sobra, controle em nomes); credencial com qualquer byte virado é "
    "recusada (teste byte a byte). Contadores com <code>checked_add</code>.",
    "<code>Segredo</code> zera ao descartar e redige o <code>Debug</code>; 38 mutações das regras de segurança, "
    "todas pegas por teste; <code>cargo deny</code> verde (RUSTSEC-2026-0620 evitado ao usar ed25519-dalek 3).",
]

RECOMENDACOES = [
    ("P1", "A-10", "No transporte do pareamento (F5.14): semear os pares do <code>TransporteUnicast</code> com os "
     "endereços de quem pareou e deixar o broadcast só para a descoberta, sem estado cifrado nem segredo. A "
     "camada de cima chama <code>selar_para</code>/<code>abrir</code> por membro; nunca um datagrama para todos."),
    ("P2", "A-3 · A-2", "Na tela do líder (F5.13): código em destaque e confirmação do código, fila visível, atalho "
     "“gerar outro convite”."),
    ("P2", "A-5", "Camada de armazenamento só no cofre do sistema (Keychain/Keystore); nunca em log, preferência ou "
     "arquivo comum. Gate de varredura quando a ponte existir."),
    ("P3", "A-4 · A-7", "Persistir o maior contador por par/execução no cofre; girar a chave do par na renovação."),
    ("P3", "A-9", "Relatório próprio para ponte FFI, transporte, telas, permissões e Bluetooth."),
]

ISSUES = [
    ("1", "[Segurança] Transporte do pareamento: semear os pares e não levar estado cifrado no broadcast",
     "security, severidade:informativa",
     "A sessão por par é selada para um membro de cada vez; o broadcast da descoberta não pode carregá-la.",
     "crates/band_link/src/host.rs:160-193 (selar_para e abrir); ADR-0037, emenda 1",
     "Um transporte que reaproveite o broadcast para o estado da sessão não entrega nada (falha fechada), ou, "
     "pior, alguém \"conserta\" voltando a uma chave de grupo.",
     "Semear os pares do TransporteUnicast no pareamento; o broadcast só descobre, sem segredo; o app chama "
     "selar_para por membro e abrir por datagrama.",
     ["Nenhum caminho envia estado cifrado em broadcast.", "Teste do transporte com três pares: cada um só abre o seu.",
      "Datagrama de membro removido é descartado pelo host."]),
    ("2", "[Segurança] Tela do líder precisa amarrar o pedido ao aparelho (código de 4 dígitos)",
     "security, severidade:baixa",
     "O nome do pedido é livre e o convite é portador; só o código confere pedido e aparelho.",
     "crates/band_link/src/host.rs:66; limites em host.rs:27-31",
     "Líder que aprova pelo nome aceita quem tem a foto do QR; a fila pode ser ocupada por quem a tem.",
     "Código em destaque com confirmação, fila visível, “gerar outro convite”.",
     ["Aprovar exige confirmar o código.", "Teste de widget da confirmação.", "Textos nos 3 ARBs."]),
    ("3", "[Segurança] Material secreto do pareamento só no cofre do sistema",
     "security, severidade:informativa",
     "codificar() devolve chaves em claro (inclusive a de cada par); o crate não grava, quem chama grava.",
     "crates/band_link/src/host.rs:511; crates/band_link/src/musico.rs:76",
     "Segredo em arquivo comum, log ou preferência vazaria a banda.",
     "Guardar só em flutter_secure_storage (Keychain/Keystore); varredura de log.",
     ["Nenhum caminho grava fora do cofre.", "Teste prova leitura/escrita pelo cofre.",
      "Gate procura o segredo em log."]),
]


def build() -> None:
    doc = SimpleDocTemplate(
        str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm,
        title=f"{TITULO_RELATORIO} — {ESCOPO}", author=PROJETO,
    )

    def rodape(canvas, d):  # cabeçalho/rodapé com nome do relatório e página
        canvas.saveState()
        canvas.setFont("Helvetica", 7.5)
        canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO_RELATORIO} · {ESCOPO_RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    por_sev: dict[str, int] = {}
    for _, sev, _, _ in ACHADOS:
        por_sev[sev] = por_sev.get(sev, 0) + 1
    corrigidos: dict[str, int] = {}
    for _, sev, _, _ in CORRIGIDOS:
        corrigidos[sev] = corrigidos.get(sev, 0) + 1

    h = [
        Paragraph(TITULO_RELATORIO, TITULO),
        Paragraph(f"{ESCOPO} · {DATA}", SUBTITULO),
        Spacer(1, 8),
        Paragraph("Escopo e nota metodológica", SECAO),
        p(
            "O crate <code>crates/band_link</code> implementa o pareamento da ADR-0037: convite por QR, handshake "
            "Noise XK, aprovação do líder, credencial assinada, sair/remover e sessão AEAD com chave por par "
            "host–membro (emenda 1). Só "
            "bytes entram e saem: não há arquivo, rede, relógio nem ponte nesta entrega. A stack é local-first, "
            "sem servidor; as cinco categorias foram mapeadas assim: <b>(1)</b> fronteira de publicação, "
            "<b>(2)</b> papéis no cliente — agora existem (líder × músico) porque a E-006 começou, "
            "<b>(3)</b> acesso por caminho/id, <b>(4)</b> chaves expostas, <b>(5)</b> entrada sem tratamento nos "
            "parsers. Todo achado foi conferido no código real; o que não se aplica está dito."
        ),
        Paragraph("Resumo executivo", SECAO),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta reauditoria")]]
            + [[chip(s), c(str(por_sev.get(s, 0))), c(str(corrigidos.get(s, 0)))]
               for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 5 * cm],
        ),
        Spacer(1, 6),
        p(
            "<b>Nenhum achado crítico, alto ou médio em aberto.</b> A reauditoria depois da emenda 1 fecha o "
            "<b>A-1</b> (remetente forjável por membro aprovado, consequência da chave de época única): a chave por "
            "par foi implementada e provada por testes (forja recusada; chaves de par vindas de handshakes reais, distintas por membro). Entra o <b>A-10</b>, um requisito do transporte: a "
            "sessão por par só viaja em unicast. Não houve fuzzing: a robustez dos parsers está provada por testes "
            "dirigidos (credencial com cada byte virado, cortada e com sobra), não por exploração aleatória."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>N/A</b>"),
                 c("O crate não publica obra nem conteúdo de terceiro: o que trafega é convite, credencial e "
                   "datagrama de sessão. Reavaliar quando a sessão carregar conteúdo.")],
                [c("2. Permissão no cliente"), c("<b>OK</b>"),
                 c("A chave da banda só existe dentro de <code>Host</code> (<code>ChaveDaBanda</code> não aparece "
                   "em <code>musico.rs</code>); aprovar, recusar e remover só existem em <code>Host</code>; o "
                   "host não pode ser removido. A autenticidade entre membros vem da chave do par (A-1 corrigido).")],
                [c("3. IDOR / caminho"), c("<b>N/A</b>"),
                 c("0 usos de sistema de arquivos. Os ids são aleatórios de 64 bits e só valem no host que os "
                   "criou (conexão, pedido); membro é identificado pela chave estática autenticada no Noise.")],
                [c("4. Segredos"), c("<b>OK, com A-5</b>"),
                 c("Nenhuma chave no repositório (gitleaks sem achados no crate; gate "
                   "<code>auditoria_seguranca.py</code> sem bloqueio). <code>Segredo</code> zera e redige "
                   "<code>Debug</code>. Guardar é papel da camada de cima (A-5).")],
                [c("5. Entrada sem tratamento"), c("<b>OK</b>"),
                 c("Todo parser é estrito e limitado (mensagem ≤ 512 B, QR ≤ 512 caracteres, nomes sem controle, "
                   "≤ 32 membros, ≤ 4 rotas). Não há saída XML/HTML/ChordPro.")],
            ],
            [3.6 * cm, 2.6 * cm, 10.8 * cm],
        ),
        PageBreak(),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Corrigido nesta reauditoria", SECAO),
        tabela(
            [[cb("id"), cb("tinha"), cb("onde"), cb("o que mudou")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in CORRIGIDOS],
            [1.1 * cm, 2.7 * cm, 3.0 * cm, 10.2 * cm],
        ),
        Paragraph("Achados em aberto", SECAO),
        tabela(
            [[cb("id"), cb("severidade"), cb("arquivo:linha"), cb("descrição")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in ACHADOS],
            [1.1 * cm, 2.7 * cm, 3.0 * cm, 10.2 * cm],
        ),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela(
            [[cb("prioridade"), cb("achado"), cb("ação")]] + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 2.2 * cm, 12.8 * cm],
        ),
        Paragraph("Método e evidência", SECAO),
        p(
            "Leitura do que a emenda 1 mudou (<code>sessao.rs</code>, <code>host.rs</code>, <code>musico.rs</code>, "
            "<code>banda.rs</code>, <code>protocolo.rs</code>) sobre a leitura integral anterior do crate (≈4,0 mil linhas, com "
            "testes), <code>cargo test -p band_link</code> (42 testes "
            "unitários + 29 de integração), <code>cargo clippy --all-targets -D warnings</code>, "
            "<code>cargo deny check</code> (advisories, bans, licenças e fontes), <code>gitleaks</code> no crate, "
            "<code>tools/auditoria_seguranca.py</code> e <b>38 mutações</b> das regras de segurança "
            "(<code>tools/mutacoes_band_link.py</code>): cada uma desliga uma regra, roda a suíte e exige "
            "reprovação por asserção; todas pegas depois da emenda 1, com a suíte de volta ao verde e os arquivos "
            "restaurados conferidos por hash. Na primeira versão, uma mutação escapou e revelou uma conferência "
            "redundante (a chave da banda já é fixada pelo <code>band_id</code>), removida em vez de ficar sem teste."
        ),
        PageBreak(),
        Paragraph("ISSUES PARA O GITHUB", SECAO),
    ]
    for n, titulo, labels, problema, evid, impacto, correcao, criterios in ISSUES:
        corpo = (
            f"--- ISSUE {n} ---\nTítulo: {titulo}\nLabels: {labels}\n\n"
            f"Problema: {problema}\nEvidência: {evid}\nImpacto: {impacto}\nCorreção: {correcao}\n"
            "Critérios de aceite:\n" + "\n".join(f"- [ ] {k}" for k in criterios) + f"\n--- FIM ISSUE {n} ---"
        )
        h.append(Preformatted(_quebrar(corpo, 98), ISSUE))
        h.append(Spacer(1, 8))
    doc.build(h, onFirstPage=rodape, onLaterPages=rodape)
    print(f"ok: {SAIDA}")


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


if __name__ == "__main__":
    build()
