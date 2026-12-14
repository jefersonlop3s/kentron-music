#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Resolução dos gaps da banda** (fatia D, ADR-0037).

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-14-resolucao-dos-gaps-da-banda.py

Saída: docs/audit/2026-12-14-resolucao-dos-gaps-da-banda.pdf

Escopo: o que a fatia D (E-006 F5.17) e o endurecimento do núcleo mudaram para fechar os gaps dos três
relatórios anteriores (`2026-12-14-pareamento-da-banda.pdf`, `2026-12-14-ponte-e-transporte-da-banda.pdf`,
`2026-12-14-autoridade-e-sucessao-da-banda.pdf`): `crates/band_link` (intenção de tamanho fixo, failover e aviso
do condutor, teste do nome do protocolo), `crates/kentron_ffi/src/banda.rs` (relé, condutor, sucessor, cópia
opaca) e, no app, `transporte_da_banda.dart`, `ancora_da_banda.dart`, `pareamento_da_banda.dart`,
`envio_udp.dart` e `sessao_mesh.dart`. Ficam **fora**: as telas, o cofre do sistema, as permissões de câmera e
de rede local, o Bluetooth, oito aparelhos físicos e Wi-Fi com ponto de acesso.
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
SAIDA = AQUI / "2026-12-14-resolucao-dos-gaps-da-banda.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-14"
ESCOPO = "Resolução dos gaps da banda: transporte conduzido, sucessão e envio UDP (fatia D da emenda 2 da ADR-0037)"
ESCOPO_RODAPE = "Gaps da banda (fatia D)"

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



# Números que só se sabem depois dos portões; o gerador recusa rodar com marcador solto.
N = {
    "NUCLEO": "133",
    "WORKSPACE": "717",
    "DART": "409",
    "MUT_NUCLEO": "98",
    "MUT_DART": "85",
}

