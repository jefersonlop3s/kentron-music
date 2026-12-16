#!/usr/bin/env python3
"""Prova no sentido negativo de receber a cifra da banda pela ascendência (ADR-0040, fatia 4).

Cada mutação desliga UMA regra — no núcleo (`crates/notation_bundle/src/bundle.rs` e `revisao.rs`:
o que a cifra da banda é para a obra do músico, o teto de pendentes, a origem e o autor) ou na ponte
(`crates/kentron_ffi/src/revisoes.rs`: o que se valida, o que se grava e o que se devolve) —, roda os
testes e exige que ao menos um reprove **por asserção** (erro de compilação não conta). O arquivo é
restaurado byte a byte depois de cada rodada e conferido por hash; ao final a suíte volta a ser verde.

    python3 tools/mutacoes_banda_pela_ascendencia.py              # a bateria inteira
    python3 tools/mutacoes_banda_pela_ascendencia.py --ancoras    # só confere que as âncoras casam
    python3 tools/mutacoes_banda_pela_ascendencia.py --so teto    # só as que têm o texto no nome

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou a suíte verde.
Se uma regra mudar de forma, a âncora deixa de casar e o script acusa ("ÂNCORAS RUINS") em vez de
passar em silêncio: atualize a âncora junto com a regra.

O que esta bateria NÃO prova, de propósito:
- as telas, o aplicador e o transporte em Dart: têm a bateria própria
  (`tools/mutacoes_banda_pela_ascendencia_dart.py`);
- `Recebimento::rev()` (acessor): nenhuma regra, e os testes o usam em toda comparação;
- o destino `Atual` da primeira revisão da obra sem cifra (`NovaRevisao::nova(Origem::Banda, Destino::Atual)`):
  `gravar_revisao` registra a primeira cifra como a em uso e ignora o destino pedido, então trocá-lo não muda nada;
- a conferência do título dentro de `receber_da_banda`: `gravar_revisao` a repete e é por onde passa toda cifra nova;
  tirar a de cá não muda o resultado (um texto sem título nunca é a em uso, nem está no histórico);
- tirar `!= atual` da escolha de quem sai no teto (`limitar_pendentes`): a em uso nunca é pendente
  (`registrar` e `adotar` a despendenciam), então a guarda é redundante por invariante;
- a condição `e_vazio()` da primeira revisão da obra sem cifra: uma obra com histórico e sem cifra
  não existe (o histórico nasce de uma cifra), então nenhum teste consegue produzi-la.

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
CORE = RAIZ / 'crates' / 'notation_bundle' / 'src'
FFI = RAIZ / 'crates' / 'kentron_ffi' / 'src'
BU, RV, PT = CORE / 'bundle.rs', CORE / 'revisao.rs', FFI / 'revisoes.rs'

ARQUIVOS = {BU: 'bundle.rs', RV: 'revisao.rs', PT: 'revisoes.rs'}

MUT = [
    # ── o que a cifra da banda é para a obra do músico (núcleo) ──────────────────────────────
    ('classe: o hash declarado nao e conferido', BU,
     'dados.hash.as_deref().is_none_or(|h| h == rev)', 'true'),
    ('classe: o pai nao precisa ter a forma de uma revisao', BU,
     '.filter(|p| hash_confere && rev_valida(p) && *p != rev);',
     '.filter(|p| hash_confere && *p != rev);'),
    ('classe: o pai pode ser a propria revisao', BU,
     '.filter(|p| hash_confere && rev_valida(p) && *p != rev);',
     '.filter(|p| hash_confere && rev_valida(p));'),
    ('classe: o pai vale mesmo com hash que mente', BU,
     '.filter(|p| hash_confere && rev_valida(p) && *p != rev);',
     '.filter(|p| rev_valida(p) && *p != rev);'),
    ('classe: toda cifra com pai e atualizacao', BU,
     'let e_atualizacao = pai.as_deref() == Some(em_uso.as_str());',
     'let e_atualizacao = pai.is_some();'),
    ('classe: nenhuma e atualizacao', BU,
     'let e_atualizacao = pai.as_deref() == Some(em_uso.as_str());',
     'let e_atualizacao = false;'),
    ('classe: a em uso implicita nao conta', BU,
     'None => hash_do_texto(&chordpro::write(&self.song)),', 'None => String::new(),'),
    ('classe: a mesma da em uso nao e "ja tinha"', BU,
     '        if rev == em_uso {\n            return Ok(Recebimento::JaTinha(rev));\n        }',
     '        if false {\n            return Ok(Recebimento::JaTinha(rev));\n        }'),
    ('classe: nao olha o que ja esta no historico', BU,
     'if let Some(existente) = self.historico.buscar(&rev) {',
     'if let Some(existente) = self.historico.buscar(&rev).filter(|_| false) {'),
    ('classe: no historico vale o pai desta mensagem, nao o gravado', BU,
     'let parte_da_em_uso = existente.pai() == Some(em_uso.as_str());',
     'let parte_da_em_uso = pai.as_deref() == Some(em_uso.as_str());'),
    ('classe: a decidida volta a perguntar', BU,
     'return Ok(classe(!existente.e_pendente(), parte_da_em_uso));',
     'return Ok(classe(false, parte_da_em_uso));'),
    ('classe: a pendente conta como decidida', BU,
     'return Ok(classe(!existente.e_pendente(), parte_da_em_uso));',
     'return Ok(classe(true, parte_da_em_uso));'),
    # ── entrar em uso sozinha (ponto 5) ──────────────────────────────────────────────────────
    ('sozinha: vale para qualquer cifra, nao so a atualizacao', BU,
     'let sozinha = e_atualizacao && dados.aceitar_atualizacao;',
     'let sozinha = dados.aceitar_atualizacao;'),
    ('sozinha: a opcao desligada e ignorada', BU,
     'let sozinha = e_atualizacao && dados.aceitar_atualizacao;',
     'let sozinha = e_atualizacao;'),
    ('sozinha: a pendente nao fica pendente', BU,
     '        } else {\n            Destino::Pendente\n        };',
     '        } else {\n            Destino::Guardada\n        };'),
    # ── o que entra no histórico ─────────────────────────────────────────────────────────────
    ('historico: a origem da banda vira colada', BU,
     'gravacao_da_banda(NovaRevisao::nova(Origem::Banda, destino), &dados, pai);',
     'gravacao_da_banda(NovaRevisao::nova(Origem::Colada, destino), &dados, pai);'),
    ('historico: o autor da banda nao e gravado', BU,
     'let mut gravacao = base.com_autor(dados.autor.clone());',
     'let mut gravacao = base;'),
    ('historico: a data da banda nao e gravada', BU,
     'gravacao = gravacao.com_em(em.clone());', 'gravacao = gravacao.com_em(String::new());'),
    ('historico: sem pai declarado a revisao herda a em uso', BU,
     '        None => gravacao.sem_pai(),', '        None => gravacao,'),
    ('historico: a primeira da obra sem cifra vira "nova" mesmo sem cifra', BU,
     'ResultadoDaRevisao::SemCifra(rev) => Recebimento::SemCifra(rev),',
     'ResultadoDaRevisao::SemCifra(rev) => Recebimento::Nova(rev),'),
    ('historico: a cifra com historico vazio e tratada como obra sem cifra', BU,
     'a da banda é a primeira revisão.\n        if self.historico.e_vazio() && !song_tem_cifra(&self.song) {',
     'a da banda é a primeira revisão.\n        if self.historico.e_vazio() {'),
    # ── o teto de pendentes ──────────────────────────────────────────────────────────────────
    ('teto: nao limita as pendentes', BU,
     'self.historico.limitar_pendentes(LIMITE_DE_PENDENTES);',
     'let _ = LIMITE_DE_PENDENTES;'),
    ('teto: sai a mais nova, nao a mais antiga', RV,
     'let Some(posicao) = self.revisoes.iter().position(|r| {\n                r.pendente && !r.fixa && self.atual.as_deref() != Some(r.rev.as_str())\n            }) else {',
     'let Some(posicao) = self.revisoes.iter().rposition(|r| {\n                r.pendente && !r.fixa && self.atual.as_deref() != Some(r.rev.as_str())\n            }) else {'),
    ('teto: poda a fixa', RV,
     'r.pendente && !r.fixa && self.atual.as_deref() != Some(r.rev.as_str())',
     'r.pendente && self.atual.as_deref() != Some(r.rev.as_str())'),
    ('teto: poda a que ja foi decidida', RV,
     'r.pendente && !r.fixa && self.atual.as_deref() != Some(r.rev.as_str())',
     '!r.fixa && self.atual.as_deref() != Some(r.rev.as_str())'),
    ('teto: conta as decididas como pendentes', RV,
     'self.revisoes.iter().filter(|r| r.pendente).count()', 'self.revisoes.len()'),
    ('decidir: manter nao tira a pendencia', RV,
     '        revisao.pendente = false;\n        Ok(())', '        Ok(())'),
    ('nova revisao: com_pai nao desfaz o sem_pai', RV,
     '        self.sem_pai = false;', '        let _ = &self.sem_pai;'),
    ('nova revisao: sem_pai nao tira o pai', RV,
     '        let pai = if self.sem_pai {', '        let pai = if false {'),
    # ── a ponte ──────────────────────────────────────────────────────────────────────────────
    ('ponte: os escritores comuns aceitam a origem banda', PT,
     '        Some(OrigemDaCifra::Banda) => Err(\n            "a origem \\"banda\\" só vem da chave do par que mandou a cifra; use receber_cifra_da_banda"\n                .to_owned(),\n        ),\n',
     ''),
    ('ponte: autor vazio e aceito', PT,
     'if autor.is_empty() || autor.len() > MAIOR_AUTOR', 'if autor.len() > MAIOR_AUTOR'),
    ('ponte: autor comprido e aceito', PT,
     'if autor.is_empty() || autor.len() > MAIOR_AUTOR', 'if autor.is_empty()'),
    ('ponte: autor com caractere de controle e aceito', PT,
     ' || autor.chars().any(char::is_control) {', ' {'),
    ('ponte: o id da cifra da banda nao e guardado', PT,
     '    aceitar_atualizacao: bool,\n) -> Result<RecebidaDaBanda, String> {\n    let id = id_de_arquivo(&id)?;',
     '    aceitar_atualizacao: bool,\n) -> Result<RecebidaDaBanda, String> {\n    let id = id.trim().to_owned();'),
    ('ponte: o id de manter nao e guardado', PT,
     '    let id = id_de_arquivo(&id)?;\n    let path: &std::path::Path = base_dir.as_ref();\n    let mut bundle = obra_existente(path, &id)?;\n    bundle\n        .decidir_revisao(&rev)',
     '    let id = id.trim().to_owned();\n    let path: &std::path::Path = base_dir.as_ref();\n    let mut bundle = obra_existente(path, &id)?;\n    bundle\n        .decidir_revisao(&rev)'),
    ('ponte: a data da banda e a do aparelho que nao grava', PT,
     'em: Some(crate::backup::agora_utc()),', 'em: None,'),
    ('ponte: a opcao de aceitar sozinha nao chega ao nucleo', PT,
     '        hash,\n        aceitar_atualizacao,\n    };', '        hash,\n        aceitar_atualizacao: false,\n    };'),
    ('ponte: o pai declarado nao chega ao nucleo', PT,
     '        em: Some(crate::backup::agora_utc()),\n        pai,', '        em: Some(crate::backup::agora_utc()),\n        pai: None,'),
    ('ponte: o hash declarado nao chega ao nucleo', PT,
     '        pai,\n        hash,\n        aceitar_atualizacao,', '        pai,\n        hash: None,\n        aceitar_atualizacao,'),
    ('ponte: sempre regrava, mesmo sem mudar', PT,
     'if bundle.historico() != &antes {', 'if true {'),
    ('ponte: nunca grava', PT,
     'if bundle.historico() != &antes {', 'if false {'),
    ('ponte: a classe atualizacao sai como outro caminho', PT,
     'Recebimento::Atualizacao(rev) => (ClasseDaRecebida::Atualizacao, rev),',
     'Recebimento::Atualizacao(rev) => (ClasseDaRecebida::OutroCaminho, rev),'),
    ('ponte: a classe outro caminho sai como atualizacao', PT,
     'Recebimento::OutroCaminho(rev) => (ClasseDaRecebida::OutroCaminho, rev),',
     'Recebimento::OutroCaminho(rev) => (ClasseDaRecebida::Atualizacao, rev),'),
    ('ponte: a classe "ja tinha" sai como nova', PT,
     'Recebimento::JaTinha(rev) => (ClasseDaRecebida::JaTinha, rev),',
     'Recebimento::JaTinha(rev) => (ClasseDaRecebida::Nova, rev),'),
    ('ponte: a atualizada sozinha sai como atualizacao', PT,
     'Recebimento::AtualizadaSozinha(rev) => (ClasseDaRecebida::AtualizadaSozinha, rev),',
     'Recebimento::AtualizadaSozinha(rev) => (ClasseDaRecebida::Atualizacao, rev),'),
    ('ponte: a sem cifra sai como nova', PT,
     'Recebimento::SemCifra(rev) => (ClasseDaRecebida::SemCifra, rev),',
     'Recebimento::SemCifra(rev) => (ClasseDaRecebida::Nova, rev),'),
    ('ponte: em uso sempre falso', PT,
     '    let em_uso =\n        atual == Some(rev.as_str()) || (atual.is_none() && classe == ClasseDaRecebida::JaTinha);',
     '    let em_uso = false;'),
    ('ponte: em uso sempre verdadeiro', PT,
     '    let em_uso =\n        atual == Some(rev.as_str()) || (atual.is_none() && classe == ClasseDaRecebida::JaTinha);',
     '    let em_uso = true;'),
    ('ponte: obra antiga sem historico nao esta em uso', PT,
     ' || (atual.is_none() && classe == ClasseDaRecebida::JaTinha);', ';'),
    ('ponte: manter nao decide, adota', PT,
     '        .decidir_revisao(&rev)\n        .map_err(|e| format!("não foi possível manter',
     '        .adotar_revisao(&rev)\n        .map_err(|e| format!("não foi possível manter'),
    ('ponte: manter nao grava', PT,
     '    persistir(path, &id, &bundle, "erro ao salvar a obra")?;\n    Ok(historico_da_ponte(bundle.historico()))\n}\n\n#[cfg(test)]\nmod testes_da_banda',
     '    Ok(historico_da_ponte(bundle.historico()))\n}\n\n#[cfg(test)]\nmod testes_da_banda'),
]


def comandos():
    core = ['cargo', 'test', '-p', 'notation_bundle', '--test', 'revisoes_tests', '--no-fail-fast']
    ffi = ['cargo', 'test', '-p', 'kentron_ffi', '--lib', '--no-fail-fast', 'testes_da_banda']
    return [core, ffi]


def preparar():
    ruins = []
    for nome, arq, velho, novo in MUT:
        n = arq.read_text().count(velho)
        if n != 1:
            ruins.append((nome, n))
    if ruins:
        print('ÂNCORAS RUINS (nome, ocorrências):')
        for nome, n in ruins:
            print(f'  {n}  {nome}')
        sys.exit(3)
    print(f'âncoras: {len(MUT)} casam, uma vez cada')


def rodar(cmds):
    # Cada rodada tem o PRÓPRIO diretório temporário, apagado ao fim: os testes criam bibliotecas;
    # uma mutação que não limpa não pode contaminar a rodada seguinte.
    tmp = tempfile.mkdtemp(prefix='mut-banda-')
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

rc, saida = rodar(comandos())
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
        rc, saida = rodar(comandos())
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

rc, saida = rodar(comandos())
print('depois de restaurar:', 'verde' if rc == 0 else 'VERMELHO')
ruins = [r for r in resultado if r[1] != 'PEGOU']
print(f'{len(resultado) - len(ruins)}/{len(resultado)} mutações pegas; fora: {[r[0] for r in ruins]}')
sys.exit(1 if ruins or rc != 0 else 0)
