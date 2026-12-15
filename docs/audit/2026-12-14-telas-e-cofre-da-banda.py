#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Telas, cofre do sistema e permissões da banda** (fatia E, ADR-0037).

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-14-telas-e-cofre-da-banda.py

Saída: docs/audit/2026-12-14-telas-e-cofre-da-banda.pdf

Escopo: o que a fatia E (E-006 F5.11 e F5.15) pôs no app para a banda funcionar na mão do músico: a tela Banda
(`banda_page.dart`: criar, convidar por QR, decidir pedidos, conduzir, designar o sucessor, sair), o controlador
(`banda_no_app.dart`), o cofre do sistema (`cofre_da_banda.dart`, `flutter_secure_storage`), o leitor de QR
(`leitor_de_qr.dart`, `mobile_scanner`), a tela de leitura passando a usar a banda cifrada (`song_reader_page.dart`,
`sessao_mesh.dart`) e as permissões das plataformas (câmera, rede local, sandbox do macOS, backup do Android). Ficam
**fora**: o núcleo Rust e a ponte (auditados nas fatias A a D e sem mudança nesta), o Bluetooth, oito aparelhos físicos,
o Wi-Fi com ponto de acesso, a leitura do QR pela câmera em aparelho real e a revisão nativa das traduções.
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
SAIDA = AQUI / "2026-12-14-telas-e-cofre-da-banda.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-14"
ESCOPO = "Telas, cofre do sistema e permissões da banda (fatia E da ADR-0037)"
ESCOPO_RODAPE = "Telas e cofre da banda (fatia E)"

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
    "DART": "510",
    "PULADOS": "5",
    "WIN": "211",
    "MUT_NOVAS": "86",
    "MUT_APP": "34",
    "MUT_TELA": "39",
    "MUT_PERM": "13",
    "MUT_TOTAL": "171",
    "NUCLEO": "133",
    "WORKSPACE": "717",
}