# Corrigido/atendido: (id, severidade que tinha, onde, o que mudou e como foi provado)
CORRIGIDOS = [
    ("N-1", "média", "envio_udp.dart:47 · transporte_da_banda.dart · sessao_mesh.dart",
     "<b>No Windows o envio UDP devolvia 0 para o datagrama que vinha logo depois de outro, e o código "
     "esquecia o destino.</b> Achado desta entrega, <b>pré-existente</b> desde o transporte unicast e o "
     "transporte da fatia B, invisível com um só destinatário. Medido numa VM Windows 11 com um script "
     "isolado (3 destinos, 900 envios): 582 devolveram 0 e dois destinos receberam 4 e 14 de 300 "
     "datagramas; no macOS saíram os 900. Com <code>FilaDeEnvio</code> (espera o aviso de escrita, em ordem, "
     "teto de 512): 900/900 no Windows e no macOS. Era disponibilidade, não sigilo: o relé perdia quase tudo "
     "para o segundo músico em diante. <b>Provado:</b> a suíte da fatia D tinha 6 falhas na VM e passou "
     "inteira com a fila (81 testes); 14 testes da fila com soquete simulado; mutações do grupo "
     "<code>envio</code>."),
    ("N-2", "baixa", "pareamento_da_banda.dart (entregarDecisao)",
     "<b>Uma segunda decisão para um pedido já em entrega tirava da lista o músico que recebia a chave.</b> "
     "A guarda tratava os dois casos como um só: o músico que sumiu (correto remover o aprovado) e a "
     "entrega em curso por outro caminho. O núcleo só produz uma decisão por pedido, então não aparecia em "
     "uso, mas a guarda fazia o contrário do que devia. Achado pelo escape de uma mutação. <b>Provado antes "
     "de corrigir:</b> o teste <code>uma segunda decisão para um pedido que já está sendo entregue não "
     "tira o membro</code> falhou contra o código antigo."),
    ("N-3", "informativa", "banda_ancora_test.dart (farol de geração já vista)",
     "<b>Um teste passava sem a regra que dizia provar.</b> O intervalo mínimo entre sondas (500 ms) engolia "
     "a sonda que a regra do farol deveria ter evitado, e a mutação correspondente escapou. O teste agora "
     "espera o intervalo antes do farol; a mutação é pega."),
    ("C-5", "baixa", "transporte_da_banda.dart:910 (sincronizarCopia) · banda.rs:910",
     "<b>A cópia do sucessor fica em dia.</b> O sucessor pede a cópia por TCP só se o estado mudou "
     "(<code>precisa_de_copia</code>) e a mantém por sondagem. Testes: <code>só o sucessor designado recebe "
     "a cópia, só se o estado mudou</code> e <code>a sondagem mantém a cópia em dia dentro do "
     "intervalo</code>; lixo no modo de cópia fecha a conexão e nada muda."),
    ("C-6", "informativa", "banda.rs:240-257 (CopiaDaAncora)",
     "<b>A cópia do estado é objeto opaco na ponte.</b> Só sai por <code>para_o_cofre</code>; o Dart não vê "
     "os bytes de outra forma. Os quatro métodos que entregam segredo em claro ficam nomeados "
     "(<code>banda.rs:257 · :497 · :548 · :1099</code>)."),
    ("C-7", "informativa", "transporte_da_banda.dart:835 (renovarChave)",
     "<b>A renovação troca cifra e receptor de uma vez, sem derrubar a sessão.</b> Teste <code>renovar troca "
     "a chave sem derrubar a sessão e a velha deixa de valer</code>; o membro que perde a resposta tenta "
     "de novo na próxima janela de silêncio."),
    ("C-9 · A-14", "informativa", "transporte_da_banda.dart:482-508 (_reescreverAck)",
     "<b>O autor do ACK vem da chave que abriu o datagrama, não do texto.</b> O ACK que o app da âncora "
     "recebe (e o que vai ao condutor membro) leva o membro autenticado no campo <code>device</code>. Testes "
     "do grupo <code>o autor do ACK vem da chave (C-9 e A-14)</code>: o app da âncora vê a chave de quem "
     "selou, não o device escrito."),
    ("C-10", "informativa", "transporte_da_banda.dart:57 (prova) · :60 · :957 (farol)",
     "<b>A âncora nova avisa e prova.</b> Farol em broadcast (id da banda e geração, sem segredo), prova de "
     "geração assinada entregue à antiga, que para. O membro só sonda com um “olá” selado e só adota o "
     "endereço depois de um datagrama autenticado de lá. Testes do grupo <code>a sucessão manual "
     "(C-10)</code>, <code>um farol forjado só provoca uma sonda selada; o destino não se move</code> e "
     "<code>a prova forjada ou de geração que não supera não derruba a âncora</code>."),
    ("A-4", "baixa", "transporte_da_banda.dart:274-292 (reaberturaDoCofre)",
     "<b>A janela anti-repetição é volátil e some com o app; agora a âncora gira as chaves de todos os pares "
     "antes de ouvir.</b> Teste <code>reabrir do cofre gira as chaves; sem isso, a chave velha ainda "
     "vale</code>."),
    ("A-6", "informativa", "protocolo.rs:26 (INTENCAO_FIXA)",
     "<b>Ingresso, renovação e saída têm o mesmo tamanho no fio</b> (64 bytes de intenção, preenchimento "
     "zerado, conferido pelo host). Testes <code>a_intencao_da_mensagem_1_tem_tamanho_fixo_e_preenchimento_"
     "zerado</code> e <code>ingresso_renovacao_e_saida_tem_a_mesma_mensagem_1_no_fio</code>."),
    ("A-7", "informativa", "transporte_da_banda.dart:651-696 (intervaloDeRenovacao)",
     "<b>A troca periódica da chave do par existe como opção</b> (<code>intervaloDeRenovacao</code>, "
     "<code>renovarAoAbrir</code>), provada no grupo <code>a renovação da chave (C-7, A-4 e A-7)</code>. "
     "Ligá-la é decisão do app (fatia E); sem sigilo de encaminhamento entre renovações."),
    ("A-8", "informativa", "identidade.rs:24-30 · :212",
     "<b>O único <code>expect</code> de produção ganhou teste próprio.</b> "
     "<code>o_nome_do_protocolo_noise_e_valido_e_e_o_do_padrao</code> prende a constante ao padrão XK, "
     "25519, ChaChaPoly e BLAKE2s e exerce o parse. Provado no sentido negativo: com o nome alterado, "
     "falha."),
    ("A-10", "informativa", "transporte_da_banda.dart:234 · :601",
     "<b>O estado cifrado só viaja em unicast.</b> <code>TransporteDoLider</code> sela por par e envia ao "
     "endereço aprendido de cada um; <code>TransporteDoMembro</code> fala com a âncora e, ao ouvir um farol, "
     "sonda quem o anunciou só com um “olá” selado. O único datagrama em broadcast é o farol, que não leva "
     "segredo."),
    ("A-12", "informativa", "transporte_da_banda.dart:202-227 (_Rota) · pareamento_da_banda.dart:486",
     "<b>Quem está no caminho não desvia mais o destino com um datagrama só.</b> O endereço de um par (e o da "
     "âncora, para o membro) só muda com <b>dois datagramas autênticos seguidos</b> do lugar novo; a "
     "confirmação de entrega do pareamento é um datagrama selado com a chave do par, conferido contra o "
     "membro e o tamanho. Testes: <code>o primeiro datagrama de outro lugar é candidato; o segundo "
     "move</code>, <code>um datagrama do lugar de sempre desfaz o candidato</code> e a confirmação de "
     "outro membro ou de tamanho errado tira o aprovado da lista."),
]

