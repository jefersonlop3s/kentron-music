#!/usr/bin/env python3
"""Prova no sentido negativo das alternativas do compasso (o motor não decide, o músico escolhe).

Cada mutação desliga UMA regra — a ponte levar as `alternativas` do motor, o campo ser opcional ao
ler uma análise salva antes dele, a tela só oferecer escolha com duas ou mais, a escolha valer para a
geração da cifra, refazer a cifra já gerada, tocar de novo tirar a escolha, a frase da escolha só
valer para uma alternativa do motor —, roda os testes que a exercitam e exige que ao menos um reprove
**por asserção** (erro de compilação não conta). O arquivo é restaurado byte a byte depois de cada
rodada e conferido por hash; ao final os testes voltam a ser verdes.

    python3 tools/mutacoes_compasso_alternativas.py              # a bateria inteira
    python3 tools/mutacoes_compasso_alternativas.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_compasso_alternativas.py --so serde   # só as que têm o texto no nome

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou os testes verdes.
Se uma regra mudar de forma, a âncora deixa de casar e o script acusa em vez de passar em silêncio.

O que NÃO prova, de propósito: a aparência dos chips, as traduções, o motor (que alternativas ele
oferece: isso é do `mir_engine`) e a regeneração dos bindings (o gate do pré-push e o teste com a
ponte de verdade cobrem).
"""

import hashlib
import signal
import subprocess
import sys
from pathlib import Path

if __name__ != '__main__':
    raise SystemExit('mutacoes_compasso_alternativas.py é um programa: rode-o, não o importe')


def _parar(sinal, _quadro):
    # O SIGTERM comum mata o Python sem rodar o `finally` que restaura o fonte mutado.
    sys.exit(128 + sinal)


signal.signal(signal.SIGTERM, _parar)
signal.signal(signal.SIGINT, _parar)

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / 'apps' / 'kentron_app'
PONTE = RAIZ / 'crates' / 'kentron_ffi' / 'src' / 'bridge.rs'
PAGINA = APP / 'lib' / 'src' / 'stage' / 'audio_import_page.dart'

RUST = ('rust', ['cargo', 'test', '-p', 'kentron_ffi', '--lib', 'alternativas'], RAIZ)
DART = ('dart', ['flutter', 'test', '--no-pub', 'test/audio_import_page_test.dart',
                 '--plain-name', 'alternativas do compasso'], APP)

# (nome, arquivo, âncora, troca, suíte)
MUT = [
    ('ponte: as alternativas do motor não chegam', PONTE,
     'alternativas: compasso.leitura.alternativas.clone(),',
     'alternativas: Vec::new(),', RUST),
    ('serde: o campo deixa de ser opcional ao ler', PONTE,
     '    #[serde(default)]\n    pub alternativas: Vec<String>,',
     '    pub alternativas: Vec<String>,', RUST),
    ('tela: uma alternativa só já vira escolha', PAGINA,
     'final ofereceEscolha = alternativas.length >= 2;',
     'final ofereceEscolha = alternativas.length >= 1;', DART),
    ('tela: nunca oferece a escolha', PAGINA,
     'final ofereceEscolha = alternativas.length >= 2;',
     'final ofereceEscolha = false;', DART),
    ('tela: o cartão não mostra o empate', PAGINA,
     "? '${alternativas.join(' · ')}?'",
     '? l10n.audioImportNoReading', DART),
    ('escolha: não vale para a geração da cifra', PAGINA,
     '    setState(() => _compassoEscolhido = nome);\n    if (_cifra != null',
     '    setState(() {});\n    if (_cifra != null', DART),
    ('escolha: não refaz a cifra já gerada', PAGINA,
     'if (_cifra != null && !_gerandoCifra) {\n      unawaited(_gerarCifra());',
     'if (false) {\n      unawaited(_gerarCifra());', DART),
    ('escolha: tocar de novo não tira', PAGINA,
     'aoEscolherCompasso!(marcada ? nome : null)',
     'aoEscolherCompasso!(nome)', DART),
    ('escolha: o chip não fica marcado', PAGINA,
     'selected: compassoEscolhido == nome,',
     'selected: false,', DART),
    ('escolha: a frase vale para qualquer compasso do seletor', PAGINA,
     'alternativas.contains(compassoEscolhido))',
     'true)', DART),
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

for suite in (RUST, DART):
    if not any(m[4] is suite for m in MUT):
        continue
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

for suite in (RUST, DART):
    if any(m[4] is suite for m in MUT):
        rc, _ = rodar(suite)
        if rc != 0:
            print('DEPOIS DE RESTAURAR: NÃO VERDE')
            sys.exit(4)
print('depois de restaurar: verde')
print(f'{pegas}/{len(MUT)} mutações pegas; fora: {escapou}')
sys.exit(0 if not escapou else 1)
