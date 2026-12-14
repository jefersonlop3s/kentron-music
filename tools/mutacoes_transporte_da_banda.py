#!/usr/bin/env python3
"""Prova no sentido negativo da ponte e do transporte da banda (ADR-0037, fatia B).

Cada mutação desliga UMA regra de segurança em UM arquivo e roda a suíte que a exercita; exige
que ao menos um teste reprove **por asserção** (erro de compilação não conta). O arquivo é
restaurado byte a byte depois de cada rodada e conferido por hash; ao final a suíte volta a ser
verde.

    python3 tools/mutacoes_transporte_da_banda.py

Dois grupos:
  - Dart (`transporte_da_banda.dart`, `pareamento_da_banda.dart`): roda
    `flutter test test/banda_pareamento_test.dart test/transporte_da_banda_test.dart`, com a ponte
    real e soquetes no loopback;
  - Rust (`crates/kentron_ffi/src/banda.rs`, o adaptador): roda `cargo test -p kentron_ffi banda`.

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou as duas suítes
verdes. Se uma regra mudar de forma, a âncora deixa de casar e o script acusa ("ÂNCORA RUIM") em
vez de passar em silêncio: atualize a âncora junto com a regra.

Uma mutação pode trazer várias trocas (lista de pares); todas precisam casar uma vez só.
"""

import hashlib
import re
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / 'apps' / 'kentron_app'
DART = APP / 'lib' / 'src' / 'stage'
RUST = RAIZ / 'crates' / 'kentron_ffi' / 'src'
P, T, R = 'pareamento_da_banda.dart', 'transporte_da_banda.dart', 'banda.rs'

# (nome, grupo, arquivo, [(velho, novo), ...])
MUT = [
 # ---- pareamento (servidor e músico), Dart
 ('o servidor ignora o teto de conexões', 'dart', P,
  [('if (_fechado || _abertas.length >= _maximoDeConexoes) {', 'if (_fechado) {')]),
 ('o quadro gigante é aceito', 'dart', P,
  [('if (tamanho > quadroMaximo) {', 'if (false && tamanho > quadroMaximo) {')]),
 ('o pedido do músico que sumiu continua no band_link', 'dart', P,
  [('_host.recusar(pedido: pendente.pedido.id, agora: _agora());', 'null;')]),
 ('sem confirmação, o membro aprovado fica', 'dart', P,
  [('_host.remover(membro: espera.pedido.chave);', 'null;')]),
 ('a confirmação malformada vale', 'dart', P,
  [('if (ack.length != 3 || ack[0] != 1) {', 'if (false) {')]),
 ('aprovar não manda gravar o estado durável', 'dart', P,
  [('      await _persistir();\n      espera.quadros.enviar(resposta);', '      espera.quadros.enviar(resposta);')]),
 ('sair não manda gravar o estado durável', 'dart', P,
  [('        await _persistir();\n        quadros.enviar(resposta);', '        quadros.enviar(resposta);')]),
 ('a entrada não avisa a semente do transporte', 'dart', P,
  [('    _aoEntrar?.call(espera.pedido.chave, espera.socket.remoteAddress, portaUdp);\n', '')]),
 # ---- transporte da sessão, Dart
 ('semear aceita quem não é membro (e o próprio host)', 'dart', T,
  [('final ehMembro = _host.membros().any((m) => m.chave == membro && !m.ehHost);', 'final ehMembro = true;')]),
 ('semear aceita porta fora da faixa', 'dart', T,
  [('if (porta <= 0 || porta > 65535) return;', '')]),
 ('o líder não esquece o endereço de quem saiu da lista', 'dart', T,
  [('    _destinos.removeWhere((chave, _) => !naLista.contains(chave));\n', '')]),
 ('o líder entrega o que não abriu', 'dart', T,
  [('      recebido = _host.abrir(datagrama: datagrama.data);\n    } on Object {\n      _descartados += 1;\n      return;',
    '      recebido = _host.abrir(datagrama: datagrama.data);\n    } on Object {\n      _entregar(datagrama.data);\n      return;')]),
 ('o membro entrega o que não abriu', 'dart', T,
  [('      aberto = _receptor.abrir(datagrama: datagrama.data);\n    } on Object {\n      _descartados += 1;\n      return;',
    '      aberto = _receptor.abrir(datagrama: datagrama.data);\n    } on Object {\n      _entregar(datagrama.data);\n      return;')]),
 ('o membro nunca diz "olá" (nem ao abrir, nem depois)', 'dart', T,
  [('(_) => transporte.enviar(_ola),', '(_) {},'),
   ('    transporte.enviar(_ola);\n    return transporte;', '    return transporte;')]),
 # ---- o adaptador Rust
 ('o pedido sai com a chave do aparelho errada', 'rust', R,
  [('chave: hex(&p.chave),', 'chave: hex(&[0u8; 32]),')]),
 ('o hexadecimal aceita tamanho errado', 'rust', R,
  [('if bytes.len() != N * 2 {', 'if false && bytes.len() != N * 2 {')]),
 ('instante negativo vira positivo', 'rust', R,
  [('u64::try_from(agora).map_err(|_| "instante antes de 1970".to_string())', 'Ok(agora.unsigned_abs())')]),
 ('a resposta Aprovado não guarda a filiação', 'rust', R,
  [('Resposta::Aprovado(f) => {\n                *trava(&self.filiacao)? = Some(f);\n                TipoDeResposta::Aprovado',
    'Resposta::Aprovado(_) => {\n                TipoDeResposta::Aprovado')]),
 ('o cofre do aparelho guarda a chave pública no lugar do segredo', 'rust', R,
  [('pub fn para_o_cofre(&self) -> Vec<u8> {\n        self.inner.codificar()', 'pub fn para_o_cofre(&self) -> Vec<u8> {\n        self.inner.publica().to_vec()')]),
 ('o Debug do convite mostra o QR', 'rust', R,
  [('            .field("texto", &"<redigido>")', '            .field("texto", &self.texto)')]),
 ('o host devolve o membro errado ao abrir', 'rust', R,
  [('membro: hex(&r.membro),', 'membro: hex(&[0u8; 32]),')]),
]