# (id, severidade, arquivo:linha, descrição) — o que segue aberto
ACHADOS = [
    ("C-4", "média", "host.rs:1166 (copia_para_sucessor) · :1205 (assumir)",
     "<b>O sucessor leva a identidade da âncora e a semente da banda — decidido: manter.</b> Um ex-sucessor "
     "hostil pode, na rede local, responder como âncora a um membro que renove e assinar uma prova de "
     "geração; a saída é recriar a banda pelo QR. Análise: o sucessor tem a mesma confiança que o "
     "aparelho do líder, porque é quem o dono designou para ficar no lugar da âncora; reduzir isso exige "
     "que os membros aceitem uma segunda chave com certificado (mudança de fio e de handshake) sem ganho "
     "enquanto o dono escolhe quem designa. <b>Decisão tomada sob a delegação do dono</b> "
     "(“tudo o que precisamos será entregue na V1 produtiva”), reversível: a tela de designação deve avisar "
     "(fatia E) e a ADR-0038 pode pedir um sucessor de menor confiança."),
    ("A-11", "baixa", "pareamento_da_banda.dart:268 · :310",
     "<b>Mitigado, não fechado.</b> O ouvinte TCP do pareamento fica aberto enquanto o servidor existir. Agora há "
     "teto por endereço (6) além do global (24); quem tem a foto do QR e usa vários endereços na rede "
     "local ainda pode ocupar a fila de pedidos. Teste <code>um só endereço não ocupa todas as "
     "conexões</code>. Fecha com o servidor só enquanto houver convite ativo (fatia E)."),
    ("A-2 · A-3", "baixa", "host.rs:27-31 · :66",
     "<b>Aceitos; o controle é da tela.</b> O convite é um portador (validade curta, limites) e o nome do "
     "pedido é livre: o código de confirmação em destaque e a comparação explícita são da interface (fatia E)."),
    ("A-5", "informativa", "banda.rs:257 · :497 · :548 · :1099",
     "<b>A fronteira do segredo está nomeada e provada; guardá-lo no cofre do sistema é da fatia E.</b> "
     "Depende da escolha do pacote do cofre (decisão do dono, ainda não tomada). Os <code>Uint8List</code> "
     "não são zerados."),
    ("A-13", "informativa", "song_reader_page.dart:99 · sessao_mesh.dart:291",
     "<b>A tela de leitura ainda usa o transporte em claro.</b> O transporte cifrado e conduzido existe e "
     "está provado, mas nenhuma tela o usa; a exposição é a mesma de antes. Fecha na fatia E."),
    ("A-15", "informativa", "banda.rs:84 (trava)",
     "<b>Aceito.</b> Um pânico com o <code>Mutex</code> trancado o envenena; o código da ponte não entra em "
     "pânico por entrada do chamador e o crate tem um único <code>expect</code> de produção, agora com teste."),
    ("C-8", "informativa", "host.rs:863 (acima_de)",
     "<b>A hierarquia entre líderes segue conservadora e provisória</b> (só se age sobre quem tem "
     "estritamente menos). Os pontos 6 a 8 da ADR-0038 dependem do dono."),
    ("N-4", "informativa", "—",
     "<b>Não provado:</b> oito aparelhos físicos, Wi-Fi real com ponto de acesso, iOS e Android reais na "
     "banda, bateria e rede que oscila. A medição em dois aparelhos (Mac e VM Windows na mesma LAN) cobre o "
     "salto de rede real, não a escala."),
]