# Corrigido/atendido: (id, severidade que tinha, onde, o que mudou e como foi provado)
CORRIGIDOS = [
    ("A-13", "informativa", "song_reader_page.dart:451-470 · :464 · :532 · sessao_mesh.dart (TransporteEmprestado)",
     "<b>A tela de leitura passa a usar a banda cifrada; o transporte em claro deixa de ser caminho de produção.</b> "
     "<code>grep</code> em <code>apps/kentron_app/lib</code>: nenhum código de produção usa "
     "<code>TransporteUnicast</code> nem <code>TransporteBroadcast</code> fora de <code>sessao_mesh.dart</code> "
     "(só comentários em <code>transporte_da_banda.dart</code>). Sem banda não há rede; só a âncora ou o condutor "
     "publica (a guarda vale mesmo com o menu já aberto); sair da banda, ser removido ou perder a condução "
     "desliga a rede da leitura. <b>Provado:</b> <code>leitura_pela_banda_test.dart</code> e as "
     "mutações do grupo <code>tela</code>."),
    ("A-5", "informativa", "cofre_da_banda.dart:68-77 (CofreDoSistema) · banda_no_app.dart (criar)",
     "<b>O segredo da banda vive no cofre do sistema.</b> <code>flutter_secure_storage</code> 11.2.0 (Keychain no "
     "iOS e macOS, com o chaveiro legado no macOS; Keystore no Android). Sem cofre a banda <b>não nasce</b> "
     "(a escrita no cofre vem primeiro; se abrir a âncora falha depois, o estado é apagado). Valor ilegível é erro "
     "do cofre, nunca lixo aceito. Nenhum <code>print</code>/<code>debugPrint</code>/log nos arquivos novos "
     "(<code>grep</code> vazio em <code>banda_page</code>, <code>banda_no_app</code>, <code>cofre_da_banda</code> e <code>leitor_de_qr</code>). "
     "<b>Provado:</b> testes do cofre e do controlador; <b>em aparelho:</b> no simulador iOS e no emulador "
     "Android a banda foi criada, o app foi reiniciado (o simulador foi desligado e religado; no Android o "
     "processo foi morto) e a banda voltou como âncora. <b>Não provado:</b> aparelho físico."),
    ("A-7", "informativa", "banda_no_app.dart:175 · :396",
     "<b>A troca periódica da chave está ligada no app.</b> Renovação a cada 10 minutos e ao reabrir o app, sem "
     "derrubar a sessão (C-7). No Android, reabrir o app de um músico removido o devolveu à tela sem banda."),
    ("C-4", "média", "banda_page.dart:738 (bandaSucessorAviso) · app_*.arb",
     "<b>O aviso da designação está na tela.</b> O texto diz que o sucessor guarda uma cópia, assume com a mesma "
     "confiança do aparelho do líder e que trocar ou remover o sucessor depois muda a chave de todos. A primeira "
     "redação dizia que <i>nomear</i> também girava as chaves; a leitura de <code>host.rs</code> mostrou que só "
     "<i>trocar ou remover</i> gira, e o texto foi corrigido nas três línguas. Visto no simulador iOS."),
    ("A-2 · A-3", "baixa", "banda_page.dart:395 (banda-codigo) · :575 (bandaPedidoCodigo)",
     "<b>O código de confirmação aparece dos dois lados.</b> O músico vê o código enquanto espera; o líder o vê no "
     "pedido, agora em letra de título e não em letra miúda (teste confere o tamanho), e a faixa diz que o nome é "
     "texto livre. Pelo simulador e pelo emulador os dois mostraram o mesmo código antes da aprovação."),
    ("N-5", "baixa", "AndroidManifest.xml · res/xml/regras_de_backup_da_banda.xml · regras_de_extracao_da_banda.xml",
     "<b>O backup automático do Android restauraria o cofre sem a chave que o abre.</b> Achado desta auditoria. "
     "O cofre guarda valores cifrados em preferências compartilhadas e a chave mora no Keystore, que não entra "
     "em backup; sem regra, restaurar em outro aparelho (ou depois de reinstalar) deixava valores que nenhuma chave "
     "abre e a leitura falhava ao desembrulhar a chave (o próprio pacote avisa). Os três arquivos do pacote "
     "(<code>FlutterSecureStorage</code>, <code>FlutterSecureKeyStorage</code> e "
     "<code>FlutterSecureStorageConfiguration</code>) ficam fora do backup antigo, do backup em nuvem e da "
     "transferência entre aparelhos; a biblioteca do usuário segue no backup. <b>Provado:</b> teste que lê o "
     "manifesto e as duas regras, 4 mutações, e <code>aapt2 dump</code> no APK montado (os dois atributos "
     "apontam para recursos que contêm as exclusões). <b>Não provado:</b> um backup e uma restauração reais."),
    ("N-6", "informativa", "banda_page.dart:121-148 (cortarEmBytes · LimiteDeBytes)",
     "<b>A tela deixava digitar um nome que o núcleo recusa.</b> O limite do núcleo (32 e 48) conta "
     "<i>bytes</i> de UTF-8, não letras: vinte letras com acento passam de 32. O músico só descobria numa faixa "
     "de erro, depois de confirmar, e o nome sugerido (o nome da máquina) podia nascer maior que o limite. Os "
     "campos cortam em bytes sem partir uma letra, inclusive na colagem; um teste com a ponte real prende os dois "
     "limites aos do núcleo. Visto no Android: um convite colado por engano no campo do nome foi cortado no limite."),
    ("N-7", "informativa", "banda_no_app.dart (convidar · encerrarConvite)",
     "<b>O convite vencido seguia na tela.</b> Ele não fazia parte da assinatura do painel; o QR morto "
     "ficava visível até outra mudança. O servidor já recusava o convite vencido (o efeito era só visual). "
     "Agora criar e encerrar o convite passam pelo painel e a tela some com ele ao vencer."),
]

