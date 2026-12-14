#!/usr/bin/env python3
"""Relatório da auditoria de segurança da entrega **Autoridade, condutor e sucessão da âncora** (fatia C).

Rode num venv isolado (só `reportlab`):

    python3 -m venv "$TMPDIR/venv-audit"
    "$TMPDIR/venv-audit/bin/pip" install reportlab
    "$TMPDIR/venv-audit/bin/python" docs/audit/2026-12-14-autoridade-e-sucessao-da-banda.py

Saída: docs/audit/2026-12-14-autoridade-e-sucessao-da-banda.pdf

Escopo (fatia C da emenda 2 da ADR-0037, E-006 F5.16): `crates/band_link` — o módulo novo `autoridade.rs`
(capacidades, comandos, envelope de controle), a geração da âncora no cabeçalho do fio (`sessao.rs`, fio 3),
a tabela de autoridade, o condutor, o sucessor, a cópia do estado, a tomada e a rotação da chave do par
(`host.rs`, `musico.rs`, `protocolo.rs`). O resto do núcleo tem relatório próprio
(`2026-12-14-pareamento-da-banda.pdf`) e a ponte e o transporte também
(`2026-12-14-ponte-e-transporte-da-banda.pdf`). Ficam **fora**: a ponte FFI e o transporte da fatia D, as
telas, o cofre do sistema e o Bluetooth, que ainda não existem para esta parte.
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
SAIDA = AQUI / "2026-12-14-autoridade-e-sucessao-da-banda.pdf"

PROJETO = "Kentron Music Hub"
TITULO_RELATORIO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-14"
ESCOPO = "Autoridade, condutor e sucessão da âncora (fatia C da emenda 2 da ADR-0037)"
ESCOPO_RODAPE = "Autoridade e sucessão da banda (fatia C)"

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
    ("C-1", "média", "host.rs:206 (achado desta auditoria, corrigido antes de fechar)",
     "<b>Qualquer membro aprovado derrubava a âncora com um número.</b> A âncora se rebaixava ao abrir um "
     "datagrama com geração maior que a dela, e essa geração é a que <i>quem manda</i> escreve no cabeçalho: "
     "um membro sem nenhuma capacidade, com o app alterado, selava com a chave do próprio par uma geração "
     "inventada e a âncora passava a recusar tudo (<code>Superado</code>) até o app do líder reabrir. "
     "<b>Provado antes de corrigir:</b> o teste "
     "<code>um_membro_com_a_geracao_inventada_nao_derruba_a_ancora</code> falhou contra o código antigo. "
     "O desenho aceito na emenda 2 (\"ao ver uma geração maior, se rebaixa\") tinha a fragilidade. Agora o "
     "cabeçalho é só dica ao transporte (<code>Recebido::aberto.geracao</code>) e o rebaixamento exige a "
     "<b>prova assinada pela chave da banda</b> (<code>prova_de_geracao</code> / <code>observar_geracao</code>), "
     "que nenhum membro tem. Provado por teste "
     "(<code>so_a_prova_assinada_pela_banda_rebaixa_a_ancora</code>: assinatura de outra chave, geração "
     "trocada, prova de <b>outra banda</b> de geração maior, malformada, com sobra, mesma geração) e por 3 "
     "mutações."),
    ("C-2", "baixa", "host.rs (entrega da renovação)",
     "<b>A renovação devolvia sempre a mesma chave do par.</b> Com um sucessor guardando uma cópia do estado, "
     "a chave nunca envelheceria. Agora cada renovação sorteia uma chave nova e a velha deixa de abrir. "
     "Provado por teste (<code>cada_renovacao_troca_a_chave_do_par_e_a_velha_deixa_de_abrir</code>) e por "
     "mutação."),
    ("C-3", "informativa", "autoridade.rs · host.rs (leitura do estado)",
     "<b>Bit de capacidade que não existe, marcador malformado, comando cortado ou com sobra</b> são recusados "
     "na leitura do comando, do controle e do estado do cofre; condutor sem a capacidade de conduzir e "
     "sucessor fora da lista também. Provado por teste (inclusive com bytes fabricados) e por mutação."),
]

# (id, severidade, arquivo:linha, descrição) — o que segue aberto
ACHADOS = [
    ("C-4", "média", "host.rs:1173 · :1134",
     "<b>O sucessor leva a identidade da âncora e a semente da banda.</b> A cópia tem a chave do aparelho "
     "da âncora, a semente da chave da banda e a chave de cada par. As chaves de par giram quando o "
     "sucessor sai, mas a <b>identidade da banda não gira</b>: um ex-sucessor hostil pode, na rede local, "
     "responder como âncora a um membro que renove (o handshake usa a chave da âncora), assinar uma "
     "lista falsa e <b>assinar uma prova de geração</b> que rebaixa a âncora legítima (o C-1 só fechou para "
     "quem não tem a chave da banda). É a confiança total que a emenda 2 aceitou; a saída, se o sucessor for "
     "comprometido, é recriar a banda. Mitigação: designar só quem o grupo conhece. Evolução possível: o "
     "sucessor receber uma delegação assinada, com validade, em vez da semente."),
    ("C-5", "baixa", "host.rs:1237",
     "<b>A cópia do sucessor pode estar atrás do estado.</b> Quem entrou depois da cópia não é conhecido da "
     "âncora nova (precisa de outro QR); quem saiu depois da cópia <b>volta com a chave antiga</b> se o "
     "sucessor ainda não viu a credencial mais nova (a reconciliação só funciona com a credencial que ele "
     "tem; testes <code>quem_saiu_da_lista_depois_da_copia_nao_volta_se_o_sucessor_ja_viu_a_credencial_nova</code> "
     "e <code>quem_entrou_depois_da_copia_nao_e_conhecido_pela_ancora_nova</code>). O núcleo marca "
     "<code>precisa_de_copia</code> a cada mudança; reenviar a cópia é do transporte (fatia D)."),
    ("C-6", "informativa", "host.rs:1134",
     "<b>A cópia do estado é segredo e vai ao Dart como bytes.</b> Quando a ponte a expuser, valem as regras "
     "do A-5 (só para o cofre do sistema, nunca em log) e os <code>Uint8List</code> não são zerados."),
    ("C-7", "informativa", "host.rs:429",
     "<b>A renovação troca a chave e interrompe a sessão do membro.</b> Se a resposta se perde, o membro "
     "fica com a chave velha até a próxima tentativa (que troca de novo). Só quem tem a chave estática do "
     "membro dispara a troca; o transporte precisa trocar a cifra e o receptor de uma vez."),
    ("C-8", "informativa", "host.rs:864",
     "<b>A hierarquia entre líderes é conservadora e provisória.</b> Só se age sobre quem tem estritamente "
     "menos capacidades; dois líderes iguais não removem um ao outro (só a âncora; teste "
     "<code>quem_remove_nao_alcanca_quem_tem_o_que_ele_nao_tem</code>). Os pontos 6 a 8 da ADR-0038 "
     "(conflito, quem nomeia e destitui) podem afrouxar isso."),
    ("C-9", "informativa", "sessao_mesh.dart:617-626 (A-14, em aberto)",
     "<b>O autor do ACK ainda é uma alegação do payload.</b> O núcleo entrega o membro pela chave do par "
     "(<code>Recebido::membro</code>, provado por teste); fecha quando o transporte da fatia D levar o "
     "membro autenticado ao <code>PublicadorDeSessao</code>."),
    ("C-10", "informativa", "host.rs:791",
     "<b>Ninguém entrega ainda a prova de geração à âncora antiga.</b> O núcleo sabe fazê-la e conferi-la; "
     "levá-la até a âncora que ficou para trás é do transporte (fatia D). Enquanto isso, a antiga que volta "
     "é contida do lado dos membros (recusam geração menor, testes "
     "<code>o_membro_descarta_a_ancora_antiga_depois_de_ouvir_a_nova</code>), mas continua achando que opera."),
]

FORTES = [
    "<b>Comando sem capacidade não muda nada.</b> Onze chamadas (os oito tipos de comando, com variações), "
    "de um músico sem capacidade, voltam <code>Negado</code> e o estado serializado fica <b>idêntico byte a "
    "byte</b> (teste <code>sem_a_capacidade_nenhum_comando_passa_e_o_estado_nao_muda</code>).",
    "<b>Quem manda vem da chave do par, não do texto.</b> Um membro que sela com o cabeçalho de outro "
    "não decifra (teste <code>comando_selado_por_um_membro_nao_se_passa_por_outro</code>).",
    "<b>Sem escalada.</b> Só se concede o que se tem, só se mexe em quem tem estritamente menos, ninguém mexe "
    "na âncora, o aparelho que sai e volta não herda capacidade, e abdicar não pede licença.",
    "<b>A geração está nos dados autenticados.</b> Virar um bit dela dá <code>NaoDecifra</code> e uma geração "
    "forjada não ensina nada ao receptor (testes <code>a_geracao_forjada_nao_ensina_nada_ao_receptor</code> e "
    "<code>a_geracao_no_cabecalho_e_autenticada</code>).",
    "<b>A âncora rebaixada não opera.</b> Selar, abrir, publicar, reemitir, convidar, remover, girar, "
    "copiar, designar, definir o condutor e executar recusam com <code>Superado</code>; e só a prova "
    "assinada pela chave da banda a rebaixa (C-1).",
    "<b>Só o condutor publica.</b> A âncora recusa reemitir de quem não é o condutor; trocar o condutor "
    "não mexe nas chaves (testes <code>o_condutor_publica_a_ancora_reemite_e_so_ele_pode</code> e "
    "<code>trocar_o_condutor_nao_mexe_nas_chaves</code>).",
    "<b>A cópia só serve ao sucessor da própria banda</b> (testes "
    "<code>a_copia_e_segredo_so_o_sucessor_abre_e_so_ele_assume</code> e "
    "<code>a_copia_de_outra_banda_nao_serve</code>), nunca a uma geração anterior à já vista; estado cortado "
    "ou com sobra não decodifica.",
    "<b>A chave do par gira onde importa:</b> a cada renovação, ao trocar ou desfazer o sucessor e ao "
    "removê-lo. A cópia do ex-sucessor não fala com quem já renovou (teste "
    "<code>a_copia_do_ex_sucessor_nao_fala_com_quem_ja_renovou</code>).",
    "<b>O fio foi recalculado de forma independente</b> (HChaCha20 em Python mais ChaCha20-Poly1305 de outra "
    "biblioteca) e bate byte a byte com o do Rust; o mesmo instrumento reproduziu o valor antigo do fio 2.",
    "<b>Sem <code>unsafe</code></b> (<code>unsafe_code = forbid</code>); nenhuma dependência nova.",
]

RECOMENDACOES = [
    ("P1", "C-4", "Decisão do dono: manter a confiança total do sucessor (e dizer na tela de designação) ou "
     "trocar a cópia da semente por uma delegação assinada com validade."),
    ("P2", "C-5 · C-10", "Fatia D: reenviar a cópia ao sucessor a cada mudança (<code>precisa_de_copia</code>), "
     "o sucessor renovar a credencial antes de qualquer tomada e a âncora nova entregar a prova de geração "
     "à antiga."),
    ("P3", "C-6 · C-7", "Ponte da fatia D: cópia só por <code>para_o_cofre</code>; trocar cifra e receptor "
     "de uma vez depois de <code>Renovado</code>."),
    ("P3", "C-9", "Levar o membro autenticado ao <code>PublicadorDeSessao</code> (A-14)."),
]

ISSUES = [
    ("1", "[Segurança] Decidir a confiança do sucessor: cópia da semente ou delegação assinada",
     "security, severidade:média",
     "A cópia do estado leva a chave do aparelho da âncora e a semente da chave da banda.",
     "crates/band_link/src/host.rs (assumir, copia_para_sucessor)",
     "Um sucessor hostil, mesmo removido, pode falar como âncora na rede local, assinar listas e provas de "
     "geração; só recriar a banda resolve.",
     "Opção A: manter e dizer na tela de designação. Opção B: o sucessor recebe uma delegação assinada "
     "pela chave da banda, com validade, em vez da semente.",
     ["Decisão registrada na ADR-0037.", "Se B: teste de que a delegação vencida ou revogada não assume."]),
    ("2", "[Segurança] Reenviar a cópia ao sucessor a cada mudança de estado",
     "security, severidade:baixa",
     "A cópia pode ficar atrás da lista: removido volta, novo é desconhecido.",
     "crates/band_link/src/host.rs (conferir_copia, precisa_de_copia)",
     "Na tomada, um membro removido depois da cópia pode voltar com a chave antiga.",
     "Fatia D: a ponte e o transporte reenviam a cópia quando precisa_de_copia for verdadeiro.",
     ["Teste de transporte: remover e a cópia chega ao sucessor.", "Sucessor renova antes de assumir."]),
    ("3", "[Segurança] Entregar a prova de geração à âncora antiga",
     "security, severidade:informativa",
     "O núcleo faz e confere a prova, mas nada a leva até a âncora que ficou para trás.",
     "crates/band_link/src/host.rs (prova_de_geracao, observar_geracao)",
     "A âncora antiga que volta segue achando que opera; só os membros a recusam.",
     "Fatia D: a âncora nova (ou o membro que ouviu as duas) entrega a prova à antiga.",
     ["Teste de transporte: a antiga recebe a prova e para.", "Prova de outra banda ou de membro não para."]),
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
            "A fatia C da emenda 2 da ADR-0037 separa, no <code>band_link</code>, a <b>âncora</b> (quem guarda "
            "as chaves de par e reemite a sessão), o <b>condutor</b> (quem publica a posição), a "
            "<b>autoridade</b> (quem pode aprovar, remover, conduzir e nomear) e o <b>sucessor</b> (quem guarda "
            "a cópia do estado para assumir). É núcleo Rust puro, sem rede nem aparelho. A stack é local-first, "
            "sem servidor; as cinco categorias foram mapeadas assim: <b>(1)</b> fronteira de publicação, "
            "<b>(2)</b> papéis e capacidades dentro do núcleo, <b>(3)</b> acesso por caminho/id, "
            "<b>(4)</b> segredos (chaves de par, semente da banda, cópia do estado), <b>(5)</b> entrada sem "
            "tratamento (comandos, controle, estado do cofre, cópia). Todo achado foi conferido no código."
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
            "<b>Nenhum achado crítico ou alto; uma média corrigida e uma em aberto.</b> A <b>C-1</b> (um "
            "membro aprovado derrubava a âncora com uma geração inventada no cabeçalho) foi achada por esta "
            "auditoria, <b>provada com teste vermelho</b> e corrigida na própria entrega: o rebaixamento agora "
            "exige prova assinada pela chave da banda. Fica em aberto a <b>C-4</b>, a confiança total do "
            "sucessor, que a emenda 2 aceitou e que o dono pode querer reduzir. <b>Não foi auditado:</b> aparelho físico, "
            "rede, Bluetooth, a ponte e o transporte da fatia D (não existem ainda) e o custo do salto extra "
            "pela âncora (não medido). Sem fuzzing: a robustez está provada por testes dirigidos."
        ),
        Paragraph("As cinco categorias", SECAO),
        tabela(
            [
                [cb("categoria"), cb("veredito"), cb("evidência")],
                [c("1. Publicação (dono)"), c("<b>N/A</b>"),
                 c("Só trafegam comandos, respostas e a cópia do estado; nenhum conteúdo de terceiro.")],
                [c("2. Permissão no cliente"), c("<b>OK, com C-8</b>"),
                 c("Pela primeira vez há papéis: cada comando confere a tabela na âncora, que sabe quem mandou "
                   "pela chave do par. Sem escalada, sem mexer na âncora, abdicação livre. A tabela é do "
                   "núcleo; a política (quais cargos) é do app e da ADR-0038.")],
                [c("3. IDOR / caminho"), c("<b>N/A</b>"),
                 c("Nenhuma função recebe caminho ou id de arquivo; os ids são de pedidos (aleatórios de 64 "
                   "bits) e chaves públicas conferidas contra a lista.")],
                [c("4. Segredos"), c("<b>OK, com C-4 e C-6</b>"),
                 c("A cópia do estado é segredo (selada no fio para o sucessor, nunca em <code>Debug</code>); "
                   "as chaves de par giram na renovação e nas trocas de sucessor; a identidade da banda não "
                   "gira (C-4).")],
                [c("5. Entrada sem tratamento"), c("<b>OK</b>"),
                 c("Leitores estritos: tipo desconhecido, campo cortado, bytes sobrando, bit de capacidade "
                   "inexistente, opcional malformado e cópia acima do teto são recusados.")],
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
        p("Os achados do relatório do núcleo (<code>2026-12-14-pareamento-da-banda.pdf</code>) e os da ponte "
          "e do transporte (<code>2026-12-14-ponte-e-transporte-da-banda.pdf</code>) seguem como estão."),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela(
            [[cb("prioridade"), cb("achado"), cb("ação")]] + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES],
            [2.0 * cm, 2.4 * cm, 12.6 * cm],
        ),
        Paragraph("Método e evidência", SECAO),
        p(
            "Leitura integral de <code>autoridade.rs</code>, <code>host.rs</code>, <code>sessao.rs</code>, "
            "<code>musico.rs</code> e <code>protocolo.rs</code> no que a fatia C mudou. Testes: <b>126</b> no "
            "crate (58 unitários, 39 de autoridade e sucessão e 29 de pareamento, pela API pública, duas pontas "
            "trocando só bytes), contra 71 antes, e <b>702</b> no workspace; <code>cargo test --workspace</code>, "
            "<code>cargo clippy --all-targets -D warnings</code>, <code>cargo fmt</code>; testes Dart de "
            "pareamento e transporte contra o núcleo recompilado. <b>87 mutações</b> "
            "(<code>tools/mutacoes_band_link.py</code>, 38 antigas com âncoras atualizadas e 49 da fatia C): cada "
            "uma desliga uma regra, roda a suíte e exige reprovação por asserção; arquivos restaurados "
            "conferidos por hash. Na primeira rodada três escaparam: um teste olhava só a variante do erro, "
            "um caso de cópia de outra banda não isolava a conferência certa e uma linha era redundante "
            "(mutante equivalente, removida). O C-1 foi encontrado na leitura do código do rebaixamento durante "
            "a auditoria e provado por um teste que <b>falhou</b> contra o código antigo antes da correção. "
            "O fio 3 foi recalculado em Python à parte do código Rust."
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
