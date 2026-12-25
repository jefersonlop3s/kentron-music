#!/usr/bin/env python3
"""Auditoria da fase 0 da E-016: o que ela mudou na ponte (F0.4, F0.7 e F0.9).

Gera o PDF pelo WebKit do macOS (`swift`), sem instalar nada: `python3 <este arquivo>`.
"""
import html
import re
import subprocess
import tempfile
from pathlib import Path

SAIDA = Path(__file__).resolve().with_suffix(".pdf")
TITULO = "Relatório de Auditoria de Segurança — Kentron Music Hub"
ESCOPO = "E-016 fase 0: remover com volta, repetir evento e pessoas no backup"
DATA = "2026-12-25"
CORES = {"crítica": "#B91C1C", "alta": "#EA580C", "média": "#D97706", "baixa": "#2563EB", "ponto forte": "#059669"}

ACHADOS = [
    ("S-1", "média", "backup.rs · `recusar_fora_do_lugar`", "**Backup forjado podia gravar o arquivo das pessoas sem passar pela limpeza.** A restauração comparava o nome exato `comunidade.json`. Uma entrada `./comunidade.json` (em qualquer sistema) ou `COMUNIDADE.JSON` (em disco que não distingue maiúsculas, como o do Mac e o do Windows) seguia pelo caminho comum e era gravada como veio, com vínculos entre aparelho e pessoa. O mesmo valia para `library.json`, o índice.", "É preciso que a pessoa abra um backup de terceiro e aceite trocar o arquivo que já tem (num aparelho novo, basta restaurar). O vínculo diz qual pessoa um aparelho representa na banda.", "Corrigido: na raiz do backup só entra `comunidade.json`, com o nome exato. Qualquer outro arquivo solto recusa o backup inteiro."),
    ("S-2", "baixa", "bridge.rs · `id_de_arquivo`", "**Uma obra podia ter o nome da pasta das removidas.** Com o id `.removidas`, a obra seria apagada na abertura seguinte do app e continuaria no índice; com isso, a biblioteca inteira não abriria.", "Exige um id escolhido fora do app, num backup, num pacote de agenda ou numa cifra da banda.", "Corrigido: o nome é recusado como id e como pasta do backup, também com outra grafia."),
]
CATEGORIAS = [
    ("1. Fronteira de publicação", "OK", "O backup passou a levar nomes, telefones e e-mails de pessoas. É cópia pessoal, sai por ação da pessoa, e a tela mostra os nomes na linha “Pessoas”, que pode ser desmarcada. O texto do ZIP não é cifrado, como já era. Letra e cifra seguem as mesmas regras de antes."),
    ("2. Permissão no cliente", "OK", "Líder e administrador são marcas do cadastro local, e restaurar pessoas traz as do backup. Vale só neste aparelho, por ação de quem o usa e depois da prévia. Vínculo de aparelho não vem junto (S-1 fechou o desvio)."),
    ("3. Acesso por caminho ou id", "corrigido", "`remover_da_biblioteca`, `desfazer_remocao` e `apagar_removida` validam o id antes de montar o caminho; a primeira só tira o que está no índice como obra. `repetir_evento` valida o id novo e só compara o de origem. Achados S-1 e S-2."),
    ("4. Chaves expostas", "OK", "As chaves dos aparelhos não entram no ZIP: o conteúdo é gerado sem os vínculos, e um teste procura a chave no arquivo. O gate não achou segredo no código nem nos documentos."),
    ("5. Entrada sem tratamento", "corrigido", "A lista de pessoas do ZIP tem limite de 8 MB na leitura e é validada antes de qualquer escrita. A data de `repetir_evento` precisa existir no calendário. A mudança na F0.12 tira das frases da tela o texto técnico e o caminho dos arquivos."),
]
FORTES = [
    "**Remoção em ordem segura.** O índice é gravado antes de a pasta sair. Se o app fechar no meio, sobra uma pasta que ninguém lista, e não um índice que cita uma obra ausente.",
    "**Desfazer não passa por cima.** Se outra obra ocupou o lugar, a volta é recusada e nada muda.",
    "**Vínculo não vem de fora.** Ao restaurar pessoas, só ficam os vínculos que já existiam neste aparelho, e só para a pessoa de mesmo id e mesmo nome.",
    "**Pessoas inválidas são dano.** Id repetido, nome vazio ou texto que não é JSON marcam o backup como corrompido, e nada é escrito.",
    "**Repetir evento não sobrescreve** e não cria evento sem data.",
]
RECOMENDACOES = [
    ("P2", "Avisar na tela que o backup não é cifrado", "O ZIP agora leva contatos. Quem o guarda na nuvem precisa saber que qualquer pessoa com o arquivo os lê. Cabe na F3.8 (backup em um botão)."),
    ("P3", "Conferir a folha “Salvar em…” num aparelho", "O destino da cópia é escolhido na folha do sistema, e a prova foi feita com ela simulada."),
]
METODO = (
    "Leitura das mudanças em `backup.rs`, `bridge.rs`, `comunidade.rs`, `agenda_ics.rs` e `anotacao.rs` entre a `main` e a branch da E-016. "
    "Os dois achados foram reproduzidos por teste antes do conserto: `as_pessoas_com_outra_grafia_no_backup_nao_passam_por_fora` e "
    "`nenhuma_obra_pode_ter_o_nome_da_pasta_das_removidas` falhavam e agora passam. `cargo test -p kentron_ffi --lib`: 327 passam, 1 ignorado. "
    "`cargo clippy` sem avisos. `tools/auditoria_seguranca.py`: nenhum bloqueio. **Limite:** a revisão foi feita por quem escreveu as mudanças, "
    "e nada foi testado em aparelho."
)
ISSUES = [
    ("[Segurança] Avisar que o backup não é cifrado", "security, baixa", "O ZIP do backup leva nomes, telefones e e-mails sem cifra. A tela diz que as pessoas vão, mas não que o arquivo pode ser lido por quem o tiver.", "`crates/kentron_ffi/src/backup.rs` (`criar`), `apps/kentron_app/lib/src/stage/backup_page.dart`", "Exposição de contatos se o arquivo for guardado em lugar compartilhado.", "Uma frase na tela, junto de “Pessoas”, e a opção de desmarcar, que já existe.", ["A frase aparece em pt, en e es", "Some quando “Pessoas” está desmarcada"]),
]


