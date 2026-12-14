//! A banda ao vivo (ADR-0037, fatia D) em **dois aparelhos**: a âncora num, os
//! músicos no outro, pela rede de verdade. Mede o que o loopback não mede: o
//! salto conduzido pelo relé (o condutor fala com a âncora, que repassa aos
//! outros músicos) e a passagem do condutor quando o dele cai.
//!
//! Dois papéis, escolhidos por `--dart-define`:
//!
//! - `PAPEL=ancora`: abre a âncora (UDP e TCP na mesma porta), escreve o convite
//!   em `ARQ`, **aprova sozinha** quem pedir (a conferência do código de seis
//!   dígitos é humana e fica de fora da medição) e dá CONDUZIR a todos; o
//!   primeiro a entrar conduz. Também ecoa datagramas crus em `PORTA + 1`, a
//!   linha de base da rede sem o app. Encerra quando os músicos mandam `FIM`
//!   para essa porta, ou depois de `SEGUNDOS`.
//! - `PAPEL=membros`: lê o convite de `ARQ`, entra como "Teclado" e "Baixo" **no
//!   mesmo aparelho** (um só relógio mede a ida e a volta), mede o eco cru, o
//!   relé do condutor para o outro músico e, no fim, derruba o condutor e mede
//!   quanto a âncora leva para passar a condução ao outro.
//!
//! Fica em `medicoes/`, fora de `test/` (não roda na suíte: precisa de dois
//! aparelhos) e fora de `integration_test/` (o `flutter test` ali exige um
//! aparelho de destino e abriria o app; esta medição só precisa do Dart e da
//! ponte real). Os dois papéis são processos distintos, em máquinas distintas.
//! Suba a âncora primeiro, leve o convite (`ARQ`) para a outra máquina e suba os
//! músicos.
//!
//!   flutter test medicoes/banda_duas_pontas_test.dart \
//!     --dart-define=PAPEL=ancora --dart-define=IP=<ip da âncora na LAN> \
//!     --dart-define=ARQ=<caminho do convite> --dart-define=PORTA=40490
//!   flutter test medicoes/banda_duas_pontas_test.dart \
//!     --dart-define=PAPEL=membros --dart-define=ARQ=<caminho do convite>
//!
//! `AMOSTRAS` (padrão 200) é quantos estados o condutor publica, um a cada 50
//! ms. O que reprova: perda acima de 3%, p95 do relé acima de 200 ms (o teto da
//! ADR-0035 para o seguidor) ou passagem do condutor acima de 800 ms.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/ancora_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/transporte_da_banda.dart';

import '../test/suporte/banda_de_teste.dart' show esperar;
import '../test/suporte/ponte_real.dart';

const String _papel = String.fromEnvironment('PAPEL');
const String _ip = String.fromEnvironment('IP');
const String _arquivo = String.fromEnvironment('ARQ');
const int _porta = int.fromEnvironment('PORTA', defaultValue: 40490);
const int _segundos = int.fromEnvironment('SEGUNDOS', defaultValue: 300);
const int _amostras = int.fromEnvironment('AMOSTRAS', defaultValue: 200);

/// O teto de um estado do condutor até o outro músico (ADR-0035, "< 200 ms").
const double _tetoDoReleMs = 200;

/// O critério da passagem do condutor (a medida em loopback foi de ~570 ms).
const double _tetoDaPassagemMs = 800;

/// A perda tolerada de datagramas (UDP perde; o 1 Hz repõe o estado).
const double _perdaMaxima = 0.03;

void main() {
  setUpAll(abrirPonteReal);

  test('dois aparelhos: $_papel', () async {
    if (_arquivo.isEmpty) {
      fail('falta --dart-define=ARQ=<caminho do convite>');
    }
    switch (_papel) {
      case 'ancora':
        if (_ip.isEmpty) fail('falta --dart-define=IP=<ip da âncora>');
        await _ancora();
      case 'membros':
        await _membros();
      default:
        fail('use --dart-define=PAPEL=ancora ou PAPEL=membros');
    }
  }, timeout: const Timeout(Duration(seconds: _segundos + 120)));
}

// ------------------------------------------------------------------ a âncora

