#!/usr/bin/env python3
"""Prova no sentido negativo das telas do histórico da cifra (ADR-0040, fatia 3).

Cada mutação desliga UMA regra de uma tela (ou da lógica pura que ela usa), roda os testes de
widget que a exercitam e exige que ao menos um teste reprove **por asserção** (erro de compilação
não conta). O arquivo é restaurado byte a byte depois de cada rodada e conferido por hash; ao
final os testes voltam a ser verdes.

    python3 tools/mutacoes_telas_da_cifra.py              # a bateria inteira
    python3 tools/mutacoes_telas_da_cifra.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_telas_da_cifra.py --compilar   # só confere que cada mutação compila (analisador)
    python3 tools/mutacoes_telas_da_cifra.py --so aviso   # só as que têm o texto no nome

Cinco grupos, cada um com os testes que o exercita:
  - `diferenca_de_cifra.dart` (a comparação linha a linha): `test/diferenca_de_cifra_test.dart`;
  - `aviso_da_cifra.dart` (o que o resultado da gravação quer dizer e o toque que desfaz):
    `test/aviso_da_cifra_test.dart` e `test/library_page_revisoes_test.dart`;
  - `revisoes_da_cifra_page.dart` (a tela do histórico): `test/revisoes_da_cifra_page_test.dart` e
    `test/revisoes_da_cifra_real_test.dart` (com a ponte de verdade);
  - `library_page.dart` (colar sobre obra que existe, gerar da gravação, o item do menu): os três
    arquivos de teste da biblioteca;
  - `audio_import_page.dart` (a cifra gerada que fica ao lado): `test/audio_import_page_test.dart`.

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou os testes verdes.
Se uma regra mudar de forma, a âncora deixa de casar e o script acusa ("ÂNCORAS RUINS") em vez de
passar em silêncio: atualize a âncora junto com a regra.

Mutações que NÃO estão aqui, de propósito, por serem **equivalentes** (o resultado não muda):
- tirar o aparo do começo e do fim iguais em `compararLinhas`: é só desempenho, o alinhamento acha
  as mesmas linhas;
- tratar o texto vazio à parte em `_linhas`: `''.split('\\n')` e tirar a última linha vazia dão o
  mesmo;
- o `persist: false` do aviso: o que ele muda é a barra ficar até o toque, e nenhum teste espera 10 s
  de relógio de verdade.

O que esta bateria NÃO prova: a aparência (cores, espaçamento, a etiqueta) e as traduções. Os
testes olham o texto e a estrutura, não o desenho.

Este script não importa nenhum outro (e não pode ser importado): o esqueleto é o mesmo, copiado,
para que mudar um não mude o outro.
"""

import hashlib
import re
import signal
import subprocess
import sys
from pathlib import Path

if __name__ != '__main__':
    raise SystemExit('mutacoes_telas_da_cifra.py é um programa: rode-o, não o importe')


def _parar(sinal, _quadro):
    # O SIGTERM comum mata o Python sem rodar o `finally` que restaura o fonte mutado; assim
    # ele vira uma saída normal e o arquivo volta ao que era.
    sys.exit(128 + sinal)


signal.signal(signal.SIGTERM, _parar)
signal.signal(signal.SIGINT, _parar)

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / 'apps' / 'kentron_app'
SRC = APP / 'lib' / 'src' / 'stage'

DF, AV, PG, LB, AU = ('diferenca_de_cifra.dart', 'aviso_da_cifra.dart', 'revisoes_da_cifra_page.dart',
                      'library_page.dart', 'audio_import_page.dart')

# Os testes de cada arquivo-fonte (relativos a apps/kentron_app).
TESTES = {
    DF: ['test/diferenca_de_cifra_test.dart'],
    AV: ['test/aviso_da_cifra_test.dart', 'test/library_page_revisoes_test.dart'],
    PG: ['test/revisoes_da_cifra_page_test.dart', 'test/revisoes_da_cifra_real_test.dart'],
    LB: ['test/library_page_revisoes_test.dart', 'test/library_page_import_test.dart',
         'test/oferta_ao_salvar_test.dart'],
    AU: ['test/audio_import_page_test.dart'],
}