def m(texto):
    t = html.escape(texto, quote=False)
    t = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t)
    return re.sub(r"`(.+?)`", r"<code>\1</code>", t)


def tabela(cabeca, linhas, larguras):
    cols = "".join(f'<col style="width:{x}%">' for x in larguras)
    ths = "".join(f"<th>{c}</th>" for c in cabeca)
    return f"<table><colgroup>{cols}</colgroup><thead><tr>{ths}</tr></thead><tbody>" + "".join(
        "<tr>" + "".join(f"<td>{c}</td>" for c in l) + "</tr>" for l in linhas) + "</tbody></table>"


def chip(s):
    return f'<span class="chip" style="background:{CORES[s]}">{s}</span>'


def rosca():
    total, volta, partes = len(ACHADOS), 0.0, ""
    for s in ("crítica", "alta", "média", "baixa"):
        n = sum(a[1] == s for a in ACHADOS)
        if n:
            arco = n / total * 251.33
            partes += f'<circle r="40" cx="55" cy="55" fill="none" stroke="{CORES[s]}" stroke-width="16" stroke-dasharray="{arco - 2} {251.33 - arco + 2}" stroke-dashoffset="{-volta}" transform="rotate(-90 55 55)"/>'
            volta += arco
    legenda = "".join(f'<text x="125" y="{28 + i * 18}" font-size="11"><tspan fill="{CORES[s]}">■</tspan> {s}: {sum(a[1] == s for a in ACHADOS)}</text>' for i, s in enumerate(("crítica", "alta", "média", "baixa")))
    return f'<svg width="230" height="110">{partes}<text x="55" y="60" text-anchor="middle" font-size="16" font-weight="bold">{total}</text>{legenda}</svg>'


def barras():
    dados = [("caminho ou id", 2), ("entrada sem tratamento", 1), ("publicação", 0), ("permissão", 0), ("chaves", 0)]
    return '<svg width="330" height="110">' + "".join(
        f'<text x="0" y="{16 + i * 20}" font-size="11">{nome}</text><rect x="140" y="{6 + i * 20}" width="{n * 70}" height="12" rx="3" fill="#475569"/><text x="{146 + n * 70}" y="{16 + i * 20}" font-size="11">{n}</text>'
        for i, (nome, n) in enumerate(dados)) + "</svg>"