# Em aberto: (id, severidade, onde, descrição)
ACHADOS = [
    ("A-11", "baixa", "pareamento_da_banda.dart:599 (conversarComOHost) · banda_no_app.dart:814 · transporte_da_banda.dart:869",
     "<b>Mitigado, não fechado, e o plano anterior estava errado.</b> O relatório da fatia D dizia que fecha com "
     "o servidor só enquanto houver convite ativo. Não fecha: o mesmo ouvinte TCP atende a renovação, a saída e a "
     "cópia do sucessor dos <i>membros</i> (três chamadores de <code>conversarComOHost</code>), que existem sem "
     "convite. Segue o teto por endereço (6) e o global (24). O que dá para fazer é recusar cedo um pedido de "
     "entrada sem convite ativo e limitar as conexões de manutenção por membro (issue 1)."),
    ("N-8", "baixa", "banda_page.dart:880 (_copiar)",
     "<b>Copiar o convite põe o texto na área de transferência do sistema.</b> No Android até a versão 12 qualquer "
     "app em primeiro plano a lê; no iOS aparece o aviso de colagem. O convite é temporário (10 minutos por "
     "padrão), encerrável e a entrada exige a aprovação do líder com o código de confirmação, então a "
     "exposição é limitada. É a única saída para quem não tem câmera (Windows e Linux), por isso fica."),
    ("N-9", "informativa", "banda_page.dart:573 · :667 · codec.rs:150 (nome_valido)",
     "<b>Nomes livres: texto puro na tela, mas o núcleo aceita caracteres de formatação.</b> Os nomes aparecem em "
     "<code>Text</code> (sem marcação, sem HTML). O núcleo recusa vazio, controle (categoria Cc) e excesso de "
     "bytes, mas não os caracteres de formato (Cf) da escrita bidirecional, que podem inverter a ordem visual "
     "de um nome e imitar outro músico. O líder confere o código antes de aprovar (issue 2)."),
    ("N-10", "informativa", "android/app/build.gradle.kts (targetSdk = flutter.targetSdkVersion = 36)",
     "<b>Dependência ao subir o <code>targetSdk</code> para 37.</b> A documentação do Android diz que, a partir do "
     "Android 17 e com <code>targetSdk</code> 37, o acesso à rede local pede a permissão "
     "<code>ACCESS_LOCAL_NETWORK</code> (grupo NEARBY_DEVICES) declarada e pedida em execução; sem ela o TCP "
     "dá tempo esgotado e o UDP dá EPERM. Hoje o alvo é 36 e a concessão é implícita, então nada quebra; "
     "o dia em que o alvo subir, a banda para de funcionar sem a permissão (issue 3). Fonte: "
     "developer.android.com/privacy-and-security/local-network-permission."),
    ("N-11", "informativa", "crates/kentron_ffi/rust-toolchain.toml",
     "<b>O build de Release do macOS sai só em arm64.</b> <code>flutter build macos --release</code> (binário "
     "universal) reprova porque o pin não lista <code>x86_64-apple-darwin</code>; o simulador iOS Intel já estava "
     "fora (o ONNX Runtime não publica binário). Pré-existente, medido com o mesmo erro antes desta entrega. O "
     "Release arm64 (<code>xcodebuild ARCHS=arm64</code>) passa e foi usado como prova dos entitlements. "
     "Decidir se o Mac Intel entra na matriz é do dono."),
    ("N-12", "informativa", "transporte_da_banda.dart:863 (renovarChave) · host.rs:530 (remover)",
     "<b>O músico removido segue vendo a banda até a próxima renovação.</b> A âncora apaga a chave do par dele na "
     "hora (<code>host.rs:530</code>, <code>remover</code>), mas o aparelho dele só descobre ao renovar (10 minutos) ou ao "
     "reabrir o app. Visto no emulador: seis segundos depois da remoção a tela ainda dizia “2 na banda”; "
     "reabrindo o app, o aparelho voltou à tela sem banda. Só aparência, mas confunde (issue 4)."),
    ("A-15", "informativa", "banda.rs:84 (trava)",
     "<b>Aceito (herdado).</b> Pânico com a trava tomada a envenena; o código da ponte não entra em pânico por "
     "entrada do chamador."),
    ("C-8", "informativa", "host.rs:863 (acima_de)",
     "<b>Hierarquia entre líderes conservadora e provisória (herdado).</b> Os pontos 6 a 8 da ADR-0038 "
     "dependem do dono; esta entrega não mexe nisso."),
    ("N-4", "informativa", "—",
     "<b>Não provado:</b> oito aparelhos físicos; Wi-Fi com ponto de acesso; a leitura do QR pela câmera (o "
     "simulador e o emulador não têm câmera útil: o pareamento foi feito colando o texto); o cofre em Keychain e "
     "Keystore de aparelho físico; o cofre do Windows e do Linux; um backup e uma restauração reais no "
     "Android; a sessão de leitura entre dois aparelhos pela tela (a sessão cifrada foi medida na fatia D); "
     "a revisão nativa das traduções (rascunhos)."),
]

