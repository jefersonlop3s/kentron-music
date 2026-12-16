#!/usr/bin/env python3
"""Prova no sentido negativo da restauração do Backup: o índice da biblioteca e as obras que abrem
(ADR-0040, fatia 5: N-22 e N-23).

Cada mutação desliga UMA regra — em `crates/kentron_ffi/src/backup.rs` (conferir que cada obra do
backup abre antes de escrever; recriar o `library.json` depois), em `bridge.rs` (o que a ponte leva
para a tela) ou em `crates/notation_bundle/src/bundle_store.rs` (ler e gravar o índice sem abrir as
obras) —, roda os testes e exige que ao menos um reprove **por asserção** (erro de compilação não
conta). O arquivo é restaurado byte a byte depois de cada rodada e conferido por hash; ao final a
suíte volta a ser verde.

    python3 tools/mutacoes_backup_e_indice.py              # a bateria inteira
    python3 tools/mutacoes_backup_e_indice.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_backup_e_indice.py --so indice  # só as que têm o texto no nome

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou a suíte verde.
Se uma regra mudar de forma, a âncora deixa de casar e o script acusa ("ÂNCORAS RUINS") em vez de
passar em silêncio: atualize a âncora junto com a regra.

O que esta bateria NÃO prova, de propósito:
- `caminho_seguro` na extração temporária da conferência de abertura: o caminho já passou por
  `caminho_seguro` na conferência (`conferir`), antes de qualquer extração; tirar a segunda chamada
  não muda nenhum resultado que um teste consiga produzir (defesa em profundidade);
- o apagamento da pasta temporária da conferência (higiene, não regra);
- a tela do Backup: ela tem a bateria própria, `tools/mutacoes_telas_da_cifra.py`.

Este script não importa nenhum outro: o esqueleto é o mesmo, copiado, para que mudar um não mude o
outro. Cada rodada tem o PRÓPRIO diretório temporário, apagado ao fim.
"""

import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FFI = RAIZ / 'crates' / 'kentron_ffi' / 'src'
CORE = RAIZ / 'crates' / 'notation_bundle' / 'src'
BK, BR, BS = FFI / 'backup.rs', FFI / 'bridge.rs', CORE / 'bundle_store.rs'

ARQUIVOS = {BK: 'backup.rs', BR: 'bridge.rs', BS: 'bundle_store.rs'}