def pagina():
    corpo = [f"<h1>{TITULO}</h1><p class=sub>{ESCOPO} · {DATA}</p>",
        "<h2>Escopo e nota metodológica</h2><p>" + m("O app não tem servidor, conta nem banco de dados. As categorias da auditoria foram mapeadas assim: isolamento de dono é o que sai do aparelho; permissão é o que o app deixa cada pessoa fazer; acesso por id são as funções da ponte que recebem caminho ou id; injeção é o texto que entra por arquivo. A fase 0 mudou a ponte em três entregas: F0.4 (repetir evento), F0.7 (remover com volta) e F0.9 (pessoas no backup).") + "</p>",
        "<h2>Resumo executivo</h2><p>" + m("**Dois achados, um médio e um baixo, os dois corrigidos nesta entrega.** Nenhum em aberto.") + f'</p><div class=lado><div><b>Por severidade</b><br>{rosca()}</div><div><b>Por categoria</b> (S-1 conta em duas)<br>{barras()}</div></div>',
        "<h2>Achados</h2>" + tabela(["id", "severidade", "onde", "descrição, condição e conserto"], [[a, chip(s), m(o), f"{m(d)}<br><b>Condição:</b> {m(c)}<br>{m(x)}"] for a, s, o, d, c, x in ACHADOS], [7, 12, 21, 60]),
        "<h2 class=nova>As cinco categorias</h2>" + tabela(["categoria", "veredito", "evidência"], [[a, b, m(c)] for a, b, c in CATEGORIAS], [22, 12, 66]),
        '<h2>Pontos fortes</h2><ul>' + "".join(f"<li>{m(f)}</li>" for f in FORTES) + "</ul>",
        "<h2>Pontos fracos</h2><p>" + m("A comparação por nome exato numa entrada que não é de confiança (S-1) e um nome reservado sem reserva (S-2) nasceram nas próprias entregas da fase 0. O S-1 agravava algo que já existia: antes da F0.9, o arquivo das pessoas de um backup de terceiro era gravado como veio em qualquer grafia.") + "</p>",
        "<h2>Recomendações priorizadas</h2>" + tabela(["prioridade", "o quê", "por quê"], [[a, m(b), m(c)] for a, b, c in RECOMENDACOES], [12, 30, 58]),
        f"<h2 class=nova>Método e evidência</h2><p>{m(METODO)}</p>", "<h2>Issues para o GitHub</h2>"]
    for i, (t, rot, prob, ev, imp, cor, ac) in enumerate(ISSUES, 1):
        texto = f"--- ISSUE {i} ---\n# {t}\nLabels: {rot}\n\n## Problema\n{prob}\n\n## Evidência\n{ev}\n\n## Impacto\n{imp}\n\n## Correção\n{cor}\n\n## Critérios de aceite\n" + "\n".join(f"- [ ] {a}" for a in ac) + f"\n--- FIM ISSUE {i} ---"
        corpo.append(f"<pre>{html.escape(texto)}</pre>")
    estilo = """body{font:10.5px/1.45 -apple-system,Helvetica;color:#1e293b;margin:0}h1{font-size:19px;margin:0 0 4px}.sub{color:#475569;margin:0 0 10px}
h2{font-size:13px;margin:16px 0 5px;break-after:avoid}.nova{break-before:page}table{border-collapse:collapse;width:100%;table-layout:fixed}th{background:#1f3a5f;color:#fff;text-align:left}
th,td{border:.5px solid #b0b0b0;padding:4px 6px;vertical-align:top;overflow-wrap:anywhere}tr,li,pre{break-inside:avoid}code{font:9.5px Menlo}
.chip{color:#fff;border-radius:8px;padding:1px 7px;font-weight:600}.lado{display:flex;gap:40px}pre{white-space:pre-wrap;font:9.5px/1.4 Menlo;background:#f4f6f9;padding:8px}ul{margin:0;padding-left:16px}"""
    return f"<!doctype html><html lang=pt-BR><meta charset=utf-8><title>{TITULO}</title><style>{estilo}</style><body>{''.join(corpo)}</body></html>"


SWIFT = r"""
import AppKit
import WebKit
let a = CommandLine.arguments
final class Impressora: NSObject, WKNavigationDelegate {
  let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 595, height: 842))
  let janela = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 595, height: 842), styleMask: [], backing: .buffered, defer: false)
  override init() { super.init(); web.configuration.preferences.shouldPrintBackgrounds = true }
  func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
    let i = NSPrintInfo(dictionary: [.jobDisposition: NSPrintInfo.JobDisposition.save, .jobSavingURL: URL(fileURLWithPath: a[2]), .headerAndFooter: true])
    i.paperSize = NSSize(width: 595.28, height: 841.89)
    (i.topMargin, i.bottomMargin, i.leftMargin, i.rightMargin) = (57, 57, 57, 57)
    i.isVerticallyCentered = false
    let o = w.printOperation(with: i)
    o.jobTitle = w.title
    o.showsPrintPanel = false; o.showsProgressPanel = false
    o.view?.frame = NSRect(x: 0, y: 0, width: 481, height: 728)
    o.runModal(for: janela, delegate: self, didRun: #selector(fim), contextInfo: nil)
  }
  @objc func fim(_ o: NSPrintOperation, success: Bool, contextInfo: UnsafeMutableRawPointer?) { exit(success ? 0 : 1) }
}
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let p = Impressora()
p.janela.contentView = p.web
p.web.navigationDelegate = p
let u = URL(fileURLWithPath: a[1])
p.web.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
DispatchQueue.main.asyncAfter(deadline: .now() + 40) { exit(2) }
app.run()
"""


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as pasta:
        (Path(pasta) / "r.html").write_text(pagina(), encoding="utf-8")
        (Path(pasta) / "r.swift").write_text(SWIFT, encoding="utf-8")
        subprocess.run(["swift", f"{pasta}/r.swift", f"{pasta}/r.html", str(SAIDA), "-AppleLanguages", "(pt-BR)"], check=True)
    print("ok:", SAIDA)
