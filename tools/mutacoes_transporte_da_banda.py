#!/usr/bin/env python3
"""Prova no sentido negativo da ponte, do transporte e do app da banda (ADR-0037, fatias B, D e E).

Cada mutação desliga UMA regra de segurança em UM arquivo e roda a suíte que a exercita; exige
que ao menos um teste reprove **por asserção** (erro de compilação não conta). O arquivo é
restaurado byte a byte depois de cada rodada e conferido por hash; ao final a suíte volta a ser
verde.

    python3 tools/mutacoes_transporte_da_banda.py              # os três grupos
    python3 tools/mutacoes_transporte_da_banda.py --grupo envio  # só um deles
    python3 tools/mutacoes_transporte_da_banda.py --so "duas vezes"  # só as de nome com esse trecho

Oito grupos:
  - envio (`envio_udp.dart`, a fila que guarda o datagrama que o Windows adia): roda
    `flutter test test/envio_udp_test.dart`; o soquete é simulado, então a prova vale em
    qualquer sistema (a ligação da fila aos transportes só se exerce no Windows: ver o insight);
  - Dart (`transporte_da_banda.dart`, `pareamento_da_banda.dart`): roda
    `flutter test test/banda_pareamento_test.dart test/transporte_da_banda_test.dart
    test/banda_ancora_test.dart`, com a ponte
    real e soquetes no loopback;
  - Rust (`crates/kentron_ffi/src/banda.rs`, o adaptador): roda `cargo test -p kentron_ffi banda`;
  - app (`banda_no_app.dart`, `cofre_da_banda.dart`, `pareamento_da_banda.dart`: o controlador
    da banda e o cofre): roda `flutter test test/banda_no_app_test.dart test/cofre_da_banda_test.dart`;
  - tela (`banda_page.dart`, `menu_principal.dart`, `song_reader_page.dart`, `sessao_mesh.dart`: a
    tela Banda e a leitura que segue a banda): roda `flutter test test/banda_page_test.dart
    test/leitura_pela_banda_test.dart test/song_reader_page_test.dart`;
  - oferta (`enviar_a_banda.dart`, `library_page.dart`: o botão "Enviar à banda" ao salvar uma cifra
    nova): roda `flutter test test/oferta_ao_salvar_test.dart test/enviar_a_banda_test.dart
    test/library_page_import_test.dart`;
  - decisão (`cifras_recebidas.dart`, `cifras_sincronizadas.dart`, `enviar_a_banda.dart`: o músico
    escolhe entre a cifra da banda e a dele quando elas diferem): roda `flutter test
    test/decisao_da_cifra_retida_test.dart test/decidir_na_tela_test.dart test/cifras_recebidas_test.dart
    test/cifras_sincronizadas_test.dart test/enviar_a_banda_test.dart`;
  - permissões (`Info.plist`, `*.entitlements`, `AndroidManifest.xml`): roda
    `flutter test test/permissoes_das_plataformas_test.dart`.

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou as duas suítes
verdes. Se uma regra mudar de forma, a âncora deixa de casar e o script acusa ("ÂNCORA RUIM") em
vez de passar em silêncio: atualize a âncora junto com a regra.

Uma mutação pode trazer várias trocas (lista de pares); todas precisam casar uma vez só.
"""

import hashlib
import re
import signal
import subprocess
import sys
from pathlib import Path

# É um programa, não um módulo: importá-lo rodava a bateria inteira (2026-12-15, ao contar as
# mutações por grupo com `importlib`) e, ao parar a tarefa no meio, deixou um fonte mutado.
if __name__ != '__main__':
    raise SystemExit('mutacoes_transporte_da_banda.py é um programa: rode-o, não o importe')


def _parar(sinal, _quadro):
    # O SIGTERM comum mata o Python sem rodar o `finally` que restaura o fonte mutado; assim
    # ele vira uma saída normal e o arquivo volta ao que era.
    sys.exit(128 + sinal)


