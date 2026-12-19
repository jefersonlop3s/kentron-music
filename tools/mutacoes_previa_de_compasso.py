#!/usr/bin/env python3
"""Prova no sentido negativo da prévia do compasso e do seletor de seis compassos.

Cada mutação desliga UMA regra — o click entrar na mistura, a grade usar o numerador do compasso
escolhido, a prévia começar no tempo 1, a conta da barra, recusar id fora da pasta, o botão de ouvir
existir, levar o andamento e o tempo 1 da análise, parar ao tocar de novo, voltar o botão quando a
prévia falha e o seletor oferecer 2/4, 5/4 e 12/8 —, roda os testes que a exercitam e exige que ao
menos um reprove **por asserção** (erro de compilação não conta). O arquivo é restaurado byte a byte
depois de cada rodada e conferido por hash; ao final os testes voltam a ser verdes.

    python3 tools/mutacoes_previa_de_compasso.py              # a bateria inteira
    python3 tools/mutacoes_previa_de_compasso.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_previa_de_compasso.py --so seletor # só as que têm o texto no nome

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou os testes verdes.

O que NÃO prova, de propósito: que o som saia no aparelho (o `just_audio` real), o limite de 30 s da
duração, e que 12/8 soe "certo" — só que a grade é a mesma conta de `forcar_compasso`.
"""

import hashlib
import signal
import subprocess
import sys
from pathlib import Path

if __name__ != '__main__':
    raise SystemExit('mutacoes_previa_de_compasso.py é um programa: rode-o, não o importe')


def _parar(sinal, _quadro):
    # O SIGTERM comum mata o Python sem rodar o `finally` que restaura o fonte mutado.
    sys.exit(128 + sinal)


signal.signal(signal.SIGTERM, _parar)
signal.signal(signal.SIGINT, _parar)

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / 'apps' / 'kentron_app'

PONTE = RAIZ / 'crates' / 'kentron_ffi' / 'src' / 'bridge.rs'
PAGINA = APP / 'lib' / 'src' / 'stage' / 'audio_import_page.dart'

T_RUST = ('rust', ['cargo', 'test', '-p', 'kentron_ffi', '--lib', 'previa'], RAIZ)
T_RUST_SEL = ('rust', ['cargo', 'test', '-p', 'kentron_ffi', '--lib', 'todo_compasso_do_seletor'], RAIZ)
T_DART = ('dart', ['flutter', 'test', '--no-pub', 'test/audio_import_page_test.dart',
                   '--plain-name', 'registro do par'], APP)

# (nome, arquivo, âncora, troca, suíte)
MUT = [
    ('prévia: o click não entra na mistura', PONTE,
     '(0.7 * m + 0.8 * click.get(i)', '(0.7 * m + 0.0 * click.get(i)', T_RUST),
    ('prévia: a grade ignora o numerador escolhido', PONTE,
     '        u32::from(numerador),\n        trecho.len() as f32 / taxa,',
     '        4,\n        trecho.len() as f32 / taxa,', T_RUST),
    ('prévia: não começa no tempo 1', PONTE,
     'let inicio = (inicio_s.max(0.0) * taxa) as usize;', 'let inicio = 0usize;', T_RUST),
    ('prévia: a conta da barra muda', PONTE,
     'let barra = (60.0 / bpm) * f32::from(numerador) * 4.0 / f32::from(denominador);',
     'let barra = (60.0 / bpm) * f32::from(numerador) * 2.0 / f32::from(denominador);', T_RUST),
    ('prévia: aceita id fora da pasta', PONTE,
     '    let id = id_de_arquivo(&id)?;\n    let (numerador, barra) = barra_do_compasso(&compasso, bpm)?;',
     '    let (numerador, barra) = barra_do_compasso(&compasso, bpm)?;', T_RUST),
    ('prévia: aceita início depois do fim', PONTE,
     'if inicio >= audio.amostras.len() {', 'if false && inicio >= audio.amostras.len() {', T_RUST),
    ('seletor (ponte): a grade forçada perde o time', PONTE,
     '        chordpro = com_time(chordpro, nome);', '        let _ = nome;', T_RUST_SEL),
    ('seletor: sem 12/8 na lista', PAGINA,
     "  '6/8',\n  '12/8',\n];", "  '6/8',\n];", T_DART),
    ('seletor: sem 5/4 na lista', PAGINA,
     "  '4/4',\n  '5/4',\n  '6/8',", "  '4/4',\n  '6/8',", T_DART),
    ('seletor: sem 2/4 na lista', PAGINA,
     "const List<String> compassosDoSeletor = <String>[\n  '2/4',", "const List<String> compassosDoSeletor = <String>[", T_DART),
    ('ouvir: sem o botão', PAGINA,
     'aoOuvirCompasso: kIsWeb ? null : _ouvirPrevia,', 'aoOuvirCompasso: null,', T_DART),
    ('ouvir: não leva o andamento da análise', PAGINA,
     '        bpm: resumo.bpm,', '        bpm: 0,', T_DART),
    ('ouvir: não leva o tempo 1 da análise', PAGINA,
     '        inicioS: resumo.compasso.inicioS,', '        inicioS: 0,', T_DART),
    ('ouvir: tocar de novo não para', PAGINA,
     '    if (_ouvindo == nome) {', '    if (false) {', T_DART),
    ('ouvir: a falha deixa o botão tocando', PAGINA,
     '      if (!mounted) return;\n      setState(() => _ouvindo = null);\n      mensageiro',
     '      if (!mounted) return;\n      mensageiro', T_DART),
    ('ouvir: a falha não é dita', PAGINA,
     '        SnackBar(content: Text(l10n.audioImportCompassoOuvirFalhou)),', '        const SnackBar(content: Text(\'\')),', T_DART),
    ('ouvir: ouvir escolhe o compasso', PAGINA,
     '    setState(() => _ouvindo = nome);\n    try {', '    setState(() => _ouvindo = nome);\n    _compassoEscolhido = nome;\n    try {', T_DART),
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
    if tipo == 'rust':
        return 'test result: FAILED' in texto and 'could not compile' not in texto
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
