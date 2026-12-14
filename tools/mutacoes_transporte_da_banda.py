#!/usr/bin/env python3
"""Prova no sentido negativo da ponte e do transporte da banda (ADR-0037, fatias B e D).

Cada mutação desliga UMA regra de segurança em UM arquivo e roda a suíte que a exercita; exige
que ao menos um teste reprove **por asserção** (erro de compilação não conta). O arquivo é
restaurado byte a byte depois de cada rodada e conferido por hash; ao final a suíte volta a ser
verde.

    python3 tools/mutacoes_transporte_da_banda.py              # os três grupos
    python3 tools/mutacoes_transporte_da_banda.py --grupo envio  # só um deles
    python3 tools/mutacoes_transporte_da_banda.py --so "duas vezes"  # só as de nome com esse trecho

Três grupos:
  - envio (`envio_udp.dart`, a fila que guarda o datagrama que o Windows adia): roda
    `flutter test test/envio_udp_test.dart`; o soquete é simulado, então a prova vale em
    qualquer sistema (a ligação da fila aos transportes só se exerce no Windows: ver o insight);
  - Dart (`transporte_da_banda.dart`, `pareamento_da_banda.dart`): roda
    `flutter test test/banda_pareamento_test.dart test/transporte_da_banda_test.dart
    test/banda_ancora_test.dart`, com a ponte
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
E = 'envio_udp.dart'

# (nome, grupo, arquivo, [(velho, novo), ...])
MUT = [
 # ---- pareamento (servidor e músico), Dart
 ('o servidor ignora o teto de conexões', 'dart', P,
  [('        _abertas.length >= _maximoDeConexoes ||\n', '')]),
 ('o teto por endereço não vale', 'dart', P,
  [('(_porEndereco[origem] ?? 0) >= _maximoPorEndereco) {', 'false) {')]),
 ('o contador por endereço nunca baixa', 'dart', P,
  [('final resto = (_porEndereco[origem] ?? 1) - 1;', 'final resto = (_porEndereco[origem] ?? 1);')]),
 ('o quadro gigante é aceito', 'dart', P,
  [('if (tamanho > quadroMaximo) {', 'if (false && tamanho > quadroMaximo) {')]),
 ('o pedido do músico que sumiu continua no band_link', 'dart', P,
  [('_host.recusar(pedido: pendente.pedido.id, agora: _agora());', 'null;')]),
 ('sem confirmação, o membro aprovado fica', 'dart', P,
  [('      _host.remover(membro: chave);\n      await _persistir();', '      await _persistir();')]),
 ('a confirmação de outro membro ou de tamanho errado vale', 'dart', P,
  [('      if (confirmacao.membro != espera.pedido.chave ||\n          confirmacao.claro.length != 2) {', '      if (false) {')]),
 ('a confirmação não é aberta pelo host (qualquer quadro vale)', 'dart', P,
  [('      final confirmacao = _host.abrir(datagrama: ack);', '      final confirmacao = RecebidoDoMembro(membro: espera.pedido.chave, claro: Uint8List.fromList(<int>[0, 0]), contador: 0);')]),
 ('aprovar não manda gravar o estado durável', 'dart', P,
  [('      await _persistir();\n      espera.quadros.enviar(resposta);', '      espera.quadros.enviar(resposta);')]),
 ('sair não manda gravar o estado durável', 'dart', P,
  [('        await _persistir();\n        quadros.enviar(resposta);', '        quadros.enviar(resposta);')]),
 ('a entrada não avisa a semente do transporte', 'dart', P,
  [('    _aoEntrar?.call(espera.pedido.chave, espera.socket.remoteAddress, portaUdp);\n', '')]),
 ('o pedido decidido por membro sem conexão deixa o aprovado na lista', 'dart', P,
  [('      if (aprovado) await _removerQuemNaoRecebeu(pedinte);', '')]),
 ('a decisão por membro ignora o pedido já decidido', 'dart', P,
  [('    if (espera.decidido) return false;\n    espera.decidido = true;\n    if (!aprovado) {', '    espera.decidido = true;\n    if (!aprovado) {')]),
 ('a decisão repetida de um pedido já decidido tira o membro da lista', 'dart', P,
  [('    if (espera.decidido) return false;\n    espera.decidido = true;\n    if (!aprovado) {', '    if (espera.decidido) {\n      if (aprovado) await _removerQuemNaoRecebeu(pedinte);\n      return false;\n    }\n    espera.decidido = true;\n    if (!aprovado) {')]),
 ('o líder aprova duas vezes o mesmo pedido', 'dart', P,
  [("    if (espera == null || espera.decidido) {\n      throw const ErroDePareamento(\n        'esse pedido não está mais esperando: peça para o músico escanear de novo',\n      );\n    }\n    espera.decidido = true;\n    final Uint8List resposta;",
    "    if (espera == null) {\n      throw const ErroDePareamento(\n        'esse pedido não está mais esperando: peça para o músico escanear de novo',\n      );\n    }\n    espera.decidido = true;\n    final Uint8List resposta;")]),
 ('o modo de cópia não é reconhecido', 'dart', P,
  [('if (m1.length == 1 && m1[0] == modoDeCopia) {', 'if (false) {')]),
 # ---- transporte da sessão, Dart
 ('semear aceita quem não é membro (e o próprio host)', 'dart', T,
  [('final ehMembro = _host.membros().any((m) => m.chave == membro && !m.ehHost);', 'final ehMembro = true;')]),
 ('semear aceita porta fora da faixa', 'dart', T,
  [('if (porta <= 0 || porta > 65535) return;', '')]),
 ('o líder não esquece o endereço de quem saiu da lista', 'dart', T,
  [('    _rotas.removeWhere((chave, _) => !naLista.contains(chave));\n', '')]),
 ('o líder entrega o que não abriu', 'dart', T,
  [('      r = _host.receber(datagrama: dados, agora: _agora());\n    } on Object {\n      _descartados += 1;\n      return;',
    '      r = _host.receber(datagrama: dados, agora: _agora());\n    } on Object {\n      _entregar(dados);\n      return;')]),
 ('o membro entrega o que não abriu', 'dart', T,
  [('      aberto = _receptor.abrir(datagrama: datagrama.data);\n    } on Object {\n      _descartados += 1;\n      return;',
    '      aberto = _receptor.abrir(datagrama: datagrama.data);\n    } on Object {\n      _entregar(datagrama.data);\n      return;')]),
 ('o membro nunca diz "olá" (nem ao abrir, nem depois)', 'dart', T,
  [('    if (_removido) return;\n    enviar(_ola);', '    if (_removido) return;'),
   ('    transporte.enviar(_ola);\n    if (portaDoFarol', '    if (portaDoFarol')]),
 ('o primeiro datagrama de um lugar novo já desvia o destino (A-12)', 'dart', T,
  [('    _candidato = _Destino(endereco, porta);\n    return false;', '    this.atual = _Destino(endereco, porta);\n    return true;')]),
 ('o datagrama do lugar de sempre não desfaz o candidato', 'dart', T,
  [('    if (atual.igual(endereco, porta)) {\n      _candidato = null;\n      return false;', '    if (atual.igual(endereco, porta)) {\n      return false;')]),
 ('o membro adota qualquer lugar sem o segundo datagrama (A-12 do lado do membro)', 'dart', T,
  [('_host.ver(datagrama.address, datagrama.port, preAprovado: preAprovado);', '_host.ver(datagrama.address, datagrama.port, preAprovado: true);')]),
 ('o ACK segue com o device que o membro escreveu (C-9)', 'dart', T,
  [("return jsonEncode(<String, dynamic>{...json, 'device': autor});", 'return texto;')]),
 ('o ACK não vai ao condutor membro', 'dart', T,
  [('    if (condutor == null || condutor == autor) return;', '    if (condutor == null || condutor == autor || autor.isNotEmpty) return;')]),
 ('a vigília nunca passa a condução adiante', 'dart', T,
  [('    if (_silencioDoCondutor.elapsed < _tolerancia) return;', '    return;')]),
 ('a vigília passa a condução sem esperar a tolerância', 'dart', T,
  [('    if (_silencioDoCondutor.elapsed < _tolerancia) return;', '')]),
 ('o condutor que fala não zera o silêncio', 'dart', T,
  [('    if (r.membro == _host.condutor()) {\n      _silencioDoCondutor\n        ..reset()\n        ..start();\n    }\n', '')]),
 ('a troca de condutor não avisa os músicos', 'dart', T,
  [('    _despachar(_host.avisarCondutor());\n  }\n\n  void _vigiarCondutor', '  }\n\n  void _vigiarCondutor')]),
 ('o condutor não bate o ponto', 'dart', T,
  [('      _timerDaBatida ??= Timer.periodic(_batida, (_) => _enviarClaro(const []));', '      null;')]),
 ('quem perdeu o posto continua batendo o ponto', 'dart', T,
  [('      _timerDaBatida?.cancel();\n      _timerDaBatida = null;\n    }\n  }', '    }\n  }')]),
 ('a âncora não diz quem conduz a quem aparece ou diz olá', 'dart', T,
  [('      _avisarCondutorA(r.membro);\n    }\n  }', '    }\n  }')]),
 ('a renovação não troca a cifra', 'dart', T,
  [('          _cifra = nova.cifra(aparelho: _aparelho);\n', '')]),
 ('a renovação não troca o receptor', 'dart', T,
  [('          _receptor = nova.receptor();\n', '')]),
 ('a renovação não manda a filiação nova ao cofre', 'dart', T,
  [('          if (aoRenovar != null) await aoRenovar(nova.paraOCofre());', '')]),
 ('o membro removido não percebe', 'dart', T,
  [('          _removido = true;\n          _timerDaBatida?.cancel();\n          _aoSerRemovido?.call();', '          _aoSerRemovido?.call();')]),
 ('o silêncio da âncora não provoca renovação', 'dart', T,
  [('      unawaited(renovarChave());\n    }\n  }\n\n  // ------------------------------------------------------------ comandos', '    }\n  }\n\n  // ------------------------------------------------------------ comandos')]),
 ('reabrir do cofre não gira as chaves', 'dart', T,
  [('    if (reaberturaDoCofre) {\n      host.girarChaves();', '    if (false && reaberturaDoCofre) {\n      host.girarChaves();')]),
 ('o farol de outra banda provoca sonda', 'dart', T,
  [('    if (banda != _filiacao.bandaId()) return;', '')]),
 ('o farol de geração já vista provoca sonda', 'dart', T,
  [('    if (geracao <= _filiacao.geracao()) return;', '')]),
 ('a prova que não supera a geração derruba a âncora', 'dart', T,
  [('    if (!_host.rebaixado()) return;\n    _rebaixada = true;', '    _rebaixada = true;')]),
 ('a sondagem da cópia não é periódica', 'dart', T,
  [('    _timerDaCopia = Timer.periodic(intervalo, (_) => unawaited(sondar()));', '')]),
 # ---- a fila de envio UDP (o 0 do send que o Windows devolve)
 ('um envio novo fura a fila que anda', 'envio', E,
  [('      if (_fila.isEmpty) {\n        if (_enviar(bytes, endereco, porta) > 0) return true;', '      if (true) {\n        if (_enviar(bytes, endereco, porta) > 0) return true;')]),
 ('o 0 nunca é adiado, nem no Windows', 'envio', E,
  [('        if (!adiarZero) return false;', '        return false;')]),
 ('o 0 é sempre adiado, até onde é falha do destino', 'envio', E,
  [('        if (!adiarZero) return false;\n', '')]),
 ('o teto da fila não vale', 'envio', E,
  [('    if (_fila.length >= limite) {', '    if (false) {')]),
 ('o teto descarta o mais novo', 'envio', E,
  [('    if (_fila.length >= limite) {\n      _fila.removeFirst();', '    if (_fila.length >= limite) {\n      _fila.removeLast();')]),
 ('enfileirar não pede o aviso de escrita', 'envio', E,
  [('    _fila.add(_Pendente(bytes, endereco, porta)..recusado = recusado);\n    _pedirAviso();\n    return true;', '    _fila.add(_Pendente(bytes, endereco, porta)..recusado = recusado);\n    return true;')]),
 ('o aviso não pede o próximo', 'envio', E,
  [('        if (!primeiro || pendente.recusas < recusasAteFalhar) {\n          _pedirAviso();\n          return;', '        if (!primeiro || pendente.recusas < recusasAteFalhar) {\n          return;')]),
 ('um 0 no meio da sequência condena o destino', 'envio', E,
  [('        if (!primeiro || pendente.recusas < recusasAteFalhar) {', '        if (primeiro && pendente.recusas < recusasAteFalhar) {')]),
 ('a recusa repetida nunca condena', 'envio', E,
  [('        if (!primeiro || pendente.recusas < recusasAteFalhar) {', '        if (true) {')]),
 ('a primeira recusa já condena', 'envio', E,
  [('        if (!primeiro || pendente.recusas < recusasAteFalhar) {', '        if (!primeiro) {')]),
 ('a recusa não é contada', 'envio', E,
  [('        if (primeiro) pendente.recusas += 1;\n', '')]),
 ('depois de um envio bom o próximo ainda conta como primeiro', 'envio', E,
  [('        _fila.removeFirst();\n        primeiro = false;\n        continue;', '        _fila.removeFirst();\n        continue;')]),
 ('a falha não avisa quem enviou', 'envio', E,
  [('      _aoFalhar?.call(pendente.endereco, pendente.porta, pendente.bytes);\n', '')]),
 ('a falha não é contada', 'envio', E,
  [('      _falhas += 1;\n', '')]),
 ('o que lança na fila vira recusa e não falha', 'envio', E,
  [('      } on Object {\n        // Fica em -1: falha do destino.\n      }', '      } on Object {\n        escritos = 0;\n      }')]),
 ('o envio direto que lança é adiado em vez de falhar', 'envio', E,
  [('    } on Object {\n      return false;\n    }\n    _adiados += 1;', '    } on Object {\n      // engolido\n    }\n    _adiados += 1;')]),
 ('limpar não limpa', 'envio', E,
  [('  void limpar() => _fila.clear();', '  void limpar() {}')]),
 ('o adiado não é contado', 'envio', E,
  [('    _adiados += 1;\n', '')]),
 ('o descartado não é contado', 'envio', E,
  [('      _perdidos += 1;\n', '')]),
 ('o soquete que cai não culpa ninguém', 'envio', E,
  [('    if (_fila.isEmpty || !_fila.first.recusado) return;', '    return;')]),
 ('o soquete que cai culpa até quem nunca foi recusado', 'envio', E,
  [('    if (_fila.isEmpty || !_fila.first.recusado) return;', '    if (_fila.isEmpty) return;')]),
 ('retomar não pede o aviso de escrita', 'envio', E,
  [('    if (_fila.isNotEmpty) _pedirAviso();', '')]),
 ('o envio direto recusado não vira suspeito', 'envio', E,
  [('_Pendente(bytes, endereco, porta)..recusado = recusado', '_Pendente(bytes, endereco, porta)..recusado = false')]),
 ('o recusado na tentativa da fila não vira suspeito', 'envio', E,
  [('        pendente.recusado = true;\n', '')]),
 ('enfileirar devolve falha', 'envio', E,
  [('    _pedirAviso();\n    return true;\n  }\n\n  /// O soquete avisou', '    _pedirAviso();\n    return false;\n  }\n\n  /// O soquete avisou')]),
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
  [('membro: hex(&r.membro),\n            claro: r.aberto.claro,', 'membro: hex(&[0u8; 32]),\n            claro: r.aberto.claro,')]),
 ('receber retransmite o que não é do condutor', 'rust', R,
  [('                if host.condutor() == Some(membro) {', '                if true {')]),
 ('a batida vai ao app e é reemitida', 'rust', R,
  [('            None if r.aberto.claro.is_empty() => {}\n', '')]),
 ('receber aceita controle que só a âncora manda', 'rust', R,
  [('            Some(_) => return Err("controle que só a âncora manda".into()),', '            Some(_) => {}')]),
 ('a cópia vai a quem não é o sucessor', 'rust', R,
  [('        if host.sucessor() != Some(r.membro) {', '        if false && host.sucessor() != Some(r.membro) {')]),
 ('a cópia em dia é reenviada', 'rust', R,
  [('        if !forcar && !host.precisa_de_copia() {', '        if false && !forcar && !host.precisa_de_copia() {')]),
 ('forçar a cópia não faz efeito', 'rust', R,
  [('        let forcar = r.aberto.claro.first() == Some(&1);', '        let forcar = false;')]),
 ('o aprovado por comando sai como recusado', 'rust', R,
  [('Comando::Aprovar { pedido } => (Some(*pedido), true),', 'Comando::Aprovar { pedido } => (Some(*pedido), false),')]),
 ('o aviso dirigido leva o condutor errado', 'rust', R,
  [('        let aviso = Controle::Condutor(host.condutor())\n            .codificar()', '        let aviso = Controle::Condutor(None)\n            .codificar()')]),
 ('o aviso lido perde o condutor', 'rust', R,
  [('            condutor: c.map(|k| hex(&k)),', '            condutor: None,')]),
]

DIRS = {'dart': DART, 'envio': DART, 'rust': RUST}


def rodar(grupo):
    if grupo == 'envio':
        cmd = ['flutter', 'test', 'test/envio_udp_test.dart']
        cwd = APP
    elif grupo == 'dart':
        cmd = ['flutter', 'test', 'test/banda_pareamento_test.dart', 'test/transporte_da_banda_test.dart', 'test/banda_ancora_test.dart']
        cwd = APP
    else:
        cmd = ['cargo', 'test', '-p', 'kentron_ffi', 'banda', '--no-fail-fast']
        cwd = RAIZ
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, check=False)
    return p.returncode, p.stdout + p.stderr


def reprovados(grupo, saida):
    if grupo in ('dart', 'envio'):
        # "00:03 +0 -1: <arquivo>: <teste> [E]"; com um arquivo só o Flutter omite "<arquivo>: "
        achados = re.findall(r'^\S+ \+\d+ -\d+: (?:\S*\.dart: )?(.+?) \[E\]$', saida, re.MULTILINE)
        return sorted(set(achados))
    return sorted(set(re.findall(r'^test (\S+) \.\.\. FAILED', saida, re.MULTILINE)))


def nao_compilou(grupo, saida):
    if grupo in ('dart', 'envio'):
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

GRUPOS = ('envio', 'dart', 'rust')
SO = sys.argv[sys.argv.index('--so') + 1] if '--so' in sys.argv else ''
if '--grupo' in sys.argv:
    GRUPOS = (sys.argv[sys.argv.index('--grupo') + 1],)

for g in GRUPOS:
    rc, saida = rodar(g)
    if rc != 0:
        print('BASE REPROVOU', g, saida[-2500:])
        sys.exit(2)
    print('base', g, ': verde', flush=True)

resultado = []
for nome, grupo, arq, trocas in MUT:
    if grupo not in GRUPOS or (SO and SO not in nome):
        continue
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

finais = [rodar(g)[0] for g in GRUPOS]
print('depois de restaurar:', 'verde' if not any(finais) else 'VERMELHO')
ruins = [r for r in resultado if r[1] != 'PEGOU']
print(f'{len(resultado) - len(ruins)}/{len(resultado)} mutações pegas; fora: {[r[0] for r in ruins]}')
sys.exit(1 if ruins or any(finais) else 0)