signal.signal(signal.SIGTERM, _parar)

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
 # ---- o app da banda (fatia E): cofre, controlador, tela, leitura e permissões
 ('o cofre em memória guarda o objeto, não uma cópia', 'app', 'cofre_da_banda.dart',
  [('    _valores[chave] = Uint8List.fromList(valor);', '    _valores[chave] = valor;')]),
 ('o cofre do sistema guarda sem o prefixo do app', 'app', 'cofre_da_banda.dart',
  [("  String _nome(String chave) => '$_prefixo$chave';", '  String _nome(String chave) => chave;')]),
 ('o cofre do sistema lê lixo como se fosse valor', 'app', 'cofre_da_banda.dart',
  [('    } on FormatException {\n      throw ErroDeCofre(\'o valor guardado em "$chave" não é legível\');\n    }', '    } on FormatException {\n      return Uint8List(0);\n    }')]),
 ('o erro do cofre do sistema escapa como erro do pacote', 'app', 'cofre_da_banda.dart',
  [("      throw ErroDeCofre('o cofre do sistema não respondeu: $erro');", '      rethrow;')]),
 ('o registro aceita âncora com host vazio', 'app', 'cofre_da_banda.dart',
  [('          if (host == null || host.isEmpty || nome is! String) {', '          if (host == null || nome is! String) {')]),
 ('o registro aceita porta fora da faixa', 'app', 'cofre_da_banda.dart',
  [('              porta is! int ||\n              porta <= 0 ||\n              porta > 65535) {', '              porta is! int) {')]),
 ('o registro aceita outra versão', 'app', 'cofre_da_banda.dart',
  [("      if (json['v'] != _versao) throw const FormatException();\n", '')]),
 ('trocar a filiação perde a cópia', 'app', 'cofre_da_banda.dart',
  [('    porta: porta!,\n    copia: copia,\n  );', '    porta: porta!,\n    copia: null,\n  );')]),
 ('criar não grava a banda no cofre', 'app', 'banda_no_app.dart',
  [('    await _cofre.gravar(\n      _chaveDoEstado,\n      BandaGuardada.ancora(host: host.paraOCofre(), nome: nomeB).codificar(),\n    );\n    _nome = nomeB;', '    _nome = nomeB;')]),
 ('criar engole a falha do cofre e abre a banda mesmo assim', 'app', 'banda_no_app.dart',
  [('    await _cofre.gravar(\n      _chaveDoEstado,\n      BandaGuardada.ancora(host: host.paraOCofre(), nome: nomeB).codificar(),\n    );\n    _nome = nomeB;', '    try {\n      await _cofre.gravar(\n        _chaveDoEstado,\n        BandaGuardada.ancora(host: host.paraOCofre(), nome: nomeB).codificar(),\n      );\n    } on Object {\n      // engolido\n    }\n    _nome = nomeB;')]),
 ('uma banda por aparelho não vale ao criar', 'app', 'banda_no_app.dart',
  [("    if (_papel != PapelNaBanda.nenhum || _entrada != null) {\n      throw const ErroDePareamento(\n        'este aparelho já está numa banda',\n        falha: FalhaDaBanda.jaNaBanda,\n      );\n    }\n    final nomeB = nomeDaBanda.trim();", '    final nomeB = nomeDaBanda.trim();')]),
 ('uma banda por aparelho não vale ao entrar', 'app', 'banda_no_app.dart',
  [("    if (_papel != PapelNaBanda.nenhum || _entrada != null) {\n      throw const ErroDePareamento(\n        'este aparelho já está numa banda',\n        falha: FalhaDaBanda.jaNaBanda,\n      );\n    }\n    final nome = nomeDoAparelho.trim();", '    final nome = nomeDoAparelho.trim();')]),
 ('criar aceita nome vazio', 'app', 'banda_no_app.dart',
  [('    if (nomeB.isEmpty || nomeA.isEmpty) {', '    if (false) {')]),
 ('o convite não exige rede', 'app', 'banda_no_app.dart',
  [('        if (enderecos.isEmpty) {', '        if (false) {')]),
 ('encerrar o convite não o invalida', 'app', 'banda_no_app.dart',
  [('    _host?.encerrarConvite();\n    _convite = null;', '    _convite = null;')]),
 ('o convite expirado segue na tela', 'app', 'banda_no_app.dart',
  [('    return host.conviteAtivo(agora: _agora()) ? c : null;', '    return c;')]),
 ('o convite fora da assinatura não redesenha a tela ao expirar', 'app', 'banda_no_app.dart',
  [("      convite != null ? 'q' : '-',\n", '')]),
 ('conduzir não concede a capacidade de conduzir', 'app', 'banda_no_app.dart',
  [('      if (atual.capacidades & capacidadeConduzir == 0) {', '      if (false) {')]),
 ('conduzir quem não está na banda é aceito', 'app', 'banda_no_app.dart',
  [("      if (atual == null) {\n        throw const ErroDePareamento('esse músico não está na banda');\n      }\n      if (atual.capacidades & capacidadeConduzir == 0) {", '      if ((atual?.capacidades ?? 0) & capacidadeConduzir == 0) {')]),
 ('quem não é âncora encerra a banda', 'app', 'banda_no_app.dart',
  [("    if (_papel != PapelNaBanda.ancora) {\n      throw const ErroDePareamento('só a âncora encerra a banda');\n    }", '')]),
 ('a recusa do líder não é percebida como recusa', 'app', 'banda_no_app.dart',
  [('      if (resposta.tipo == TipoDeResposta.recusado) {', '      if (false) {')]),
 ('o aprovado que não guarda a chave segue na banda do líder', 'app', 'banda_no_app.dart',
  [('          await _avisarSaida(\n            filiacao,\n            aparelho,\n            resposta.endereco,\n            resposta.porta,\n          );\n          rethrow;', '          rethrow;')]),
 ('o músico aprovado não grava a banda no cofre', 'app', 'banda_no_app.dart',
  [('          await _cofre.gravar(_chaveDoEstado, guardada.codificar());\n        } on Object {\n          // Aprovado', '        } on Object {\n          // Aprovado')]),
 ('sair não avisa a âncora', 'app', 'banda_no_app.dart',
  [('    if (filiacao != null && guardada != null && aparelho != null) {\n      await _avisarSaida(', '    if (false && filiacao != null && guardada != null && aparelho != null) {\n      await _avisarSaida(')]),
 ('sair não apaga o estado do cofre', 'app', 'banda_no_app.dart',
  [('    await _fecharTudo();\n    await _apagarEstado();\n    notifyListeners();\n  });\n\n  Future<void> _avisarSaida(', '    await _fecharTudo();\n    notifyListeners();\n  });\n\n  Future<void> _avisarSaida(')]),
 ('o removido só descobre pelo relógio de renovação (10 min)', 'app', 'transporte_da_banda.dart',
  [('    if (_desdeAUltimaVozDaAncora.elapsed > _limiteDeSilencio) {', '    if (false) {')]),
 ('o removido não apaga o estado do cofre', 'app', 'banda_no_app.dart',
  [('        await _fecharTudo();\n        await _apagarEstado();\n        _saida = MotivoDaSaida.removido;', '        await _fecharTudo();\n        _saida = MotivoDaSaida.removido;')]),
 ('o removido não sabe o motivo', 'app', 'banda_no_app.dart',
  [('        _saida = MotivoDaSaida.removido;', '        _saida = MotivoDaSaida.superada;')]),
 ('a âncora superada não apaga o estado e volta do cofre', 'app', 'banda_no_app.dart',
  [('        await _fecharTudo();\n        await _apagarEstado();\n        _saida = MotivoDaSaida.superada;', '        await _fecharTudo();\n        _saida = MotivoDaSaida.superada;')]),
 ('a âncora que não respondeu faz o sucessor perder a cópia', 'app', 'banda_no_app.dart',
  [('    if (erro is ErroDePareamento && erro.inalcancavel) return;\n', '')]),
 ('o sucessor trocado segue com a cópia', 'app', 'banda_no_app.dart',
  [('          final nova = atual.comCopia(null);', '          final nova = atual;')]),
 ('esquecer não apaga o estado do cofre', 'app', 'banda_no_app.dart',
  [('    await _fecharTudo();\n    await _apagarEstado();\n    _erro = null;', '    await _fecharTudo();\n    _erro = null;')]),
 ('o erro do cofre não é marcado como do cofre', 'app', 'banda_no_app.dart',
  [('    _erro = e.mensagem;\n    _erroDoCofre = true;', '    _erro = e.mensagem;')]),
 ('limpar o erro mantém a marca do cofre', 'app', 'banda_no_app.dart',
  [('    if (_erro == null) return;\n    _erro = null;\n    _erroDoCofre = false;', '    if (_erro == null) return;\n    _erro = null;')]),
 ('o QR que não é convite perde a classe da falha', 'app', 'pareamento_da_banda.dart',
  [("      'o QR não é um convite válido da banda',\n      falha: FalhaDaBanda.convite,\n", "      'o QR não é um convite válido da banda',\n")]),
 ('criar aceita nome vazio na tela', 'tela', 'banda_page.dart',
  [('  bool get _valido =>\n      _banda.text.trim().isNotEmpty && _aparelho.text.trim().isNotEmpty;', '  bool get _valido => true;')]),
 ('entrar aceita convite vazio na tela', 'tela', 'banda_page.dart',
  [('  bool get _valido =>\n      _convite.text.trim().isNotEmpty && _aparelho.text.trim().isNotEmpty;', '  bool get _valido => true;')]),
 ('o texto do convite colado não é aparado', 'tela', 'banda_page.dart',
  [(').pop((_convite.text.trim(), _aparelho.text.trim()))', ').pop((_convite.text, _aparelho.text.trim()))')]),
 ('o botão da câmera aparece onde não há câmera', 'tela', 'banda_page.dart',
  [('            if (widget.cameraDisponivel)\n              OutlinedButton.icon(', '            if (true)\n              OutlinedButton.icon(')]),
 ('o QR lido pela câmera não preenche o convite', 'tela', 'banda_page.dart',
  [('    setState(() => _convite.text = texto.trim());', '    setState(() {});')]),
 ('o QR desenhado não é o do convite', 'tela', 'banda_page.dart',
  [('                  data: convite.texto,', "                  data: 'kentron://banda/1/',")]),
 ('remover sem confirmação', 'tela', 'banda_page.dart',
  [('        if (ok && context.mounted) {\n          await _agir(context, () => banda.remover(membro.chave));', '        if (context.mounted) {\n          await _agir(context, () => banda.remover(membro.chave));')]),
 ('designar o sucessor sem o aviso de confiança', 'tela', 'banda_page.dart',
  [("        final ok = await _confirmar(\n          context,\n          titulo: l10n.bandaDesignarSucessor,\n          corpo: l10n.bandaSucessorAviso,\n          confirmar: l10n.bandaDesignarConfirmar,\n          chave: 'banda-confirmar-sucessor',\n        );", '        const ok = true;')]),
 ('cancelar o aviso designa o sucessor mesmo assim', 'tela', 'banda_page.dart',
  [('        if (ok && context.mounted) {\n          await _agir(context, () => banda.designarSucessor(membro.chave));', '        if (context.mounted) {\n          await _agir(context, () => banda.designarSucessor(membro.chave));')]),
 ('sair sem confirmação', 'tela', 'banda_page.dart',
  [('  if (ok && context.mounted) await _agir(context, banda.sair);', '  if (context.mounted) await _agir(context, banda.sair);')]),
 ('encerrar a banda sem confirmação', 'tela', 'banda_page.dart',
  [('  if (ok && context.mounted) await _agir(context, banda.encerrarBanda);', '  if (context.mounted) await _agir(context, banda.encerrarBanda);')]),
 ('assumir sem confirmação', 'tela', 'banda_page.dart',
  [('              if (ok && context.mounted) await _agir(context, banda.assumir);', '              if (context.mounted) await _agir(context, banda.assumir);')]),
 ('o músico vê o menu de âncora nos outros', 'tela', 'banda_page.dart',
  [('    final comMenu = ehAncora && !souEu && !membro.ehHost;', '    final comMenu = !souEu;')]),
 ('quem não é sucessor aparece como sucessor', 'tela', 'banda_page.dart',
  [('        : (souEu && banda.souSucessor);', '        : souEu;')]),
 ('a âncora sem condutor nomeado não conduz', 'tela', 'banda_page.dart',
  [('        ? banda.condutor == null\n        : banda.condutor == membro.chave;', '        ? false\n        : banda.condutor == membro.chave;')]),
 ('a frase técnica da recusa vaza para a tela', 'tela', 'banda_page.dart',
  [('      FalhaDaBanda.recusado => l10n.bandaFalhaRecusado,', '      FalhaDaBanda.recusado => erro.mensagem,')]),
 ('o erro do cofre não oferece esquecer a banda', 'tela', 'banda_page.dart',
  [('                if (banda.papel == PapelNaBanda.nenhum && banda.erroDoCofre)', '                if (false)')]),
 ('esquecer é oferecido em qualquer erro', 'tela', 'banda_page.dart',
  [('                if (banda.papel == PapelNaBanda.nenhum && banda.erroDoCofre)', '                if (banda.papel == PapelNaBanda.nenhum)')]),
 ('a saída forçada não tem aviso', 'tela', 'banda_page.dart',
  [('      if (banda.saida != null) _AvisoDeSaida(banda: banda),\n', '')]),
 ('o aviso de saída troca os motivos', 'tela', 'banda_page.dart',
  [('    final texto = banda.saida == MotivoDaSaida.removido\n        ? l10n.bandaSaidaRemovido\n        : l10n.bandaSaidaSuperada;', '    final texto = banda.saida == MotivoDaSaida.removido\n        ? l10n.bandaSaidaSuperada\n        : l10n.bandaSaidaRemovido;')]),
 ('o código de 4 dígitos não aparece na espera', 'tela', 'banda_page.dart',
  [('          if (codigo == null) ...<Widget>[', '          if (codigo == null || codigo.isNotEmpty) ...<Widget>[')]),
 ('aprovar o pedido chama recusar', 'tela', 'banda_page.dart',
  [('_agir(context, () => banda.aprovar(pedido.id)),', '_agir(context, () => banda.recusar(pedido.id)),')]),
 ('a tela decide antes de a banda ser restaurada do cofre', 'tela', 'banda_page.dart',
  [('    if (!banda.restaurada) {\n      return const Center(child: CircularProgressIndicator());\n    }', '')]),
 ('a Banda não está na barra inferior', 'tela', 'menu_principal.dart',
  [('    TelaPrincipal.agenda,\n    TelaPrincipal.banda,\n    TelaPrincipal.ajustes,\n  ];', '    TelaPrincipal.agenda,\n    TelaPrincipal.ajustes,\n  ];')]),

 # ---- ADR-0039: a caixa de cifras da banda
 ('o id aceita barra', 'cifras', 'cifras_da_banda.dart',
  [("r'^[A-Za-z0-9][A-Za-z0-9._-]{0,95}$'", "r'^[A-Za-z0-9][A-Za-z0-9._/-]{0,95}$'")]),
 ('o id aceita ponto na frente', 'cifras', 'cifras_da_banda.dart',
  [("r'^[A-Za-z0-9][A-Za-z0-9._-]{0,95}$'", "r'^[A-Za-z0-9.][A-Za-z0-9._-]{0,95}$'")]),
 ('o id passa do tamanho', 'cifras', 'cifras_da_banda.dart',
  [("{0,95}$'", "{0,300}$'")]),
 ('a cifra em branco passa', 'cifras', 'cifras_da_banda.dart',
  [('conteudo.trim().isEmpty || ', '')]),
 ('a cifra com NUL passa', 'cifras', 'cifras_da_banda.dart',
  [(" || conteudo.contains('\\u0000')", '')]),
 ('o limite do texto conta caracteres e não bytes', 'cifras', 'cifras_da_banda.dart',
  [('utf8.encode(conteudo).length > cifraMaximaEmBytes', 'conteudo.length > cifraMaximaEmBytes')]),
 ('o evento não precisa ser objeto', 'cifras', 'cifras_da_banda.dart',
  [('tipo == TipoDeEnvio.evento && !_ehObjetoJson(conteudo)', 'false')]),
 ('o limite do quadro não conta o JSON', 'cifras', 'cifras_da_banda.dart',
  [('utf8.encode(pior).length > quadroDeCifraMaximo', 'false')]),
 ('o mesmo conteúdo do mesmo autor duplica', 'cifras', 'cifras_da_banda.dart',
  [('if (anterior.conteudo == conteudo) {', 'if (false) {')]),
 ('a versão nova do autor não troca a antiga', 'cifras', 'cifras_da_banda.dart',
  [('      _itens.remove(anterior);\n', '')]),
 ('a versão nova troca a de qualquer autor', 'cifras', 'cifras_da_banda.dart',
  [('e.autor == autor && e.tipo == tipo && e.id == id,', 'e.tipo == tipo && e.id == id,')]),
 ('a obra e o evento do mesmo id se confundem', 'cifras', 'cifras_da_banda.dart',
  [('e.autor == autor && e.tipo == tipo && e.id == id,', 'e.autor == autor && e.id == id,')]),
 ('a caixa não respeita o limite de entradas', 'cifras', 'cifras_da_banda.dart',
  [('_itens.length > maxEntradas || _bytes > maxBytes', '_bytes > maxBytes')]),
 ('a caixa não respeita o limite de bytes', 'cifras', 'cifras_da_banda.dart',
  [('_itens.length > maxEntradas || _bytes > maxBytes', '_itens.length > maxEntradas')]),
 ('a numeração recua quando a caixa expulsa', 'cifras', 'cifras_da_banda.dart',
  [('    _ultimo += 1;\n', '    _ultimo = _itens.length + 1;\n')]),
 ('o autor vem do pedido e não do selo', 'cifras', 'cifras_da_banda.dart',
  [('return guardar(\n          autor: autor,', "return guardar(\n          autor: (json['autor'] as String?) ?? autor,")]),
 ('a lista traz o conteúdo das obras', 'cifras', 'cifras_da_banda.dart',
  [('item.paraJson(comConteudo: false),', 'item.paraJson(),')]),
 ('a lista não pagina', 'cifras', 'cifras_da_banda.dart',
  [('todos.take(paginaDaLista)', 'todos.take(1000)')]),
 ('o cursor da página não avança', 'cifras', 'cifras_da_banda.dart',
  [("'ultimo': mais ? pagina.last.n : _ultimo,", "'ultimo': _ultimo,")]),
 ('a versão do pedido não é conferida', 'cifras', 'cifras_da_banda.dart',
  [("json == null || json['v'] != 1", 'json == null')]),
 ('o cursor parado não é detectado', 'cifras', 'cifras_da_banda.dart',
  [('if (pagina.ultimo <= cursor) {', 'if (false) {')]),
 ('a lista sem fim devolve o que tem', 'cifras', 'cifras_da_banda.dart',
  [("throw const RespostaIncoerente('a lista não acaba');", 'return todas;')]),
 ('a âncora conta o desfecho antes de abrir o selo', 'cifras', 'pareamento_da_banda.dart',
  [('    final aberto = _host.abrir(datagrama: selado);\n    aoAutenticar();\n', '    aoAutenticar();\n    final aberto = _host.abrir(datagrama: selado);\n')]),
 ('a âncora não reconhece o modo de cifra', 'cifras', 'pareamento_da_banda.dart',
  [('m1[0] == modoDeCifra', 'm1[0] == 0xC2')]),
 ('a âncora entrega a caixa a um autor fixo', 'cifras', 'pareamento_da_banda.dart',
  [('caixa.responder(autor: aberto.membro, pedido: pedido)', "caixa.responder(autor: 'k-fixo', pedido: pedido)")]),
 ('o membro não recusa antes de abrir conexão', 'cifras', 'transporte_da_banda.dart',
  [('    if (recusa != null) return RespostaDoEnvio.recusado(recusa);\n', '')]),
 ('o membro pede sempre a primeira página', 'cifras', 'transporte_da_banda.dart',
  [('buscar: (int cursor) => listarCifras(desde: cursor),', 'buscar: (int cursor) => listarCifras(desde: 0),')]),

 # ---- ADR-0039: o que o aparelho faz com o que a banda mandou
 ('o aparelho sobrescreve a obra que já tem', 'recebidas', 'cifras_recebidas.dart',
  [('if (ids.contains(envio.id)) {', 'if (false) {')]),
 ('a obra diferente conta como igual', 'recebidas', 'cifras_recebidas.dart',
  [('destino: atual == envio.conteudo', 'destino: true')]),
 ('a obra igual conta como retida', 'recebidas', 'cifras_recebidas.dart',
  [('destino: atual == envio.conteudo', 'destino: false')]),
 ('o aparelho acredita na âncora e não confere o id', 'recebidas', 'cifras_recebidas.dart',
  [('if (recusa != null) {\n      return Recebido(', 'if (recusa != null && 1 > 2) {\n      return Recebido(')]),
 ('o evento aceita o id de outra entrada', 'recebidas', 'cifras_recebidas.dart',
  [('if (evento == null || evento.id != envio.id) {\n      return Recebido(', 'if (evento == null) {\n      return Recebido(')]),
 ('o evento entra sem as obras dele', 'recebidas', 'cifras_recebidas.dart',
  [('if (faltam.isNotEmpty) {\n      return Recebido(', 'if (false) {\n      return Recebido(')]),
 ('o evento igual conta como retido', 'recebidas', 'cifras_recebidas.dart',
  [('eventoParaTexto(jaTem.first) == evento.paraTexto()', 'false')]),
 ('o evento diferente conta como igual', 'recebidas', 'cifras_recebidas.dart',
  [('eventoParaTexto(jaTem.first) == evento.paraTexto()', 'true')]),
 ('o aparelho sobrescreve o evento que já tem', 'recebidas', 'cifras_recebidas.dart',
  [('if (jaTem.isNotEmpty) {', 'if (false) {')]),
 ('o evento com obra de id estranho passa', 'recebidas', 'cifras_recebidas.dart',
  [('if (!idDeCifraValido(e.songId)) {\n        return Recebido(', 'if (false) {\n        return Recebido(')]),
 ('o tom do evento se perde no caminho', 'recebidas', 'cifras_recebidas.dart',
  [("'tom': e.tom,\n        'atribuicoes': <Map<String, Object?>>[\n          for (final AtribuicaoAgenda a in e.atribuicoes)\n            <String, Object?>{'papel': a.papel, 'nomes': a.nomes},\n        ],\n      },\n  ],\n  'participantes': <Map<String, Object?>>[\n    for (final ParticipanteAgenda p in evento.participantes)", "'tom': null,\n        'atribuicoes': <Map<String, Object?>>[\n          for (final AtribuicaoAgenda a in e.atribuicoes)\n            <String, Object?>{'papel': a.papel, 'nomes': a.nomes},\n        ],\n      },\n  ],\n  'participantes': <Map<String, Object?>>[\n    for (final ParticipanteAgenda p in evento.participantes)")]),
 ('uma falha ao gravar derruba o app', 'recebidas', 'cifras_recebidas.dart',
  [('} on Object catch (erro) {\n      return Recebido(', '} on FormatException catch (erro) {\n      return Recebido(')]),
 ('a biblioteca sem índice derruba o aplicador', 'recebidas', 'cifras_recebidas.dart',
  [('} on Object {\n      // Biblioteca sem índice ainda', '} on FormatException {\n      // Biblioteca sem índice ainda')]),

 # ---- ADR-0039: o sincronizador, a ligação à banda e as telas
 ('o aparelho aplica o que ele mesmo mandou', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('      if (resumo.autor == minhaChave) continue;', '      if (false) continue;')]),
 ('o cursor não anda', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('      _cursor = lista.ultimo;', '      _cursor = 0 * lista.ultimo;')]),
 ('a caixa nova não é percebida', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('      if (_caixa != null && lista.caixa != null && lista.caixa != _caixa) {', '      if (false) {')]),
 ('a falha da rodada é engolida', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('    } finally {\n      _ocupado = false;', '    } on Object {\n      // engolida\n    } finally {\n      _ocupado = false;')]),
 ('duas rodadas correm ao mesmo tempo', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('    if (_ocupado) return;\n', '')]),
 ('a retida entra como nova', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('        _retidas[chave] = r;', '        _novas.insert(0, r);')]),
 ('a recusada não é contada', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('        _recusadas += 1;', '        _recusadas += 0;')]),
 ('o evento que espera nunca é refeito', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('    for (final int n in _aguardando.keys.toList()..sort()) {', '    for (final int n in <int>[]) {')]),
 ('a retida não some quando passa a ser igual', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('        return _retidas.remove(chave) != null;', '        return false;')]),
 ('as obras do evento vão na ordem trocada', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('      for (final ExecucaoAgenda e in evento.execucoes) e.songId,', '      for (final ExecucaoAgenda e in evento.execucoes.reversed) e.songId,')]),
 ('a obra recusada some do resultado do evento', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('        recusadas[obra] = r.motivo ?? MotivoDaRecusa.pedidoInvalido;', '        recusadas.remove(obra);')]),
 ('o erro da busca derruba a tela', 'sincronizadas', 'cifras_sincronizadas.dart',
  [("    } on Object catch (e) {\n      final texto = '$e';", "    } on FormatException catch (e) {\n      final texto = '$e';")]),
 ('o erro da busca nunca limpa', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('      if (_erro != null) {\n        _erro = null;', '      if (false) {\n        _erro = null;')]),
 ('fechar não para a busca', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('    if (_fechada) return;\n    try {\n      await _sincronizador.sincronizar();', '    try {\n      await _sincronizador.sincronizar();'), ('    _relogio?.cancel();\n    _relogio = null;\n    _sincronizador', '    _sincronizador')]),
 ('a busca não se repete', 'sincronizadas', 'cifras_sincronizadas.dart',
  [('    _relogio = Timer.periodic(intervalo, (_) => unawaited(buscarAgora()));', '    _relogio = Timer(intervalo, () {});')]),
 ('a âncora não abre a função de cifras', 'sincronizadas', 'banda_no_app.dart',
  [("    _abrirCifras(\n      CanalDaCaixa(\n        (String pedido) async =>\n            caixa.responder(autor: autor ?? '', pedido: pedido),\n      ),\n    );\n", '')]),
 ('o músico não abre a função de cifras', 'sincronizadas', 'banda_no_app.dart',
  [('    _abrirCifras(CanalDaCaixa(membro.conversarComAsCifras));\n', '')]),
 ('a âncora manda com a chave errada', 'sincronizadas', 'banda_no_app.dart',
  [("caixa.responder(autor: autor ?? '', pedido: pedido)", "caixa.responder(autor: 'x', pedido: pedido)")]),
 ('fechar a banda não fecha a função de cifras', 'sincronizadas', 'banda_no_app.dart',
  [('    _fecharCifras();\n    final membro = _membro;', '    final membro = _membro;'), ('    _fecharCifras();\n    await _fecharMembro();', '    await _fecharMembro();')]),
 ('a função de cifras abre sem saber onde fica a biblioteca', 'sincronizadas', 'banda_no_app.dart',
  [('    if (base == null || minha == null) return;', '    if (minha == null) return;'),
   ('      diretorioBase: base(),', '      diretorioBase: base!(),')]),
 ('a leitura manda a obra errada', 'envio_telas', 'song_reader_page.dart',
  [('                      _idDaObra(_indiceBiblioteca)!,\n                    ),\n              icon: const Icon(Icons.send_outlined),', "                      '${_idDaObra(_indiceBiblioteca)!}x',\n                    ),\n              icon: const Icon(Icons.send_outlined),")]),
 ('o editor mostra o botão no evento novo', 'envio_telas', 'agenda_editor_page.dart',
  [('_editando ? cifrasDaBandaDaTela(context) : null;', 'cifrasDaBandaDaTela(context);')]),
 ('o editor manda o evento errado', 'envio_telas', 'agenda_editor_page.dart',
  [('enviarEventoAaBanda(context, cifras, widget.evento!.id)', 'enviarEventoAaBanda(context, cifras, widget.evento!.nome)')]),
 ('a recusa por tamanho diz a frase genérica', 'envio_telas', 'enviar_a_banda.dart',
  [('    motivo == MotivoDaRecusa.grandeDemais\n', '    false\n')]),
 ('toda recusa diz que é grande demais', 'envio_telas', 'enviar_a_banda.dart',
  [('    motivo == MotivoDaRecusa.grandeDemais\n', '    true\n')]),
 ('a falha de rede estoura ao enviar a obra', 'envio_telas', 'enviar_a_banda.dart',
  [('_porQueNaoFoi(l10n, r.motivo);\n  } on Object {', '_porQueNaoFoi(l10n, r.motivo);\n  } on FormatException {')]),
 ('a falha de rede estoura ao enviar o evento', 'envio_telas', 'enviar_a_banda.dart',
  [('_porQueNaoFoi(l10n, r.evento.motivo);\n    }\n  } on Object {', '_porQueNaoFoi(l10n, r.evento.motivo);\n    }\n  } on FormatException {')]),
 ('o evento sempre sai como completo', 'envio_telas', 'enviar_a_banda.dart',
  [('    if (r.completo) {', '    if (true) {')]),
 ('as cifras que ficaram de fora são contadas pelas enviadas', 'envio_telas', 'enviar_a_banda.dart',
  [('bandaEventoEnviadoParcial(r.obrasRecusadas.length)', 'bandaEventoEnviadoParcial(r.obrasEnviadas)')]),
 ('o evento recusado é dado como enviado', 'envio_telas', 'enviar_a_banda.dart',
  [('    } else if (r.evento.ok) {', '    } else if (true) {')]),
 ('o cartão esconde as retidas', 'envio_telas', 'enviar_a_banda.dart',
  [('                if (retidas.isNotEmpty) ...<Widget>[', '                if (false) ...<Widget>[')]),
 ('o cartão mostra de quem veio pelo id da obra', 'envio_telas', 'enviar_a_banda.dart',
  [('                      l10n.bandaCifrasDe(r.envio.id, _quem(r.envio.autor)),\n                      style', '                      l10n.bandaCifrasDe(r.envio.id, _quem(r.envio.id)),\n                      style')]),
 ('a retida mostra de quem veio pelo id da obra', 'envio_telas', 'enviar_a_banda.dart',
  [('                                r.envio.id,\n                                _quem(r.envio.autor),\n                              ),\n                              style', '                                r.envio.id,\n                                _quem(r.envio.id),\n                              ),\n                              style')]),
 ('o cartão não escuta o que chega', 'envio_telas', 'enviar_a_banda.dart',
  [('      listenable: cifras,', '      listenable: Listenable.merge(<Listenable>[]),')]),
 ('o nome do músico vira a chave', 'envio_telas', 'enviar_a_banda.dart',
  [('      if (m.chave == chave) return m.nome;', '      if (false) return m.nome;')]),
 ('o botão de buscar não busca', 'envio_telas', 'enviar_a_banda.dart',
  [('                onPressed: cifras.buscarAgora,', '                onPressed: () {},')]),
 ('o cartão esconde a falta de contato', 'envio_telas', 'enviar_a_banda.dart',
  [('              if (cifras.erro != null) ...<Widget>[', '              if (false) ...<Widget>[')]),
 ('só os eventos esperando contam como nada', 'envio_telas', 'enviar_a_banda.dart',
  [('              if (novas.isEmpty && retidas.isEmpty && cifras.aguardando == 0)', '              if (novas.isEmpty && retidas.isEmpty)')]),
 ('a âncora não tem o cartão de cifras', 'envio_telas', 'banda_page.dart',
  [("            CartaoDeCifras(banda: banda),\n            const SizedBox(height: 16),\n            _AcaoDeSaida(\n              chave: const Key('banda-encerrar'),", "            const SizedBox(height: 16),\n            _AcaoDeSaida(\n              chave: const Key('banda-encerrar'),")]),
 ('o músico não tem o cartão de cifras', 'envio_telas', 'banda_page.dart',
  [("            CartaoDeCifras(banda: banda),\n            const SizedBox(height: 16),\n            _AcaoDeSaida(\n              chave: const Key('banda-sair'),", "            const SizedBox(height: 16),\n            _AcaoDeSaida(\n              chave: const Key('banda-sair'),")]),
 ('a leitura não acompanha a banda que chega depois', 'envio_telas', 'enviar_a_banda.dart',
  [('    BandaScope.maybeOf(context)?.cifras;', '    BandaScope.leitura(context)?.cifras;')]),

 # ---- F5.3c: o ACK só vale para quem tem a obra
 ('a falta de obra não é lida pelo decodificador', 'sessao', 'sessao_mesh.dart',
  [("      if (tipo == 'falta') {\n", '      if (false) {\n')]),
 ('o seguidor confirma mesmo sem a obra', 'sessao', 'sessao_mesh.dart',
  [('    final tem = consulta == null || musica == null || consulta(musica);', '    final tem = consulta == null || musica == null || consulta(musica) || musica.isNotEmpty;')]),
 ('o seguidor lembra a falta para sempre', 'sessao', 'sessao_mesh.dart',
  [('    _faltaA = tem ? null : musica;', '    _faltaA = tem ? _faltaA : musica;')]),
 ('a falta não sai quando o ACK volta', 'sessao', 'sessao_mesh.dart',
  [('    if (falta != null && falta.seq <= mensagem.seq) _faltas.remove(device);\n', '')]),
 ('o líder conta a falta de música que já passou', 'sessao', 'sessao_mesh.dart',
  [('        if (falta.value.musica == musica && _seq - falta.value.seq <= 2)', '        if (_seq - falta.value.seq <= 2)')]),
 ('o líder conta a falta de estado velho', 'sessao', 'sessao_mesh.dart',
  [('        if (falta.value.musica == musica && _seq - falta.value.seq <= 2)', '        if (falta.value.musica == musica)')]),
 ('a falta atrasada desfaz o ACK que já chegou', 'sessao', 'sessao_mesh.dart',
  [('      if (mensagem.seq <= (_acks[device] ?? -1) || mensagem.seq < visto) {', '      if (mensagem.seq < visto) {')]),
