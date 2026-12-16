#!/usr/bin/env python3
"""Prova no sentido negativo da cifra da banda pela ascendência, do lado Dart (ADR-0040, fatias 4 e 5).

Cada mutação desliga UMA regra — o que viaja (`hash`, `pai`), o que o aparelho faz com o que a banda
mandou, a decisão do músico, a oferta de enviar que segue a cifra em uso, a opção de aceitar sozinha
e o aviso do Backup —, roda os testes que a exercitam e exige que ao menos um reprove **por
asserção** (erro de compilação não conta). O arquivo é restaurado byte a byte depois de cada rodada
e conferido por hash; ao final os testes voltam a ser verdes.

    python3 tools/mutacoes_banda_pela_ascendencia_dart.py              # a bateria inteira
    python3 tools/mutacoes_banda_pela_ascendencia_dart.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_banda_pela_ascendencia_dart.py --compilar   # só confere que cada mutação compila
    python3 tools/mutacoes_banda_pela_ascendencia_dart.py --so oferta  # só as que têm o texto no nome

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou os testes verdes.
Se uma regra mudar de forma, a âncora deixa de casar e o script acusa ("ÂNCORAS RUINS") em vez de
passar em silêncio: atualize a âncora junto com a regra.

O que esta bateria NÃO prova, de propósito:
- as regras do núcleo e da ponte (que classe a cifra tem, o teto de pendentes, o autor): têm a bateria
  própria, `tools/mutacoes_banda_pela_ascendencia.py`;
- a aparência (cores, espaçamento) e as traduções: os testes olham o texto e a estrutura;
- o `persist: false` das barras (a barra ficar até o toque): nenhum teste espera 10 s de relógio.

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
    raise SystemExit('mutacoes_banda_pela_ascendencia_dart.py é um programa: rode-o, não o importe')


def _parar(sinal, _quadro):
    # O SIGTERM comum mata o Python sem rodar o `finally` que restaura o fonte mutado; assim
    # ele vira uma saída normal e o arquivo volta ao que era.
    sys.exit(128 + sinal)


signal.signal(signal.SIGTERM, _parar)
signal.signal(signal.SIGINT, _parar)

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / 'apps' / 'kentron_app'
SRC = APP / 'lib' / 'src' / 'stage'

CB, CR, CS, EB, AV, LB, AU, AC, AJ, BN, TB, BP = (
    'cifras_da_banda.dart', 'cifras_recebidas.dart', 'cifras_sincronizadas.dart', 'enviar_a_banda.dart',
    'aviso_da_cifra.dart', 'library_page.dart', 'audio_import_page.dart', 'aceitar_da_banda.dart',
    'ajustes_page.dart', 'banda_no_app.dart', 'transporte_da_banda.dart', 'backup_page.dart')

# Os testes de cada arquivo-fonte (relativos a apps/kentron_app).
TESTES = {
    CB: ['test/cifras_da_banda_test.dart', 'test/cifras_na_banda_test.dart'],
    CR: ['test/cifra_da_banda_pela_ascendencia_test.dart', 'test/cifras_recebidas_test.dart',
         'test/decisao_da_cifra_retida_test.dart', 'test/cifras_na_banda_test.dart'],
    CS: ['test/cifra_da_banda_pela_ascendencia_test.dart', 'test/decisao_da_cifra_retida_test.dart',
         'test/cifras_sincronizadas_test.dart', 'test/cifras_na_banda_test.dart'],
    EB: ['test/decidir_na_tela_test.dart', 'test/oferta_ao_salvar_test.dart'],
    AV: ['test/aviso_da_cifra_test.dart', 'test/library_page_revisoes_test.dart'],
    LB: ['test/library_page_revisoes_test.dart', 'test/oferta_ao_salvar_test.dart'],
    AU: ['test/audio_import_page_test.dart'],
    AC: ['test/ajustes_da_banda_test.dart'],
    AJ: ['test/ajustes_da_banda_test.dart'],
    BN: ['test/cifras_na_banda_test.dart'],
    TB: ['test/cifras_na_banda_test.dart', 'test/cifras_pela_ancora_test.dart'],
    BP: ['test/backup_page_test.dart', 'test/backup_real_test.dart'],
}

MUT = [
    # ── o que viaja: hash e pai (aditivos, só das obras, só com a forma de uma revisão) ─────────
    ('fio: hash maiusculo ou de tamanho errado vale', CB,
     "final RegExp _padraoDeRev = RegExp(r'^[0-9a-f]{64}$');",
     "final RegExp _padraoDeRev = RegExp(r'^.*$');"),
    ('fio: valor que nao e texto vale', CB,
     'rev is String && _padraoDeRev.hasMatch(rev) ? rev : null;', 'rev is String ? rev : null;'),
    ('fio: o envio nao leva o hash', CB,
     "    if (comConteudo && hash != null) 'hash': hash,\n", ''),
    ('fio: o envio nao leva o pai', CB,
     "    if (comConteudo && pai != null) 'pai': pai,\n", ''),
    ('fio: a lista tambem leva hash e pai', CB,
     "    if (comConteudo && hash != null) 'hash': hash,\n    if (comConteudo && pai != null) 'pai': pai,",
     "    if (hash != null) 'hash': hash,\n    if (pai != null) 'pai': pai,"),
    ('fio: o item pedido nao le o hash', CB, "        hash: revDeEnvio(bruto['hash']),\n", ''),
    ('fio: o item pedido nao le o pai', CB, "        pai: revDeEnvio(bruto['pai']),\n", ''),
    ('fio: o pedido de enviar nao leva o hash', CB,
     "    if (hash != null) 'hash': hash,\n    if (pai != null) 'pai': pai,\n  });",
     "    if (pai != null) 'pai': pai,\n  });"),
    ('fio: o pedido de enviar nao leva o pai', CB,
     "    if (hash != null) 'hash': hash,\n    if (pai != null) 'pai': pai,\n  });",
     "    if (hash != null) 'hash': hash,\n  });"),
    ('fio: a caixa nao guarda o hash', CB, '        hash: hashValido,\n', ''),
    ('fio: a caixa nao guarda o pai', CB, '        pai: paiValido,\n', ''),
    ('fio: o evento guarda hash e pai', CB,
     'final hashValido = tipo == TipoDeEnvio.obra ? revDeEnvio(hash) : null;',
     'final hashValido = revDeEnvio(hash);'),
    ('fio: a conversa nao passa o hash', CB, "          hash: revDeEnvio(json['hash']),\n", ''),
    ('fio: a conversa nao passa o pai', CB, "          pai: revDeEnvio(json['pai']),\n", ''),
    ('fio: o transporte nao leva o hash', TB, '          hash: hash,\n          pai: pai,\n        ),',
     '          pai: pai,\n        ),'),
    ('fio: o transporte nao leva o pai', TB, '          hash: hash,\n          pai: pai,\n        ),',
     '          hash: hash,\n        ),'),
    ('fio: o canal da caixa nao leva o hash', CS,
     '              conteudo: conteudo,\n              hash: hash,\n              pai: pai,',
     '              conteudo: conteudo,\n              pai: pai,'),
    ('fio: o canal da caixa nao leva o pai', CS,
     '              conteudo: conteudo,\n              hash: hash,\n              pai: pai,',
     '              conteudo: conteudo,\n              hash: hash,'),

    # ── o que o aparelho manda: a em uso e o pai dela ────────────────────────────────────────
    ('envio: manda sem hash', CS, '        hash = emUso;\n', ''),
    ('envio: manda sem pai', CS,
     '        pai = h.revisoes\n            .where((RevisaoDaCifra r) => r.rev == emUso)\n            .firstOrNull\n            ?.pai;\n',
     ''),
    ('envio: o pai e o da revisao errada', CS,
     '.where((RevisaoDaCifra r) => r.rev == emUso)', '.where((RevisaoDaCifra r) => r.rev != emUso)'),
    ('envio: historico que nao le derruba o envio', CS,
     '    } on Object {\n      hash = null;\n      pai = null;\n    }',
     '    } on Object {\n      rethrow;\n    }'),

    # ── o que o aparelho faz com o que a banda mandou ────────────────────────────────────────
    ('recebe: o autor nao e o do par', CR, '    autor: envio.autor,\n', "    autor: 'k-fixo',\n"),
    ('recebe: a ascendencia declarada nao chega', CR,
     '    hash: envio.hash,\n    pai: envio.pai,\n', ''),
    ('recebe: aceita sozinha mesmo com a opcao desligada', CR,
     'aceitarSozinha: await _aceitaSozinha());', 'aceitarSozinha: true);'),
    ('recebe: nunca aceita sozinha', CR,
     'aceitarSozinha: await _aceitaSozinha());', 'aceitarSozinha: false);'),
    ('recebe: opcao que nao le liga sozinha', CR,
     '      return await _aceitarAtualizacao();\n    } on Object {\n      return false;',
     '      return await _aceitarAtualizacao();\n    } on Object {\n      return true;'),
    ('recebe: a atualizacao nao fica retida', CR,
     '      ClasseDaRecebida.atualizacao ||\n      ClasseDaRecebida.outroCaminho => como(DestinoDoRecebido.retida),',
     '      ClasseDaRecebida.atualizacao ||\n      ClasseDaRecebida.outroCaminho => como(DestinoDoRecebido.igual),'),
    ('recebe: o ja tinha vira retida', CR,
     '      ClasseDaRecebida.jaTinha => como(DestinoDoRecebido.igual),',
     '      ClasseDaRecebida.jaTinha => como(DestinoDoRecebido.retida),'),
    ('recebe: a nova nao e nova', CR,
     '      ClasseDaRecebida.atualizadaSozinha => como(DestinoDoRecebido.nova),',
     '      ClasseDaRecebida.atualizadaSozinha => como(DestinoDoRecebido.retida),'),
    ('recebe: a classe nao chega a tela', CR, '      classe: r.classe,\n', ''),
    ('recebe: a revisao nao chega a tela', CR, '      rev: r.rev,\n', ''),
    ('recebe: o texto sem cifra vira nova', CR,
     "      ClasseDaRecebida.semCifra => como(\n        DestinoDoRecebido.recusada,\n        erro: 'o texto não tem cifra',\n      ),",
     "      ClasseDaRecebida.semCifra => como(DestinoDoRecebido.nova),"),

    # ── a decisão do músico ──────────────────────────────────────────────────────────────────
    ('usar: nao move a em uso', CR,
     '        await _usarRevisao(baseDir: diretorioBase, id: envio.id, rev: r.rev);\n        return const DecisaoAplicada(ResultadoDaTroca.trocada);',
     '        return const DecisaoAplicada(ResultadoDaTroca.trocada);'),
    ('usar: a que ja esta em uso nao diz que ja e igual', CR,
     '      case ClasseDaRecebida.jaTinha when r.emUso:', '      case ClasseDaRecebida.jaTinha when false:'),
    ('usar: sempre diz que ja e igual', CR,
     '      case ClasseDaRecebida.jaTinha when r.emUso:', '      case ClasseDaRecebida.jaTinha when true:'),
    ('usar: o texto sem cifra conta como trocado', CR,
     "        return const DecisaoAplicada.falhou('o texto não tem cifra');",
     '        return const DecisaoAplicada(ResultadoDaTroca.trocada);'),
    ('manter: nao grava a decisao', CR,
     '      await _manterRevisao(baseDir: diretorioBase, id: envio.id, rev: r.rev);', '      return;'),
    ('manter: grava mesmo a que ja estava decidida', CR,
     '    if (r.classe == ClasseDaRecebida.atualizacao ||\n        r.classe == ClasseDaRecebida.outroCaminho) {',
     '    if (true) {'),
    ('manter: nao confere o envio', CR,
     '    if (recusa != null) {\n      throw StateError', '    if (recusa != null && false) {\n      throw StateError'),
    ('manter: o evento tambem grava', CR,
     '    if (envio.tipo != TipoDeEnvio.obra) return;\n    final r = await _entregar',
     '    final r = await _entregar'),
    ('manter: a lista em memoria vale tambem para a obra', CS,
     '    if (r.envio.tipo == TipoDeEnvio.obra) {\n      await aplicador.manterDaBanda(r.envio);\n    } else {\n      _mantidas[chave] = r.envio.conteudo;\n    }',
     '    _mantidas[chave] = r.envio.conteudo;'),
    ('manter: o evento nao e lembrado', CS,
     '    } else {\n      _mantidas[chave] = r.envio.conteudo;\n    }\n    if (_retidas.remove(chave) != null) notifyListeners();',
     '    }\n    if (_retidas.remove(chave) != null) notifyListeners();'),
    ('manter: sai da lista antes de gravar', CS,
     '    final chave = _chaveDe(r.envio);\n    if (r.envio.tipo == TipoDeEnvio.obra) {\n      await aplicador.manterDaBanda(r.envio);',
     '    final chave = _chaveDe(r.envio);\n    _retidas.remove(chave);\n    if (r.envio.tipo == TipoDeEnvio.obra) {\n      await aplicador.manterDaBanda(r.envio);'),
    ('manter: a tela nao e avisada', CS,
     '    if (_retidas.remove(chave) != null) notifyListeners();\n  }\n\n  /// Anota o resultado',
     '    _retidas.remove(chave);\n  }\n\n  /// Anota o resultado'),

    # ── a tela da decisão ────────────────────────────────────────────────────────────────────
    ('tela: manter que falha diz que mantive', EB,
     '      } on Object {\n        frase = l10n.bandaDecidirFalhou;\n      }\n    case _Escolha.usarDaBanda:',
     '      } on Object {\n        frase = l10n.bandaDecidirMantida;\n      }\n    case _Escolha.usarDaBanda:'),
    ('tela: manter nao espera a gravacao', EB, '        await cifras.manterMinha(r);', '        unawaited(cifras.manterMinha(r));'),
    ('tela: a obra trocada nao diz que a dela esta no historico', EB,
     '                ? l10n.bandaDecidirUsadaNoHistorico\n', '                ? l10n.bandaDecidirUsadaSemCopia\n'),
    ('tela: nao diz de onde a da banda partiu', EB,
     '      ClasseDaRecebida.atualizacao => l10n.bandaDecidirAtualizacao,\n', ''),
    ('tela: troca atualizacao por outro caminho', EB,
     '      ClasseDaRecebida.atualizacao => l10n.bandaDecidirAtualizacao,',
     '      ClasseDaRecebida.atualizacao => l10n.bandaDecidirOutroCaminho,'),
    ('tela: troca outro caminho por atualizacao', EB,
     '      ClasseDaRecebida.outroCaminho => l10n.bandaDecidirOutroCaminho,',
     '      ClasseDaRecebida.outroCaminho => l10n.bandaDecidirAtualizacao,'),
    ('tela: a obra promete copia', EB,
     '                envio.tipo == TipoDeEnvio.obra\n                    ? l10n.bandaDecidirAvisoHistorico\n                    : l10n.bandaDecidirAviso,',
     '                l10n.bandaDecidirAviso,'),
    ('tela: o evento promete historico', EB,
     '                envio.tipo == TipoDeEnvio.obra\n                    ? l10n.bandaDecidirAvisoHistorico\n                    : l10n.bandaDecidirAviso,',
     '                l10n.bandaDecidirAvisoHistorico,'),

    # ── a oferta de enviar segue a cifra em uso ──────────────────────────────────────────────
    ('oferta: a troca no aviso nao oferece', AV,
     '  final oferecer =\n      cifras != null && aviso.situacao == SituacaoDaGravacao.trocada;',
     '  final oferecer =\n      cifras != null && aviso.situacao == SituacaoDaGravacao.trocada && false;'),
    ('oferta: o que ja estava em uso tambem oferece', AV,
     '  final oferecer =\n      cifras != null && aviso.situacao == SituacaoDaGravacao.trocada;',
     '  final oferecer =\n      cifras != null && aviso.situacao != SituacaoDaGravacao.aoLado;'),
    ('oferta: a gerada guardada ao lado tambem oferece', AV,
     '  final oferecer =\n      cifras != null && aviso.situacao == SituacaoDaGravacao.trocada;',
     '  final oferecer =\n      cifras != null && aviso.situacao != SituacaoDaGravacao.jaEmUso;'),
    ('oferta: usar a gerada ao lado nao oferece', AV,
     '                  if (cifras != null &&\n                      aviso.situacao == SituacaoDaGravacao.aoLado) {',
     '                  if (cifras != null &&\n                      aviso.situacao == SituacaoDaGravacao.aoLado &&\n                      false) {'),
    ('oferta: o botao do aviso envia outra obra', AV,
     '                botaoDaOfertaDeEnvio(\n                  mensageiro: mensageiro,\n                  l10n: l10n,\n                  cifras: cifras,\n                  id: id,',
     "                botaoDaOfertaDeEnvio(\n                  mensageiro: mensageiro,\n                  l10n: l10n,\n                  cifras: cifras,\n                  id: 'outra',"),
    ('oferta: obra que so tinha a gravacao fica sem oferta', LB,
     '        dizerEOferecerEnvio(\n          context,\n          CoreL10n.of(context).bibliotecaImportarFeito(nome),\n          id,\n        );\n        return;',
     '        ScaffoldMessenger.of(context).showSnackBar(\n          SnackBar(content: Text(CoreL10n.of(context).bibliotecaImportarFeito(nome))),\n        );\n        return;'),
    ('oferta: a primeira cifra gerada na biblioteca nao oferece', LB,
     '        if (avisoDaGravacao(resultado).situacao ==\n            SituacaoDaGravacao.primeira) {',
     '        if (false) {'),
    ('oferta: toda cifra gerada na biblioteca oferece', LB,
     '        if (avisoDaGravacao(resultado).situacao ==\n            SituacaoDaGravacao.primeira) {',
     '        if (true) {'),
    ('oferta: a gerada que ficou em uso nao oferece (importacao de audio)', AU,
     '          emUsoNovo =\n              aviso.situacao == SituacaoDaGravacao.primeira ||\n              aviso.situacao == SituacaoDaGravacao.trocada;',
     '          emUsoNovo = false;'),
    ('oferta: a gerada ao lado oferece (importacao de audio)', AU,
     '          emUsoNovo =\n              aviso.situacao == SituacaoDaGravacao.primeira ||\n              aviso.situacao == SituacaoDaGravacao.trocada;',
     '          emUsoNovo = true;'),
    ('oferta: usar a gerada nao oferece (importacao de audio)', AU,
     '      dizerEOferecerEnvio(context, l10n.revisaoUsandoGerada, obra.id);',
     '      mensageiro.showSnackBar(\n        SnackBar(content: Text(l10n.revisaoUsandoGerada)),\n      );'),
    ('oferta: fora de uma banda a importacao de audio ganha barra', AU,
     '        oferecerEnvioDaEmUso(\n          context,', '        dizerEOferecerEnvio(\n          context,'),

    # ── a opção de aceitar sozinha ───────────────────────────────────────────────────────────
    ('opcao: o padrao e ligada', AC,
     "  if (!arquivo.existsSync()) return false;\n  try {\n    final json = jsonDecode(await arquivo.readAsString());\n    if (json is! Map<String, dynamic>) return false;",
     "  if (!arquivo.existsSync()) return true;\n  try {\n    final json = jsonDecode(await arquivo.readAsString());\n    if (json is! Map<String, dynamic>) return false;"),
    ('opcao: texto que nao e booleano liga', AC,
     '    return json[chaveDeAceitarAtualizacao] == true;', '    return json[chaveDeAceitarAtualizacao] != null;'),
    ('opcao: arquivo ilegivel liga', AC,
     '  } on Object {\n    return false;\n  }\n}', '  } on Object {\n    return true;\n  }\n}'),
    ('opcao: gravar apaga as outras chaves', AC,
     '      if (lido is Map<String, dynamic>) json = lido;', '      if (lido is Map<String, dynamic>) json = <String, dynamic>{};'),
    ('opcao: gravar nao grava', AC,
     '  await arquivo.writeAsString(const JsonEncoder.withIndent(\'  \').convert(json));',
     '  await arquivo.writeAsString(const JsonEncoder.withIndent(\'  \').convert(<String, dynamic>{}));'),
    ('opcao: a tela nao carrega o que esta gravado', AJ,
     '      if (mounted) setState(() => _aceitaAtualizacao = valor);', '      if (mounted) setState(() {});'),
    ('opcao: a tela nao grava', AJ,
     '      await widget.salvarAceitaAtualizacaoDaBanda(valor);', '      await Future<void>.value();'),
    ('opcao: a tela nao desfaz o interruptor quando nao grava', AJ,
     '      if (mounted) setState(() => _aceitaAtualizacao = anterior);', '      if (mounted) setState(() {});'),
    ('opcao: a tela nao avisa quando nao grava', AJ,
     "      mensageiro.showSnackBar(\n        SnackBar(content: Text('${l10n.ajustesBandaFalhou}: $erro')),\n      );\n    }\n  }\n\n  Future<void> _escolher(Locale? idioma)",
     "    }\n  }\n\n  Future<void> _escolher(Locale? idioma)"),
    ('opcao: o aparelho da banda nao usa a opcao', BN,
     '        aceitarAtualizacao: aceitarAtualizacaoDaBanda,\n', ''),

    # ── o aviso do Backup (fatia 5) ──────────────────────────────────────────────────────────
    ('backup: a previa nao diz as obras recusadas', BP,
     'previa.obrasRecusadas.isNotEmpty', 'false'),
    ('backup: o resultado nao diz as obras recusadas', BP,
     'if (r.recusadas.isNotEmpty) {', 'if (false) {'),
    ('backup: o resultado nao diz as fora do indice', BP,
     'if (r.foraDoIndice.isNotEmpty) {', 'if (false) {'),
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