MUT = [
    # ── a comparação linha a linha ───────────────────────────────────────────────────────────
    ('comparar: a linha que sai vira linha que entra', DF,
     '    } else if (t[i + 1][j] >= t[i][j + 1]) {\n      saida.add(LinhaComparada(TipoDeLinha.saiu, a[i]));',
     '    } else if (t[i + 1][j] >= t[i][j + 1]) {\n      saida.add(LinhaComparada(TipoDeLinha.entrou, a[i]));'),
    ('comparar: no empate entra antes de sair', DF,
     '    } else if (t[i + 1][j] >= t[i][j + 1]) {', '    } else if (t[i + 1][j] > t[i][j + 1]) {'),
    ('comparar: a linha igual não conta no alinhamento', DF,
     '          ? t[i + 1][j + 1] + 1', '          ? t[i + 1][j + 1] + 0'),
    ('comparar: o que sobra da cifra de antes entra em vez de sair', DF,
     '  for (; i < a.length; i++) {\n    saida.add(LinhaComparada(TipoDeLinha.saiu, a[i]));',
     '  for (; i < a.length; i++) {\n    saida.add(LinhaComparada(TipoDeLinha.entrou, a[i]));'),
    ('comparar: o que sobra da cifra de depois sai em vez de entrar', DF,
     '  for (; j < b.length; j++) {\n    saida.add(LinhaComparada(TipoDeLinha.entrou, b[j]));',
     '  for (; j < b.length; j++) {\n    saida.add(LinhaComparada(TipoDeLinha.saiu, b[j]));'),
    ('comparar: o fim igual não é aparado direito', DF,
     '    fimA--;\n    fimB--;', '    fimA--;'),
    ('comparar: o começo igual pula uma linha a mais', DF,
     '    inicio++;\n  }\n  var fimA', '    inicio += 2;\n  }\n  var fimA'),
    ('comparar: o teto passa a valer só acima dele (>=)', DF,
     '(a.length + 1) * (b.length + 1) > tetoDeCelulasDaComparacao',
     '(a.length + 1) * (b.length + 1) >= tetoDeCelulasDaComparacao'),
    ('comparar: o teto sobe e a comparação enorme alinha', DF,
     'const int tetoDeCelulasDaComparacao = 4000000;', 'const int tetoDeCelulasDaComparacao = 400000000;'),
    ('comparar: o retorno de carro vira parte da linha', DF,
     "linha.endsWith('\\r') ? linha.substring(0, linha.length - 1) : linha;", 'linha;'),
    ('comparar: o \\n final vira uma linha vazia a mais', DF,
     'if (linhas.isNotEmpty && linhas.last.isEmpty) linhas.removeLast();', 'if (false) linhas.removeLast();'),
    ('comparar: sem diferença olha só o que não saiu', DF,
     'linhas.every((LinhaComparada l) => l.tipo == TipoDeLinha.igual);',
     'linhas.every((LinhaComparada l) => l.tipo != TipoDeLinha.saiu);'),

    # ── o que o resultado da gravação quer dizer, e o toque ──────────────────────────────────
    ('aviso: sem cifra deixa de valer antes de tudo', AV,
     '  if (resultado.efeito == EfeitoDaGravacao.semCifra) {', '  if (false) {'),
    ('aviso: a revisão que não ficou em uso deixa de ser a ao lado', AV,
     '  if (!resultado.emUso) {', '  if (false) {'),
    ('aviso: o toque do ao lado leva à revisão anterior', AV,
     'AvisoDaCifra(SituacaoDaGravacao.aoLado, resultado.rev)',
     'AvisoDaCifra(SituacaoDaGravacao.aoLado, resultado.revAnterior)'),
    ('aviso: o toque da troca leva à revisão nova', AV,
     'AvisoDaCifra(SituacaoDaGravacao.trocada, anterior)',
     'AvisoDaCifra(SituacaoDaGravacao.trocada, resultado.rev)'),
    ('aviso: não ter anterior deixa de ser "troca"', AV,
     '  if (anterior != null) {', '  if (anterior == null) {'),
    ('aviso: a repetida deixa de ser "já em uso"', AV,
     '  if (resultado.efeito == EfeitoDaGravacao.repetida) {', '  if (false) {'),
    ('aviso: a frase da troca é a do ao lado', AV,
     'frase = l10n.revisaoAvisoTrocada(titulo);', 'frase = l10n.revisaoAvisoAoLado(titulo);'),
    ('aviso: o botão da troca diz "usar a gerada"', AV,
     'rotuloDoToque = l10n.revisaoAcaoVoltar;', 'rotuloDoToque = l10n.revisaoAcaoUsarGerada;'),
    ('aviso: a frase do ao lado é a da troca', AV,
     'frase = l10n.revisaoAvisoAoLado(titulo);', 'frase = l10n.revisaoAvisoTrocada(titulo);'),
    ('aviso: o toque não recarrega a lista', AV,
     '                  await aoMudar?.call();', '                  // sem recarregar'),
    ('aviso: o toque usa a revisão errada', AV,
     'await usar(baseDir: diretorio, id: id, rev: alvo);', "await usar(baseDir: diretorio, id: id, rev: '');"),
    ('aviso: o toque usa a obra errada', AV,
     'await usar(baseDir: diretorio, id: id, rev: alvo);', "await usar(baseDir: diretorio, id: '', rev: alvo);"),
    ('aviso: o toque usa outra biblioteca', AV,
     'await usar(baseDir: diretorio, id: id, rev: alvo);', "await usar(baseDir: '', id: id, rev: alvo);"),
    ('aviso: a falha do toque não aparece', AV,
     "SnackBar(content: Text(l10n.comumErro('$erro'))),", 'SnackBar(content: Text(fraseDoToque)),'),
    ('aviso: a primeira cifra passa a avisar', AV,
     '    case SituacaoDaGravacao.primeira || SituacaoDaGravacao.semCifra:\n      return false;',
     '    case SituacaoDaGravacao.primeira || SituacaoDaGravacao.semCifra:\n      frase = l10n.revisaoAvisoJaEmUso(titulo);\n      rotuloDoToque = null;\n      fraseDoToque = \'\';'),

    # ── a tela do histórico ──────────────────────────────────────────────────────────────────
    ('histórico: a mais velha vem primeiro', PG,
     'final reversa = historico.revisoes.reversed.toList();', 'final reversa = historico.revisoes.toList();'),
    ('histórico: some a etiqueta "em uso"', PG,
     'if (r.emUso) _Etiqueta(l10n.revisaoEmUso, destaque: true),', 'if (false) _Etiqueta(l10n.revisaoEmUso, destaque: true),'),
    ('histórico: some a etiqueta "fixada"', PG,
     'if (r.fixa) _Etiqueta(l10n.revisaoFixa),', 'if (false) _Etiqueta(l10n.revisaoFixa),'),
    ('histórico: some a etiqueta da banda pendente', PG,
     'if (r.pendente) _Etiqueta(l10n.revisaoPendente),', 'if (false) _Etiqueta(l10n.revisaoPendente),'),
    ('histórico: o autor em branco vira "por "', PG,
     '(r.autor == null || r.autor!.trim().isEmpty)', '(r.autor == null)'),
    ('histórico: sem data não diz "sem data"', PG,
     'if (data == null) return l10n.revisaoSemData;', "if (data == null) return '';"),
    ('histórico: some o rótulo do músico', PG,
     "if ((r.rotulo ?? '').isNotEmpty) Text(r.rotulo!),", "if (false) Text(r.rotulo!),"),
    ('histórico: a em uso passa a oferecer "usar esta"', PG,
     'if (!r.emUso)\n            PopupMenuItem<_Acao>(\n              value: _Acao.usar,',
     'if (true)\n            PopupMenuItem<_Acao>(\n              value: _Acao.usar,'),
    ('histórico: oferece comparar sem revisão em uso', PG,
     'if (!r.emUso && historico.emUso != null)', 'if (!r.emUso)'),
    ('histórico: fixar e soltar trocados no menu', PG,
     'value: r.fixa ? _Acao.soltar : _Acao.fixar,', 'value: r.fixa ? _Acao.fixar : _Acao.soltar,'),
    ('histórico: fixar manda o flag ao contrário', PG,
     '_Acao.fixar => _fixar(r.rev, fixa: true),', '_Acao.fixar => _fixar(r.rev, fixa: false),'),
    ('histórico: o apagar fica sempre habilitado', PG,
     'enabled: podeApagar,', 'enabled: true,'),
    ('histórico: a fixa passa a poder ser apagada', PG,
     'final podeApagar = !r.emUso && !r.fixa;', 'final podeApagar = !r.emUso;'),
    ('histórico: a em uso passa a poder ser apagada', PG,
     'final podeApagar = !r.emUso && !r.fixa;', 'final podeApagar = !r.fixa;'),
    ('histórico: o motivo de não apagar é o trocado', PG,
     '                      r.emUso\n                          ? l10n.revisaoNaoApagaEmUso\n                          : l10n.revisaoNaoApagaFixa,',
     '                      r.emUso\n                          ? l10n.revisaoNaoApagaFixa\n                          : l10n.revisaoNaoApagaEmUso,'),
    ('histórico: apaga sem esperar a confirmação', PG,
     'if (confirmou != true || !mounted) return;', 'if (!mounted) return;'),
    ('histórico: comparar lê a em uso como a de depois', PG,
     'antes: antes,\n          depois: depois,', 'antes: depois,\n          depois: antes,'),
    ('histórico: sair da comparação já usa a revisão', PG,
     'if (usar == true && mounted) await _usar(revisao.rev);', 'if (mounted) await _usar(revisao.rev);'),
    ('histórico: usar pede a revisão errada', PG,
     'widget.usar(baseDir: bibliotecaDir(), id: widget.obraId, rev: rev),', "widget.usar(baseDir: bibliotecaDir(), id: widget.obraId, rev: ''),"),
    ('histórico: a falha de uma operação não aparece', PG,
     "_dizer(l10n.comumErro('$erro'));\n    }\n  }\n\n  Future<void> _usar",
     "_dizer('');\n    }\n  }\n\n  Future<void> _usar"),
    ('histórico: a contagem troca o limite pelo número', PG,
     'l10n.revisaoContagem(historico.revisoes.length, historico.limite)',
     'l10n.revisaoContagem(historico.limite, historico.revisoes.length)'),
    ('histórico: sem revisões mostra "0 de 20"', PG,
     'if (historico.revisoes.isNotEmpty)\n            Text(', 'if (true)\n            Text('),
    ('histórico: o arquivo ganha o nome da colada', PG,
     'OrigemDaCifra.arquivo => l10n.revisaoOrigemArquivo,', 'OrigemDaCifra.arquivo => l10n.revisaoOrigemColada,'),
    ('histórico: o botão da comparação não usa', PG,
     'onPressed: () => Navigator.of(context).pop(true),\n                child: Text(l10n.revisaoUsar),',
     'onPressed: () => Navigator.of(context).pop(false),\n                child: Text(l10n.revisaoUsar),'),
    ('histórico: o diálogo de apagar confirma com "não"', PG,
     'onPressed: () => Navigator.of(context).pop(true),\n            child: Text(l10n.revisaoApagar),',
     'onPressed: () => Navigator.of(context).pop(false),\n            child: Text(l10n.revisaoApagar),'),
    ('histórico: a legenda ignora a igualdade', PG,
     'semDiferenca(linhas)\n                      ? l10n.revisaoSemDiferenca',
     '!semDiferenca(linhas)\n                      ? l10n.revisaoSemDiferenca'),
    ('histórico: a linha que sai ganha o sinal de entrar', PG,
     "TipoDeLinha.saiu => '− ',", "TipoDeLinha.saiu => '+ ',"),

    # ── a biblioteca: colar sobre obra que existe, gerar da gravação, o item do menu ────────
    ('biblioteca: colar sobre obra existente cai na frase e na oferta', LB,
     '      if (avisou) return;\n', ''),
    ('biblioteca: obra que já existia ganha a oferta da banda', LB,
     '      if (!nova) {\n        // A obra já existia', '      if (false) {\n        // A obra já existia'),
    ('biblioteca: o aviso do colar usa a ponte de verdade', LB,
     '            aoMudar: _recarregarSeMontada,\n            usar: widget.usarRevisao,\n          );',
     '            aoMudar: _recarregarSeMontada,\n          );'),
    ('biblioteca: o aviso da gerada usa a ponte de verdade', LB,
     '        aoMudar: _recarregarSeMontada,\n        usar: widget.usarRevisao,\n      )) {',
     '        aoMudar: _recarregarSeMontada,\n      )) {'),
    ('biblioteca: o aviso do colar leva a obra errada', LB,
     '            id: id,\n            titulo: nome,\n            aoMudar: _recarregarSeMontada,',
     "            id: '',\n            titulo: nome,\n            aoMudar: _recarregarSeMontada,"),
    ('biblioteca: gerar da gravação não avisa o ao lado', LB,
     '      if (!mostrarAvisoDaGravacao(\n        context,\n        resultado: resultado,\n        id: obra.id,',
     '      if (true ||\n          !mostrarAvisoDaGravacao(\n        context,\n        resultado: resultado,\n        id: obra.id,'),
    ('biblioteca: sem gravação diz que não há análise', LB,
     'gerada.motivo == SemCifraDaGravacao.semGravacao', 'gerada.motivo == SemCifraDaGravacao.semAnalise'),
    ('biblioteca: o histórico aparece em obra sem cifra', LB,
     "if (musica.sections > 0)\n          PopupMenuItem<String>(\n            value: 'historico',",
     "if (true)\n          PopupMenuItem<String>(\n            value: 'historico',"),
    ('biblioteca: o histórico abre a obra errada', LB,
     '          obraId: obra.id,\n          titulo: obra.titulo.isNotEmpty ? obra.titulo : obra.title,\n          listar:',
     "          obraId: '',\n          titulo: obra.titulo.isNotEmpty ? obra.titulo : obra.title,\n          listar:"),
    ('biblioteca: voltar do histórico não recarrega a lista', LB,
     '          listar: widget.listarRevisoes,\n        ),\n      ),\n    );\n    await _recarregarSeMontada();',
     '          listar: widget.listarRevisoes,\n        ),\n      ),\n    );'),
    ('biblioteca: o toque do aviso não recarrega a biblioteca', LB,
     '    if (mounted) await _recarregar();\n  }\n\n  Future<void> _recarregar',
     '    if (mounted) {}\n  }\n\n  Future<void> _recarregar'),

    # ── a importação de áudio: a cifra gerada que fica ao lado ──────────────────────────────
    ('áudio: a gerada que ficou ao lado não é lembrada', AU,
     'if (aviso.situacao == SituacaoDaGravacao.aoLado) aoLado = aviso.alvo;',
     'if (false) aoLado = aviso.alvo;'),
    ('áudio: o toque usa outra revisão', AU,
     'if (aviso.situacao == SituacaoDaGravacao.aoLado) aoLado = aviso.alvo;',
     "if (aviso.situacao == SituacaoDaGravacao.aoLado) aoLado = 'x';"),
    ('áudio: usar a gerada não limpa o botão', AU,
     'setState(() => _geradaAoLado = null);', 'setState(() {});'),
    ('áudio: a gerada ao lado diz que foi salva na obra', AU,
     'if (_salvouCifra && _geradaAoLado == null)', 'if (_salvouCifra)'),
    ('áudio: o toque usa outra obra', AU,
     'await widget.usarRevisao(baseDir: bibliotecaDir(), id: obra.id, rev: rev);',
     "await widget.usarRevisao(baseDir: bibliotecaDir(), id: '', rev: rev);"),
    ('áudio: a falha de usar a gerada não aparece', AU,
     "        SnackBar(content: Text(l10n.comumErro('$erro'))),\n      );\n    }\n  }\n\n  Future<void> _importar",
     "        SnackBar(content: Text(l10n.revisaoUsandoGerada)),\n      );\n    }\n  }\n\n  Future<void> _importar"),
]


