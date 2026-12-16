#!/usr/bin/env python3
"""Prova no sentido negativo dos escritores de cifra da ponte e da restauração do Backup (ADR-0040, fatia 2).

Cada mutação desliga UMA regra da ponte (`crates/kentron_ffi/src/revisoes.rs`, `bridge.rs`
e a de restaurar a obra inteira em `backup.rs`), roda os testes da biblioteca `kentron_ffi` e exige que ao menos um teste
reprove **por asserção** (erro de compilação não conta). O arquivo é restaurado byte a byte
depois de cada rodada e conferido por hash; ao final a suíte volta a ser verde.

    python3 tools/mutacoes_escritores_de_cifra.py              # a bateria inteira
    python3 tools/mutacoes_escritores_de_cifra.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_escritores_de_cifra.py --so origem  # só as que têm o texto no nome

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou a suíte verde.
Se uma regra mudar de forma, a âncora deixa de casar e o script acusa ("ÂNCORAS RUINS") em
vez de passar em silêncio: atualize a âncora junto com a regra.

O que esta bateria NÃO prova, de propósito:
- o campo `pendente` e o `autor` da lista: nenhum escritor da ponte na fatia 2 cria revisão
  pendente nem declara autor (a banda entra na fatia 4); trocar o mapeamento deles não muda
  nenhum resultado que um teste da ponte consiga produzir;
- o `rotulo`: nenhum escritor o declara ainda (é do editor, na fatia 3);
- a camada de baixo (o núcleo): ela tem a bateria própria, `tools/mutacoes_revisoes_da_cifra.py`.

Este script não importa nenhum outro: o esqueleto é o mesmo, copiado, para que mudar um não
mude o outro.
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
SRC = RAIZ / 'crates' / 'kentron_ffi' / 'src'
RV, BR, BK = 'revisoes.rs', 'bridge.rs', 'backup.rs'

GUARDA = 'let id = id_de_arquivo(&id)?;'
SEM_GUARDA = 'let id = id.trim().to_owned();'

MUT = [
    # ── a origem que o escritor grava ────────────────────────────────────────
    ('a origem anterior passa a se declarar', RV,
     'Some(OrigemDaCifra::Anterior) => Err(', 'Some(OrigemDaCifra::Anterior) if false => Err('),
    ('sem origem declarada vale sempre colada', RV, 'None => Ok(padrao),', 'None => Ok(Origem::Colada),'),
    ('origem banda vira colada ao gravar', RV, 'Self::Banda => Origem::Banda,', 'Self::Banda => Origem::Colada,'),
    ('origem banda vira colada ao listar', RV, 'Origem::Banda => Self::Banda,', 'Origem::Banda => Self::Colada,'),
    ('origem musicxml vira colada ao gravar', RV, 'Self::Musicxml => Origem::Musicxml,',
     'Self::Musicxml => Origem::Colada,'),
    ('origem musicxml vira colada ao listar', RV, 'Origem::Musicxml => Self::Musicxml,',
     'Origem::Musicxml => Self::Colada,'),
    ('origem arquivo vira colada ao gravar', RV, 'Self::Arquivo => Origem::Arquivo,',
     'Self::Arquivo => Origem::Colada,'),
    ('origem gerada vira digitada ao listar', RV, 'Origem::Gerada => Self::Gerada,',
     'Origem::Gerada => Self::Digitada,'),
    ('colar sem origem declarada vira arquivo', BR, 'origem_do_pedido(origem, Origem::Colada)?',
     'origem_do_pedido(origem, Origem::Arquivo)?'),
    ('o editor sem origem declarada vira colada', BR, 'origem_do_pedido(origem, Origem::Digitada)?',
     'origem_do_pedido(origem, Origem::Colada)?'),
    ('o MusicXML entra como colada', BR, 'gravar_a_cifra(path, &id, bundle, &cifra, Origem::Musicxml, None)',
     'gravar_a_cifra(path, &id, bundle, &cifra, Origem::Colada, None)'),
    ('a cifra da análise entra como digitada', BR, 'gravar_a_cifra(path, id, bundle, &cifra, Origem::Gerada, None)',
     'gravar_a_cifra(path, id, bundle, &cifra, Origem::Digitada, None)'),
    ('a hora da gravação não é registrada', RV,
     'NovaRevisao::nova(origem, destino).com_em(crate::backup::agora_utc())',
     'NovaRevisao::nova(origem, destino)'),

    # ── o destino: a gerada nunca troca trabalho humano ──────────────────────
    ('a gerada troca o trabalho do músico', RV, '        bundle.destino_da_gerada()', '        Destino::Atual'),
    ('o que não é gerado fica guardado ao lado', RV, '    } else {\n        Destino::Atual\n    }',
     '    } else {\n        Destino::Guardada\n    }'),

    # ── a obra nova nasce só com o título (a primeira cifra tem origem verdadeira) ──
    ('colar numa obra nova guarda o texto inteiro antes', BR,
     '        None => obra_nova_so_com_titulo(&song_id, titulo_da_cifra(&song))?,\n    };\n'
     '    gravar_a_cifra(path, &id, bundle, &chordpro, origem, None)',
     '        None => notation_bundle::bundle::SongBundle::new(song_id.clone(), song.clone())\n'
     '            .map_err(|e| format!("bundle inválido: {e}"))?,\n    };\n'
     '    gravar_a_cifra(path, &id, bundle, &chordpro, origem, None)'),
    ('o MusicXML numa obra nova guarda a música inteira antes', BR,
     '        None => obra_nova_so_com_titulo(&song_id, titulo_da_cifra(&song))?,\n    }\n    .com_musicxml(fonte);',
     '        None => notation_bundle::bundle::SongBundle::new(song_id.clone(), song.clone())\n'
     '            .map_err(|e| format!("bundle inválido: {e}"))?,\n    }\n    .com_musicxml(fonte);'),

    # ── o resultado que a tela lê ────────────────────────────────────────────
    ('repetida é dada como criada', RV,
     'ResultadoDaRevisao::Repetida(rev) => (EfeitoDaGravacao::Repetida, Some(rev)),',
     'ResultadoDaRevisao::Repetida(rev) => (EfeitoDaGravacao::Criada, Some(rev)),'),
    ('sem cifra é dada como criada', RV,
     'ResultadoDaRevisao::SemCifra(_) => (EfeitoDaGravacao::SemCifra, None),',
     'ResultadoDaRevisao::SemCifra(rev) => (EfeitoDaGravacao::Criada, Some(rev)),'),
    ('toda gravação diz que ficou em uso', RV, 'let em_uso = rev.is_some() && rev == em_uso_agora;',
     'let em_uso = rev.is_some();'),
    ('nunca há o que desfazer', RV, 'let rev_anterior = if em_uso && em_uso_antes != em_uso_agora {',
     'let rev_anterior = if false {'),
    ('há desfazer mesmo sem a em uso mudar', RV, 'let rev_anterior = if em_uso && em_uso_antes != em_uso_agora {',
     'let rev_anterior = if em_uso {'),
    ('o desfazer esquece a anterior que o núcleo criou', RV, '.and_then(|a| a.pai())', '.and_then(|_| None)'),
    ('a obra sempre tinha cifra', RV, 'let tinha_cifra = bundle.tem_cifra();', 'let tinha_cifra = true;'),
    ('o índice não é regravado', RV, 'notation_bundle::bundle_store::save_library(path, &library)',
     'Ok::<(), notation_bundle::bundle_store::StoreError>(())'),

    # ── a lista ──────────────────────────────────────────────────────────────
    ('toda revisão aparece em uso', RV, 'em_uso: em_uso.as_deref() == Some(r.rev()),', 'em_uso: true,'),
    ('a fixa não aparece fixa', RV, 'fixa: r.fixa(),', 'fixa: false,'),
    ('o limite mostrado é outro', RV, 'limite: u32::try_from(LIMITE_DE_REVISOES).unwrap_or(u32::MAX),',
     'limite: 0,'),

    # ── voltar, fixar e apagar ───────────────────────────────────────────────
    ('voltar não move a em uso', RV, '.adotar_revisao(&rev)', '.fixar_revisao(&rev, false)'),
    ('fixar inverte o pedido', RV, '.fixar_revisao(&rev, fixa)', '.fixar_revisao(&rev, !fixa)'),
    ('apagar não apaga', RV, '.apagar_revisao(&rev)', '.fixar_revisao(&rev, false)'),

    # ── editar a obra: dados × cifra ─────────────────────────────────────────
    ('todo ajuste vai pelos dados (a cifra nova some sem histórico)', BR,
     'if song.sections == bundle.song().sections {', 'if true {'),
    ('nenhum ajuste vai pelos dados (cada link vira revisão)', BR,
     'if song.sections == bundle.song().sections {', 'if false {'),
    ('o tom regerado da análise não marca gerada', BR, 'origem_da_troca = Origem::Gerada;',
     'origem_da_troca = Origem::Digitada;'),
    ('o tom transposto marca gerada', BR, 'let mut origem_da_troca = Origem::Digitada;',
     'let mut origem_da_troca = Origem::Gerada;'),
    ('o tom novo não vira a em uso', BR, 'NovaRevisao::nova(origem_da_troca, Destino::Atual)',
     'NovaRevisao::nova(origem_da_troca, Destino::Guardada)'),

    # ── restaurar uma obra com histórico: meta.json, song.cho e revisoes/* andam juntos ────────
    ('restaurar um arquivo da obra não leva os outros do histórico', BK,
     '            || arquivo_do_historico(caminho).is_some_and(|obra| obras_inteiras.contains(obra))',
     '            || false'),
    ('o meta.json não conta como do histórico', BK, 'resto == "meta.json" ||', 'false ||'),
    ('o song.cho não conta como do histórico', BK, 'resto == "song.cho" ||', 'false ||'),
    ('as revisões não contam como do histórico', BK, 'resto.starts_with("revisoes/")', 'false'),
    ('toda a pasta da obra conta como do histórico', BK,
     '(resto == "meta.json" || resto == "song.cho" || resto.starts_with("revisoes/")).then_some(obra)',
     'Some(obra)'),
    ('o histórico só do aparelho não conta', BK, '        base_dir.join(obra).join("revisoes").is_dir()\n            || manifesto',
     '        false\n            || manifesto'),
    ('o histórico só do backup não conta', BK,
     '                .any(|i| i.caminho.starts_with(&format!("{obra}/revisoes/")))',
     '                .any(|_| false)'),
    ('toda obra conta como com histórico', BK, '        .filter(|obra| com_historico(obra))',
     '        .filter(|_| true)'),
]

# o guard do `id` em cada função pública do histórico: sem ele, `../` alcança outra pasta
for nome, cabeca in [
    ('listar', 'pub fn listar_revisoes_da_cifra(base_dir: String, id: String) -> Result<HistoricoDaCifra, String> {\n    '),
    ('ler', 'pub fn ler_revisao_da_cifra(base_dir: String, id: String, rev: String) -> Result<String, String> {\n    '),
    ('voltar', 'pub fn usar_revisao_da_cifra(\n    base_dir: String,\n    id: String,\n    rev: String,\n) -> Result<HistoricoDaCifra, String> {\n    '),
    ('fixar', 'pub fn fixar_revisao_da_cifra(\n    base_dir: String,\n    id: String,\n    rev: String,\n    fixa: bool,\n) -> Result<HistoricoDaCifra, String> {\n    '),
    ('apagar', 'pub fn apagar_revisao_da_cifra(\n    base_dir: String,\n    id: String,\n    rev: String,\n) -> Result<HistoricoDaCifra, String> {\n    '),
]:
    MUT.append((f'{nome} sem o guard do id', RV, cabeca + GUARDA, cabeca + SEM_GUARDA))

# o guard do `id` nos escritores da ponte (cada um tem o seu contexto)
for nome, antes in [
    ('salvar_na_biblioteca', '    let id = id_de_arquivo(&id)?;\n    let origem = origem_do_pedido(origem, Origem::Colada)?;'),
    ('salvar_cifra_texto', '    let id = id_de_arquivo(&id)?;\n    let origem = origem_do_pedido(origem, Origem::Digitada)?;'),
]:
    MUT.append((f'{nome} sem o guard do id', BR, antes,
                antes.replace(GUARDA, SEM_GUARDA)))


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


def rodar():
    # Cada rodada tem o PRÓPRIO diretório temporário, apagado ao fim. Uma mutação que tira o guard do
    # `id` faz o escritor gravar FORA da biblioteca de teste (`$TMPDIR/escapa`); sem este isolamento o
    # resíduo ficaria no temporário da máquina e reprovaria o teste de contenção na rodada seguinte —
    # inclusive a de "depois de restaurar", que foi o que aconteceu na primeira execução desta bateria.
    tmp = tempfile.mkdtemp(prefix='mut-escritores-')
    try:
        p = subprocess.run(['cargo', 'test', '-p', 'kentron_ffi', '--lib', '--no-fail-fast'], cwd=RAIZ,
                           capture_output=True, text=True, check=False, env={**os.environ, 'TMPDIR': tmp + '/'})
        return p.returncode, p.stdout + p.stderr
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def sha(b):
    return hashlib.sha256(b).hexdigest()


preparar()
if '--ancoras' in sys.argv:
    sys.exit(0)

# linha de base: tem de passar inteira
rc, saida = rodar()
if rc != 0:
    print('BASE REPROVOU', saida[-2500:])
    sys.exit(2)
print('base: verde')

resultado = []
SO = sys.argv[sys.argv.index('--so') + 1] if '--so' in sys.argv else ''
for nome, arq, velho, novo in MUT:
    if SO and SO not in nome:
        continue
    caminho = SRC / arq
    original = caminho.read_bytes()
    texto = original.decode()
    try:
        caminho.write_text(texto.replace(velho, novo, 1))
        rc, saida = rodar()
    finally:
        caminho.write_bytes(original)
    assert sha(caminho.read_bytes()) == sha(original), 'restauração falhou ' + arq
    if 'error[' in saida or 'could not compile' in saida:
        resultado.append((nome, 'NAO COMPILOU', []))
        print(f'NAO COMPILOU {nome}', flush=True)
        continue
    reprovados = sorted(set(re.findall(r'^test (\S+) \.\.\. FAILED', saida, re.MULTILINE)))
    resultado.append((nome, 'PEGOU' if rc != 0 and reprovados else 'ESCAPOU', reprovados))
    print(f'{resultado[-1][1]:8} {nome}  <- {len(reprovados)} teste(s): {", ".join(reprovados[:3])}', flush=True)

# prova final: tudo restaurado e verde
rc, saida = rodar()
print('depois de restaurar:', 'verde' if rc == 0 else 'VERMELHO')
ruins = [r for r in resultado if r[1] != 'PEGOU']
print(f'{len(resultado) - len(ruins)}/{len(resultado)} mutações pegas; fora: {[r[0] for r in ruins]}')
sys.exit(1 if ruins or rc != 0 else 0)