FORTES = [
    "<b>Sem cofre, sem banda.</b> A criação só vale depois de o cofre gravar; a falha desfaz tudo, e o teste "
    "confere que nada fica em outro lugar (testes do controlador com um cofre que falha).",
    "<b>Nada do segredo em log</b> nos arquivos novos; o erro do cofre vira uma frase na tela, sem o valor.",
    "<b>A leitura nunca cai para o claro.</b> Sem banda a rede não liga, e o que desliga a banda desliga a leitura.",
    "<b>O convite vencido ou encerrado não entra:</b> o encerrado é recusado na hora, sem pedido ao líder, e o "
    "vencido some da tela.",
    "<b>Ações destrutivas pedem confirmação</b> (sair, encerrar, assumir, remover) e o cancelar não faz nada.",
    "<b>Permissões mínimas e provadas nos arquivos:</b> câmera opcional (o músico sem câmera cola o texto), "
    "sandbox do macOS ligado com rede de saída e de entrada e câmera, descrição de uso no iOS; lidas por teste "
    "e por 13 mutações, e conferidas nos binários montados.",
    "<b>Sem <code>unsafe</code> e sem mudança no Rust:</b> o núcleo e a ponte seguem como auditados.",
]

RECOMENDACOES = [
    ("P1", "A-11", "Recusar cedo o pedido de entrada sem convite ativo e limitar as conexões de manutenção por membro."),
    ("P2", "N-9", "Rejeitar caracteres de formato (Cf) em <code>nome_valido</code> (mudança no Rust, com teste)."),
    ("P2", "N-10", "Antes de subir o <code>targetSdk</code> para 37: declarar e pedir <code>ACCESS_LOCAL_NETWORK</code>."),
    ("P3", "N-4", "Banda em aparelhos físicos (iOS e Android), com câmera, e oito aparelhos em Wi-Fi com ponto de acesso."),
    ("P3", "N-11 · N-12", "Decidir o Mac Intel; avisar o músico removido sem esperar a renovação."),
]

