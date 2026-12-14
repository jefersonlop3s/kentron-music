//! A sessão ao vivo (ADR-0035) com o **app nas duas pontas**: o líder publica, o
//! seguidor aplica e devolve o ACK, e o líder **mede** o tempo até cada ACK.
//! Usa o `PublicadorDeSessao`, o `SeguidorDeSessao` e o transporte real do app,
//! sem alterar nenhum deles: só um decorador mede o que passa pelo transporte.
//!
//! O líder percorre as três mudanças que a ADR-0035 exige que o seguidor
//! reflita (próxima música, pausa e retomada) e exige o ACK de cada uma em até
//! 200 ms (o "seguidor aplica em < 200 ms" do aceite: o ACK só sai depois de
//! aplicar, então o tempo de ida e volta é um teto para a aplicação). Depois
//! mede, por `JANELA` segundos (padrão 10), quantos dos estados periódicos
//! receberam ACK e como se distribui a volta (mínimo, mediana, p95 e máximo;
//! só relatados, sem limite).
//!
//! Três modos, escolhidos por `--dart-define`:
//!
//! - sem `PAPEL` (o padrão): **líder e seguidor no mesmo aparelho**, cada um com
//!   o seu soquete. Roda sozinho em qualquer plataforma e prova o transporte e
//!   o protocolo, **não a rede entre dois aparelhos**.
//! - `PAPEL=seguidor`: só o seguidor. **Suba este primeiro**, no outro aparelho.
//! - `PAPEL=lider`: só o líder, depois que o seguidor já estiver escutando.
//!
//! `VIA=broadcast` (o padrão, o transporte do v1), `VIA=multicast` ou
//! `VIA=unicast` (o `TransporteUnicast`, que descobre o par pelo remetente).
//! `SEGUNDOS` é o quanto cada ponta espera pela outra (padrão 90) e `JANELA` é
//! a duração, em segundos, da medição dos estados periódicos (padrão 10).
//! `VOLTAS` acrescenta ciclos de pausa e retomada (padrão 0): todas as mudanças
//! entram na distribuição da volta, e **cada uma** tem de ficar abaixo de 200 ms.
//!
//!   flutter test integration_test/mesh_duas_pontas_test.dart -d <aparelho>
//!   # dois aparelhos, na mesma sub-rede (o seguidor primeiro):
//!   flutter test integration_test/mesh_duas_pontas_test.dart -d windows \
//!     --dart-define=PAPEL=seguidor
//!   flutter test integration_test/mesh_duas_pontas_test.dart -d macos \
//!     --dart-define=PAPEL=lider
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

const String _papel = String.fromEnvironment('PAPEL');
const String _via = String.fromEnvironment('VIA', defaultValue: 'broadcast');
const int _segundos = int.fromEnvironment('SEGUNDOS', defaultValue: 90);
const int _janela = int.fromEnvironment('JANELA', defaultValue: 10);

/// Quantos ciclos extras de pausa e retomada o líder faz depois das três
/// mudanças de sempre (padrão 0). Mais mudanças dão a distribuição da volta.
const int _voltas = int.fromEnvironment('VOLTAS', defaultValue: 0);

/// O teto de ida e volta por mudança (ADR-0035: seguidor aplica em < 200 ms).
const int _tetoDoAckMs = 200;

Future<TransporteDeSessao> _abrir() async {
  switch (_via) {
    case 'broadcast':
      return TransporteBroadcast.abrir();
    case 'multicast':
      return TransporteMulticast.abrir();
    case 'unicast':
      return TransporteUnicast.abrir();
  }
  throw ArgumentError.value(_via, 'VIA', 'use broadcast, multicast ou unicast');
}

/// A porta do seguidor quando os dois lados estão no mesmo aparelho.
const int _portaDoSeguidorLocal = 40486;

