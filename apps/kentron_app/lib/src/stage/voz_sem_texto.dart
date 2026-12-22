import '../rust/bridge.dart';
import 'perfil_vocal.dart';

/// Um trecho do áudio, em milissegundos.
typedef TrechoSemTexto = ({int deMs, int ateMs});

/// Onde **há voz e nenhuma palavra** foi transcrita.
///
/// É o que impede a perda silenciosa: o músico vê "1:35–2:05" e vai ouvir o
/// trecho, em vez de achar que a letra está completa (GAP 2026-12-22: 30 s de
/// canto viraram quatro palavras sem aviso algum).
///
/// Um intervalo de 500 ms conta como **com voz** quando a fração de quadros
/// válidos passa de [vozMinima]; conta como **coberto** quando alguma palavra o
/// toca, com [folgaMs] de folga (nota sustentada não é buraco). Intervalos
/// descobertos a até [uniaoMs] um do outro formam um trecho só, e só trecho de
/// [minimoMs] ou mais é avisado.
List<TrechoSemTexto> trechosComVozSemTexto(
  PerfilVocal perfil,
  List<PalavraTempo> palavras, {
  int minimoMs = 6000,
  double vozMinima = 0.3,
  int folgaMs = 1500,
  int uniaoMs = 1500,
}) {
  final passo = perfil.passoMs;
  if (passo <= 0 || perfil.fracoes.isEmpty) return <TrechoSemTexto>[];
  final cobertos = <({int de, int ate})>[
    for (final p in palavras)
      (
        de: (p.inicioS * 1000).round() - folgaMs,
        ate: (p.fimS * 1000).round() + folgaMs,
      ),
  ];
  final descobertos = <int>[];
  for (var i = 0; i < perfil.fracoes.length; i++) {
    if (perfil.fracoes[i] < vozMinima) continue;
    final de = i * passo;
    final ate = de + passo;
    final coberto = cobertos.any((c) => c.de < ate && c.ate > de);
    if (!coberto) descobertos.add(i);
  }
  final trechos = <TrechoSemTexto>[];
  final folgaEmPassos = (uniaoMs / passo).ceil();
  var i = 0;
  while (i < descobertos.length) {
    var j = i;
    while (j + 1 < descobertos.length &&
        descobertos[j + 1] - descobertos[j] <= folgaEmPassos + 1) {
      j++;
    }
    final de = descobertos[i] * passo;
    final ate = (descobertos[j] + 1) * passo;
    if (ate - de >= minimoMs) trechos.add((deMs: de, ateMs: ate));
    i = j + 1;
  }
  return trechos;
}

/// "1:35" — minuto e segundo, o que o músico procura no player.
String minutoESegundo(int ms) {
  final total = (ms / 1000).floor();
  final m = total ~/ 60;
  final s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// "1:35–2:05, 3:10–3:20" — a lista que a tela mostra.
String descreverTrechos(List<TrechoSemTexto> trechos) => trechos
    .map((t) => '${minutoESegundo(t.deMs)}–${minutoESegundo(t.ateMs)}')
    .join(', ');