ISSUES = [
    ("1", "[Segurança] Reduzir a superfície do ouvinte TCP do pareamento (A-11)",
     "security, severidade:baixa",
     "O ouvinte TCP atende o pedido de entrada e também a renovação, a saída e a cópia do sucessor; não pode fechar "
     "sem convite ativo.",
     "apps/kentron_app/lib/src/stage/pareamento_da_banda.dart:599 · banda_no_app.dart:814 · transporte_da_banda.dart:869",
     "Quem tem a foto do QR e usa vários endereços na rede local ainda ocupa a fila de pedidos.",
     "Recusar cedo (antes de abrir o handshake) o pedido de entrada quando não há convite ativo; limitar as "
     "conexões de manutenção por membro.",
     ["Sem convite ativo, um pedido de entrada é recusado sem custo.", "Teste do teto por membro."]),
    ("2", "[Segurança] Rejeitar caracteres de formatação bidirecional nos nomes",
     "security, severidade:informativa",
     "nome_valido recusa controle (Cc) mas aceita os caracteres de formato (Cf).",
     "crates/band_link/src/codec.rs:150",
     "Um nome pode inverter a ordem visual e imitar outro músico na lista; o líder ainda confere o código.",
     "Recusar a categoria Cf em nome_valido, com teste.",
     ["Nome com U+202E é recusado.", "Nomes acentuados continuam aceitos."]),
    ("3", "[Segurança] Pedir ACCESS_LOCAL_NETWORK ao subir o targetSdk para 37",
     "security, severidade:informativa",
     "No Android 17 com targetSdk 37 o acesso à rede local pede permissão em execução.",
     "apps/kentron_app/android/app/build.gradle.kts · AndroidManifest.xml",
     "Sem ela o TCP dá tempo esgotado e o UDP dá EPERM: a banda para de funcionar.",
     "Declarar a permissão, pedir em execução com explicação e tratar a recusa.",
     ["A banda funciona no Android 17 com targetSdk 37.", "A recusa da permissão mostra uma frase, não um erro."]),
    ("4", "[Segurança] Avisar o músico removido sem esperar a renovação",
     "security, severidade:informativa",
     "O aparelho removido só descobre ao renovar (10 minutos) ou ao reabrir o app.",
     "apps/kentron_app/lib/src/stage/transporte_da_banda.dart:863 (renovarChave)",
     "A tela dele mostra a banda por até 10 minutos depois de a âncora descartar a chave.",
     "Tratar o fim dos datagramas aceitos como sinal para renovar antes do prazo.",
     ["Removido, o aparelho volta à tela sem banda em menos de 30 segundos."]),
    ("5", "[Segurança] Provar a banda em aparelhos físicos, com câmera",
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
            "Esta entrega põe a banda na mão do músico: a tela Banda (criar, convidar por QR, decidir pedidos, "
            "conduzir, designar o sucessor, sair), o cofre do sistema para o segredo, o leitor de QR, a tela de "
            "leitura passando a usar a banda cifrada e as permissões das plataformas. É Dart e configuração de "
            "plataforma; <b>não há mudança no Rust</b> (<code>git diff --stat</code> de <code>crates</code> vazio). "
            "A stack é local-first, sem servidor; as cinco categorias foram mapeadas assim: <b>(1)</b> fronteira "
            "de publicação, <b>(2)</b> papéis e capacidades (quem convida, decide, conduz e publica), "
            "<b>(3)</b> acesso por caminho/id, <b>(4)</b> segredos (cofre do sistema, backup, área de "
            "transferência, log), <b>(5)</b> entrada sem tratamento (nomes livres, texto do convite, texto "
            "do QR). Todo achado foi conferido no código e, quando coube, num aparelho."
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
            "<b>Nenhum achado crítico, alto ou médio em aberto.</b> Dos gaps herdados fecharam o A-13 (a leitura "
            "segue a banda cifrada), o A-5 (o segredo vive no cofre do sistema), o A-7 (a troca periódica da "
            "chave liga no app), o C-4 (o aviso da designação está na tela) e o A-2/A-3 (o código de "
            "confirmação aparece nos dois lados, em destaque do lado do líder). <b>O A-11 continua mitigado, "
            "não fechado</b>, e a razão corrige o relatório anterior: o ouvinte TCP também atende a renovação, "
            "a saída e a cópia do sucessor dos membros, então não pode fechar sem convite ativo. Esta auditoria "
            "achou e corrigiu três coisas: o <b>N-5</b> (o backup automático do Android restauraria o cofre "
            "sem a chave que o abre), o <b>N-6</b> (a tela deixava digitar um nome que o núcleo recusa, porque "
            "o limite conta bytes) e o <b>N-7</b> (o convite vencido seguia na tela). <b>Não provado:</b> "
            "oito aparelhos físicos, Wi-Fi com ponto de acesso, a câmera lendo o QR em aparelho real, o cofre em "
            "Keychain e Keystore de aparelho físico e um backup e uma restauração reais."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>N/A</b>"),
                 c("A banda leva posição, ACK, comandos e a cópia do estado; nenhum conteúdo de terceiro. A "
                   "guarda de quem publica a sessão está na tela e no controlador.")],
                [c("2. Permissão no cliente"), c("<b>OK</b>"),
                 c("Só a âncora convida e decide pedidos; só a âncora ou o condutor publica (a guarda vale com o "
                   "menu já aberto); ações destrutivas pedem confirmação e o cancelar não faz nada. A decisão "
                   "continua no núcleo, não na tela.")],
                [c("3. IDOR / caminho"), c("<b>N/A</b>"),
                 c("Nenhuma função da ponte nova; o app não recebe caminho nem id de arquivo da banda.")],
                [c("4. Segredos"), c("<b>OK, com N-5 e N-8</b>"),
                 c("O segredo só existe no cofre do sistema e sem ele a banda não nasce; nada em log; o backup "
                   "do Android deixa o cofre de fora (N-5, corrigido); copiar o convite usa a área de "
                   "transferência (N-8, aceito).")],
                [c("5. Entrada sem tratamento"), c("<b>OK, com N-9</b>"),
                 c("Nomes e convite entram como texto puro, com limite em bytes igual ao do núcleo; texto "
                   "que não é convite vira uma frase, não uma exceção. O núcleo aceita caracteres de formato "
                   "bidirecional em nomes (N-9).")],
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
            f"Testes: <b>{N['DART']}</b> no app Flutter (mais {N['PULADOS']} testes opt-in de telas em retrato, "
            f"pulados como antes), <b>{N['WIN']}</b> numa VM Windows 11 (12 arquivos de teste da banda, "
            "sem falha), <b>" + N["NUCLEO"] + "</b> no crate <code>band_link</code> e <b>" + N["WORKSPACE"] +
            "</b> no workspace Rust (sem mudança neste lado); <code>flutter analyze</code> sem achados. "
            f"<b>{N['MUT_NOVAS']} mutações novas</b> em <code>tools/mutacoes_transporte_da_banda.py</code> "
            f"(cofre e controlador {N['MUT_APP']}, tela {N['MUT_TELA']}, permissões {N['MUT_PERM']}; o script "
            f"somado roda {N['MUT_TOTAL']}): cada uma desliga uma regra, roda a suíte e exige reprovação por "
            "asserção (erro de compilação não conta). Na primeira bateria 15 não foram reprovadas: uma era "
            "equivalente (retirada), uma não compilava (refeita) e as outras ganharam teste; um desses testes "
            "revelou o N-7. Depois: todas reprovadas e os arquivos restaurados. "
            "<b>Binários montados:</b> o APK de depuração arm64 (<code>aapt2 dump</code> confere os dois "
            "atributos de backup, a permissão de câmera e a câmera como opcional), o app de iOS de aparelho "
            "(<code>NSCameraUsageDescription</code> e <code>NSLocalNetworkUsageDescription</code> no "
            "<code>Info.plist</code> montado) e o macOS de Release arm64 (<code>codesign -d --entitlements</code>: "
            "sandbox, câmera, rede de saída e de entrada). O APK só leva arm64; o x86_64 não foi provado."
        ),
        Paragraph("Em aparelho (simulador, emulador e VM)", SECAO),
        p(
            "<b>iOS (simulador, arm64):</b> o app criou a banda (a escrita no Keychain valeu: sem cofre a "
            "banda não nasce), gerou o QR com a validade e o botão de copiar, mostrou o aviso da designação "
            "do sucessor e a confirmação da remoção; o simulador foi desligado e religado e a banda voltou do "
            "Keychain como âncora. <b>Android (emulador, arm64):</b> o app criou a banda no Keystore, o "
            "processo foi encerrado e a banda voltou. <b>Os dois juntos:</b> a âncora no simulador gerou o "
            "convite; no emulador o texto foi colado (a câmera não é testável ali); o músico viu um código "
            "de quatro dígitos e o líder viu o mesmo código no pedido; o líder aprovou e o emulador entrou "
            "(a lista passou a mostrar dois músicos e o papel de músico ligado à âncora); o líder removeu o músico pela tela, e reabrir o app dele "
            "o devolveu à tela sem banda. A sessão de leitura entre dois aparelhos pela tela não foi "
            "repetida aqui (a sessão cifrada foi medida na fatia D)."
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
