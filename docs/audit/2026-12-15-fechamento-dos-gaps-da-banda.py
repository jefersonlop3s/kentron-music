#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Fechamento dos gaps da banda: A-11, N-9 e N-12** (ADR-0037).

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-15-fechamento-dos-gaps-da-banda.py

Saída: docs/audit/2026-12-15-fechamento-dos-gaps-da-banda.pdf

Escopo: os três gaps de baixo risco que o relatório da fatia E deixou abertos, a pedido do dono ("Sim, fechar os gaps"):
**A-11** (a superfície do ouvinte TCP do pareamento: `pareamento_da_banda.dart`, `host.rs` e a ponte
`kentron_ffi/src/banda.rs`), **N-9** (caracteres de formato em nomes: `codec.rs`, `banda.rs`, `host.rs`,
`protocolo.rs`, `convite.rs`, `banda_page.dart`) e **N-12** (o músico removido). Esta entrega **muda o Rust** e **uma
função da ponte**. Ficam **fora**: o Bluetooth, oito aparelhos físicos, o Wi-Fi com ponto de acesso, a câmera lendo o QR em
aparelho real, o cofre em Keychain e Keystore físicos e a revisão nativa das traduções.
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.pdfbase.pdfmetrics import stringWidth
from reportlab.platypus import PageBreak, Paragraph, Preformatted, SimpleDocTemplate, Spacer, Table, TableStyle

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-15-fechamento-dos-gaps-da-banda.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-15"
ESCOPO = "Fechamento dos gaps da banda: A-11, N-9 e N-12 (ADR-0037)"
ESCOPO_RODAPE = "Fechamento dos gaps da banda"

COR = {
    "crítica": "#B91C1C",
    "alta": "#EA580C",
    "média": "#D97706",
    "baixa": "#2563EB",
    "informativa": "#6B7280",
    "ponto forte": "#059669",
    "retratado": "#7C3AED",
}

