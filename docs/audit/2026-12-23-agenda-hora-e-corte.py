#!/usr/bin/env python3
"""Relatório de auditoria da entrega: agenda com hora e corte automático (ADR-0066).

Escopo: campos <code>hora_inicio</code>/<code>hora_fim</code> em Setlist/SetlistFile/EventoAgenda,
<code>salvar_evento_agenda</code> (ponte), pacote <code>.zip</code> (EventoDoPacote/Previa/construção)
e <code>.ics</code> (DTSTART/DTEND com hora local e fim efetivo). Inclui o aceite das
ADRs 0066/0067/0068 e a extensibilidade futura para OAuth Google/Apple/Microsoft
registrada nas três ADRs.

Rode neste venv isolado: "$TMPDIR/venv-audit2/bin/python" <este arquivo>
"""

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (
    Image,
    PageBreak,
    Paragraph,
    Preformatted,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI / "2026-12-23-agenda-hora-e-corte.pdf"
TMP = AQUI / "_tmp-audit-agenda-hora"
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
DATA = "2026-12-23"
ESCOPO = "E-012 / ADR-0066: agenda com hora, duração padrão e corte automático"
RODAPE = "Agenda com hora e corte automático (2026-12-23)"
COR = {"crítica": "#B91C1C", "alta": "#EA580C", "média": "#D97706", "baixa": "#2563EB", "informativa": "#6B7280"}

ACHADOS = []
ISSUES = []
FORTES = [
    "<b>Validação na origem (núcleo):</b> <code>Setlist::com_horario</code> "
    "(<code>crates/notation_bundle/src/bundle.rs</code>) aceita só <code>HH:MM</code> "
    "24 h estrito, exige data para ter hora, início para ter fim e fim posterior "
    "ao início; <code>bundle_store::load_setlist</code> reaplica a validação ao ler "
    "o JSON (arquivo adulterado falha alto) e o campo é aditivo (<code>serde(default)</code>), "
    "mantendo <code>schema_version</code> 3.",
    "<b>Ponte sem superfície nova de arquivo:</b> <code>salvar_evento_agenda</code> "
    "(<code>crates/kentron_ffi/src/bridge.rs</code>) só acrescenta dois "
    "<code>Option&lt;String&gt;</code> validados pelo núcleo; <code>id_de_arquivo</code>, "
    "<code>caminho_seguro</code> e a contenção de diretório não mudaram. Os bindings "
    "FRB foram regenerados (nomes <code>horaInicio</code>/<code>horaFim</code>).",
    "<b>Importação de pacote é entrada não confiável:</b> <code>agenda_pacote::construir_setlist</code> "
    "valida os horários do manifesto por <code>com_horario</code> antes de gravar; teste "
    "<code>importar_manifesto_com_horario_invalido_falha_sem_gravar</code> prova que "
    "manifesto com <code>25:00</code> recusa e não importa nada. Nenhum caminho/ficheiro "
    "novo é aberto por horário.",
    "<b>Cálculo derivado, sem sobrescrever o usuário:</b> o corte (4 h para culto/ensaio; "
    "próximo evento do mesmo dia de qualquer tipo; evento livre) é calculado em "
    "<code>agenda_ics::horario_efetivo</code> e em <code>horario_da_agenda.dart</code>, "
    "não persistido. O <code>.ics</code> continua escapando SUMMARY/DESCRIPTION/UID/CATEGORIES "
    "(<code>escapar</code>); datas inválidas e horas inválidas não viram compromisso; "
    "fim padrão que cruza a meia-noite usa a data seguinte com cálculo civil validado.",
    "<b>Sem segredo, rede ou nova permissão:</b> nenhum token/chave foi adicionado; "
    "não há chamada de rede, nova permissão Android/iOS ou acesso a arquivo além do "
    "próprio JSON da agenda. O relatório não contém segredo.",
    "<b>Privacidade e escopo declarados:</b> a hora é local (floating, sem fuso), como "
    "a data; campos antigos sem hora seguem dia inteiro. App antigo ignora e pode "
    "descartar a hora ao regravar (limite declarado); ADR-0067/0068 ficam aceitas "
    "sem implementação nesta entrega, com OAuth Google/Apple/Microsoft registrado "
    "como adaptador opcional futuro.",
    "<b>Textos via ARB:</b> nenhuma string de interface hardcoded; 9 chaves novas "
    "em pt/en/es (<code>agendaEventStartTime</code>, <code>agendaEventEndTime</code>, "
    "<code>agendaTimeHint</code>, <code>agendaTimeInvalid</code>, <code>agendaTimeNeedsDate</code>, "
    "<code>agendaEndNeedsStart</code>, <code>agendaEndAfterStart</code>, "
    "<code>agendaEndsDefault</code>, <code>agendaEndsByNext</code>), com placeholders "
    "declarados no template <code>app_en.arb</code>; <code>check_arb.py</code> e "
    "<code>verificar_l10n.py --tudo</code> verdes.",
    "<b>Provas:</b> <code>agenda_ics.rs</code> 12 verdes (4 h, corte 17h×18h, fim "
    "declarado maior cortado, evento livre não cortado e cortando anterior, sem hora "
    "não corta, outro dia não corta, virada de meia-noite, data inválida); "
    "<code>bridge.rs</code> novos testes de roundtrip, recusa de 7 casos inválidos "
    "sem escrever, repetição de hora só com data e exportação .ics pela ponte; "
    "<code>agenda_pacote.rs</code> roundtrip no pacote e recusa de manifesto inválido; "
    "<code>bundle.rs</code> validação; <code>horario_da_agenda_test.dart</code>, "
    "<code>agenda_editor_page_test.dart</code> (envio de horas e 5 casos de validação), "
    "<code>agenda_page_test.dart</code> (intervalo e motivo no cartão) e "
    "<code>bridge_test.dart</code> (FFI real: ida/volta + .ics cortado + recusa).",
    "<b>Gates:</b> <code>cargo test --workspace --lib</code> 775 verdes (3 ignorados); "
    "<code>cargo clippy -p kentron_ffi --all-targets -- -D warnings</code> e "
    "<code>cargo fmt --all -- --check</code> verdes; <code>flutter analyze</code> "
    "limpo; <code>flutter test</code> 1290 verdes (7 pulados); <code>verificar_adr.py</code>, "
    "<code>verificar_refs.py</code> e <code>auditoria_seguranca.py --entrega</code> verdes.",
]
CATEGORIAS = [
    ("1. Publicação (dono)", "<b>N/A</b>", "Não há exportação/projeção de conteúdo de terceiro nesta entrega; o <code>.ics</code> é gerado localmente como antes e não publica nada."),
    ("2. Permissão no cliente", "<b>OK</b>", "Sem servidor/papéis (N/A). Nenhuma permissão de sistema nova; a hora é digitada/selecionada na tela."),
    ("3. IDOR / caminho", "<b>OK</b>", "Nenhum caminho novo; <code>id_de_arquivo</code>, <code>caminho_seguro</code> e contenção do pacote/backup inalterados. Horas entram só como <code>HH:MM</code> validado e não viram caminho."),
    ("4. Segredos", "<b>OK</b>", "Nenhum token/credencial adicionado; o arquivo <code>.ics</code> e o JSON não carregam segredo."),
    ("5. Entrada sem tratamento", "<b>OK</b>", "JSON de agenda e manifesto <code>.zip</code> validam hora; <code>.ics</code> escapa texto e ignora data/hora inválida. O cálculo de data seguinte valida mês/dia/ano bissexto; não há HTML/XML montado a partir de entrada."),
]
RECOMENDACOES = [
    ("P3", "—", "Se um dia a agenda precisar de fuso explícito (<code>TZID</code>) ou eventos recorrentes (<code>RRULE</code>), registrar em ADR própria; hoje a hora é local e pontual, coerente com a data."),
    ("P3", "—", "Aceitar que app antigo que reabra/regrave um evento perca a hora (campo aditivo, sem bump de schema); declarado na ADR-0066 e no CHANGELOG. Se isso incomodar no alpha, reavaliar bump de <code>schema_version</code>."),
]


def p(t: str) -> Paragraph:
    return Paragraph(t, CORPO)


def c(t: str) -> Paragraph:
    return Paragraph(t, CELULA)


def cb(t: str) -> Paragraph:
    return Paragraph(t, CELULA_B)


def chip(sev: str) -> Paragraph:
    return Paragraph(f'<font color="{COR[sev]}"><b>{sev.upper()}</b></font>', CELULA)


estilos = getSampleStyleSheet()
TITULO_S = ParagraphStyle("titulo", parent=estilos["Title"], fontSize=17, leading=21)
SUB = ParagraphStyle("sub", parent=estilos["Normal"], fontSize=10, textColor=colors.HexColor("#555555"))
SECAO = ParagraphStyle("secao", parent=estilos["Heading2"], fontSize=12, spaceBefore=12, keepWithNext=1)
CORPO = ParagraphStyle("corpo", parent=estilos["BodyText"], fontSize=9.5, leading=13)
CELULA = ParagraphStyle("celula", parent=estilos["BodyText"], fontSize=8.5, leading=11)
CELULA_B = ParagraphStyle("celula_b", parent=CELULA, fontName="Helvetica-Bold", textColor=colors.white)


def tabela(linhas, larguras):
    t = Table(linhas, colWidths=larguras, repeatRows=1)
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#1f3a5f")),
        ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
        ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#b0b0b0")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 5),
        ("RIGHTPADDING", (0, 0), (-1, -1), 5),
        ("TOPPADDING", (0, 0), (-1, -1), 3),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f4f6f9")]),
    ]))
    return t


