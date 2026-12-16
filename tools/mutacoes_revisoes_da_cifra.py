#!/usr/bin/env python3
"""Prova no sentido negativo do histórico de revisões da cifra (ADR-0040, fatia 1).

Cada mutação desliga UMA regra do histórico (`revisao.rs`, `bundle.rs`, `bundle_store.rs`),
roda a suíte inteira do crate `notation_bundle` e exige que ao menos um teste reprove **por
asserção** (erro de compilação não conta). O arquivo é restaurado byte a byte depois de cada
rodada e conferido por hash; ao final a suíte volta a ser verde.

    python3 tools/mutacoes_revisoes_da_cifra.py              # a bateria inteira
    python3 tools/mutacoes_revisoes_da_cifra.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_revisoes_da_cifra.py --so limite  # só as que têm o texto no nome

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou a suíte verde.
Se uma regra mudar de forma, a âncora deixa de casar e o script acusa ("ÂNCORAS RUINS") em vez
de passar em silêncio: atualize a âncora junto com a regra.

O que esta bateria NÃO prova, de propósito: a **ordem** de gravação (revisões → manifesto →
`song.cho`) e a escolha de gravar `song.cho` antes do manifesto numa obra nova. Trocar a ordem
não muda nenhum resultado sem um corte no meio da escrita, e o teste não corta a escrita. O que
se prova é a outra metade: a leitura se recupera do corte (mutações "a atual não passa para a
que o leitor via" e "song.cho estranho passa").
"""

import hashlib
import re
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SRC = RAIZ / 'crates' / 'notation_bundle' / 'src'
R, B, S = 'revisao.rs', 'bundle.rs', 'bundle_store.rs'