Future<void> _ancora() async {
  final host = HostDaBanda.criar(
    bandaNome: 'Banda de duas pontas',
    nomeDoAparelho: 'Âncora',
    agora: agoraEmSegundos(),
  );
  final ancora = await AncoraDaBanda.abrir(host: host, porta: _porta);
  final fim = Completer<void>();

  // O eco cru: o que a rede faz com um datagrama UDP, sem o app no caminho.
  final eco = await RawDatagramSocket.bind(InternetAddress.anyIPv4, _porta + 1);
  eco.listen((evento) {
    if (evento != RawSocketEvent.read) return;
    final d = eco.receive();
    if (d == null) return;
    if (utf8.decode(d.data, allowMalformed: true) == 'FIM') {
      if (!fim.isCompleted) fim.complete();
      return;
    }
    eco.send(d.data, d.address, d.port);
  });

  var aprovados = 0;
  ancora.novosPedidos.listen((pedido) async {
    try {
      await ancora.aprovar(pedido.id);
      final entrou = await esperar(
        () => host.membros().any((m) => m.chave == pedido.chave),
      );
      if (!entrou) throw StateError('${pedido.nome} aprovado e fora da lista');
      host.conceder(
        membro: pedido.chave,
        capacidades: 4,
        agora: agoraEmSegundos(),
      );
      aprovados += 1;
      if (aprovados == 1) await ancora.definirCondutor(pedido.chave);
      debugPrint('ÂNCORA aprovou ${pedido.nome} (#$aprovados)');
    } on Object catch (e) {
      debugPrint('ÂNCORA falhou ao aprovar ${pedido.nome}: $e');
    }
  });

  final convite = ancora.convidar(ip: _ip, validadeEmSegundos: _segundos);
  final destino = File(_arquivo);
  final temporario = File('${destino.path}.tmp')..writeAsStringSync(convite);
  temporario.renameSync(destino.path);
  debugPrint(
    'ÂNCORA em $_ip:${ancora.porta} (eco cru em ${_porta + 1}); '
    'convite em $_arquivo',
  );

  await fim.future.timeout(
    const Duration(seconds: _segundos),
    onTimeout: () => debugPrint('ÂNCORA: o tempo acabou sem o FIM dos músicos'),
  );
  debugPrint(
    'ÂNCORA: membros=${host.membros().length} '
    'condutor=${host.condutor() == null ? "nenhum" : "um membro"} '
    'passagens=${ancora.transporte.failovers}',
  );
  eco.close();
  await ancora.fechar();
  if (destino.existsSync()) destino.deleteSync();
}

// ----------------------------------------------------------------- os músicos

class _Musico {
  _Musico(this.nome, this.aparelho, this.transporte);

  final String nome;
  final AparelhoDaBanda aparelho;
  final TransporteDoMembro transporte;

  String get chave => aparelho.publica();
}

Future<int> _portaLivre() async {
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final porta = socket.port;
  socket.close();
  return porta;
}

Future<_Musico> _entrar(
  String convite,
  String nome,
  InternetAddress ancora,
  int portaDaAncora,
) async {
  final aparelho = AparelhoDaBanda.gerar();
  final portaUdp = await _portaLivre();
  final resposta = await entrarNaBanda(
    convite: convite,
    aparelho: aparelho,
    nome: nome,
    portaUdp: portaUdp,
    aoTerCodigo: (_) {},
  );
  final filiacao = resposta.filiacao;
  if (filiacao == null) throw StateError('$nome foi aprovado sem filiação');
  final transporte = await TransporteDoMembro.abrir(
    filiacao: filiacao,
    aparelho: aparelho,
    endereco: ancora,
    portaDoHost: portaDaAncora,
    porta: portaUdp,
    intervaloDeOla: const Duration(milliseconds: 500),
  );
  return _Musico(nome, aparelho, transporte);
}

Future<String> _lerConvite() async {
  final arquivo = File(_arquivo);
  final achou = await esperar(
    arquivo.existsSync,
    limite: const Duration(seconds: _segundos),
  );
  if (!achou) fail('o convite não apareceu em $_arquivo');
  return arquivo.readAsStringSync().trim();
}