def preparar():
    ruins = []
    for nome, arq, velho, novo in MUT:
        n = (SRC / arq).read_text().count(velho)
        if n != 1:
            ruins.append((nome, n))
    if ruins:
        print('ÂNCORAS RUINS (nome, ocorrências):')
        for nome, n in ruins:
            print(f'  {n}  {nome}')
        sys.exit(3)
    print(f'âncoras: {len(MUT)} casam, uma vez cada')


def sha(b):
    return hashlib.sha256(b).hexdigest()


def rodar(testes):
    p = subprocess.run(['flutter', 'test', '--no-pub', *testes], cwd=APP, capture_output=True, text=True,
                       check=False)
    return p.returncode, p.stdout + p.stderr


def todos_os_testes():
    vistos = []
    for lista in TESTES.values():
        for t in lista:
            if t not in vistos:
                vistos.append(t)
    return vistos


preparar()
if '--ancoras' in sys.argv:
    sys.exit(0)

if '--compilar' in sys.argv:
    # Só o analisador, sem teste: lista as mutações que nem compilam (essas não provam nada).
    ruins = []
    for nome, arq, velho, novo in MUT:
        caminho = SRC / arq
        original = caminho.read_bytes()
        try:
            caminho.write_text(original.decode().replace(velho, novo, 1))
            p = subprocess.run(['flutter', 'analyze', '--no-pub'], cwd=APP, capture_output=True, text=True,
                               check=False)
        finally:
            caminho.write_bytes(original)
        assert sha(caminho.read_bytes()) == sha(original), 'restauração falhou ' + arq
        erros = [l.strip() for l in (p.stdout + p.stderr).splitlines() if l.strip().startswith('error')]
        if erros:
            ruins.append((nome, erros[0][:150]))
            print(f'NAO COMPILA {nome}: {erros[0][:150]}', flush=True)
    print(f'{len(MUT) - len(ruins)}/{len(MUT)} mutações compilam')
    sys.exit(1 if ruins else 0)

