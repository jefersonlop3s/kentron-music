import 'package:kentron_app/src/rust/bridge.dart';

/// O trecho de acorde que **soa** em [segundos] — `inicioS <= s < fimS`.
///
/// É a leitura do relatório do motor (tempo por trecho), não uma previsão: o
/// que não está no relatório continua `null` (o motor abstém, a tela não
/// inventa).
TrechoAcorde? acordeEm(List<TrechoAcorde> trechos, double segundos) {
  for (final trecho in trechos) {
    if (segundos >= trecho.inicioS && segundos < trecho.fimS) return trecho;
  }
  return null;
}

/// O índice do trecho que **soa** em [segundos] — o mesmo critério de
/// [acordeEm], mas preservando a posição na lista para quem precisa alinhar o
/// relatório à cifra. Fora de qualquer trecho devolve `null` (abstenção).
int? indiceDoAcordeEm(List<TrechoAcorde> trechos, double segundos) {
  for (var i = 0; i < trechos.length; i++) {
    final trecho = trechos[i];
    if (segundos >= trecho.inicioS && segundos < trecho.fimS) return i;
  }
  return null;
}

/// O próximo acorde **diferente** do atual e quantos segundos faltam para ele.
///
/// Repetir o mesmo acorde não é "o que vem" — o músico quer a próxima mudança.
TrechoAcordeProximo? proximoAcorde(
  List<TrechoAcorde> trechos,
  double segundos,
) {
  final atual = acordeEm(trechos, segundos);
  for (final (indice, trecho) in trechos.indexed) {
    if (trecho.inicioS <= segundos) continue;
    if (atual != null && trecho.acorde == atual.acorde) continue;
    return TrechoAcordeProximo(
      indice: indice,
      acorde: trecho,
      faltamS: trecho.inicioS - segundos,
    );
  }
  return null;
}

/// O "depois": o acorde, a posição dele na lista e o tempo até ele.
class TrechoAcordeProximo {
  const TrechoAcordeProximo({
    required this.indice,
    required this.acorde,
    required this.faltamS,
  });

  final int indice;
  final TrechoAcorde acorde;
  final double faltamS;
}
