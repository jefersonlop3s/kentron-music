/// Onde há voz, **no tempo**: a fração de quadros com voz em cada passo.
///
/// O gate de presença (`vocalPresente`) responde "a faixa tem voz?" — uma
/// resposta só. O transcritor precisa de outra: "**este trecho** tem voz?".
/// Sem ela ele não sabe distinguir uma janela que o Whisper esvaziou de uma
/// que é instrumental de verdade (medido em 2026-12-22: 30 s de canto viraram
/// um crédito inventado, e o mesmo crédito sai em intro instrumental).
class PerfilVocal {
  const PerfilVocal({required this.passoMs, required this.fracoes});

  /// Largura de cada intervalo do perfil.
  final int passoMs;

  /// Fração (0..1) de quadros válidos em cada intervalo, desde o 0 s.
  final List<double> fracoes;

  int get duracaoMs => passoMs * fracoes.length;

  /// A voz média entre [deMs] e [ateMs]. **Fora do perfil devolve 1** (não se
  /// sabe: nunca descartar texto por falta de informação).
  double vozEm(int deMs, int ateMs) {
    if (fracoes.isEmpty || passoMs <= 0) return 1.0;
    final de = deMs < 0 ? 0 : deMs;
    if (ateMs <= de || de >= duracaoMs) return 1.0;
    final primeiro = de ~/ passoMs;
    var ultimo = (ateMs - 1) ~/ passoMs;
    if (ultimo >= fracoes.length) ultimo = fracoes.length - 1;
    var soma = 0.0;
    var n = 0;
    for (var i = primeiro; i <= ultimo; i++) {
      soma += fracoes[i];
      n++;
    }
    return n == 0 ? 1.0 : soma / n;
  }

  /// Há voz no trecho? O limiar é o mesmo do gate da faixa inteira (0,1).
  bool temVoz(int deMs, int ateMs, {double limiar = limiarDeVoz}) =>
      vozEm(deMs, ateMs) >= limiar;
}

/// Fração mínima de quadros válidos para dizer que há voz (medido em
/// 2026-12-08: instrumental 0,002–0,005; vozes 0,44–0,52).
const double limiarDeVoz = 0.1;

/// Abaixo disto o trecho é **silêncio vocal**: nenhum texto curto sobrevive ali.
const double limiarSemVoz = 0.03;
