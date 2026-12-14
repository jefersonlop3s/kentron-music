#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Ponte FFI e transporte do pareamento da banda**.

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-14-ponte-e-transporte-da-banda.py

Saída: docs/audit/2026-12-14-ponte-e-transporte-da-banda.pdf

Escopo (fatia B do pareamento, ADR-0037, E-006 F5.11/F5.12/F5.14): o módulo `crates/kentron_ffi/src/banda.rs`
(a ponte do `band_link`: objetos opacos, segredos só por métodos `para_o_cofre`), o transporte do pareamento em
TCP (`apps/kentron_app/lib/src/stage/pareamento_da_banda.dart`) e o transporte cifrado da sessão em unicast
por par (`transporte_da_banda.dart`). O núcleo `band_link` já tem relatório próprio
(`2026-12-14-pareamento-da-banda.pdf`); os achados A-2 a A-9 dele seguem como estão. Ficam **fora** daqui as
telas, o leitor de QR, a câmera, o cofre do sistema, as permissões e o Bluetooth, que ainda não existem.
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
SAIDA = AQUI / "2026-12-14-ponte-e-transporte-da-banda.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-14"
ESCOPO = "Ponte FFI e transporte do pareamento da banda (fatia B da ADR-0037)"
ESCOPO_RODAPE = "Ponte FFI e transporte da banda (fatia B)"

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


# Corrigido/atendido nesta entrega: (id, severidade que tinha, onde estava, o que mudou)
CORRIGIDOS = [
    ("A-10", "informativa", "host.rs:160-193 (relatório do núcleo)",
     "<b>A sessão por par só viaja em unicast.</b> O transporte novo "
     "(<code>transporte_da_banda.dart</code>) sela o texto <b>uma vez por membro</b> com a chave do par "
     "(<code>selar_para</code>) e manda só ao endereço dele; <b>não há caminho de broadcast</b> nele "
     "(<code>_enviarUm</code> só é chamado com o endereço de um membro ou o do host). O endereço vem da "
     "semente do pareamento e só se move com um datagrama <b>autenticado e inédito</b>. Provado: "
     "<code>a semente do pareamento dá o endereço ao líder antes de qualquer \"olá\"</code>, "
     "<code>quem foi removido não ouve mais…</code>. <b>Não há teste de que nada sai em broadcast</b>: a "
     "ausência é por construção (leitura do código), e o transporte antigo em claro segue na tela até a "
     "fatia de telas (A-13)."),
    ("A-16", "baixa", "banda.rs:100 (achado e corrigido nesta entrega)",
     "<b><code>ConviteGerado</code> derivava <code>Debug</code> com o texto do QR</b>, que leva o token do "
     "convite (um portador, válido até 24 h, 10 min por padrão): um <code>{:?}</code> esquecido num log o "
     "vazaria. O <code>Debug</code> agora redige o texto. Provado por teste "
     "(<code>o_debug_do_convite_nao_mostra_o_token</code>) e por mutação."),
]