estilos = getSampleStyleSheet()
TITULO = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=17, leading=21)
SUBTITULO = ParagraphStyle("subtitulo", parent=estilos["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
SECAO = ParagraphStyle("secao", parent=estilos["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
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


# Números que só se sabem depois dos portões; o gerador recusa rodar com marcador solto.
N = {
    "DART": "527",
    "PULADOS": "5",
    "NUCLEO": "147",
    "NUCLEO_ANTES": "133",
    "WORKSPACE": "732",
    "MUT_NUCLEO": "27",
    "MUT_TRANSP": "25",
    "MUT_TOTAL": "321",
    "FFI": "141",
    "CORE_FINAL": "125 de 125 pegas, com a base verde antes e depois",
}

# Corrigido, atendido ou retratado: (id, severidade que tinha, onde, o que mudou e como foi provado)
CORRIGIDOS = [
    ("A-11", "baixa",
     "pareamento_da_banda.dart (_aceitar · _atender · LimitesDoOuvinte) · host.rs (abandonar) · kentron_ffi/src/banda.rs (abandonar_conexao)",
     "<b>Fechado para quem age de um endereço só; o resto vira o N-13.</b> O diagnóstico desta rodada corrige o "
     "anterior: os tetos por endereço (6) e global (24) limitam conexões <i>simultâneas</i>, não a <i>taxa</i>. Quem "
     "tem a chave pública do host (ela está no QR) abria a conexão, mandava a mensagem 1 e fechava; o "
     "<code>band_link</code> guardava o handshake por 60 s, são 16 vagas, e 16 conexões curtas deixavam a banda sem "
     "entrar e sem renovar por um minuto, de novo e de novo. O pedido de renovação e o de saída não precisam de convite, "
     "e por isso o plano antigo (fechar o ouvinte sem convite ativo) estava errado. <b>Agora:</b> (1) a primeira mensagem "
     "tem prazo de 3 s, e a conexão calada é cortada; (2) a conexão que cai antes da mensagem 3 devolve a vaga na hora "
     "(<code>Host::abandonar</code>, pela ponte <code>abandonar_conexao</code>); (3) o endereço que acumula "
     "8 conexões sem desfecho em 60 s fica 60 s recusado na porta; quem termina a conversa (entrar, renovar, sair, "
     "pedir a cópia do sucessor, ficar de pé esperando o líder) <b>não é punido</b>; (4) um pedido de entrada sem "
     "convite ativo não deixa rastro nenhum no host. <b>O que a linha de base das mutações achou:</b> a primeira "
     "versão contava o pedido de cópia <i>recusado</i> como falha, e o teste do app (vários aparelhos no mesmo "
     "endereço, cópia a cada 200 ms) mandou o endereço para a quarentena; quem foi trocado no posto de sucessor, ou "
     "ainda tem a chave de antes da renovação, é recusado a cada ciclo, e isso é o protocolo. Hoje o pedido de "
     "cópia que chega inteiro é desfecho, mesmo recusado (a cópia não toca na tabela de handshakes); só o silêncio "
     "conta. <b>Provado:</b> sete testes do ouvinte, um da âncora e quatro do núcleo; as mutações que desligam cada "
     "regra (grupos <code>dart</code> e <code>rust</code>)."),
    ("N-9", "informativa",
     "codec.rs (FORMATO_RECUSADO · nome_valido · nome_gravado) · banda_page.dart (SemFormatoInvisivel) · tools/verificar_formato_unicode.py",
     "<b>Fechado, com um residual (N-14).</b> Nomes que vêm de fora (o digitado, o do pedido de entrada, o da banda no "
     "QR) recusam os 168 pontos de formato (categoria Cf) do Unicode 17.0.0, <b>menos</b> U+200C e U+200D, que o "
     "emoji, o persa e as escritas indianas exigem. O núcleo não tem tabela de categoria na biblioteca padrão; a "
     "tabela é <b>à mão</b> (22 faixas) e o gate <code>verificar_formato_unicode.py</code> a prende ao Unicode do "
     "Python e à cópia da tela (as duas têm de ser iguais, em ordem, sem sobreposição, e cobrir todo Cf). O "
     "gate foi provado nos dois sentidos (<code>--autoteste</code>: 7 quebras, todas pegas). <b>O estado já "
     "gravado segue abrindo:</b> a lista que a âncora assinou e o estado do cofre recusam só o controle (Cc), para "
     "uma banda antiga não perder o músico por uma regra nova (<code>nome_gravado</code>). A tela tira o formato do "
     "que é digitado, colado ou sugerido, com o cursor no lugar. <b>Provado:</b> testes do núcleo, da ponte e da "
     "tela com a ponte real; mutações."),
    ("N-12", "retratado",
     "transporte_da_banda.dart (vigília do silêncio · renovarChave) · banda_no_app_test.dart",
     "<b>Retratado: o achado do relatório da fatia E estava errado.</b> Ele dizia que o músico removido via a banda até "
     "a próxima renovação (10 minutos). Não vê: o músico manda o olá a cada 3 s, e se a âncora cala por mais de 10 s "
     "(três olás e 1 s) ele renova na hora, recebe <i>não é membro</i> e volta à tela sem banda. <b>Medido</b> com os "
     "intervalos de produção (olá de 3 s), três músicos, a âncora removendo cada um: <b>10 684, 11 792 e 9 909 ms</b>. "
     "A observação no emulador (a tela ainda dizia “2 na banda” seis segundos depois) cabia na janela de 10 s e foi "
     "lida como 10 minutos. Nada mudou no código; o teste do app que cobre o caminho ganhou um limite menor (5 s com "
     "o olá de 100 ms, antes 12 s), para não aceitar a renovação de 10 minutos por acaso, e uma mutação que desliga o "
     "relógio de silêncio. <b>O relatório e o insight da fatia E ficam como história; esta é a correção.</b>"),
]

# Em aberto: (id, severidade, onde, descrição)
ACHADOS = [
    ("N-13", "informativa", "pareamento_da_banda.dart (_aceitar) · host.rs (ANDAMENTO_MAX)",
     "<b>Quem tem a chave pública do host e vários endereços na rede ainda segura conexões por um tempo curto.</b> "
     "Com 4 endereços ou mais, 24 conexões ficam abertas por até 10 s (o prazo do passo) e o host tem 16 vagas de "
     "handshake; cada endereço é recusado por 60 s depois de 8 falhas. O custo do ataque subiu de “uma conexão que "
     "abre e fecha, de um aparelho só” para “vários endereços, mantendo as conexões abertas”, e a banda volta sozinha. "
     "Não há como distinguir o músico do atacante antes da mensagem 3 (é nela que o host aprende a chave do músico): "
     "um teto <i>por membro</i>, que o relatório anterior sugeria, não existe nesta fase do handshake. Quem manda "
     "lixo no modo de cópia também não é contado (a recusa é desfecho e a cópia não ocupa vaga); o custo dele é uma "
     "tentativa de decifrar por membro, limitada pelo teto de conexões por endereço (issue 1)."),
    ("N-14", "informativa", "codec.rs (nome_valido)",
     "<b>Nomes aceitam junções invisíveis e preenchimentos que não são Cf.</b> U+200C e U+200D ficam permitidos (o "
     "emoji, o persa e as escritas indianas dependem deles); um nome só de junções, ou de espaços, é recusado. "
     "Fora do Cf há caracteres que desenham em branco (por exemplo o preenchimento do hangul, U+3164, e o braile "
     "vazio, U+2800) e são letras ou símbolos: a lista é aberta e não cabe numa tabela. A defesa que resta é a que "
     "sempre existiu: o líder só aprova depois de ver o mesmo código de 4 dígitos nos dois aparelhos."),
    ("N-15", "informativa", "convite.rs:91 (decodificar) · host.rs (Host::novo)",
     "<b>Uma banda criada antes da regra, com um caractere de formato no nome, entra por QR só depois de renomeada.</b> "
     "O convite recusa o nome de banda com formato (entrada de fora, estrita); a banda continua abrindo do cofre, e os "
     "músicos que já estão nela não sentem nada. É uma falha segura, sem perda de dado, e só atinge quem digitou um "
     "nome com Cf antes desta entrega (a tela de antes aceitava)."),
    ("N-8", "baixa", "banda_page.dart (_copiar)",
     "<b>Aceito (herdado).</b> Copiar o convite põe o texto na área de transferência do sistema; é a única saída de "
     "quem não tem câmera, o convite é temporário e a entrada exige o código de confirmação."),
    ("N-10", "informativa", "android/app/build.gradle.kts (targetSdk = 36)",
     "<b>Condicional (herdado).</b> Com <code>targetSdk</code> 37 (Android 17) o acesso à rede local pede "
     "<code>ACCESS_LOCAL_NETWORK</code>; hoje o alvo é 36 e a concessão é implícita (issue 2)."),
    ("N-11", "informativa", "crates/kentron_ffi/rust-toolchain.toml",
     "<b>Herdado, decisão do dono.</b> O Release do macOS sai só em arm64; o simulador iOS Intel está fora."),
    ("A-15", "informativa", "banda.rs (trava)",
     "<b>Aceito (herdado).</b> Pânico com a trava tomada a envenena; a ponte não entra em pânico por entrada do chamador."),
    ("C-8", "informativa", "host.rs (acima_de)",
     "<b>Hierarquia entre líderes conservadora e provisória (herdado).</b> Pontos 6 a 8 da ADR-0038, do dono."),
    ("N-4", "informativa", "—",
     "<b>Não provado:</b> oito aparelhos físicos; Wi-Fi com ponto de acesso; a câmera lendo o QR; o cofre em Keychain e "
     "Keystore físicos; um backup e uma restauração reais no Android; a sessão de leitura entre dois aparelhos pela "
     "tela; o simulador iOS nesta rodada; a revisão nativa das 73 chaves de tradução (rascunho); o Bluetooth."),
]

FORTES = [
    "<b>A conversa que termina não é punida.</b> Entrar, renovar, sair, a cópia do sucessor (servida ou recusada) e o "
    "pedido que espera o líder contam como desfecho; um teste faz duas entradas, seis renovações e uma saída com o "
    "limite em 2, outro faz seis recusas de cópia com o limite em 3, e o endereço nunca entra em quarentena.",
    "<b>A quarentena é por endereço e tem prazo.</b> Recusar na porta não conta como nova falha (a conexão nem chega a "
    "ser atendida), então ela não se prorroga sozinha; vence e apaga a ficha. A lista de fichas poda o que venceu ao passar de 256 endereços.",
    "<b>A vaga volta na hora.</b> Vinte handshakes largados na mensagem 2 e, em seguida, uma renovação de verdade que "
    "passa; sem a regra o host recusaria a renovação com as 16 vagas ocupadas.",
    "<b>A ponte ganhou uma função só, sem caminho e sem segredo:</b> recebe o número da conexão em hexadecimal e devolve "
    "um booleano; não toca em arquivo, em chave nem em log.",
    "<b>A tabela de formato não depende de memória.</b> O gate a confere contra o Unicode do Python e contra a cópia "
    "da tela, e foi provado no sentido negativo.",
    "<b>A regra nova não tranca banda antiga:</b> o que a âncora já assinou e o que o cofre já guardou abre com a "
    "regra de antes (só o controle), e há teste para os dois.",
    "<b>O erro foi dito.</b> O N-12 foi medido e retratado em vez de corrigido por cima; o relatório anterior fica como "
    "história e este aponta a correção.",
]

RECOMENDACOES = [
    ("P2", "N-13", "Se a medição em campo (oito aparelhos, ponto de acesso) mostrar o problema, estender a quarentena a um prefixo de rede."),
    ("P2", "N-10", "Antes de subir o <code>targetSdk</code> para 37: declarar e pedir <code>ACCESS_LOCAL_NETWORK</code>."),
    ("P3", "N-4", "Banda em aparelhos físicos (iOS e Android), com câmera, e oito aparelhos em Wi-Fi com ponto de acesso."),
    ("P3", "N-11", "Decidir o Mac Intel."),
]

ISSUES = [
    ("1", "[Segurança] Medir o ouvinte do pareamento contra vários endereços na rede (N-13)",
     "security, severidade:informativa",
     "O ouvinte recusa por endereço; quem tem a chave pública do host e vários endereços segura até 24 conexões por 10 s.",
     "apps/kentron_app/lib/src/stage/pareamento_da_banda.dart (_aceitar · _registrarFalha) · crates/band_link/src/host.rs (ANDAMENTO_MAX)",
     "A banda fica sem entrar e sem renovar durante o ataque, e volta sozinha.",
     "Medir em Wi-Fi com ponto de acesso; se for preciso, estender a quarentena a um prefixo de rede ou limitar a taxa "
     "global de mensagens 1 por janela.",
     ["Medição com vários endereços numa rede real.", "Decisão registrada: aceitar ou estender a quarentena."]),
    ("2", "[Segurança] Pedir ACCESS_LOCAL_NETWORK ao subir o targetSdk para 37",
     "security, severidade:informativa",
     "No Android 17 com targetSdk 37 o acesso à rede local pede permissão em execução.",
     "apps/kentron_app/android/app/build.gradle.kts · AndroidManifest.xml",
     "Sem ela o TCP dá tempo esgotado e o UDP dá EPERM: a banda para de funcionar.",
     "Declarar a permissão, pedir em execução com explicação e tratar a recusa.",
     ["A banda funciona no Android 17 com targetSdk 37.", "A recusa da permissão mostra uma frase, não um erro."]),
    ("3", "[Segurança] Provar a banda em aparelhos físicos, com câmera",
     "security, severidade:informativa",
     "A prova é de simulador, emulador e VM; falta câmera, Keychain e Keystore reais e Wi-Fi com ponto de acesso.",
     "apps/kentron_app/lib/src/stage/leitor_de_qr.dart · cofre_da_banda.dart",
     "A leitura do QR, o cofre em aparelho físico e o backup do Android seguem sem prova.",
     "Rodar o roteiro em dois aparelhos físicos (um iOS, um Android) e em oito em Wi-Fi com ponto de acesso.",
     ["QR lido pela câmera em iOS e Android.", "Banda restaurada do cofre em aparelho físico.",
      "Backup e restauração do Android sem erro de chave."]),
]


def _checar_rodape() -> None:
    texto = f"{TITULO_RELATORIO} · {ESCOPO_RODAPE}"
    largura = stringWidth(texto, "Helvetica", 7.5)
    disponivel = A4[0] - 4 * cm - stringWidth("página 99", "Helvetica", 7.5) - 12
    assert largura <= disponivel, f"rodapé de {largura:.0f} pt não cabe em {disponivel:.0f} pt"


def build() -> None:
    _checar_rodape()
    soltos = [k for k, v in N.items() if "@@" in v]
    assert not soltos, f"números sem preencher: {soltos}"
    assert "@@" not in Path(__file__).read_text().split("def build", 1)[1].replace('"@@" not in', "").replace('"@@" in', ""), "texto sem preencher"
    doc = SimpleDocTemplate(
        str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm,
        title=f"{TITULO_RELATORIO} — {ESCOPO}", author=PROJETO,
    )

    def rodape(canvas, d):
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
            "Esta entrega fecha os três gaps de baixo risco que o relatório da fatia E deixou: o A-11 (a superfície "
            "do ouvinte TCP do pareamento), o N-9 (caracteres de formato em nomes) e o N-12 (o músico removido). "
            "Diferente da fatia E, <b>ela muda o Rust</b> (<code>codec.rs</code>, <code>banda.rs</code>, "
            "<code>host.rs</code>, <code>protocolo.rs</code>, <code>convite.rs</code>) e <b>uma função da ponte</b> "
            "(<code>abandonar_conexao</code>). A stack é local-first, sem servidor; as cinco categorias foram mapeadas "
            "assim: <b>(1)</b> fronteira de publicação, <b>(2)</b> papéis e capacidades, <b>(3)</b> acesso por "
            "caminho/id na ponte, <b>(4)</b> segredos, <b>(5)</b> entrada sem tratamento (os nomes). Todo achado foi "
            "conferido no código e, quando coube, medido ou provado por um teste que reprova com a regra desligada."
        ),
        Paragraph("Resumo executivo", SECAO),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos ou retratados nesta entrega")]]
            + [[chip(s), c(str(por_sev.get(s, 0))), c(str(corrigidos.get(s, 0)))]
               for s in ("crítica", "alta", "média", "baixa", "informativa", "retratado")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p(
            "<b>Nenhum achado crítico, alto ou médio, e nenhum aberto de severidade maior que baixa.</b> O <b>A-11</b> "
            "fechou para quem age de um endereço só: a conexão calada é cortada em 3 s, o handshake largado devolve a "
            "vaga na hora, o endereço que só acumula conexão sem desfecho fica 60 s recusado, e quem termina a conversa "
            "não é punido. O relatório anterior pedia um teto <i>por membro</i>; ele não existe nessa fase do "
            "handshake (o host só aprende a chave do músico na mensagem 3) e o critério foi trocado, "
            "com a razão escrita. O <b>N-9</b> fechou: os nomes de fora recusam os caracteres de formato, sem trancar "
            "a banda que já está gravada; fica o residual das junções de largura zero (N-14). O <b>N-12 é retratado</b>: "
            "o músico removido descobre em cerca de 10 s, não em 10 minutos (medido, 9,9 a 11,8 s). Esta auditoria "
            "também registra três residuais informativos (N-13, N-14 e N-15). <b>Não provado:</b> oito aparelhos "
            "físicos, Wi-Fi com ponto de acesso, a câmera lendo o QR, o cofre em Keychain e Keystore físicos."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>N/A</b>"),
                 c("Nada de conteúdo de terceiro entra ou sai por esta entrega.")],
                [c("2. Permissão no cliente"), c("<b>OK</b>"),
                 c("A quarentena é por endereço, não por papel; a decisão de quem entra continua no núcleo e no líder.")],
                [c("3. IDOR / caminho"), c("<b>OK</b>"),
                 c("Uma função nova na ponte, <code>abandonar_conexao</code>: recebe o número da conexão (hex) e só "
                   "mexe na tabela de handshakes do próprio host; nenhum caminho, nenhum arquivo. Número que não é "
                   "hexadecimal vira erro, número desconhecido vira <code>false</code>.")],
                [c("4. Segredos"), c("<b>OK</b>"),
                 c("Nada de segredo novo. As fichas de quarentena guardam o texto do endereço e instantes; nada vai a log.")],
                [c("5. Entrada sem tratamento"), c("<b>OK, com N-14 e N-15</b>"),
                 c("Nomes de fora recusam o formato invisível no núcleo, e a tela o tira antes de o músico confirmar; "
                   "o estado já gravado abre como antes.")],
            ],
            [3.6 * cm, 3.0 * cm, 10.4 * cm],
        ),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Corrigido, atendido ou retratado nesta entrega", SECAO),
        tabela(
            [[cb("id"), cb("era"), cb("onde"), cb("o que mudou e como foi provado")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in CORRIGIDOS],
            [1.4 * cm, 2.8 * cm, 3.2 * cm, 9.6 * cm],
        ),
        Paragraph("Achados em aberto", SECAO),
        tabela(
            [[cb("id"), cb("severidade"), cb("arquivo:linha"), cb("descrição")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in ACHADOS],
            [1.4 * cm, 2.8 * cm, 3.2 * cm, 9.6 * cm],
        ),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela(
            [[cb("prioridade"), cb("achado"), cb("ação")]] + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 3.0 * cm, 12.0 * cm],
        ),
        Paragraph("Método e evidência", SECAO),
        p(
            f"Testes: <b>{N['NUCLEO']}</b> no crate <code>band_link</code> (eram {N['NUCLEO_ANTES']}), <b>{N['FFI']}</b> na "
            f"ponte, <b>{N['WORKSPACE']}</b> no workspace Rust e <b>{N['DART']}</b> no app Flutter (mais {N['PULADOS']} "
            "testes opt-in de telas em retrato, pulados como antes); <code>clippy -D warnings</code>, "
            "<code>cargo fmt</code> e <code>flutter analyze</code> sem achados. "
            f"<b>{N['MUT_NUCLEO']} mutações novas do núcleo</b> (<code>tools/mutacoes_band_link.py</code>) e "
            f"<b>{N['MUT_TRANSP']} do ouvinte, da ponte e da tela</b> (<code>tools/mutacoes_transporte_da_banda.py</code>; "
            f"{N['MUT_TOTAL']} no total): cada uma desliga uma regra, roda a suíte e exige reprovação por asserção (erro de "
            "compilação não conta), com o arquivo restaurado por hash. Do núcleo, a rodada final completa deu "
            f"{N['CORE_FINAL']}. No ouvinte uma mutação escapou e <b>era equivalente</b> (abandonar um handshake que "
            "a mensagem 3 já consumiu não faz nada no host, e um teste do núcleo prova isso); foi retirada. A linha de "
            "base do grupo <code>app</code> reprovou uma vez, e era uma regressão de verdade (ver o A-11). "
            "<b>Medição do N-12:</b> teste descartável com os "
            "intervalos de produção, três músicos, a âncora removendo cada um (10 684, 11 792 e 9 909 ms). "
            "<b>Gate novo:</b> <code>tools/verificar_formato_unicode.py</code> roda no <code>ci-local.sh</code> e foi "
            "provado nos dois sentidos."
        ),
        Paragraph("Em aparelho (simulador e emulador)", SECAO),
        p(
            "<b>Android (emulador, arm64, APK de depuração montado desta árvore):</b> o app abriu com o núcleo novo "
            "(a ponte carregou, sem erro de hash dos bindings), a tela Banda criou a banda no Keystore e a âncora "
            "subiu (1 músico, papel de âncora). Uma sonda do Mac, por <code>adb forward</code> para a porta 40485 da "
            "âncora: a <b>conexão calada foi cortada em 3,01 s</b>; oito mensagens 1 inválidas fecharam na hora; a "
            "conexão calada seguinte, logo depois, foi <b>cortada em 3 ms</b> (o endereço já estava em quarentena); "
            "62 s depois a mesma conexão calada esperou de novo <b>3,01 s</b> (a quarentena venceu). "
            "<b>iOS (simulador): não rodou nesta entrega.</b> A integração do simulador respondeu que o Xcode ainda não "
            "terminou a configuração inicial; o build do simulador pediu o alvo x86_64, para o qual o ONNX Runtime não "
            "publica binário; e o <code>simctl</code> ficou sem responder. O pareamento entre dois aparelhos pela tela "
            "(simulador e emulador, feito na fatia E) <b>não foi repetido</b>; o que cobre esta mudança são os testes "
            "com a ponte real e sockets reais, e a sonda acima. O N-12 foi medido em loopback com os intervalos de "
            "produção, não em aparelho. O emulador foi desligado ao fim (<code>adb devices</code> vazio)."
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
        if n != ISSUES[-1][0]:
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
