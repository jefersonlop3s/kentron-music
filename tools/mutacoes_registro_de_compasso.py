#!/usr/bin/env python3
"""Prova no sentido negativo do registro local das escolhas de compasso (opt-in, só neste aparelho).

Cada mutação desliga UMA regra — o registro vir desligado, valer a opção a cada gravação, não
repetir a mesma decisão (por música, por escolha e por "viu o motor"), acrescentar em vez de
sobrescrever, recusar escolha ou áudio vazios, nunca estourar, guardar a margem numérica, preservar as
outras chaves do ajustes.json, apagar de verdade, marcar se o músico viu o motor, registrar o resumo da
análise e nunca derrubar a geração da cifra —, roda os testes que a exercitam e exige que ao menos um
reprove **por asserção** (erro de compilação não conta). O arquivo é restaurado byte a byte depois de
cada rodada e conferido por hash; ao final os testes voltam a ser verdes.

    python3 tools/mutacoes_registro_de_compasso.py              # a bateria inteira
    python3 tools/mutacoes_registro_de_compasso.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_registro_de_compasso.py --so serde   # só as que têm o texto no nome

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou os testes verdes.
Se uma regra mudar de forma, a âncora deixa de casar e o script acusa em vez de passar em silêncio.

O que NÃO prova, de propósito: a aparência da seção em Ajustes, as traduções, e se o registro
**calibra** alguma coisa (nenhum código aqui lê o registro de volta: é só a coleta).
"""

import hashlib
import signal
import subprocess
import sys
from pathlib import Path

if __name__ != '__main__':
    raise SystemExit('mutacoes_registro_de_compasso.py é um programa: rode-o, não o importe')


def _parar(sinal, _quadro):
    # O SIGTERM comum mata o Python sem rodar o `finally` que restaura o fonte mutado.
    sys.exit(128 + sinal)


signal.signal(signal.SIGTERM, _parar)
signal.signal(signal.SIGINT, _parar)

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / 'apps' / 'kentron_app'

STAGE = APP / 'lib' / 'src' / 'stage'
REG = STAGE / 'registro_de_compasso.dart'
PAGINA = STAGE / 'audio_import_page.dart'
AJUSTES = STAGE / 'ajustes_page.dart'

T_REG = ('dart', ['flutter', 'test', '--no-pub', 'test/registro_de_compasso_test.dart'], APP)
T_PAG = ('dart', ['flutter', 'test', '--no-pub', 'test/audio_import_page_test.dart',
                  '--plain-name', 'alternativas do compasso'], APP)

# (nome, arquivo, âncora, troca, suíte)
MUT = [
    ('opt-in: sem arquivo de ajustes, vem ligado', REG,
     "final arquivo = arquivoDeAjustes(raiz: raiz);\n  if (!arquivo.existsSync()) return false;\n  try {\n    final json = jsonDecode(arquivo.readAsStringSync());\n    if (json is! Map<String, dynamic>) return false;\n    return json[chaveDoRegistroDeCompasso] == true;",
     "final arquivo = arquivoDeAjustes(raiz: raiz);\n  if (!arquivo.existsSync()) return true;\n  try {\n    final json = jsonDecode(arquivo.readAsStringSync());\n    if (json is! Map<String, dynamic>) return false;\n    return json[chaveDoRegistroDeCompasso] == true;", T_REG),
    ('opt-in: grava sem conferir a opção', REG,
     'if (!await carregarRegistroDeCompasso(raiz: raiz)) return false;', '', T_REG),
    ('opt-in: qualquer valor no ajustes liga', REG,
     'return json[chaveDoRegistroDeCompasso] == true;',
     'return json[chaveDoRegistroDeCompasso] != null;', T_REG),
    ('vazio: aceita escolha e áudio vazios', REG,
     'if (kIsWeb || audio.isEmpty || escolha.isEmpty) return false;',
     'if (kIsWeb) return false;', T_REG),
    ('dedupe: nunca repete a verificação', REG,
     'if (ultima is Map<String, dynamic> &&', 'if (false &&', T_REG),
    ('dedupe: ignora a música', REG,
     "ultima['audio'] == audio &&", 'true &&', T_REG),
    ('dedupe: ignora a escolha', REG,
     "ultima['escolha'] == escolha &&", 'true &&', T_REG),
    ('dedupe: ignora se viu o motor', REG,
     "ultima['viu_o_motor'] == viuOMotor) {", 'true) {', T_REG),
    ('arquivo: sobrescreve em vez de acrescentar', REG,
     'mode: FileMode.append,', 'mode: FileMode.write,', T_REG),
    ('disco: a falha estoura', REG,
     "} on Object {\n    return false;\n  }\n}\n\n/// Quantas escolhas",
     "} on Object {\n    rethrow;\n  }\n}\n\n/// Quantas escolhas", T_REG),
    ('ajustes: gravar a opção apaga as outras chaves', REG,
     'if (lido is Map<String, dynamic>) json = lido;',
     'if (lido is Map<String, dynamic>) json = <String, dynamic>{};', T_REG),
    ('linha: a margem numérica não vai', REG,
     "'margem': motor.margem,", "'margem': 0,", T_REG),
    ('linha: a margem da dobra não vai', REG,
     "'margem_dobra': motor.margemDobra,", "'margem_dobra': 0,", T_REG),
    ('linha: a confiança não vai', REG,
     "'confianca': motor.confianca,", "'confianca': 0,", T_REG),
    ('linha: as alternativas não vão', REG,
     "'alternativas': motor.alternativas,", "'alternativas': <String>[],", T_REG),
    ('linha: o hash do áudio não vai', REG,
     "'audio': audio,", "'audio': '',", T_REG),
    ('linha: não diz se viu o motor', REG,
     "'viu_o_motor': viuOMotor,", "'viu_o_motor': true,", T_REG),
    ('apagar: não apaga o arquivo', REG,
     'if (arquivo.existsSync()) arquivo.deleteSync();', '', T_REG),
    ('apagar: diz zero', REG,
     'final quantas = await contarEscolhasDeCompasso(raiz: raiz);',
     'final quantas = 0;', T_REG),
    ('tela de importação: nunca registra', PAGINA,
     'if (resumoVisto != null && escolhido != null) {',
     'if (resumoVisto != null && escolhido != null && escolhido.isEmpty) {', T_PAG),
    ('tela de importação: o chip não conta como "viu o motor"', PAGINA,
     '_escolheuVendoOMotor = nome != null;', '_escolheuVendoOMotor = false;', T_PAG),
    ('tela de importação: o seletor conta como "viu o motor"', PAGINA,
     '_compassoEscolhido = valor;\n            _escolheuVendoOMotor = false;',
     '_compassoEscolhido = valor;\n            _escolheuVendoOMotor = true;', T_PAG),
    ('tela de importação: a falha de registro derruba a geração', PAGINA,
     '.catchError((Object _) {', ".catchError((Object _) {\n              throw StateError('x');", T_PAG),
    ('Ajustes: ligar grava sempre desligado', AJUSTES,
     'await salvarRegistroDeCompasso(valor, raiz: widget.raiz);',
     'await salvarRegistroDeCompasso(false, raiz: widget.raiz);', T_REG),
    ('Ajustes: apagar só conta', AJUSTES,
     'await apagarEscolhasDeCompasso(raiz: widget.raiz);',
     'await contarEscolhasDeCompasso(raiz: widget.raiz);', T_REG),
]

