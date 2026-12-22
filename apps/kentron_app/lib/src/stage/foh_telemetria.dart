/// Telemetria FOH (E-006 F4.4): LUFS por linha, mutes e cena.
///
/// O modelo **não inventa medição**: `lufs == null` é abstenção explícita (a
/// linha existe, mas não há áudio medido no palco). Quando a captura/medição
/// real existir, ela preenche o valor; a tela só mostra o que veio.
class LinhaFoh {
  LinhaFoh({required this.nome, this.lufs, this.mudo = false});

  /// Nome da linha (dado do operador/equipamento; não é texto de interface).
  final String nome;

  /// LUFS integrado medido, ou `null` para abstenção.
  double? lufs;

  /// Estado de mute da linha (ação do operador).
  bool mudo;
}

class FohTelemetria {
  FohTelemetria({
    List<LinhaFoh> linhas = const <LinhaFoh>[],
    List<String> cenas = const <String>[],
    this.cena,
  }) : linhas = List<LinhaFoh>.of(linhas),
       cenas = List<String>.of(cenas);

  final List<LinhaFoh> linhas;
  final List<String> cenas;

  /// A cena ativa, quando há cenas declaradas.
  String? cena;

  void alternarMudo(int indice) {
    if (indice < 0 || indice >= linhas.length) return;
    linhas[indice].mudo = !linhas[indice].mudo;
  }

  void definirCena(String valor) {
    if (cenas.contains(valor)) cena = valor;
  }
}