# (id, severidade, arquivo:linha, descrição) — o que segue aberto
ACHADOS = [
    ("A-11", "baixa", "pareamento_da_banda.dart:36 · :289",
     "<b>O ouvinte TCP do pareamento fica aberto à rede local enquanto o servidor existir.</b> Limites que "
     "seguram o abuso: no máximo 24 conexões (<code>maximoDeConexoes</code>), quadro de até 16 KiB, 10 s por "
     "passo antes do pedido existir, e no <code>band_link</code> 8 pedidos pendentes e 16 handshakes em curso. "
     "Quem tem a foto do QR ainda pode ocupar os 8 pedidos por até 10 min (o mesmo A-2). Sem convite ativo, a "
     "mensagem 1 é recusada e a conexão fecha. Recomendação: o servidor viver só enquanto houver convite "
     "(a tela do líder, F5.13) e ouvir só na interface da rede da banda."),
    ("A-12", "informativa", "transporte_da_banda.dart:214 · :283",
     "<b>Quem está no caminho pode desviar o destino, não ler nem forjar.</b> O endereço de um par é "
     "atualizado por um datagrama autêntico ainda não visto; um atacante no caminho que reenvie "
     "<i>antes</i> do original, de outro endereço, move o destino até o próximo datagrama do par verdadeiro. "
     "A confirmação de entrega do pareamento (<code>[1][porta]</code>) também não é autenticada: no caminho, "
     "dá para derrubá-la (o host remove o membro; ele pede de novo) ou forjá-la (o membro fica sem ter "
     "recebido a chave, e a renovação o devolve como não membro). Exige posição na mesma rede e não revela nem "
     "forja conteúdo."),
    ("A-13", "informativa", "song_reader_page.dart:99 · sessao_mesh.dart:281",
     "<b>A tela ainda usa o transporte em claro.</b> O transporte cifrado existe e está provado, mas "
     "nenhuma tela o usa: o <code>PublicadorDeSessao</code>/<code>SeguidorDeSessao</code> da tela de leitura "
     "seguem no <code>TransporteUnicast</code>, em claro e sem autenticar o remetente (A-1/ADR-0037, Contexto). "
     "A exposição é a mesma de antes desta entrega; fecha quando a fatia de telas adotar "
     "<code>TransporteDoLider</code>/<code>TransporteDoMembro</code> para a banda pareada."),
    ("A-14", "informativa", "sessao_mesh.dart:617-626",
     "<b>O autor do ACK é uma alegação dentro do payload.</b> O <code>PublicadorDeSessao</code> conta ACKs "
     "pelo campo <code>device</code> do JSON; o transporte do líder sabe qual membro abriu o datagrama, mas "
     "a interface <code>TransporteDeSessao</code> só entrega texto. Um membro aprovado pode confirmar em nome "
     "de outro e inflar o <code>emSync</code> (um contador de tela; não muda o que ninguém recebe). Corrigir "
     "exige o autor autenticado na interface do transporte."),
    ("A-15", "informativa", "banda.rs:81",
     "<b>Um pânico dentro de um método com o <code>Mutex</code> trancado o envenena para sempre</b> (o "
     "<code>trava</code> devolve \"estado da banda indisponível\" dali em diante). O código da ponte não "
     "entra em pânico por entrada do chamador (teste <code>entradas_ruins_viram_erro_e_nunca_panico</code>) e o "
     "<code>band_link</code> tem um único <code>expect</code> de produção (A-8); a recuperação é reabrir pelo "
     "cofre. Aceito."),
    ("A-5", "informativa", "banda.rs:266 · :317 · :602 (atualização do relatório do núcleo)",
     "<b>O segredo agora tem fronteira nomeada.</b> Três métodos entregam segredo em claro ao Dart, e só eles: "
     "<code>AparelhoDaBanda::para_o_cofre</code> (chave privada do aparelho), <code>HostDaBanda::para_o_cofre</code> "
     "(semente da banda e a chave de cada par) e <code>FiliacaoDaBanda::para_o_cofre</code> (a chave do par e a "
     "credencial). Os objetos que guardam chave são opacos (sem <code>Debug</code> nem campo público). Segue "
     "aberto: o chamador precisa gravar no Keychain/Keystore (ainda não existe) e os <code>Uint8List</code> que "
     "chegam ao Dart não são zerados."),
]