# ---- F5.3 a e b: o seguidor só segue a sessão em que entrou; o líder novo assume
 ('o seguidor ignora de que sessão a mensagem é', 'sessao', 'sessao_mesh.dart',
  [('    if (atual != null && mensagem.sessao != atual) {\n', '    if (false) {\n')]),
 ('a sessão nova nunca assume, mesmo com a antiga muda', 'sessao', 'sessao_mesh.dart',
  [('      if (!calou) return;\n', '      if (!calou || true) return;\n')]),
 ('a sessão nova assume sem esperar a antiga calar', 'sessao', 'sessao_mesh.dart',
  [('      if (!calou) return;\n', '      if (false) return;\n')]),
 ('a sessão nova herda o seq da antiga', 'sessao', 'sessao_mesh.dart',
  [('      seqVisto = -1; // sessão nova, `seq` novo\n', '      seqVisto = _ultimoSeq;\n')]),
 ('o silêncio conta da primeira mensagem, não da última aceita', 'sessao', 'sessao_mesh.dart',
  [('    _ultimaEm = entrada;\n', '    _ultimaEm ??= entrada;\n')]),
 ('a mensagem recusada de outra sessão renova o silêncio', 'sessao', 'sessao_mesh.dart',
  [('      if (!calou) return;\n', '      if (!calou) {\n        _ultimaEm = entrada;\n        return;\n      }\n')]),
 ('o seguidor esquece em que sessão está', 'sessao', 'sessao_mesh.dart',
  [('    _sessaoId = mensagem.sessao;\n', '')]),
 ('a tela não passa o silêncio da troca ao seguidor', 'sessao', 'song_reader_page.dart',
  [('          silencioParaTrocar: widget.tempoSemSync,\n', '')]),
 ('a falta velha sobrescreve a mais nova', 'sessao', 'sessao_mesh.dart',
  [('      if (mensagem.seq <= (_acks[device] ?? -1) || mensagem.seq < visto) {', '      if (mensagem.seq <= (_acks[device] ?? -1)) {')]),
 ('a tela do seguidor não diz qual obra falta', 'sessao', 'song_reader_page.dart',
  [('                if (_seguidor != null && _seguidor!.faltaA != null)', '                if (false)')]),
 ('a tela do líder não mostra quem está sem a música', 'sessao', 'song_reader_page.dart',
  [('                if (_publicador != null && _publicador!.semAObra.isNotEmpty)', '                if (false)')]),
 ('a tela do líder não redesenha quando muda quem falta', 'sessao', 'song_reader_page.dart',
  [('          if (emSync == _emSyncVisto && semAObra == _semAObraVisto) return;', '          if (emSync == _emSyncVisto) return;')]),
 ('o seguidor da tela não pergunta se tem a obra', 'sessao', 'song_reader_page.dart',
  [('          possui: (String musica) => _idsDaLista().contains(musica),\n', '')]),
 ('a dica mostra a chave e não o nome', 'sessao', 'song_reader_page.dart',
  [("    return chaves.map(nomeDe).join(', ');", "    return chaves.join(', ');")]),
 ('a falta de obra leva o device que o membro escreveu', 'dart', 'transporte_da_banda.dart',
  [("      if (json['t'] != 'ack' && json['t'] != 'falta') return null;", "      if (json['t'] != 'ack') return null;")]),

 # ---- F5.2: o tom do evento chega ao leitor
 ('o leitor ignora o tom do evento', 'tela', 'song_reader_page.dart',
  [('      await _aplicarTomDoEvento(indice);\n', '')]),
 ('o leitor transpõe mesmo quando o tom do evento é o salvo', 'tela', 'song_reader_page.dart',
  [('    if (tom == null || cifra == null || cifra.key == tom) return;', '    if (tom == null || cifra == null) return;')]),
 ('o tom que chega atrasado vale para a obra nova', 'tela', 'song_reader_page.dart',
  [('      if (!mounted || _indiceBiblioteca != indice) return;\n      setState(() => _cifra = noTom);', '      if (!mounted) return;\n      setState(() => _cifra = noTom);')]),
 ('o tom do evento recusado vira erro de tela e apaga a cifra', 'tela', 'song_reader_page.dart',
  [('      ScaffoldMessenger.of(context).showSnackBar(\n        SnackBar(\n          content: Text(CoreL10n.of(context).comumErro(erro.toString())),\n        ),\n      );\n    }\n  }\n\n  /// O identificador', '      setState(() => _erro = erro);\n    }\n  }\n\n  /// O identificador')]),
 ('o tom vazio do evento conta como tom', 'tela', 'song_reader_page.dart',
  [('    return (tom == null || tom.isEmpty) ? null : tom;', '    return tom;')]),
 ('a agenda não leva o tom do evento ao palco', 'tela', 'agenda_page.dart',
  [('    final List<String?> tons = tonsDasExecucoes(evento.execucoes);', '    final List<String?> tons = const <String?>[];')]),
 ('o ensaio por evento não leva o tom ao palco', 'tela', 'ensaio_page.dart',
  [('                                      tons: tonsDasExecucoes(evento.execucoes),\n', '')]),
 ('o palco não repassa o tom ao leitor', 'tela', 'agenda_page.dart',
  [('  tonsDoEvento: tons,\n', '')]),
 ('o tom do evento segue só para a primeira música', 'tela', 'agenda_page.dart',
  [('  for (final ExecucaoAgenda execucao in execucoes) execucao.tom,', '  for (final ExecucaoAgenda execucao in execucoes.take(1)) execucao.tom,')]),

 ('sem banda a leitura oferece rede assim mesmo', 'tela', 'song_reader_page.dart',
  [('    final semBanda = !injetado && !naBanda;', '    final semBanda = false;')]),
 ('quem não conduz recebe o botão de publicar', 'tela', 'song_reader_page.dart',
  [('    final publica = injetado || (naBanda && banda.possoPublicar);', '    final publica = injetado || naBanda;')]),
 ('quem conduz também recebe o botão de seguir', 'tela', 'song_reader_page.dart',
  [('    final segue = injetado || (naBanda && !banda.possoPublicar);', '    final segue = injetado || naBanda;')]),
 ('publicar sem poder conduzir passa pela guarda', 'tela', 'song_reader_page.dart',
  [('        if (lider && !banda.possoPublicar) {', '        if (false) {')]),
 ('o transporte emprestado fecha o da banda', 'tela', 'sessao_mesh.dart',
  [('  Future<void> fechar() async {}', '  Future<void> fechar() => _dono.fechar();')]),
 ('a leitura não vigia a banda', 'tela', 'song_reader_page.dart',
  [('        _transporteVigiado = real;\n        banda.addListener(_aoMudarBanda);', '        _transporteVigiado = real;')]),
 ('sair da banda não desliga a rede da leitura', 'tela', 'song_reader_page.dart',
  [('    final saiu = !identical(banda.transporte, _transporteVigiado);', '    final saiu = false;')]),
 ('perder a condução não desliga a publicação', 'tela', 'song_reader_page.dart',
  [('    final perdeuOBastao = _publicador != null && !banda.possoPublicar;', '    final perdeuOBastao = false;')]),
 ('o nome sugerido do aparelho não é cortado', 'tela', 'banda_page.dart',
  [('      return cortarEmBytes(semFormatoInvisivel(dado), nomeDoAparelhoMaxBytes);', '      return dado;')]),
 ('o nome sugerido traz o formato invisível', 'tela', 'banda_page.dart',
  [('      return cortarEmBytes(semFormatoInvisivel(dado), nomeDoAparelhoMaxBytes);', '      return cortarEmBytes(dado, nomeDoAparelhoMaxBytes);')]),
 ('o campo do nome da banda perde o limite', 'tela', 'banda_page.dart',
  [('              LimiteDeBytes(nomeDaBandaMaxBytes),', '              LimiteDeBytes(100000),')]),
 ('o campo do aparelho (criar) perde o limite', 'tela', 'banda_page.dart',
  [('controller: _aparelho,\n            inputFormatters: const <TextInputFormatter>[\n              SemFormatoInvisivel(),\n              LimiteDeBytes(nomeDoAparelhoMaxBytes),', 'controller: _aparelho,\n            inputFormatters: const <TextInputFormatter>[\n              SemFormatoInvisivel(),\n              LimiteDeBytes(100000),')]),
 ('o campo do aparelho (entrar) perde o limite', 'tela', 'banda_page.dart',
  [('controller: _aparelho,\n              inputFormatters: const <TextInputFormatter>[\n                SemFormatoInvisivel(),\n                LimiteDeBytes(nomeDoAparelhoMaxBytes),', 'controller: _aparelho,\n              inputFormatters: const <TextInputFormatter>[\n                SemFormatoInvisivel(),\n                LimiteDeBytes(100000),')]),
 ('o limite conta letras, não bytes', 'tela', 'banda_page.dart',
  [('    final tamanho = utf8.encode(String.fromCharCode(letra)).length;', '    final tamanho = 1;')]),
 ('o corte deixa passar a letra que estoura o limite', 'tela', 'banda_page.dart',
  [('    if (bytes + tamanho > max) break;', '    if (bytes > max) break;')]),
 ('a colagem longa entra inteira', 'tela', 'banda_page.dart',
  [('    if (cortado == novo.text) return novo;\n    return TextEditingValue(', '    if (cortado == novo.text || true) return novo;\n    return TextEditingValue(')]),
 ('o iOS perde a descrição de uso da câmera', 'permissoes', 'ios/Runner/Info.plist',
  [('\t<key>NSCameraUsageDescription</key>\n\t<string>A câmera lê o QR de convite da sua banda. Nada que ela vê é gravado nem enviado.</string>\n', '')]),
 ('o iOS perde a descrição de uso da rede local', 'permissoes', 'ios/Runner/Info.plist',
  [('\t<key>NSLocalNetworkUsageDescription</key>\n\t<string>O app conversa com os aparelhos da sua banda, na mesma rede Wi-Fi, para entrar na banda e sincronizar a cifra. Nada sai da rede local.</string>\n', '')]),
 ('o macOS perde a descrição de uso da câmera', 'permissoes', 'macos/Runner/Info.plist',
  [('\t<key>NSCameraUsageDescription</key>\n\t<string>A câmera lê o QR de convite da sua banda. Nada que ela vê é gravado nem enviado.</string>\n', '')]),
 ('o Release do macOS perde a rede de saída', 'permissoes', 'macos/Runner/Release.entitlements',
  [('\t<key>com.apple.security.network.client</key>\n\t<true/>\n', '')]),
 ('o Release do macOS perde a rede de entrada', 'permissoes', 'macos/Runner/Release.entitlements',
  [('\t<key>com.apple.security.network.server</key>\n\t<true/>\n', '')]),
 ('o Release do macOS perde a câmera', 'permissoes', 'macos/Runner/Release.entitlements',
  [('\t<key>com.apple.security.device.camera</key>\n\t<true/>\n', '')]),
 ('o Release do macOS desliga o sandbox', 'permissoes', 'macos/Runner/Release.entitlements',
  [('\t<key>com.apple.security.app-sandbox</key>\n\t<true/>', '\t<key>com.apple.security.app-sandbox</key>\n\t<false/>')]),
 ('o Android perde a permissão da câmera', 'permissoes', 'android/app/src/main/AndroidManifest.xml',
  [('    <uses-permission android:name="android.permission.CAMERA"/>\n', '')]),
 ('o Android exige a câmera para instalar', 'permissoes', 'android/app/src/main/AndroidManifest.xml',
  [('<uses-feature android:name="android.hardware.camera" android:required="false"/>', '<uses-feature android:name="android.hardware.camera" android:required="true"/>')]),
 ('o Android volta a levar o cofre no backup antigo', 'permissoes', 'android/app/src/main/AndroidManifest.xml',
  [('        android:fullBackupContent="@xml/regras_de_backup_da_banda"\n', '')]),
 ('o Android volta a levar o cofre no backup novo', 'permissoes', 'android/app/src/main/AndroidManifest.xml',
  [('\n        android:dataExtractionRules="@xml/regras_de_extracao_da_banda"', '')]),
 ('o backup antigo deixa de excluir as chaves embrulhadas', 'permissoes', 'android/app/src/main/res/xml/regras_de_backup_da_banda.xml',
  [('    <exclude domain="sharedpref" path="FlutterSecureKeyStorage.xml"/>\n', '')]),
 ('a transferência entre aparelhos leva o cofre', 'permissoes', 'android/app/src/main/res/xml/regras_de_extracao_da_banda.xml',
  [('    <device-transfer>\n        <exclude domain="sharedpref" path="FlutterSecureStorage.xml"/>\n', '    <device-transfer>\n')]),

 # ---- A-11: o ouvinte TCP contra quem o ocupa (Dart)
 ('a conexão calada espera o limite do passo inteiro', 'dart', P,
  [('      final m1 = await quadros.proximo(_limites.primeiraMensagem);', '      final m1 = await quadros.proximo(_limiteDoPasso);')]),
 ('o handshake largado não devolve o lugar ao host', 'dart', P,
  [('          _host.abandonarConexao(conexao: largado);', '          null;')]),
 ('a quarentena não vale na porta', 'dart', P,
  [('        _emQuarentena(origem) ||\n', '')]),
 ('a conexão sem desfecho deixa de contar como falha', 'dart', P,
  [('      if (!concluiu) _registrarFalha(origem);', '      null;')]),
 ('toda conexão conta como falha, até a que deu certo', 'dart', P,
  [('      if (!concluiu) _registrarFalha(origem);', '      _registrarFalha(origem);')]),
 ('o pedido de pé conta como falha', 'dart', P,
  [('      concluiu = true;\n      espera = _Espera(socket, quadros, pedido);', '      espera = _Espera(socket, quadros, pedido);')]),
 ('a cópia só é desfecho depois de servida (a recusada vira falha)', 'dart', P,
  [('    aoChegarOPedido();\n    final copia = _host.copiaPara(pedido: pedido);', '    final copia = _host.copiaPara(pedido: pedido);\n    aoChegarOPedido();')]),
 ('a cópia nunca é desfecho (a servida vira falha)', 'dart', P,
  [('          aoChegarOPedido: () => concluiu = true,', '          aoChegarOPedido: () {},')]),
 ('renovar e sair contam como falha', 'dart', P,
  [('        await socket.flush();\n        concluiu = true;\n        return;', '        await socket.flush();\n        return;')]),
 ('a quarentena nunca acaba', 'dart', P,
  [('    if (_cronometro.elapsedMilliseconds < ate) return true;\n    _fichas.remove(origem);\n    return false;', '    return true;')]),
 ('a quarentena começa uma falha tarde demais', 'dart', P,
  [('    if (ficha.falhas.length >= _limites.falhasParaQuarentena) {', '    if (ficha.falhas.length > _limites.falhasParaQuarentena) {')]),
 ('as falhas velhas nunca saem da janela', 'dart', P,
  [('      ..removeWhere((quando) => agora - quando > janela)\n', '')]),
 ('abandonar_conexao não chama o núcleo (adaptador)', 'rust', R,
  [('        Ok(trava(&self.inner)?.abandonar(conexao))', '        let _ = conexao;\n        Ok(false)')]),

 # ---- o formato invisível nos nomes (a tela)
 ('o campo do nome da banda aceita formato invisível', 'tela', 'banda_page.dart',
  [('            inputFormatters: const <TextInputFormatter>[\n              SemFormatoInvisivel(),\n              LimiteDeBytes(nomeDaBandaMaxBytes),', '            inputFormatters: const <TextInputFormatter>[\n              LimiteDeBytes(nomeDaBandaMaxBytes),')]),
 ('o campo do aparelho (criar) aceita formato invisível', 'tela', 'banda_page.dart',
  [('controller: _aparelho,\n            inputFormatters: const <TextInputFormatter>[\n              SemFormatoInvisivel(),\n              LimiteDeBytes(nomeDoAparelhoMaxBytes),', 'controller: _aparelho,\n            inputFormatters: const <TextInputFormatter>[\n              LimiteDeBytes(nomeDoAparelhoMaxBytes),')]),
 ('o campo do aparelho (entrar) aceita formato invisível', 'tela', 'banda_page.dart',
  [('controller: _aparelho,\n              inputFormatters: const <TextInputFormatter>[\n                SemFormatoInvisivel(),\n                LimiteDeBytes(nomeDoAparelhoMaxBytes),', 'controller: _aparelho,\n              inputFormatters: const <TextInputFormatter>[\n                LimiteDeBytes(nomeDoAparelhoMaxBytes),')]),
 ('a tela deixa passar o controle de direção', 'tela', 'banda_page.dart',
  [('  (0x202A, 0x202E),\n', '')]),
 ('a tela deixa passar o espaço de largura zero', 'tela', 'banda_page.dart',
  [('  (0x200B, 0x200B),\n', '')]),
 ('a tela deixa passar a marca de ordem de bytes', 'tela', 'banda_page.dart',
  [('  (0xFEFF, 0xFEFF),\n', '')]),
 ('a tela tira também a junção de largura zero', 'tela', 'banda_page.dart',
  [('  (0x200B, 0x200B),\n  (0x200E, 0x200F),', '  (0x200B, 0x200F),')]),
 ('a tela não tira o controle', 'tela', 'banda_page.dart',
  [('  if (ponto <= 0x1F || (ponto >= 0x7F && ponto <= 0x9F)) return true;\n', '')]),
 ('a tela tira a faixa vizinha do controle (um ponto a mais)', 'tela', 'banda_page.dart',
  [('ponto >= 0x7F && ponto <= 0x9F', 'ponto >= 0x7F && ponto <= 0xA0')]),
 ('o formatador leva o cursor para o fim', 'tela', 'banda_page.dart',
  [('      selection: TextSelection.collapsed(offset: antes),', '      selection: TextSelection.collapsed(offset: limpo.length),')]),

 # ---- a oferta de enviar à banda ao salvar uma cifra nova (ADR-0039, regra 3)
 ('a oferta envia sozinha, sem o toque do músico', 'oferta', 'enviar_a_banda.dart',
  [("  final cifras = BandaScope.leitura(context)?.cifras;\n", "  final cifras = BandaScope.leitura(context)?.cifras;\n  if (cifras != null) unawaited(_enviarObra(mensageiro, l10n, cifras, id));\n")]),
 ('a oferta nunca traz o botão', 'oferta', 'enviar_a_banda.dart',
  [("  final cifras = BandaScope.leitura(context)?.cifras;\n", "  final CifrasDaBanda? cifras = null;\n")]),
 ('o botão da oferta manda outra obra', 'oferta', 'enviar_a_banda.dart',
  [("                  unawaited(_enviarObra(mensageiro, l10n, cifras, id)),", "                  unawaited(_enviarObra(mensageiro, l10n, cifras, '$id-x')),")]),
 ('o botão da oferta usa a tela que já pode ter fechado', 'oferta', 'enviar_a_banda.dart',
  [("              onPressed: () =>\n                  unawaited(_enviarObra(mensageiro, l10n, cifras, id)),", "              onPressed: () => unawaited(enviarObraAaBanda(context, cifras, id)),")]),
 ('a oferta não some sem o toque', 'oferta', 'enviar_a_banda.dart',
  [("      persist: false,\n", "")]),
 ('a importação não oferece o envio', 'oferta', 'library_page.dart',
  [("      dizerEOferecerEnvio(\n        context,\n        l10n.bibliotecaImportarFeito(\n          titulo.isNotEmpty ? titulo : escolhido.nome,\n        ),\n        id,\n      );\n", "      mensageiro.showSnackBar(\n        SnackBar(content: Text(l10n.bibliotecaImportarFeito(escolhido.nome))),\n      );\n")]),
 ('a importação oferece outra obra', 'oferta', 'library_page.dart',
  [("          titulo.isNotEmpty ? titulo : escolhido.nome,\n        ),\n        id,\n", "          titulo.isNotEmpty ? titulo : escolhido.nome,\n        ),\n        escolhido.nome,\n")]),
 ('a importação engole a falha de gravar e ainda oferece', 'oferta', 'library_page.dart',
  [("        await widget.salvarCifra(\n          baseDir: diretorio,\n          id: id,\n          chordpro: texto,\n        );\n", "        try {\n          await widget.salvarCifra(\n            baseDir: diretorio,\n            id: id,\n            chordpro: texto,\n          );\n        } on Object {\n          // engolida\n        }\n")]),
 ('colar a cifra não oferece o envio', 'oferta', 'library_page.dart',
  [("      if (!mounted || !nova) return;\n      dizerEOferecerEnvio(\n        context,\n        CoreL10n.of(context).bibliotecaImportarFeito(\n          titulo.isNotEmpty ? titulo : id,\n        ),\n        id,\n      );\n", "")]),
 ('colar oferece até a obra que só foi trocada', 'oferta', 'library_page.dart',
  [("      if (!mounted || !nova) return;\n", "      if (!mounted) return;\n")]),
 ('colar acha nova a obra que já existe', 'oferta', 'library_page.dart',
  [("      final nova = !_musicas.any((SongSummary obra) => obra.id == id);\n", "      const nova = true;\n")]),
 ('colar oferece o título no lugar do id', 'oferta', 'library_page.dart',
  [("          titulo.isNotEmpty ? titulo : id,\n        ),\n        id,\n", "          titulo.isNotEmpty ? titulo : id,\n        ),\n        titulo,\n")]),

 # ---- a decisão do músico sobre a cifra (ou evento) retida (ADR-0039 §5)
 ('a troca solta a gravação (grava pelo caminho que recomeça a versão)', 'decisao', 'cifras_recebidas.dart',
  [('      await _salvarTexto(\n        baseDir: diretorioBase,\n        id: envio.id,', '      await _salvar(\n        baseDir: diretorioBase,\n        id: envio.id,')]),
 ('a troca acontece sem guardar a do músico', 'decisao', 'cifras_recebidas.dart',
  [('      await _salvar(baseDir: diretorioBase, id: copia, chordpro: atual);\n      guardada = true;', '      guardada = true;')]),
 ('a cópia guarda a cifra da banda no lugar da do músico', 'decisao', 'cifras_recebidas.dart',
  [('      await _salvar(baseDir: diretorioBase, id: copia, chordpro: atual);', '      await _salvar(baseDir: diretorioBase, id: copia, chordpro: envio.conteudo);')]),
 ('a cópia pisa numa obra que o músico já tem', 'decisao', 'cifras_recebidas.dart',
  [('    if (!ocupados.contains(candidato) && idDeCifraValido(candidato)) {', '    if (idDeCifraValido(candidato)) {')]),
 ('o id da cópia passa do limite de tamanho', 'decisao', 'cifras_recebidas.dart',
  [('    final raiz = id.length + sufixo.length > _maximoDoId\n        ? id.substring(0, _maximoDoId - sufixo.length)\n        : id;', '    final raiz = id;')]),
 ('a cópia não se distingue da original na biblioteca', 'decisao', 'cifras_recebidas.dart',
  [("              '${minha.titulo.isNotEmpty ? minha.titulo : minha.id} '\n              '$sufixoDaCopia',", '              minha.titulo,')]),
 ('um título que não renomeia derruba a troca', 'decisao', 'cifras_recebidas.dart',
  [('      } on Object {\n        // A cópia existe e tem a cifra do músico; só o título continua o da\n        // original. Não vale desfazer a cópia por isso.\n      }', '      } on Object {\n        rethrow;\n      }')]),
 ('a troca que falhou diz que deu certo', 'decisao', 'cifras_recebidas.dart',
  [("      return DecisaoAplicada.falhou('$erro', copia: guardada ? copia : null);", '      return DecisaoAplicada(ResultadoDaTroca.trocada, copia: copia);')]),
 ('a falha não diz onde a cópia ficou', 'decisao', 'cifras_recebidas.dart',
  [("      return DecisaoAplicada.falhou('$erro', copia: guardada ? copia : null);", "      return DecisaoAplicada.falhou('$erro');")]),
 ('o que já é igual é trocado e copiado mesmo assim', 'decisao', 'cifras_recebidas.dart',
  [('    if (atual == envio.conteudo) {\n      return const DecisaoAplicada(ResultadoDaTroca.jaIgual);\n    }\n', '')]),
 ('sem a obra do músico, a da banda não entra', 'decisao', 'cifras_recebidas.dart',
  [('      await _salvar(\n        baseDir: diretorioBase,\n        id: envio.id,\n        chordpro: envio.conteudo,\n      );\n      return const DecisaoAplicada(ResultadoDaTroca.trocada);', '      return const DecisaoAplicada(ResultadoDaTroca.trocada);')]),
 ('a troca aceita um envio que o aparelho recusaria', 'decisao', 'cifras_recebidas.dart',
  [("    if (recusa != null) {\n      return DecisaoAplicada.falhou('não aceito (${recusa.codigo})');\n    }\n", '')]),
 ('o evento é trocado faltando cifras dele', 'decisao', 'cifras_recebidas.dart',
  [('    if (faltam.isNotEmpty) {\n      return DecisaoAplicada(ResultadoDaTroca.faltamObras, faltam: faltam);\n    }\n', '')]),
 ('o evento é trocado sem guardar o do músico', 'decisao', 'cifras_recebidas.dart',
  [('      if (minho != null) {\n        final meu =', '      if (minho != null && existentes.isEmpty) {\n        final meu =')]),
 ('a cópia do evento não se distingue do original', 'decisao', 'cifras_recebidas.dart',
  [("          nome: '${minho.nome} $sufixoDaCopia',", '          nome: minho.nome,')]),
 ('a cópia do evento leva as execuções da banda', 'decisao', 'cifras_recebidas.dart',
  [('          execucoes: meu.execucoes,', '          execucoes: evento.execucoes,')]),
 ('a leitura da versão do músico devolve a da banda', 'decisao', 'cifras_recebidas.dart',
  [('          return await _carregar(baseDir: diretorioBase, id: envio.id);\n        case TipoDeEnvio.evento:', '          return envio.conteudo;\n        case TipoDeEnvio.evento:')]),
 ('usar a da banda não tira a cifra da lista', 'decisao', 'cifras_sincronizadas.dart',
  [('      final chave = _chaveDe(r.envio);\n      _retidas.remove(chave);\n      _mantidas.remove(chave);\n      notifyListeners();', '      final chave = _chaveDe(r.envio);\n      _mantidas.remove(chave);\n      notifyListeners();')]),
 ('usar a da banda tira da lista até o que falhou', 'decisao', 'cifras_sincronizadas.dart',
  [('    if (d.resultado == ResultadoDaTroca.trocada ||\n        d.resultado == ResultadoDaTroca.jaIgual) {', '    if (true) {')]),
 ('o que já estava igual não sai da lista', 'decisao', 'cifras_sincronizadas.dart',
  [('    if (d.resultado == ResultadoDaTroca.trocada ||\n        d.resultado == ResultadoDaTroca.jaIgual) {', '    if (d.resultado == ResultadoDaTroca.trocada) {')]),
 ('manter a minha não tira a cifra da lista', 'decisao', 'cifras_sincronizadas.dart',
  [('    if (_retidas.remove(chave) != null) notifyListeners();', '    if (_retidas[chave] != null) notifyListeners();')]),
 ('manter a minha não lembra a versão que ele viu', 'decisao', 'cifras_sincronizadas.dart',
  [('    _mantidas[chave] = r.envio.conteudo;\n', '')]),
 ('manter a minha vale para qualquer versão futura', 'decisao', 'cifras_sincronizadas.dart',
  [('        if (_mantidas[chave] == r.envio.conteudo) return false;', '        if (_mantidas.containsKey(chave)) return false;')]),
 ('manter a minha não avisa a tela', 'decisao', 'cifras_sincronizadas.dart',
  [('    if (_retidas.remove(chave) != null) notifyListeners();', '    _retidas.remove(chave);')]),
 ('a tela pede a troca sem o sufixo da cópia', 'decisao', 'enviar_a_banda.dart',
  [('          sufixoDaCopia: l10n.bandaDecidirSufixoDaCopia,', "          sufixoDaCopia: '',")]),
 ('manter a minha também troca', 'decisao', 'enviar_a_banda.dart',
  [('    case _Escolha.manterMinha:\n      cifras.manterMinha(r);', "    case _Escolha.manterMinha:\n      unawaited(cifras.usarDaBanda(r, sufixoDaCopia: ''));")]),
 ('fechar o diálogo decide pela dele', 'decisao', 'enviar_a_banda.dart',
  [('  if (escolha == null) return;\n  String frase;', '  if (escolha == null) {\n    cifras.manterMinha(r);\n    return;\n  }\n  String frase;')]),
 ('o diálogo mostra a da banda no lugar da do músico', 'decisao', 'enviar_a_banda.dart',
  [('              texto: dela == null\n                  ? l10n.bandaDecidirSemMinha\n                  : _legivel(l10n, envio.tipo, dela),', '              texto: _legivel(l10n, envio.tipo, envio.conteudo),')]),
 ('o diálogo promete a cópia até quando não há a dele', 'decisao', 'enviar_a_banda.dart',
  [('            if (dela != null) ...<Widget>[', '            if (true) ...<Widget>[')]),
 ('o evento aparece como o JSON que viaja', 'decisao', 'enviar_a_banda.dart',
  [('  if (tipo == TipoDeEnvio.obra) return texto.trim();\n', '  return texto.trim();\n')]),
 ('faltar cifras do evento é dito como já igual', 'decisao', 'enviar_a_banda.dart',
  [('          ResultadoDaTroca.faltamObras => l10n.bandaDecidirFaltamObras(\n            d.faltam.length,\n          ),', '          ResultadoDaTroca.faltamObras => l10n.bandaDecidirJaIgual,')]),
 ('a falha não diz onde a cópia ficou (tela)', 'decisao', 'enviar_a_banda.dart',
  [('                : l10n.bandaDecidirFalhouComCopia(copia),', '                : l10n.bandaDecidirFalhou,')]),
 ('a tela diz que usou a da banda sem dizer onde a dele ficou', 'decisao', 'enviar_a_banda.dart',
  [('                : l10n.bandaDecidirUsada(copia),', '                : l10n.bandaDecidirUsadaSemCopia,')]),
 ('o botão Decidir abre o primeiro item da lista', 'decisao', 'enviar_a_banda.dart',
  [('                                cifras,\n                                r,\n                                _quem(r.envio.autor),', '                                cifras,\n                                retidas.first,\n                                _quem(r.envio.autor),')]),
 ('uma exceção ao trocar derruba a tela', 'decisao', 'enviar_a_banda.dart',
  [('      } on Object {\n        frase = l10n.bandaDecidirFalhou;\n      }', '      } on ArgumentError {\n        frase = l10n.bandaDecidirFalhou;\n      }')]),
]