ARGS = sys.argv[1:]
SO = ARGS[ARGS.index('--so') + 1] if '--so' in ARGS else None
if SO:
    MUT = [m for m in MUT if SO in m[0]]


def hash_de(caminho):
    return hashlib.sha256(caminho.read_bytes()).hexdigest()


def rodar(suite):
    _tipo, cmd, cwd = suite
    saida = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    return saida.returncode, saida.stdout + saida.stderr


def compilou_mas_reprovou(tipo, texto):
    erro_de_compilacao = ('Error:' in texto and 'lib/' in texto and 'Failed to load' in texto) or \
        'Compilation failed' in texto or 'Failed to load' in texto
    return 'Some tests failed' in texto and not erro_de_compilacao


ruins = [(n, a) for n, f, a, _t, _s in MUT if f.read_text(encoding='utf-8').count(a) != 1]
if ruins:
    for nome, ancora in ruins:
        print(f'ÂNCORAS RUINS: {nome}: {ancora[:60]!r}')
    sys.exit(2)
if '--ancoras' in ARGS:
    print(f'{len(MUT)}/{len(MUT)} âncoras casam')
    sys.exit(0)

SUITES = []
for m in MUT:
    if m[4] not in SUITES:
        SUITES.append(m[4])

for suite in SUITES:
    rc, _ = rodar(suite)
    if rc != 0:
        print(f'A BASE NÃO É VERDE ({suite[0]})')
        sys.exit(3)
print('base verde')

pegas, escapou = 0, []
for nome, arquivo, ancora, troca, suite in MUT:
    original = arquivo.read_bytes()
    antes = hash_de(arquivo)
    try:
        arquivo.write_text(original.decode('utf-8').replace(ancora, troca, 1), encoding='utf-8')
        rc, texto = rodar(suite)
    finally:
        arquivo.write_bytes(original)
    assert hash_de(arquivo) == antes, f'restauração falhou em {arquivo}'
    if rc != 0 and compilou_mas_reprovou(suite[0], texto):
        pegas += 1
        print(f'  pega: {nome}')
    else:
        escapou.append(nome)
        motivo = 'não compila' if rc != 0 else 'os testes passaram'
        print(f'  ESCAPOU ({motivo}): {nome}')

for suite in SUITES:
    rc, _ = rodar(suite)
    if rc != 0:
        print('DEPOIS DE RESTAURAR: NÃO VERDE')
        sys.exit(4)
print('depois de restaurar: verde')
print(f'{pegas}/{len(MUT)} mutações pegas; fora: {escapou}')
sys.exit(0 if not escapou else 1)