FORTES = [
    "<b>O estado fica no Rust.</b> Host, músico em entrada, filiação, cifra e receptor são objetos <b>opacos</b>: "
    "o Dart guarda uma referência e chama métodos; janela anti-repetição, contadores, handshakes em curso e a "
    "chave de cada par nunca atravessam a fronteira.",
    "<b>Segredo só sai por <code>para_o_cofre</code></b> (3 métodos); nenhum caminho da ponte lê o relógio, abre "
    "arquivo ou socket: tempo e bytes entram como argumento. <code>ConviteGerado</code> redige o <code>Debug</code>.",
    "<b>Nenhuma função da ponte recebe caminho nem id de arquivo</b>; os ids são hexadecimal de números aleatórios "
    "do protocolo (conexão, pedido) ou chaves públicas, conferidos por <code>de_hex</code> (tamanho e dígitos) e "
    "pelo <code>band_link</code> (pedido inexistente, quem não é membro). O gate de segurança agora inventaria "
    "<b>os dois</b> módulos da ponte, não só o <code>bridge.rs</code>.",
    "Entrada ruim vira <code>Err(String)</code>, nunca pânico: hexadecimal com tamanho ou dígito errado, instante "
    "negativo, cofre corrompido, QR que não é da banda, datagrama vazio ou lixo (teste "
    "<code>entradas_ruins_viram_erro_e_nunca_panico</code>).",
    "<b>O pareamento só conclui com a chave entregue.</b> O host grava o estado durável <i>antes</i> de mandar a "
    "resposta e só mantém o membro se o músico confirma o recebimento; sem confirmação, com confirmação de forma "
    "errada ou curta, o membro <b>é removido</b> e o estado regravado (3 testes).",
    "Músico que some antes da decisão não pode ser aprovado: o pedido sai do <code>band_link</code> com a "
    "conexão (<code>recusar</code> interno); o líder só decide pedidos com conexão viva.",
    "Lixo no fio fecha só a conexão: quadro de 4 GiB, mensagem 1 que não é Noise, teto de 24 conexões; o "
    "servidor segue pareando depois (testes).",
    "<b>Sessão em unicast selado por par:</b> o líder sela uma vez por membro; o membro só aceita o que o host "
    "selou para ele; membro removido não ouve nem fala; selado para outro membro, membro fingindo ser o host, "
    "datagrama de outra banda, repetido e lixo são descartados e contados (6 testes com soquetes UDP reais).",
    "A semente de endereço só vale para quem <b>está na lista e não é o host</b>, com porta na faixa; o endereço "
    "só se move com datagrama autenticado e inédito; quem sai da lista perde o endereço.",
    "<b>21 mutações</b> das regras de segurança desta entrega (8 do pareamento e 6 do transporte em Dart, 7 do "
    "adaptador em Rust), todas pegas por teste que reprova por asserção; os arquivos voltam byte a byte.",
]

RECOMENDACOES = [
    ("P1", "A-13 · A-10", "Fatia de telas: o líder e o músico adotam <code>ServidorDePareamento</code>, "
     "<code>TransporteDoLider</code> e <code>TransporteDoMembro</code> para a banda pareada e aposentam o "
     "<code>TransporteUnicast</code> em claro nesse caminho."),
    ("P2", "A-11 · A-2", "Servidor de pareamento só enquanto houver convite ativo, na interface da rede da banda; "
     "contagem de pedidos visível ao líder."),
    ("P2", "A-5", "Gravar os três <code>para_o_cofre</code> só no Keychain/Keystore (<code>flutter_secure_storage</code>); "
     "nunca em log, preferência ou arquivo; varredura de log no gate."),
    ("P3", "A-14", "Levar o membro autenticado até o <code>PublicadorDeSessao</code> (interface do transporte com o "
     "autor) para contar ACK por membro."),
    ("P3", "A-12", "Se o desvio de destino por quem está no caminho importar: autenticar a confirmação do pareamento "
     "(MAC com a chave do par) e exigir dois datagramas do novo endereço antes de mover o destino."),
]

ISSUES = [
    ("1", "[Segurança] A banda pareada precisa usar o transporte cifrado; aposentar o broadcast em claro nela",
     "security, severidade:informativa",
     "O transporte cifrado por par existe e está provado, mas a tela de leitura segue no TransporteUnicast em claro.",
     "apps/kentron_app/lib/src/stage/song_reader_page.dart:99; apps/kentron_app/lib/src/stage/sessao_mesh.dart:281",
     "Quem está na rede lê e injeta posição na sessão da banda enquanto a tela não adotar o transporte novo.",
     "Fatia de telas: ServidorDePareamento + TransporteDoLider/TransporteDoMembro; o TransporteUnicast fica só para "
     "a sessão sem banda (se ainda existir).",
     ["Nenhuma sessão de banda pareada trafega em claro.", "Teste de widget/integração com dois nós pareados.",
      "O transporte em claro não é oferecido à banda pareada."]),
    ("2", "[Segurança] Servidor de pareamento só enquanto houver convite ativo",
     "security, severidade:baixa",
     "O ouvinte TCP fica aberto à rede local enquanto o ServidorDePareamento existir, com ou sem convite.",
     "apps/kentron_app/lib/src/stage/pareamento_da_banda.dart:253 e :289",
     "Superfície aberta à rede sem necessidade; quem tem a foto do QR ocupa os pedidos por até 10 min.",
     "Abrir ao gerar o convite e fechar ao encerrá-lo ou vencê-lo; ouvir só na interface da rede da banda.",
     ["Sem convite ativo, a porta TCP não escuta.", "Teste de fechamento ao encerrar/vencer o convite."]),
    ("3", "[Segurança] ACK da sessão sem autor autenticado na interface do transporte",
     "security, severidade:informativa",
     "O PublicadorDeSessao conta ACK pelo device do JSON; o autor autenticado se perde na interface do transporte.",
     "apps/kentron_app/lib/src/stage/sessao_mesh.dart:617-626; transporte_da_banda.dart:205-216",
     "Um membro aprovado confirma em nome de outro e infla o contador de quem está em sync.",
     "Entregar (membro, texto) ao Publicador e contar ACK por membro autenticado.",
     ["Teste: ACK com device alheio não conta para o alheio.", "Interface do transporte com o autor."]),
]