/// O transporte de cada lado quando líder e seguidor estão no **mesmo
/// aparelho**. O unicast não divide a porta (o datagrama vai a um soquete só),
/// então o seguidor escuta noutra e cada um já conhece o outro: aqui não há
/// descoberta por broadcast (o seguidor, noutra porta, nem o ouviria); ela é
/// o que o modo de dois aparelhos prova.
Future<TransporteDeSessao> _abrirLocal({required bool lider}) async {
  if (_via != 'unicast') return _abrir();
  if (lider) {
    return TransporteUnicast.abrir(
      paresIniciais: <(InternetAddress, int)>[
        (InternetAddress.loopbackIPv4, _portaDoSeguidorLocal),
      ],
    );
  }
  return TransporteUnicast.abrir(
    porta: _portaDoSeguidorLocal,
    destinosDeDescoberta: const <InternetAddress>[],
    paresIniciais: <(InternetAddress, int)>[
      (InternetAddress.loopbackIPv4, TransporteUnicast.portaPadrao),
    ],
  );
}

/// Envolve um transporte e anota **quando** cada estado saiu e cada ACK voltou.
/// Não muda nada do que passa: o app fala com ele como com o transporte real.
class _Medido implements TransporteDeSessao {
  _Medido(this._base) {
    _assinatura = _base.recebidas.listen((texto) {
      final agora = relogio.elapsedMicroseconds;
      final mensagem = MensagemDeSessao.decodificar(texto);
      if (mensagem != null && mensagem.ehAck) {
        ackEm.putIfAbsent(mensagem.seq, () => agora);
      }
      if (mensagem != null && mensagem.ehEstado) {
        estadosRecebidos.add(mensagem);
        ultimoEstadoEm = agora;
      }
      _recebidas.add(texto);
    });
  }

  final TransporteDeSessao _base;
  late final StreamSubscription<String> _assinatura;
  final StreamController<String> _recebidas =
      StreamController<String>.broadcast();
  final Stopwatch relogio = Stopwatch()..start();

  /// `seq` -> instante (µs) em que o estado saiu.
  final Map<int, int> enviadoEm = <int, int>{};

  /// `seq` -> instante (µs) do primeiro ACK.
  final Map<int, int> ackEm = <int, int>{};

  /// Os estados que chegaram (no seguidor).
  final List<MensagemDeSessao> estadosRecebidos = <MensagemDeSessao>[];
  int? ultimoEstadoEm;

  @override
  void enviar(String dados) {
    final mensagem = MensagemDeSessao.decodificar(dados);
    if (mensagem != null && mensagem.ehEstado) {
      enviadoEm[mensagem.seq] = relogio.elapsedMicroseconds;
    }
    _base.enviar(dados);
  }

  @override
  Stream<String> get recebidas => _recebidas.stream;

  /// Ida e volta do estado `seq`, em ms; `null` se ainda não houve ACK.
  double? rttMs(int seq) {
    final saiu = enviadoEm[seq];
    final voltou = ackEm[seq];
    if (saiu == null || voltou == null) return null;
    return (voltou - saiu) / 1000.0;
  }

  @override
  Future<void> fechar() async {
    await _assinatura.cancel();
    await _recebidas.close();
    await _base.fechar();
  }
}