FORTES = [
    "<b>O relé só vem de quem conduz e o autor é autenticado.</b> A âncora não retransmite o que um membro "
    "que não conduz manda, e o ACK leva a chave que abriu o datagrama (grupos <code>o relé do condutor</code> "
    "e <code>o autor do ACK vem da chave</code>).",
    "<b>Failover sem mexer em chave.</b> A condução passa ao próximo que pode conduzir, ou volta à âncora; "
    "o aviso vai selado a cada músico (testes do núcleo <code>o_condutor_so_falha_se_estiver_entre_os_"
    "ausentes</code> e <code>o_aviso_do_condutor_chega_a_cada_musico_selado_com_a_chave_dele</code>).",
    "<b>Farol e prova forjados não movem nada.</b> O farol só provoca uma sonda selada, com intervalo "
    "mínimo, e só a resposta autêntica da âncora move o destino; a prova que não supera a geração não "
    "derruba a âncora.",
    "<b>O destino de um par não se desvia com um datagrama.</b> Dois autênticos seguidos do lugar novo, dos "
    "dois lados (A-12).",
    "<b>A confirmação de entrega é selada pelo par</b> e conferida contra o membro e o tamanho; sem ela "
    "(ou selada por outro) o aprovado sai da lista e não fica com chave que não recebeu.",
    "<b>Sem <code>unsafe</code></b> (<code>unsafe_code = forbid</code>); nenhuma dependência nova no núcleo "
    "nem no app; a medição fica em <code>medicoes/</code>, fora da suíte e do pacote.",
]

RECOMENDACOES = [
    ("P1", "A-13 · A-11 · A-2/A-3", "Fatia E: as telas adotam <code>AncoraDaBanda</code> e "
     "<code>TransporteDoMembro</code>, o servidor de pareamento só enquanto houver convite ativo, código "
     "de confirmação em destaque e fila de pedidos visível ao líder."),
    ("P1", "C-4", "Tela de designação do sucessor avisa que ele recebe a identidade da âncora; ADR-0038 "
     "decide se vale um sucessor de menor confiança."),
    ("P2", "A-5 · A-7", "Cofre do sistema (escolha do pacote é do dono) e ligar a renovação periódica no app."),
    ("P3", "N-4", "Repetir a medição em oito aparelhos reais, com Wi-Fi de verdade."),
]