def _checar_rodape() -> None:
    texto = f"{TITULO_RELATORIO} · {ESCOPO_RODAPE}"
    largura = stringWidth(texto, "Helvetica", 7.5)
    disponivel = A4[0] - 4 * cm - stringWidth("página 99", "Helvetica", 7.5) - 12
    assert largura <= disponivel, f"rodapé de {largura:.0f} pt não cabe em {disponivel:.0f} pt"


def build() -> None:
    _checar_rodape()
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
            "A fatia B do pareamento (ADR-0037) liga o núcleo <code>band_link</code> ao app: o módulo "
            "<code>crates/kentron_ffi/src/banda.rs</code> expõe o núcleo pela ponte (flutter_rust_bridge 2.13.0) "
            "em objetos opacos; <code>pareamento_da_banda.dart</code> leva o handshake entre os dois aparelhos "
            "em <b>TCP</b> (a rota do QR, <code>host:porta</code>, serve o pareamento em TCP e a sessão em UDP no "
            "mesmo número de porta); <code>transporte_da_banda.dart</code> leva a sessão da ADR-0035 em "
            "<b>unicast selado por par</b>. A stack é local-first, sem servidor; as cinco categorias foram "
            "mapeadas assim: <b>(1)</b> fronteira de publicação, <b>(2)</b> papéis no cliente (líder × músico), "
            "<b>(3)</b> acesso por caminho/id na ponte, <b>(4)</b> chaves expostas, <b>(5)</b> entrada sem "
            "tratamento (bytes, hexadecimal, quadros). Todo achado foi conferido no código; o que não se aplica "
            "está dito."
        ),
        Paragraph("Resumo executivo", SECAO),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos/atendidos nesta entrega")]]
            + [[chip(s), c(str(por_sev.get(s, 0))), c(str(corrigidos.get(s, 0)))]
               for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p(
            "<b>Nenhum achado crítico, alto ou médio.</b> A entrega atende o requisito A-10 (unicast por par, sem "
            "broadcast no transporte novo) e corrige um achado dela mesma (o <code>Debug</code> do convite). O que "
            "segue aberto é de integração e de borda: a tela ainda usa o transporte em claro (A-13), o ouvinte TCP "
            "não tem a vida do convite (A-11) e a confirmação do pareamento e o destino do par podem ser desviados "
            "por quem está no caminho (A-12). <b>Não foi auditado:</b> aparelho físico, rede com isolamento, tela, "
            "QR, câmera, cofre do sistema, permissões e Bluetooth (ainda não existem). Sem fuzzing: a robustez "
            "está provada por testes dirigidos."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>N/A</b>"),
                 c("O que trafega é convite, handshake e posição/ACK da sessão (o pacote da ADR-0035 não leva cifra "
                   "nem letra). Nenhum conteúdo de terceiro cruza a ponte nem o transporte.")],
                [c("2. Permissão no cliente"), c("<b>OK, com A-14</b>"),
                 c("Aprovar, recusar, remover, convidar e selar para um membro existem só em "
                   "<code>HostDaBanda</code>, que só existe no aparelho do líder; <code>FiliacaoDaBanda</code> e "
                   "<code>MusicoEmEntrada</code> não têm operação de host. O líder só decide pedido com conexão "
                   "viva. No Dart isto é desenho, não fronteira: qualquer código do app poderia chamar o host.")],
                [c("3. IDOR / caminho"), c("<b>N/A</b>"),
                 c("Nenhuma função da ponte recebe caminho, diretório ou id de arquivo (o gate "
                   "<code>auditoria_seguranca.py</code> inventaria <code>bridge.rs</code> e <code>banda.rs</code>; "
                   "<code>banda.rs</code> não entra na lista; o inventário só lia <code>bridge.rs</code> e foi "
                   "estendido, com prova: uma função de sonda com parâmetro <code>caminho</code> acrescentada ao "
                   "<code>banda.rs</code> apareceu na lista e, removida, saiu). Os ids são hexadecimal conferido "
                   "de números aleatórios do protocolo.")],
                [c("4. Segredos"), c("<b>OK, com A-5</b>"),
                 c("Segredo só por 3 métodos <code>para_o_cofre</code>; objetos com chave são opacos; "
                   "<code>ConviteGerado</code> redige o <code>Debug</code> (achado corrigido nesta entrega). "
                   "<code>gitleaks</code> sem achados nos arquivos novos; gate sem bloqueio.")],
                [c("5. Entrada sem tratamento"), c("<b>OK</b>"),
                 c("Hexadecimal estrito (tamanho e dígitos), instante negativo recusado, quadro TCP de até 16 KiB, "
                   "datagrama que não decifra é descartado e contado; o texto do nome do músico é do "
                   "<code>band_link</code> (sem controle, tamanho limitado) e a tela precisa mostrá-lo como texto.")],
            ],
            [3.6 * cm, 3.0 * cm, 10.4 * cm],
        ),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Corrigido ou atendido nesta entrega", SECAO),
        tabela(
            [[cb("id"), cb("era"), cb("onde"), cb("o que mudou")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in CORRIGIDOS],
            [1.3 * cm, 2.5 * cm, 3.0 * cm, 10.2 * cm],
        ),
        Paragraph("Achados em aberto desta entrega", SECAO),
        tabela(
            [[cb("id"), cb("severidade"), cb("arquivo:linha"), cb("descrição")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in ACHADOS],
            [1.1 * cm, 2.5 * cm, 3.2 * cm, 10.2 * cm],
        ),
        p("Os achados <b>A-2 a A-4</b> e <b>A-6 a A-9</b> do relatório do núcleo "
          "(<code>2026-12-14-pareamento-da-banda.pdf</code>) seguem como estão."),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela(
            [[cb("prioridade"), cb("achado"), cb("ação")]] + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 2.4 * cm, 12.6 * cm],
        ),
        Paragraph("Método e evidência", SECAO),
        p(
            "Leitura integral do módulo <code>banda.rs</code> (≈ 850 linhas com testes), de "
            "<code>pareamento_da_banda.dart</code> (≈ 550) e de <code>transporte_da_banda.dart</code> (≈ 290), "
            "sobre o núcleo já auditado. Testes: 7 do adaptador Rust, <b>21 em Dart</b> com a ponte real "
            "(<code>cdylib</code> do workspace) e soquetes TCP e UDP no loopback, incluindo os que "
            "<i>reprovam</i> (removido, forjado, repetido, selado para outro, de outro membro, de outra banda, "
            "sem confirmação, quadro gigante, teto de conexões). <code>cargo clippy --all-targets -D warnings</code>, "
            "<code>cargo deny check</code> (advisories, bans, licenças e fontes), <code>flutter analyze</code>, "
            "<code>gitleaks</code> nos arquivos novos e <code>tools/auditoria_seguranca.py --entrega</code> "
            "(46 funções inventariadas, nenhuma de <code>banda.rs</code>). "
            "<b>21 mutações</b> (<code>tools/mutacoes_transporte_da_banda.py</code>): cada uma desliga uma regra "
            "em um arquivo, roda a suíte e exige reprovação por asserção; todas pegas, arquivos restaurados "
            "conferidos por hash, suítes de volta ao verde. Duas observações do método: um teste meu esperava "
            "3 descartes e só viu 2 porque o <code>send</code> de datagrama vazio do Dart devolve 0 e nada "
            "chega (medido; o teste passou a usar 1 byte), e o ouvinte do pareamento foi desenhado em TCP em vez "
            "de UDP por decisão minha, a confirmar pelo dono."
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