Future<bool> _ate(bool Function() condicao, Duration limite) async {
  final fim = DateTime.now().add(limite);
  while (DateTime.now().isBefore(fim)) {
    if (condicao()) return true;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  return condicao();
}

/// O líder: espera o primeiro ACK, muda a sessão três vezes e mede a volta.
/// Ao terminar **para de publicar** (o seguidor usa esse silêncio para encerrar).
Future<void> _lider(_Medido transporte) async {
  final sessao = SessaoDePalco(musicas: const <String>['a', 'b', 'c']);
  final publicador = PublicadorDeSessao(
    transporte: transporte,
    sessao: sessao,
    device: 'lider',
    sessaoId: 'duas-pontas',
    intervalo: const Duration(seconds: 1),
  );
  try {
    await _percorrer(transporte, sessao, publicador);
  } finally {
    publicador.dispose();
  }
}

Future<void> _percorrer(
  _Medido transporte,
  SessaoDePalco sessao,
  PublicadorDeSessao publicador,
) async {
  final achou = await _ate(
    () => transporte.ackEm.isNotEmpty,
    const Duration(seconds: _segundos),
  );
  expect(
    achou,
    isTrue,
    reason: 'nenhum ACK em $_segundos s: o seguidor não respondeu',
  );

  final medidas = <String, double?>{};
  final mudancas = <double>[]; // a volta de cada mudança que teve ACK
  var mudancasSemAck = 0;
  Future<void> mudar(String nome, void Function() acao) async {
    acao();
    final seq = publicador.seq; // a mudança publica na hora, com o seq novo
    final voltou = await _ate(
      () => transporte.ackEm.containsKey(seq),
      const Duration(seconds: 5),
    );
    final rtt = voltou ? transporte.rttMs(seq) : null;
    medidas.putIfAbsent(nome, () => rtt);
    if (rtt == null) {
      mudancasSemAck += 1;
    } else {
      mudancas.add(rtt);
    }
    // Deixa o ciclo do 1 Hz seguir sem encavalar a próxima mudança.
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  await mudar('proxima', sessao.proxima);
  await mudar('pausa', sessao.pausar);
  await mudar('retomada', sessao.retomar);
  for (var i = 0; i < _voltas; i++) {
    await mudar('pausa', sessao.pausar);
    await mudar('retomada', sessao.retomar);
  }

  // Os estados periódicos (1 Hz) por `_janela` s: quantos receberam ACK.
  final primeiro = publicador.seq + 1;
  await Future<void>.delayed(const Duration(seconds: _janela));
  final ultimo = publicador.seq;
  var enviados = 0;
  var confirmados = 0;
  final rtts = <double>[];
  for (var seq = primeiro; seq <= ultimo; seq++) {
    if (!transporte.enviadoEm.containsKey(seq)) continue;
    enviados += 1;
    final rtt = transporte.rttMs(seq);
    if (rtt != null) {
      confirmados += 1;
      rtts.add(rtt);
    }
  }
  rtts.sort();
  String ms(double? v) => v == null ? 'sem ACK' : '${v.toStringAsFixed(1)} ms';
  debugPrint(
    'MEDICAO duas-pontas lider via=$_via '
    'proxima=${ms(medidas['proxima'])} pausa=${ms(medidas['pausa'])} '
    'retomada=${ms(medidas['retomada'])} '
    'mudancas=${mudancas.length + mudancasSemAck} '
    'mud_mediana=${mudancas.isEmpty ? '-' : ms((List<double>.of(mudancas)..sort())[mudancas.length ~/ 2])} '
    'mud_p95=${mudancas.isEmpty ? '-' : ms((List<double>.of(mudancas)..sort())[((mudancas.length - 1) * 0.95).round()])} '
    'mud_max=${mudancas.isEmpty ? '-' : ms(mudancas.reduce((a, b) => a > b ? a : b))} '
    'periodicos=$confirmados/$enviados '
    'rtt_min=${rtts.isEmpty ? '-' : ms(rtts.first)} '
    'rtt_mediana=${rtts.isEmpty ? '-' : ms(rtts[rtts.length ~/ 2])} '
    'rtt_p95=${rtts.isEmpty ? '-' : ms(rtts[((rtts.length - 1) * 0.95).round()])} '
    'rtt_max=${rtts.isEmpty ? '-' : ms(rtts.last)}',
  );

  for (final nome in <String>['proxima', 'pausa', 'retomada']) {
    final rtt = medidas[nome];
    expect(rtt, isNotNull, reason: 'sem ACK para a mudança "$nome" em 5 s');
    expect(
      rtt!,
      lessThanOrEqualTo(_tetoDoAckMs.toDouble()),
      reason: 'a volta de "$nome" passou de $_tetoDoAckMs ms (ADR-0035)',
    );
  }
  expect(
    mudancasSemAck,
    0,
    reason: '$mudancasSemAck mudança(s) sem ACK em 5 s',
  );
  final pior = mudancas.reduce((a, b) => a > b ? a : b);
  expect(
    pior,
    lessThanOrEqualTo(_tetoDoAckMs.toDouble()),
    reason:
        'a pior volta entre ${mudancas.length} mudanças foi '
        '${pior.toStringAsFixed(1)} ms, acima de $_tetoDoAckMs ms (ADR-0035)',
  );
  expect(confirmados, greaterThan(0), reason: 'nenhum periódico teve ACK');
}

/// O seguidor: aplica o que chega (pelo `SeguidorDeSessao`) e termina quando o
/// líder cala por 4 s; depois confere que viu as três mudanças.
Future<void> _seguidor(_Medido transporte, {required String device}) async {
  final seguidor = SeguidorDeSessao(transporte: transporte, device: device);
  try {
    await _conferir(transporte);
  } finally {
    seguidor.dispose();
  }
}

Future<void> _conferir(_Medido transporte) async {
  final recebeu = await _ate(
    () => transporte.estadosRecebidos.isNotEmpty,
    const Duration(seconds: _segundos),
  );
  expect(
    recebeu,
    isTrue,
    reason: 'nenhum estado em $_segundos s: o líder não chegou',
  );
  final inicio = transporte.relogio.elapsedMicroseconds;
  await _ate(() {
    final ultimo = transporte.ultimoEstadoEm ?? inicio;
    return transporte.relogio.elapsedMicroseconds - ultimo > 4000000;
  }, const Duration(seconds: _segundos + 60));

  final estados = transporte.estadosRecebidos;
  final iPausa = estados.indexWhere((e) => e.pausado);
  final retomou = iPausa >= 0 && estados.skip(iPausa).any((e) => !e.pausado);
  debugPrint(
    'MEDICAO duas-pontas seguidor via=$_via estados=${estados.length} '
    'viu_proxima=${estados.any((e) => e.indice == 1)} '
    'viu_pausa=${iPausa >= 0} viu_retomada=$retomou',
  );
  expect(
    estados.any((e) => e.indice == 1),
    isTrue,
    reason: 'não viu a próxima',
  );
  expect(iPausa, greaterThanOrEqualTo(0), reason: 'não viu a pausa');
  expect(retomou, isTrue, reason: 'não viu a retomada depois da pausa');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const folga = Duration(seconds: _segundos * 2 + 90 + _janela + _voltas * 8);

  switch (_papel) {
    case 'lider':
      testWidgets('líder: o seguidor aplica e o ACK volta', (tester) async {
        final transporte = _Medido(await _abrir());
        addTearDown(transporte.fechar);
        await _lider(transporte);
      }, timeout: const Timeout(folga));
    case 'seguidor':
      testWidgets('seguidor: aplica o estado e responde o ACK', (tester) async {
        final transporte = _Medido(await _abrir());
        addTearDown(transporte.fechar);
        await _seguidor(transporte, device: 'seguidor');
      }, timeout: const Timeout(folga));
    case '':
      testWidgets('líder e seguidor no mesmo aparelho', (tester) async {
        final doLider = _Medido(await _abrirLocal(lider: true));
        final doSeguidor = _Medido(await _abrirLocal(lider: false));
        addTearDown(doLider.fechar);
        addTearDown(doSeguidor.fechar);
        await Future.wait(<Future<void>>[
          _lider(doLider),
          _seguidor(doSeguidor, device: 'seguidor'),
        ]);
      }, timeout: const Timeout(folga));
    default:
      throw ArgumentError.value(_papel, 'PAPEL', 'use lider, seguidor ou nada');
  }
}