Future<void> _membros() async {
  final convite = await _lerConvite();
  final lido = lerConvite(texto: convite);
  final ip = lido.ip;
  final portaDaAncora = lido.porta;
  if (ip == null || portaDaAncora == null) {
    fail('o convite não traz a rota da âncora');
  }
  final ancora = InternetAddress(ip);
  debugPrint('MÚSICOS: âncora em $ip:$portaDaAncora');

  final base = await _ecoCru(ancora, portaDaAncora + 1);
  _relatar('eco cru UDP (RTT)', base.latencias, base.enviados);

  final teclado = await _entrar(convite, 'Teclado', ancora, portaDaAncora);
  final baixo = await _entrar(convite, 'Baixo', ancora, portaDaAncora);
  try {
    final conduz = await esperar(
      () =>
          teclado.transporte.souCondutor &&
          baixo.transporte.condutorAtual == teclado.chave,
      limite: const Duration(seconds: 15),
    );
    expect(conduz, isTrue, reason: 'o Teclado devia conduzir e o Baixo saber');

    // O relé: o Teclado publica, a âncora repassa, o Baixo recebe.
    final cronometro = Stopwatch()..start();
    final saiu = <int, int>{};
    final latencias = <double>[];
    final assinatura = baixo.transporte.recebidas.listen((texto) {
      final chegou = cronometro.elapsedMicroseconds;
      try {
        final json = jsonDecode(texto) as Map<String, dynamic>;
        final i = json['i'];
        final quando = i is int ? saiu[i] : null;
        if (quando != null) latencias.add((chegou - quando) / 1000);
      } on Object {
        // Não é um dos estados da medição.
      }
    });
    for (var i = 0; i < _amostras; i++) {
      saiu[i] = cronometro.elapsedMicroseconds;
      teclado.transporte.enviar(
        jsonEncode(<String, Object>{'t': 'estado', 'i': i}),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await Future<void>.delayed(const Duration(seconds: 1));
    await assinatura.cancel();
    _relatar('relé Teclado → âncora → Baixo', latencias, _amostras);

    // A passagem do condutor: o Teclado some, a âncora passa a condução ao Baixo.
    final passou = baixo.transporte.condutores.firstWhere(
      (c) => c == baixo.chave,
    );
    final t0 = cronometro.elapsedMicroseconds;
    await teclado.transporte.fechar();
    var passagemMs = double.infinity;
    try {
      await passou.timeout(const Duration(seconds: 5));
      passagemMs = (cronometro.elapsedMicroseconds - t0) / 1000;
    } on TimeoutException {
      // Fica em infinito: reprova abaixo, com a medida à vista.
    }
    debugPrint(
      'MEDIDA passagem do condutor: '
      '${passagemMs.isFinite ? passagemMs.toStringAsFixed(1) : "não passou"} ms',
    );
    final baixoConduz = baixo.transporte.souCondutor;

    final perda = 1 - latencias.length / _amostras;
    final p95 = _percentil(latencias, 0.95);
    expect(
      perda,
      lessThanOrEqualTo(_perdaMaxima),
      reason: 'perda do relé: ${(perda * 100).toStringAsFixed(1)}%',
    );
    expect(p95, lessThan(_tetoDoReleMs), reason: 'p95 do relé em ms');
    expect(passagemMs, lessThan(_tetoDaPassagemMs), reason: 'passagem em ms');
    expect(baixoConduz, isTrue, reason: 'o Baixo devia conduzir agora');
  } finally {
    await _avisarFim(ancora, portaDaAncora + 1);
    await baixo.transporte.fechar();
    await teclado.transporte.fechar();
  }
}

// ------------------------------------------------------------------- medidas

class _Eco {
  _Eco(this.latencias, this.enviados);

  final List<double> latencias;
  final int enviados;
}

/// Manda [n] datagramas crus à porta de eco da âncora e mede a volta de cada um.
Future<_Eco> _ecoCru(InternetAddress ancora, int porta, {int n = 100}) async {
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final cronometro = Stopwatch()..start();
  final saiu = <int, int>{};
  final latencias = <double>[];
  socket.listen((evento) {
    if (evento != RawSocketEvent.read) return;
    final d = socket.receive();
    if (d == null || d.data.length != 4) return;
    final i = ByteData.sublistView(d.data).getUint32(0);
    final quando = saiu[i];
    if (quando != null) {
      latencias.add((cronometro.elapsedMicroseconds - quando) / 1000);
    }
  });
  for (var i = 0; i < n; i++) {
    final dados = Uint8List(4);
    ByteData.sublistView(dados).setUint32(0, i);
    saiu[i] = cronometro.elapsedMicroseconds;
    socket.send(dados, ancora, porta);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  await Future<void>.delayed(const Duration(seconds: 1));
  socket.close();
  return _Eco(latencias, n);
}

Future<void> _avisarFim(InternetAddress ancora, int porta) async {
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  for (var i = 0; i < 3; i++) {
    socket.send(utf8.encode('FIM'), ancora, porta);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  socket.close();
}

double _percentil(List<double> valores, double p) {
  if (valores.isEmpty) return double.infinity;
  final ordenados = List<double>.of(valores)..sort();
  final i = math.min(ordenados.length - 1, (ordenados.length * p).ceil() - 1);
  return ordenados[math.max(0, i)];
}

void _relatar(String nome, List<double> latencias, int enviados) {
  if (latencias.isEmpty) {
    debugPrint('MEDIDA $nome: nenhuma amostra de $enviados');
    return;
  }
  String f(double v) => v.toStringAsFixed(1);
  final ordenados = List<double>.of(latencias)..sort();
  debugPrint(
    'MEDIDA $nome: ${latencias.length}/$enviados; '
    'mín ${f(ordenados.first)} · mediana ${f(_percentil(latencias, 0.5))} · '
    'p95 ${f(_percentil(latencias, 0.95))} · máx ${f(ordenados.last)} ms',
  );
}