MUT = [
    # ── a identidade: o hash e o formato do identificador ─────────────────────
    ('hash: nibble alto errado', R, 'usize::from(byte >> 4)', 'usize::from(byte & 0x0f)'),
    ('hash: hex em maiúsculas', R,
     'hex.push(char::from(b"0123456789abcdef"[usize::from(byte & 0x0f)]));',
     'hex.push(char::from(b"0123456789ABCDEF"[usize::from(byte & 0x0f)]));'),
    ('rev_valida aceita tamanho menor', R, 'rev.len() == 64', 'rev.len() <= 64'),
    ('rev_valida aceita tamanho maior', R, 'rev.len() == 64', 'rev.len() >= 64'),
    ('rev_valida aceita fora do hex', R, "(b'a'..=b'f')", "(b'a'..=b'z')"),
    ('rev_valida aceita maiúsculas', R, 'b.is_ascii_digit() || (b', 'b.is_ascii_hexdigit() || (b'),
    ('origem desconhecida vira a primeira', R, '.find(|origem| origem.codigo() == codigo)', '.find(|_| true)'),
    ('código de origem trocado', R, 'Self::Gerada => "gerada",', 'Self::Gerada => "banda",'),
    # ── a revisão e o histórico reconstruído ──────────────────────────────────
    ('pai inválido é aceito', R, 'if !rev_valida(pai) {', 'if false && !rev_valida(pai) {'),
    ('a revisão pode ser o próprio pai', R, 'if pai.as_deref() == Some(rev.as_str()) {',
     'if false && pai.as_deref() == Some(rev.as_str()) {'),
    ('histórico aceita revisão repetida', R, 'if revisoes[..i].iter().any(|outra| outra.rev == revisao.rev) {',
     'if false && revisoes[..i].iter().any(|outra| outra.rev == revisao.rev) {'),
    ('histórico aceita ciclo', R, 'if let Some(rev) = ciclo_em(&revisoes) {',
     'if let Some(rev) = ciclo_em(&revisoes).filter(|_| false) {'),
    ('ciclo_em não acha a volta', R, 'if atual.rev == inicio.rev {', 'if false && atual.rev == inicio.rev {'),
    ('atual desconhecida é aceita', R, '(Some(rev), false) if revisoes.iter().any(|r| &r.rev == rev) => {}',
     '(Some(_), false) => {}'),
    ('revisões sem atual são aceitas', R, '(None, false) => return Err(BundleError::UnknownRevision(String::new())),',
     '(None, false) => {}'),
    # ── a gravação no histórico, o destino e a pendência ─────────────────────
    ('guardada move a atual', R, '        if destino == Destino::Atual {\n            self.atual = Some(rev);',
     '        if destino != Destino::Pendente {\n            self.atual = Some(rev);'),
    ('a recebida da banda não fica pendente', R, 'revisao.pendente = destino == Destino::Pendente;',
     'revisao.pendente = false;'),
    ('regravar a pendente não a decide', R,
     '            if destino == Destino::Atual {\n                existente.pendente = false;',
     '            if false {\n                existente.pendente = false;'),
    ('adotar não limpa a pendência', R, '        revisao.pendente = false;\n        self.atual = Some(rev.to_owned());',
     '        self.atual = Some(rev.to_owned());'),
    ('manter a minha não dá por decidida', R, '        revisao.pendente = false;\n        Ok(())',
     '        Ok(())'),
    # ── apagar e a retenção ───────────────────────────────────────────────────
    ('apagar deixa apagar a atual', R, 'if self.atual.as_deref() == Some(rev) || self.revisoes[posicao].fixa {',
     'if self.revisoes[posicao].fixa {'),
    ('apagar deixa apagar a fixa', R, 'if self.atual.as_deref() == Some(rev) || self.revisoes[posicao].fixa {',
     'if self.atual.as_deref() == Some(rev) {'),
    ('o limite deixa uma a menos', R, 'while self.revisoes.len() > LIMITE_DE_REVISOES {',
     'while self.revisoes.len() >= LIMITE_DE_REVISOES {'),
    ('o limite poda a fixa', R, 'Some(r.rev.as_str()) != atual && !r.fixa && !r.pendente',
     'Some(r.rev.as_str()) != atual && !r.pendente'),
    ('o limite poda a pendente', R, 'Some(r.rev.as_str()) != atual && !r.fixa && !r.pendente',
     'Some(r.rev.as_str()) != atual && !r.fixa'),
    ('o limite poda a atual', R, 'Some(r.rev.as_str()) != atual && !r.fixa && !r.pendente',
     '!r.fixa && !r.pendente'),
    ('o limite deixa de ser vinte', R, 'pub const LIMITE_DE_REVISOES: usize = 20;',
     'pub const LIMITE_DE_REVISOES: usize = 21;'),
    # ── SongBundle: a gravação única ──────────────────────────────────────────
    ('gravar o mesmo texto cria histórico', B, 'if hash_do_texto(&texto_atual) == rev {',
     'if false && hash_do_texto(&texto_atual) == rev {'),
    ('texto que já é revisão é recriado', B,
     'if self.historico.buscar(&rev).is_some() {\n            if dados.destino()',
     'if false && self.historico.buscar(&rev).is_some() {\n            if dados.destino()'),
    ('voltar por gravação não troca a música', B,
     'if dados.destino() == Destino::Atual {\n                self.historico.adotar(&rev)?;\n                self.song = song;',
     'if dados.destino() == Destino::Atual {\n                self.historico.adotar(&rev)?;'),
    ('o pai da primeira gravação não é a anterior', B, 'Some(anterior) => Some(anterior.rev().to_owned()),',
     'Some(_) => None,'),
    ('o pai das seguintes não é a em uso', B, 'None => self.historico.atual_rev().map(str::to_owned),',
     'None => None,'),
    ('gravar como atual não troca a música', B,
     '        if destino == Destino::Atual {\n            self.song = song;\n        }\n        Ok(ResultadoDaRevisao::Criada(rev))',
     '        let _ = song;\n        Ok(ResultadoDaRevisao::Criada(rev))'),
    ('a anterior não vira a em uso', B, 'self.historico.registrar(anterior, Destino::Atual);',
     'self.historico.registrar(anterior, Destino::Guardada);'),
    ('sem título passa na gravação', B,
     'map_err(BundleError::InvalidRevisionText)?;\n        match song.metadata.get("title") {\n            Some(title) if !title.trim().is_empty() => {}\n            _ => return Err(BundleError::MissingTitle),',
     'map_err(BundleError::InvalidRevisionText)?;\n        match song.metadata.get("title") {\n            Some(title) if !title.trim().is_empty() => {}\n            _ => {}'),
    ('com_song com histórico troca sem registrar', B, '        if self.historico.e_vazio() {\n            self.song = song;',
     '        if true {\n            self.song = song;'),
    ('sem título passa em com_song', B,
     '            _ => return Err(BundleError::MissingTitle),\n        }\n        if self.historico.e_vazio() {',
     '            _ => {}\n        }\n        if self.historico.e_vazio() {'),
    ('adotar a revisão não troca a música', B, '        self.historico.adotar(rev)?;\n        self.song = song;',
     '        self.historico.adotar(rev)?;\n        let _ = song;'),
    # ── a primeira cifra da obra e a cifra gerada ─────────────────────────────
    ('tem_cifra ignora a letra', B, '!linha.text.trim().is_empty() || !linha.chords.is_empty()',
     '!linha.chords.is_empty()'),
    ('tem_cifra ignora os acordes', B, '!linha.text.trim().is_empty() || !linha.chords.is_empty()',
     '!linha.text.trim().is_empty()'),
    ('a primeira cifra guarda uma anterior vazia', B,
     'if self.historico.e_vazio() && !song_tem_cifra(&self.song) {',
     'if false && self.historico.e_vazio() && !song_tem_cifra(&self.song) {'),
    ('texto sem cifra vira revisão', B, '            if !song_tem_cifra(&song) {\n                self.song = song;',
     '            if false && !song_tem_cifra(&song) {\n                self.song = song;'),
    ('a primeira cifra não vira a atual', B,
     '            self.historico.registrar(revisao, Destino::Atual);\n            self.song = song;\n            return Ok(ResultadoDaRevisao::Criada(rev));',
     '            self.historico.registrar(revisao, Destino::Guardada);\n            self.song = song;\n            return Ok(ResultadoDaRevisao::Criada(rev));'),
    ('a gerada numa obra sem cifra fica de lado', B, '        if !self.tem_cifra() {\n            return Destino::Atual;',
     '        if !self.tem_cifra() {\n            return Destino::Guardada;'),
    ('regerar não troca a gerada', B, 'Some(Origem::Gerada) => Destino::Atual,',
     'Some(Origem::Gerada) => Destino::Guardada,'),
    ('a gerada troca o trabalho do músico', B, '            _ => Destino::Guardada,',
     '            _ => Destino::Atual,'),
    # ── o ajuste dos dados da obra ────────────────────────────────────────────
    ('o ajuste de dados cria revisão em vez de trocar', B, '        if song.sections == self.song.sections {\n            let rev = hash_do_texto(&texto);',
     '        if false && song.sections == self.song.sections {\n            let rev = hash_do_texto(&texto);'),
    ('o ajuste de dados troca também a cifra que mudou', B, '        if song.sections == self.song.sections {\n            let rev = hash_do_texto(&texto);',
     '        if true {\n            let rev = hash_do_texto(&texto);'),
    ('o ajuste que repete uma revisão não a adota', B, '            if self.historico.buscar(&rev).is_some() {\n                self.historico.adotar(&rev)?;\n                self.song = song;',
     '            if false && self.historico.buscar(&rev).is_some() {\n                self.historico.adotar(&rev)?;\n                self.song = song;'),
    ('a fixa é trocada pelo ajuste', R, '        if self.revisoes[posicao].fixa {\n            return Err(BundleError::RevisionInUse(antiga));',
     '        if false && self.revisoes[posicao].fixa {\n            return Err(BundleError::RevisionInUse(antiga));'),
    ('trocar não confere se já é outra revisão', R, '        if self.buscar(&nova).is_some() {\n            return Err(BundleError::DuplicateRevision(nova));',
     '        if false && self.buscar(&nova).is_some() {\n            return Err(BundleError::DuplicateRevision(nova));'),
    ('trocar perde a origem', R, 'Revisao::nova(texto, base.pai.clone(), base.origem)?;',
     'Revisao::nova(texto, base.pai.clone(), Origem::Digitada)?;'),
    ('trocar perde o pai', R, 'Revisao::nova(texto, base.pai.clone(), base.origem)?;',
     'Revisao::nova(texto, None, base.origem)?;'),
    ('trocar perde a hora', R, '        trocada.em.clone_from(&base.em);\n', ''),
    ('trocar perde o autor', R, '        trocada.autor.clone_from(&base.autor);\n', ''),
    ('trocar perde o rótulo', R, '        trocada.rotulo.clone_from(&base.rotulo);\n', ''),
    ('os filhos ficam com o pai antigo', R, '                revisao.pai = Some(nova.clone());\n', '                let _ = &nova;\n'),
    ('a atual fica na identidade antiga', R, '        self.atual = Some(nova.clone());\n        Ok(nova)', '        Ok(nova)'),
    ('a troca no lugar ainda vale com o mesmo texto', R, '        if nova == antiga {\n            return Ok(nova);\n        }\n', ''),
    # ── a persistência: o que sai ─────────────────────────────────────────────
    ('manifesto sem histórico sai v4', S,
     'schema_version: if historico.e_vazio() {\n            SCHEMA_VERSION\n        } else {\n            SCHEMA_VERSION_COM_HISTORICO\n        },',
     'schema_version: SCHEMA_VERSION_COM_HISTORICO,'),
    ('manifesto com histórico sai v3', S,
     'schema_version: if historico.e_vazio() {\n            SCHEMA_VERSION\n        } else {\n            SCHEMA_VERSION_COM_HISTORICO\n        },',
     'schema_version: SCHEMA_VERSION,'),
    ('o manifesto não grava a atual', S, 'atual: historico.atual_rev().map(str::to_owned),', 'atual: None,'),
    ('o manifesto sem histórico leva o campo vazio', S,
     '    #[serde(default, skip_serializing_if = "Vec::is_empty")]\n    pub revisoes: Vec<RevisaoFile>,',
     '    #[serde(default)]\n    pub revisoes: Vec<RevisaoFile>,'),
    ('a fixa não vai ao manifesto', S, 'fixa: revisao.fixa(),', 'fixa: false,'),
    ('a pendência não vai ao manifesto', S, 'pendente: revisao.e_pendente(),', 'pendente: false,'),
    ('o texto da revisão não é gravado', S, 'write_file(&dir.join(&declarado), revisao.texto())?;',
     'let _ = &declarado;'),
    ('a revisão não é declarada em files', S, 'revisao.texto())?;\n            files.push(declarado);',
     'revisao.texto())?;'),
    ('a pasta das revisões não é escrita', S, 'if !historico.e_vazio() {', 'if false && !historico.e_vazio() {'),
    ('a revisão que saiu do histórico fica no disco', S, 'if historico.buscar(&rev).is_none() {',
     'if false && historico.buscar(&rev).is_none() {'),
    ('a limpeza apaga qualquer arquivo', S,
     'let Some(rev) = rev_do_nome(&caminho) else {\n            continue;\n        };',
     'let rev = String::new();'),
    ('nome sem hash vira revisão', S, '(rev_valida(rev) && caminho.is_file()).then(|| rev.to_owned())',
     'caminho.is_file().then(|| rev.to_owned())'),
    ('song.cho de obra existente não é regravado', S,
     '    if !obra_nova {\n        write_file(&dir.join(SONG_FILE), &cifra)?;\n    }',
     '    let _ = obra_nova;'),
    # ── a persistência: a leitura ─────────────────────────────────────────────
    ('a leitura do manifesto para em v3', S, 'parse_json_ate(&dir.join(MANIFEST_FILE), SCHEMA_VERSION_COM_HISTORICO)?;',
     'parse_json_ate(&dir.join(MANIFEST_FILE), SCHEMA_VERSION)?;'),
    ('sem degrau 3 para 4', S, '    (3, migrar_3_para_4),\n', ''),
    ('o inventário de revisões não é conferido', S, 'conferir_inventario_das_revisoes(dir, &declarado)?;',
     'let _ = &declarado;'),
    ('arquivo estranho em revisoes passa', S,
     'if !declarado(&format!("{REVISION_DIR}/{nome}")) && rev_do_nome(&caminho).is_none() {',
     'if false && !declarado(&format!("{REVISION_DIR}/{nome}")) && rev_do_nome(&caminho).is_none() {'),
    ('sobra bem-formada reprova a leitura', S, '&& rev_do_nome(&caminho).is_none() {',
     '|| rev_do_nome(&caminho).is_none() {'),
    ('revisoes/ não é classificada', S, 'if dir == REVISION_DIR {', 'if false && dir == REVISION_DIR {'),
    ('atual solta passa', S, 'if manifest.atual.is_some() {', 'if false && manifest.atual.is_some() {'),
    ('o hash do texto não é conferido', S, 'if hash_do_texto(&texto) != entrada.rev {',
     'if false && hash_do_texto(&texto) != entrada.rev {'),
    ('origem desconhecida passa', S, '.ok_or_else(|| integridade(&entrada.rev, "unknown origin"))?;',
     '.unwrap_or(Origem::Digitada);'),
    ('a fixa não volta da leitura', S, '            .fixada(entrada.fixa)\n', ''),
    ('a pendência não volta da leitura', S, '\n            .pendente(entrada.pendente);', ';'),
    ('o autor não volta da leitura', S, 'if let Some(autor) = &entrada.autor {',
     'if let Some(autor) = &entrada.autor.clone().filter(|_| false) {'),
    ('a data não volta da leitura', S, 'if let Some(em) = &entrada.em {',
     'if let Some(em) = &entrada.em.clone().filter(|_| false) {'),
    ('o rótulo não volta da leitura', S, 'if let Some(rotulo) = &entrada.rotulo {',
     'if let Some(rotulo) = &entrada.rotulo.clone().filter(|_| false) {'),
    ('a atual do manifesto não é conferida contra o song.cho', S,
     'if historico.atual_rev() != Some(lido.as_str()) {',
     'if false && historico.atual_rev() != Some(lido.as_str()) {'),
    ('song.cho estranho passa', S, 'if historico.buscar(&lido).is_none() {',
     'if false && historico.buscar(&lido).is_none() {'),
    ('a atual não passa para a que o leitor via', S, '        historico.adotar(&lido)?;', '        let _ = &lido;'),
    ('texto sem entrada passa (sem histórico)', S,
     '        if let Some(rev) = textos.keys().next() {\n            return Err(integridade(\n                rev,\n                "revision text declared without a manifest entry",\n            ));\n        }\n        return Ok(Historico::vazio());',
     '        return Ok(Historico::vazio());'),
    ('texto sem entrada passa (com histórico)', S,
     '        revisoes.push(revisao);\n    }\n    if let Some(rev) = textos.keys().next() {\n        return Err(integridade(\n            rev,\n            "revision text declared without a manifest entry",\n        ));\n    }',
     '        revisoes.push(revisao);\n    }'),
]

def preparar():
    ruins = []
    for nome, arq, velho, _ in MUT:
        n = (SRC / arq).read_text().count(velho)
        if n != 1:
            ruins.append((nome, n))
    if ruins:
        print('ÂNCORAS RUINS (nome, ocorrências):')
        for nome, n in ruins:
            print(f'  {n}  {nome}')
        sys.exit(2)
    print(f'âncoras: {len(MUT)} casam, uma vez cada')


def rodar():
    p = subprocess.run(['cargo', 'test', '-p', 'notation_bundle', '--no-fail-fast'], cwd=RAIZ,
                       capture_output=True, text=True, check=False)
    return p.returncode, p.stdout + p.stderr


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