DIRS = {'dart': DART, 'rust': RUST}


def rodar(grupo):
    if grupo == 'dart':
        cmd = ['flutter', 'test', 'test/banda_pareamento_test.dart', 'test/transporte_da_banda_test.dart']
        cwd = APP
    else:
        cmd = ['cargo', 'test', '-p', 'kentron_ffi', 'banda', '--no-fail-fast']
        cwd = RAIZ
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, check=False)
    return p.returncode, p.stdout + p.stderr


def reprovados(grupo, saida):
    if grupo == 'dart':
        # "00:03 +0 -1: <arquivo>: <teste> [E]"
        achados = re.findall(r'^\S+ \+\d+ -\d+: .*?: (.+?) \[E\]$', saida, re.MULTILINE)
        return sorted(set(achados))
    return sorted(set(re.findall(r'^test (\S+) \.\.\. FAILED', saida, re.MULTILINE)))


def nao_compilou(grupo, saida):
    if grupo == 'dart':
        return 'Failed to load' in saida or ('Error: ' in saida and ' [E]' not in saida)
    return 'error[' in saida or 'could not compile' in saida


def sha(b):
    return hashlib.sha256(b).hexdigest()


if '--ancoras' in sys.argv:
    # só confere que cada âncora casa uma vez (sem rodar suíte nenhuma)
    ruins = 0
    for nome, grupo, arq, trocas in MUT:
        texto = (DIRS[grupo] / arq).read_text()
        for velho, _ in trocas:
            if texto.count(velho) != 1:
                ruins += 1
                print('ÂNCORA RUIM', nome, texto.count(velho))
    print('âncoras:', 'ok' if not ruins else f'{ruins} ruim(ns)')
    sys.exit(1 if ruins else 0)

for g in ('dart', 'rust'):
    rc, saida = rodar(g)
    if rc != 0:
        print('BASE REPROVOU', g, saida[-2500:])
        sys.exit(2)
    print('base', g, ': verde', flush=True)

resultado = []
for nome, grupo, arq, trocas in MUT:
    caminho = DIRS[grupo] / arq
    original = caminho.read_bytes()
    texto = original.decode()
    ruim = [v for v, _ in trocas if texto.count(v) != 1]
    if ruim:
        print('ÂNCORA RUIM', nome, [texto.count(v) for v, _ in trocas], flush=True)
        resultado.append((nome, 'ANCORA', []))
        continue
    mutado = texto
    for velho, novo in trocas:
        mutado = mutado.replace(velho, novo, 1)
    try:
        caminho.write_text(mutado)
        rc, saida = rodar(grupo)
    finally:
        caminho.write_bytes(original)
    assert sha(caminho.read_bytes()) == sha(original), 'restauração falhou ' + arq
    if nao_compilou(grupo, saida):
        resultado.append((nome, 'NAO COMPILOU', []))
        print('NAO COMPILOU', nome, flush=True)
        continue
    falhos = reprovados(grupo, saida)
    resultado.append((nome, 'PEGOU' if rc != 0 and falhos else 'ESCAPOU', falhos))
    print(f'{resultado[-1][1]:8} [{grupo}] {nome}  <- {len(falhos)} teste(s): {"; ".join(falhos[:2])}', flush=True)

finais = [rodar(g)[0] for g in ('dart', 'rust')]
print('depois de restaurar:', 'verde' if not any(finais) else 'VERMELHO')
ruins = [r for r in resultado if r[1] != 'PEGOU']
print(f'{len(resultado) - len(ruins)}/{len(resultado)} mutações pegas; fora: {[r[0] for r in ruins]}')
sys.exit(1 if ruins or any(finais) else 0)