DIRS = {'dart': DART, 'envio': DART, 'rust': RUST, 'app': DART, 'tela': DART, 'sessao': DART, 'cifras': DART, 'recebidas': DART, 'sincronizadas': DART, 'envio_telas': DART, 'oferta': DART, 'decisao': DART, 'permissoes': APP}


def rodar(grupo):
    if grupo == 'envio':
        cmd = ['flutter', 'test', 'test/envio_udp_test.dart']
        cwd = APP
    elif grupo == 'dart':
        cmd = ['flutter', 'test', 'test/banda_pareamento_test.dart', 'test/transporte_da_banda_test.dart', 'test/banda_ancora_test.dart']
        cwd = APP
    elif grupo == 'app':
        cmd = ['flutter', 'test', 'test/banda_no_app_test.dart', 'test/cofre_da_banda_test.dart']
        cwd = APP
    elif grupo == 'tela':
        cmd = ['flutter', 'test', 'test/banda_page_test.dart', 'test/nome_da_banda_test.dart', 'test/leitura_pela_banda_test.dart', 'test/song_reader_page_test.dart', 'test/agenda_page_test.dart', 'test/ensaio_page_test.dart']
        cwd = APP
    elif grupo == 'sessao':
        cmd = ['flutter', 'test', 'test/sessao_mesh_test.dart', 'test/song_reader_page_test.dart', 'test/leitura_pela_banda_test.dart']
        cwd = APP
    elif grupo == 'cifras':
        cmd = ['flutter', 'test', 'test/cifras_da_banda_test.dart', 'test/cifras_pela_ancora_test.dart']
        cwd = APP
    elif grupo == 'recebidas':
        cmd = ['flutter', 'test', 'test/cifras_recebidas_test.dart']
        cwd = APP
    elif grupo == 'sincronizadas':
        cmd = ['flutter', 'test', 'test/cifras_sincronizadas_test.dart', 'test/cifras_na_banda_test.dart']
        cwd = APP
    elif grupo == 'envio_telas':
        cmd = ['flutter', 'test', 'test/enviar_a_banda_test.dart']
        cwd = APP
    elif grupo == 'oferta':
        cmd = ['flutter', 'test', 'test/oferta_ao_salvar_test.dart', 'test/enviar_a_banda_test.dart', 'test/library_page_import_test.dart']
        cwd = APP
    elif grupo == 'decisao':
        cmd = ['flutter', 'test', 'test/decisao_da_cifra_retida_test.dart', 'test/decidir_na_tela_test.dart', 'test/cifras_recebidas_test.dart', 'test/cifras_sincronizadas_test.dart', 'test/enviar_a_banda_test.dart']
        cwd = APP
    elif grupo == 'permissoes':
        cmd = ['flutter', 'test', 'test/permissoes_das_plataformas_test.dart']
        cwd = APP
    else:
        cmd = ['cargo', 'test', '-p', 'kentron_ffi', 'banda', '--no-fail-fast']
        cwd = RAIZ
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, check=False)
    return p.returncode, p.stdout + p.stderr


def reprovados(grupo, saida):
    if grupo != 'rust':
        # "00:03 +0 -1: <arquivo>: <teste> [E]"; com um arquivo só o Flutter omite "<arquivo>: "
        achados = re.findall(r'^\S+ \+\d+ -\d+: (?:\S*\.dart: )?(.+?) \[E\]$', saida, re.MULTILINE)
        return sorted(set(achados))
    return sorted(set(re.findall(r'^test (\S+) \.\.\. FAILED', saida, re.MULTILINE)))


def nao_compilou(grupo, saida):
    if grupo != 'rust':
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

GRUPOS = ('envio', 'dart', 'rust', 'app', 'tela', 'sessao', 'cifras', 'recebidas', 'sincronizadas', 'envio_telas', 'oferta', 'decisao', 'permissoes')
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
    if grupo not in GRUPOS or (SO and not any(t in nome for t in SO.split('|'))):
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