def grafico(dados, titulo, destino, tipo):
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    val = [v for _, v in dados if v > 0]
    plt.figure(figsize=(6.4, 2.2), dpi=150)
    if not val:
        plt.text(0.5, 0.5, "sem achados", ha="center", va="center", fontsize=12, color="#6b7280")
        plt.axis("off")
    elif tipo == "rosca":
        rot = [r for r, v in dados if v > 0]
        plt.pie(val, labels=[f"{r} ({v})" for r, v in zip(rot, val)], colors=[COR[r] for r, v in dados if v > 0], autopct="%1.0f%%", startangle=90, wedgeprops={"width": 0.42}, textprops={"fontsize": 8})
    else:
        plt.bar(["achados"], [0], color="#374151")
        plt.ylim(0, 1)
    plt.title(titulo, fontsize=10)
    plt.tight_layout()
    plt.savefig(destino)
    plt.close()


def conferir_pdf():
    try:
        import pymupdf
    except ImportError:
        return
    texto = "".join(pg.get_text() for pg in pymupdf.open(SAIDA))
    for r in ("`", "<b>", "</b>", "<i>", "</i>", "<code>", "</code>", "@@"):
        assert r not in texto, f"resíduo no PDF: {r!r}"


def build():
    TMP.mkdir(exist_ok=True)
    grafico([(s, 0) for s in COR], "Achados em aberto por severidade", TMP / "rosca.png", "rosca")
    grafico([], "Achados por categoria", TMP / "barras.png", "barras")
    doc = SimpleDocTemplate(str(SAIDA), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=2 * cm, title=f"{TITULO} — {ESCOPO}", author="Kentron Music Hub")

    def rodape_pg(canvas, d):
        canvas.saveState()
        canvas.setFont("Helvetica", 7.5)
        canvas.setFillColor(colors.HexColor("#555555"))
        canvas.drawString(2 * cm, 1.2 * cm, f"{TITULO} · {RODAPE}")
        canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"página {d.page}")
        canvas.restoreState()

    h = [
        Spacer(1, 1.2 * cm),
        Paragraph(TITULO, TITULO_S),
        Paragraph(f"{ESCOPO} · {DATA}", SUB),
        Spacer(1, 6),
        Paragraph("Escopo e nota metodológica", SECAO),
        p("Escopo: a entrega da ADR-0066 — <code>hora_inicio</code>/<code>hora_fim</code> aditivos no evento, validação no núcleo/ponte/pacote, fim padrão de 4 h para culto/ensaio, corte automático pelo próximo evento do mesmo dia, evento livre, telas e <code>.ics</code> com <code>DATE-TIME</code> e <code>DTEND</code>. Também registra o aceite das ADRs 0066/0067/0068 com a extensibilidade futura para OAuth Google/Apple/Microsoft. As cinco categorias foram mapeadas à stack local-first (sem servidor); verificações no código real e nos testes Rust/Flutter."),
        Paragraph("Resumo executivo", SECAO),
        Image(str(TMP / "rosca.png"), width=7.6 * cm, height=2.6 * cm),
        Image(str(TMP / "barras.png"), width=7.6 * cm, height=2.6 * cm),
        tabela(
            [[cb("severidade"), cb("em aberto"), cb("corrigidos nesta entrega")]]
            + [[chip(s), c("0"), c("—")] for s in ("crítica", "alta", "média", "baixa", "informativa")],
            [5 * cm, 3 * cm, 6 * cm],
        ),
        Spacer(1, 6),
        p("<b>Nenhum achado crítico, alto, médio, baixo ou informativo em aberto.</b> A mudança acrescenta dois campos opcionais validados (hora local) e cálculo derivado; não cria caminho de arquivo, permissão nova, rede, segredo nem saída HTML/XML. As recomendações P3 são de escopo futuro (fuso/recorrência e o limite conhecido de app antigo)."),
        Paragraph("As cinco categorias", SECAO),
        tabela([[cb("categoria"), cb("veredito"), cb("evidência")]] + [[c(a), c(b), c(d)] for a, b, d in CATEGORIAS], [3.6 * cm, 2.6 * cm, 10.8 * cm]),
        Paragraph("Pontos fortes", SECAO),
    ]
    for f in FORTES:
        h.append(Paragraph("• " + f, CORPO))
    h += [
        Paragraph("Achados em aberto", SECAO),
        tabela([[cb("id"), cb("severidade"), cb("arquivo:linha"), cb("descrição")]], [1.4 * cm, 2.9 * cm, 3.3 * cm, 9.4 * cm]),
        Paragraph("Recomendações priorizadas", SECAO),
        tabela([[cb("prioridade"), cb("achado"), cb("ação")]] + [[c(a), c(b), c(d)] for a, b, d in RECOMENDACOES], [2.0 * cm, 3.0 * cm, 12.0 * cm]),
        Paragraph("Método e evidência", SECAO),
        p("<b>Validação:</b> <code>cargo test --workspace --lib</code> 775 verdes (3 ignorados); <code>cargo test -p kentron_ffi --lib</code> 291 verdes (1 ignorado); <code>cargo clippy -p kentron_ffi --all-targets -- -D warnings</code> e <code>cargo fmt --all -- --check</code> verdes; <code>flutter analyze</code> limpo; <code>flutter test</code> 1290 verdes (7 pulados); <code>verificar_adr.py</code>, <code>verificar_refs.py</code>, <code>check_arb.py</code>, <code>verificar_l10n.py --tudo</code> e <code>auditoria_seguranca.py --entrega</code> verdes. <b>Limites:</b> a validação é de núcleo e widget tests; não houve prova manual de digitação no aparelho físico nesta entrega. A app antiga pode perder a hora ao regravar (campo aditivo sem bump de schema)."),
        PageBreak(),
        Paragraph("ISSUES PARA O GITHUB", SECAO),
        Preformatted("Nenhum achado acionável nesta entrega.", ParagraphStyle("issue", parent=estilos["Code"], fontSize=8)),
    ]
    doc.build(h, onFirstPage=rodape_pg, onLaterPages=rodape_pg)
    conferir_pdf()
    print(f"ok: {SAIDA}")


if __name__ == "__main__":
    build()
