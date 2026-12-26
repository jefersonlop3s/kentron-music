import 'package:kentron_app/src/rust/bridge.dart';

/// Os filtros avançados da biblioteca (delta (a) da prévia, E-004 F8.2): o
/// músico restringe a lista por **tom**, **compasso** e faixa de **andamento**.
///
/// O filtro só **esconde**; não muda a obra nem a ordem. Campo vazio no filtro
/// = sem restrição. Obra **sem** o campo filtrado (sem tom, sem compasso, sem
/// andamento) **não passa** por aquele filtro: dizer "tom G" e ver uma obra sem
/// tom na lista seria afirmar o que a biblioteca não sabe.
class FiltroDaBiblioteca {
  const FiltroDaBiblioteca({
    this.tom,
    this.compasso,
    this.bpmMinimo,
    this.bpmMaximo,
    this.soComAudio = false,
  });

  /// Sem nenhuma restrição.
  static const FiltroDaBiblioteca nenhum = FiltroDaBiblioteca();

  final String? tom;
  final String? compasso;
  final double? bpmMinimo;
  final double? bpmMaximo;

  /// Só as que têm gravação.
  final bool soComAudio;

  /// Quantas restrições estão valendo (para o indicador do botão).
  int get ativos =>
      (tom == null ? 0 : 1) +
      (compasso == null ? 0 : 1) +
      (bpmMinimo == null && bpmMaximo == null ? 0 : 1) +
      (soComAudio ? 1 : 0);

  bool get ativo => ativos > 0;

  /// O que o diálogo escolheu, dito em poucas letras: “G · 4/4 · 90–120 BPM”.
  String get resumo {
    String numero(double? v) => v == null ? '' : v.round().toString();
    return <String>[
      ?tom,
      ?compasso,
      if (bpmMinimo != null || bpmMaximo != null)
        '${numero(bpmMinimo)}–${numero(bpmMaximo)} BPM',
    ].join(' · ');
  }

  FiltroDaBiblioteca copiarCom({
    String? Function()? tom,
    String? Function()? compasso,
    double? Function()? bpmMinimo,
    double? Function()? bpmMaximo,
    bool? soComAudio,
  }) => FiltroDaBiblioteca(
    tom: tom == null ? this.tom : tom(),
    compasso: compasso == null ? this.compasso : compasso(),
    bpmMinimo: bpmMinimo == null ? this.bpmMinimo : bpmMinimo(),
    bpmMaximo: bpmMaximo == null ? this.bpmMaximo : bpmMaximo(),
    soComAudio: soComAudio ?? this.soComAudio,
  );

  /// `true` se a obra passa por **todas** as restrições valendo.
  bool aceita(SongSummary obra) {
    if (soComAudio && !obra.temGravacao) return false;
    if (tom != null && !_igual(obra.key, tom)) return false;
    if (compasso != null && !_igual(obra.time, compasso)) return false;
    if (bpmMinimo != null || bpmMaximo != null) {
      final bpm = obra.bpm;
      if (bpm == null) return false;
      if (bpmMinimo != null && bpm < bpmMinimo!) return false;
      if (bpmMaximo != null && bpm > bpmMaximo!) return false;
    }
    return true;
  }

  static bool _igual(String? a, String? b) =>
      (a ?? '').trim().toLowerCase() == (b ?? '').trim().toLowerCase();
}

/// As obras que passam pelo filtro, **na ordem em que vieram**. Não altera a
/// lista recebida.
List<SongSummary> filtrarObras(
  List<SongSummary> obras,
  FiltroDaBiblioteca filtro,
) => filtro.ativo
    ? obras.where(filtro.aceita).toList()
    : List<SongSummary>.of(obras);

/// Os valores distintos que o músico pode escolher, tirados **da própria
/// biblioteca** (nunca uma lista fixa de tons que ela não tem), na ordem em que
/// aparecem pela primeira vez, sem vazios e sem repetir por caixa.
List<String> valoresDistintos(
  Iterable<SongSummary> obras,
  String? Function(SongSummary) campo,
) {
  final vistos = <String>{};
  final saida = <String>[];
  for (final obra in obras) {
    final valor = (campo(obra) ?? '').trim();
    if (valor.isEmpty) continue;
    if (vistos.add(valor.toLowerCase())) saida.add(valor);
  }
  return saida;
}