MUT = [
    # ── a conferência de que cada obra do backup abre, antes de escrever (N-22) ──────────────
    ('conferencia: a abertura sempre aprova', BK,
     'if let Err(motivo) = a_obra_abriria(base_dir, zip, obra, entradas) {',
     'if let Err(motivo) = a_obra_abriria(base_dir, zip, obra, entradas).or(Ok::<(), String>(())) {'),
    ('conferencia: ignora o que o aparelho ja tem da obra', BK,
     '        if local.is_dir() {', '        if false && local.is_dir() {'),
    ('conferencia: ignora o que vem do backup', BK,
     'for entrada in entradas {', 'for entrada in entradas.iter().take(0) {'),
    ('a obra recusada e escrita assim mesmo', BK,
     '.is_some_and(|obra| resultado.recusadas.iter().any(|r| r.obra == obra))', '.is_some_and(|_| false)'),
    ('previa: nao confere a abertura', BK,
     '    if previa.corrompidos.is_empty() {', '    if false {'),
    ('previa: confere mesmo com arquivo corrompido', BK,
     '    if previa.corrompidos.is_empty() {', '    if true {'),
    ('previa: supoe todos os conflitos trocados', BK,
     '                previa.novos.iter().any(|n| n == caminho)\n            })?;',
     '                previa.novos.iter().any(|n| n == caminho)\n                    || previa.conflitos.iter().any(|c| c.caminho == caminho)\n            })?;'),
    # o que não é pasta de obra não passa pela conferência de obra
    ('audio do backup conta como pasta de obra', BK,
     '["audio", "stems", "setlists"]', '["zzz", "stems", "setlists"]'),
    ('stems contam como pasta de obra', BK,
     '["audio", "stems", "setlists"]', '["audio", "zzz", "setlists"]'),
    ('agenda conta como pasta de obra', BK,
     '["audio", "stems", "setlists"]', '["audio", "stems", "zzz"]'),

    # ── recriar o library.json (N-23) ────────────────────────────────────────────────────────
    ('indice: a restauracao nao recria o indice', BK,
     '    reindexar(base_dir, &mut resultado)?;', '    if false {\n        reindexar(base_dir, &mut resultado)?;\n    }'),
    ('indice: sem indice nao varre as pastas', BK,
     '    if existentes.is_none() {', '    if false {'),
    ('indice: perde os ids que o aparelho ja tinha', BK,
     'let mut ids: BTreeSet<String> = existentes.clone().unwrap_or_default().into_iter().collect();',
     'let mut ids: BTreeSet<String> = BTreeSet::new();'),
    ('indice: obra que nao abre entra no indice', BK,
     'match notation_bundle::bundle_store::load_bundle(&base_dir.join(&obra)) {', 'match Ok::<(), String>(()) {'),
    ('indice: as obras restauradas nao viram candidatas', BK,
     '        .filter_map(|c| obra_de(c))', '        .filter_map(|_| None::<&str>)'),
    ('indice: toda pasta vira candidata (sem exigir meta.json)', BK,
     'if entrada.path().join("meta.json").is_file()', 'if true'),
    ('indice: reescreve mesmo sem obra nova', BK,
     '    if existentes.is_some() && novas.is_empty() {', '    if false {'),
    ('indice: o resultado nao conta as indexadas', BK,
     'resultado.indexadas = novas;', 'resultado.indexadas = Vec::new();'),

    # ── o que a ponte leva para a tela ───────────────────────────────────────────────────────
    ('ponte: a previa nao leva as obras recusadas', BR,
     'obras_recusadas: previa.obras_recusadas.into_iter().map(Into::into).collect(),',
     'obras_recusadas: Vec::new(),'),
    ('ponte: o resultado nao leva as recusadas', BR,
     'recusadas: r.recusadas.into_iter().map(Into::into).collect(),', 'recusadas: Vec::new(),'),
    ('ponte: o resultado nao leva as indexadas', BR, 'indexadas: r.indexadas,', 'indexadas: Vec::new(),'),
    ('ponte: o resultado nao leva as fora do indice', BR,
     'fora_do_indice: r.fora_do_indice.into_iter().map(Into::into).collect(),', 'fora_do_indice: Vec::new(),'),
    ('ponte: o motivo some', BR, 'motivo: o.motivo,', 'motivo: String::new(),'),

    # ── ler e gravar o índice sem abrir as obras (núcleo) ────────────────────────────────────
    ('nucleo: indice ausente le como vazio', BS,
     '    let file: LibraryFile = parse_json(&dir.join(LIBRARY_FILE))?;\n    Ok(file.songs)',
     '    let file: LibraryFile = parse_json(&dir.join(LIBRARY_FILE)).unwrap_or(LibraryFile {\n        schema_version: SCHEMA_VERSION,\n        songs: Vec::new(),\n    });\n    Ok(file.songs)'),
    ('nucleo: gravar o indice nao cria a pasta', BS,
     '    fs::create_dir_all(dir).map_err(|source| StoreError::Io {\n        path: dir.to_path_buf(),\n        source,\n    })?;\n    let songs: std::collections::BTreeSet<String>',
     '    let songs: std::collections::BTreeSet<String>'),
    ('nucleo: gravar o indice sem ordenar nem tirar repetidos', BS,
     '    let songs: std::collections::BTreeSet<String> =\n        ids.into_iter().map(|id| id.as_str().to_owned()).collect();\n    let file = LibraryFile {\n        schema_version: SCHEMA_VERSION,\n        songs: songs.into_iter().collect(),\n    };',
     '    let songs: Vec<String> = ids.into_iter().map(|id| id.as_str().to_owned()).collect();\n    let file = LibraryFile {\n        schema_version: SCHEMA_VERSION,\n        songs,\n    };'),
]