ISSUES = [
    ("1", "[Segurança] Telas adotam o transporte cifrado e conduzido; servidor de pareamento só com convite ativo",
     "security, severidade:baixa",
     "A tela de leitura segue no transporte em claro e o ouvinte do pareamento fica aberto enquanto existir.",
     "apps/kentron_app/lib/src/stage/song_reader_page.dart · pareamento_da_banda.dart",
     "A exposição é a de antes da banda cifrada; quem tem a foto do QR em vários endereços pode ocupar a "
     "fila de pedidos.",
     "Fatia E: adotar AncoraDaBanda/TransporteDoMembro e fechar o ouvinte sem convite ativo.",
     ["Nenhuma tela usa TransporteUnicast para a banda pareada.", "Sem convite ativo a porta TCP está fechada."]),
    ("2", "[Segurança] Avisar na tela de designação que o sucessor recebe a identidade da âncora",
     "security, severidade:média",
     "O sucessor leva a semente da banda e a chave do aparelho da âncora (C-4).",
     "crates/band_link/src/host.rs (copia_para_sucessor, assumir)",
     "Um ex-sucessor hostil pode falar como âncora na rede local; só recriar a banda resolve.",
     "Texto de aviso na designação e registro na ADR-0038 (ou sucessor de menor confiança).",
     ["Aviso visível antes de designar.", "Decisão registrada na ADR-0038."]),
    ("3", "[Segurança] Guardar o segredo da banda no cofre do sistema",
     "security, severidade:informativa",
     "Os quatro para_o_cofre entregam segredo em claro ao Dart; ainda não há cofre.",
     "crates/kentron_ffi/src/banda.rs (:257 · :497 · :548 · :1099)",
     "Segredo da banda em arquivo comum, se a camada de cima errar.",
     "Gravar só no Keychain/Keystore, nunca em log; varredura de log no gate.",
     ["Teste de que nada do cofre vai a log.", "Pacote do cofre escolhido pelo dono."]),
    ("4", "[Segurança] Medir a banda em oito aparelhos reais",
     "security, severidade:informativa",
     "A medição cobre dois aparelhos na mesma LAN.",
     "apps/kentron_app/medicoes/banda_duas_pontas_test.dart",
     "Perda e failover em escala e em Wi-Fi com ponto de acesso seguem sem prova.",
     "Repetir a medição com oito aparelhos.",
     ["Perda até 3%, p95 do relé abaixo de 200 ms e passagem abaixo de 800 ms em oito aparelhos."]),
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
            "Esta entrega fecha os gaps dos três relatórios anteriores da banda (núcleo, ponte e transporte, "
            "autoridade e sucessão) que dependiam do transporte conduzido: o relé pela âncora, o condutor com "
            "failover, a sucessão manual com farol e prova de geração, a renovação da chave sem derrubar a "
            "sessão e o envio UDP. É Rust (núcleo e ponte) e Dart (transporte), com soquetes no loopback e "
            "numa medição em dois aparelhos. A stack é local-first, sem servidor; as cinco categorias foram "
            "mapeadas assim: <b>(1)</b> fronteira de publicação, <b>(2)</b> papéis e capacidades (a âncora "
            "decide pela chave do par), <b>(3)</b> acesso por caminho/id, <b>(4)</b> segredos (chaves de par, "
            "cópia do estado), <b>(5)</b> entrada sem tratamento (datagramas, farol, prova, comandos). Todo "
            "achado foi conferido no código."
        ),
        Paragraph("Resumo executivo", SECAO),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta entrega")]]
            + [[chip(s), c(str(por_sev.get(s, 0))), c(str(corrigidos.get(s, 0)))]
               for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p(
            "<b>Nenhum achado crítico ou alto.</b> Dos gaps herdados, 11 fecharam (C-5, C-6, C-7, C-9, C-10, "
            "A-4, A-6, A-8, A-10, A-12 e A-14); a troca periódica da chave (A-7) existe como opção que o app "
            "liga; <b>A-11 está mitigado, não fechado</b>; C-4 foi "
            "<b>decidido: manter</b>; e ficam para a fatia E (telas, cofre do sistema e permissões) o A-2, o A-3, "
            "o A-5 e o A-13. Esta auditoria achou e corrigiu três coisas: o <b>N-1</b>, "
            "o envio UDP que perdia datagramas no Windows (defeito antigo, só aparece com mais de um destino), "
            "o <b>N-2</b>, uma segunda decisão que tirava da lista quem recebia a chave, e o <b>N-3</b>, um "
            "teste que não provava o que dizia. <b>Não provado:</b> oito aparelhos físicos, Wi-Fi com ponto "
            "de acesso, iOS e Android reais na banda e fuzzing."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>N/A</b>"),
                 c("Trafegam posição, ACK, comandos e a cópia do estado; nenhum conteúdo de terceiro.")],
                [c("2. Permissão no cliente"), c("<b>OK</b>"),
                 c("A âncora decide pela chave que abriu o datagrama: relé só do condutor, comando com a "
                   "autoridade do autor, controle só da âncora, ACK com o autor autenticado.")],
                [c("3. IDOR / caminho"), c("<b>N/A</b>"),
                 c("Nenhuma função nova recebe caminho ou id de arquivo; a medição lê o convite de um caminho "
                   "passado por <code>--dart-define</code>, fora do app.")],
                [c("4. Segredos"), c("<b>OK, com C-4 e A-5</b>"),
                 c("A cópia é opaca na ponte e só sai por <code>para_o_cofre</code>; o farol não leva segredo; "
                   "a identidade da banda não gira (C-4); o cofre do sistema é da fatia E.")],
                [c("5. Entrada sem tratamento"), c("<b>OK</b>"),
                 c("Farol de 21 bytes exatos, prova assinada, ACK reescrito pelo autor autenticado; lixo no "
                   "modo de cópia fecha a conexão sem mudar o estado; fila de envio com teto.")],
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
            [[cb("id"), cb("era"), cb("onde"), cb("o que mudou e como foi provado")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in CORRIGIDOS],
            [1.4 * cm, 2.8 * cm, 3.4 * cm, 9.4 * cm],
        ),
        Paragraph("Achados em aberto", SECAO),
        tabela(
            [[cb("id"), cb("severidade"), cb("arquivo:linha"), cb("descrição")]]
            + [[c(i), chip(s), c(a), c(d)] for i, s, a, d in ACHADOS],
            [1.4 * cm, 2.8 * cm, 3.4 * cm, 9.4 * cm],
        ),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela(
            [[cb("prioridade"), cb("achado"), cb("ação")]] + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 3.0 * cm, 12.0 * cm],
        ),
        Paragraph("Método e evidência", SECAO),
        p(
            f"Testes: <b>{N['NUCLEO']}</b> no crate <code>band_link</code>, <b>{N['WORKSPACE']}</b> no "
            f"workspace e <b>{N['DART']}</b> no app Flutter (5 testes opt-in de telas em retrato seguem pulados, como antes); <code>cargo clippy --workspace --all-targets -D "
            "warnings</code>, <code>cargo fmt --check</code>, <code>cargo deny</code>, "
            "<code>flutter analyze</code>. "
            f"<b>{N['MUT_NUCLEO']} mutações do núcleo</b> (<code>tools/mutacoes_band_link.py</code>) e "
            f"<b>{N['MUT_DART']} do transporte, da fila de envio e da ponte</b> "
            "(<code>tools/mutacoes_transporte_da_banda.py</code>): cada uma desliga uma regra, roda a suíte "
            "e exige reprovação por asserção (erro de compilação não conta); arquivos restaurados "
            "conferidos por hash. Na primeira bateria três escaparam: uma decisão duplicada (N-2, defeito "
            "real corrigido), um ACK que não compilava (mutação refeita) e o farol de geração já vista "
            "(N-3, teste corrigido). <b>Windows:</b> a mesma suíte da fatia D rodou numa VM Windows 11: 6 "
            "falhas antes da fila de envio (N-1), 81 testes verdes depois."
        ),
        Paragraph("Medição em dois aparelhos (rede de verdade)", SECAO),
        p(
            "A âncora no Mac e os músicos Teclado e Baixo numa VM Windows 11, na mesma LAN, quatro rodadas, "
            "com o código da fatia D e a ponte real. Critérios: perda até 3%, p95 do relé abaixo de 200 ms "
            "(teto da ADR-0035), passagem do condutor abaixo de 800 ms. Linha de base: eco UDP cru entre os "
            "dois aparelhos."
        ),
        tabela(
            [[cb("rodada"), cb("eco cru, mediana · p95"), cb("relé: recebidos"), cb("relé, mediana · p95 · máx"),
              cb("passagem do condutor")],
             [c("1"), c("5,6 · 11,5 ms"), c("200/200"), c("8,1 · 14,1 · 59,2 ms"), c("557 ms")],
             [c("2"), c("6,2 · 30,1 ms"), c("400/400"), c("8,1 · 17,7 · 64,7 ms"), c("388 ms")],
             [c("3"), c("6,4 · 14,1 ms"), c("400/400"), c("8,3 · 15,8 · 63,0 ms"), c("600 ms")],
             [c("4"), c("6,3 · 14,3 ms"), c("400/400"), c("8,7 · 15,9 · 62,0 ms"), c("440 ms")]],
            [1.6 * cm, 3.8 * cm, 2.8 * cm, 4.6 * cm, 4.2 * cm],
        ),
        p(
            "Sem perda e dentro dos três critérios. O relé custa cerca de 2 ms a mais na mediana que o eco cru "
            "de ida e volta (a âncora repassa em vez de responder). É a mesma LAN e dois aparelhos: não prova "
            "oito músicos nem Wi-Fi com ponto de acesso."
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