# linha de base: tem de passar inteira
rc, saida = rodar(todos_os_testes())
if rc != 0:
    print('BASE REPROVOU', saida[-2500:])
    sys.exit(2)
print('base: verde', flush=True)

SO = sys.argv[sys.argv.index('--so') + 1] if '--so' in sys.argv else ''
resultado = []
for nome, arq, velho, novo in MUT:
    if SO and SO not in nome:
        continue
    caminho = SRC / arq
    original = caminho.read_bytes()
    texto = original.decode()
    try:
        caminho.write_text(texto.replace(velho, novo, 1))
        rc, saida = rodar(TESTES[arq])
    finally:
        caminho.write_bytes(original)
    assert sha(caminho.read_bytes()) == sha(original), 'restauração falhou ' + arq
    # `flutter test` marca cada falha com `[E]`. Um arquivo que NÃO COMPILA aparece como `loading <arquivo> [E]`
    # (e depois "Some tests failed"), e isso NÃO é um teste que pegou a mutação: só conta asserção.
    reprovados = sorted(set(re.findall(r'^\d\d:\d\d \+\d+ -\d+: (.+?) \[E\]$', saida, re.MULTILINE)))
    if any(r.startswith('loading ') for r in reprovados) or re.search(r'Compilation failed|Failed to load', saida):
        resultado.append((nome, 'NAO COMPILOU', []))
        print(f'NAO COMPILOU {nome}', flush=True)
        continue
    resultado.append((nome, 'PEGOU' if rc != 0 and reprovados else 'ESCAPOU', reprovados))
    print(f'{resultado[-1][1]:8} {nome}  <- {len(reprovados)} teste(s)', flush=True)

# prova final: tudo restaurado e verde
rc, saida = rodar(todos_os_testes())
print('depois de restaurar:', 'verde' if rc == 0 else 'VERMELHO')
ruins = [r for r in resultado if r[1] != 'PEGOU']
print(f'{len(resultado) - len(ruins)}/{len(resultado)} mutações pegas; fora: {[r[0] for r in ruins]}')
sys.exit(1 if ruins or rc != 0 else 0)