def comandos(arq):
    ffi = ['cargo', 'test', '-p', 'kentron_ffi', '--lib', '--no-fail-fast', 'backup']
    core = ['cargo', 'test', '-p', 'notation_bundle', '--test', 'bundle_store_tests', '--no-fail-fast']
    return [core, ffi] if arq == BS else [ffi]


def preparar():
    ruins = []
    for nome, arq, velho, novo in MUT:
        n = arq.read_text().count(velho)
        # as três regras de pasta compartilham a âncora: cada uma conta uma vez no arquivo
        if n != 1:
            ruins.append((nome, n))
    if ruins:
        print('ÂNCORAS RUINS (nome, ocorrências):')
        for nome, n in ruins:
            print(f'  {n}  {nome}')
        sys.exit(3)
    print(f'âncoras: {len(MUT)} casam, uma vez cada')


def rodar(cmds):
    # Cada rodada tem o PRÓPRIO diretório temporário, apagado ao fim: os testes criam bibliotecas
    # e a conferência de abertura cria pastas temporárias; uma mutação que não limpa não pode
    # contaminar a rodada seguinte.
    tmp = tempfile.mkdtemp(prefix='mut-backup-')
    saida = ''
    rc = 0
    try:
        for cmd in cmds:
            p = subprocess.run(cmd, cwd=RAIZ, capture_output=True, text=True, check=False,
                               env={**os.environ, 'TMPDIR': tmp + '/'})
            saida += p.stdout + p.stderr
            rc = rc or p.returncode
        return rc, saida
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def sha(b):
    return hashlib.sha256(b).hexdigest()


preparar()
if '--ancoras' in sys.argv:
    sys.exit(0)

# linha de base: tem de passar inteira (os dois conjuntos de testes)
rc, saida = rodar([comandos(BK)[0], comandos(BS)[0]])
if rc != 0:
    print('BASE REPROVOU', saida[-2500:])
    sys.exit(2)
print('base: verde')

resultado = []
SO = sys.argv[sys.argv.index('--so') + 1] if '--so' in sys.argv else ''
for nome, arq, velho, novo in MUT:
    if SO and SO not in nome:
        continue
    original = arq.read_bytes()
    texto = original.decode()
    try:
        arq.write_text(texto.replace(velho, novo, 1))
        rc, saida = rodar(comandos(arq))
    finally:
        arq.write_bytes(original)
    assert sha(arq.read_bytes()) == sha(original), 'restauração falhou ' + ARQUIVOS[arq]
    if 'error[' in saida or 'could not compile' in saida:
        resultado.append((nome, 'NAO COMPILOU', []))
        print(f'NAO COMPILOU {nome}', flush=True)
        continue
    reprovados = sorted(set(re.findall(r'^test (\S+) \.\.\. FAILED', saida, re.MULTILINE)))
    resultado.append((nome, 'PEGOU' if rc != 0 and reprovados else 'ESCAPOU', reprovados))
    print(f'{resultado[-1][1]:8} {nome}  <- {len(reprovados)} teste(s): {", ".join(reprovados[:3])}', flush=True)

# prova final: tudo restaurado e verde
rc, saida = rodar([comandos(BK)[0], comandos(BS)[0]])
print('depois de restaurar:', 'verde' if rc == 0 else 'VERMELHO')
ruins = [r for r in resultado if r[1] != 'PEGOU']
print(f'{len(resultado) - len(ruins)}/{len(resultado)} mutações pegas; fora: {[r[0] for r in ruins]}')
sys.exit(1 if ruins or rc != 0 else 0)
