import 'package:kentron_app/src/rust/bridge.dart';

/// Como a biblioteca se ordena (pedido do dono, 2026-12-10).
///
/// O músico procura a obra por **quem canta**, pelo **nome**, pelo **tom**, pelo
/// **andamento** ou pelo **compasso** — e, no ensaio, por uma combinação
/// (artista → tom → andamento → compasso).
///
/// **Tom da banda:** o modelo da biblioteca só guarda o **tom original**. O tom
/// da banda é o da **execução na agenda** (`ExecucaoAgenda.tom`), que é por
/// evento, não por obra — por isso a ordem por tom usa o original, e assim fica
/// declarado em vez de inventar um campo que não existe.
enum OrdemDaBiblioteca {
  artista,
  musica,
  tom,
  andamento,
  compasso,

  /// Artista → tom → andamento → compasso, com desempate pelo título. É a ordem
  /// de ensaio: junta as obras do mesmo artista e, dentro dele, caminha do tom
  /// mais grave ao agudo.
  ensaio,
}

/// Ordena **sem tocar** na lista original (o `ListView` recebe uma cópia).
List<SongSummary> ordenarObras(
  List<SongSummary> obras,
  OrdemDaBiblioteca ordem,
) {
  final copia = List<SongSummary>.of(obras);
  int porTexto(String? a, String? b) =>
      (a ?? '').toLowerCase().compareTo((b ?? '').toLowerCase());
  // Vazios vão para o fim em toda ordem: obra sem tom não pode abrir a lista.
  int comVazios(String? a, String? b, {bool numerico = false}) {
    final va = (a ?? '').trim();
    final vb = (b ?? '').trim();
    if (va.isEmpty && vb.isEmpty) return 0;
    if (va.isEmpty) return 1;
    if (vb.isEmpty) return -1;
    if (numerico) {
      return (double.tryParse(va) ?? 0).compareTo(double.tryParse(vb) ?? 0);
    }
    return va.toLowerCase().compareTo(vb.toLowerCase());
  }

  int porArtista(SongSummary a, SongSummary b) =>
      porTexto(a.artist ?? a.interprete, b.artist ?? b.interprete);
  int porTom(SongSummary a, SongSummary b) => comVazios(a.key, b.key);
  int porBpm(SongSummary a, SongSummary b) => comVazios(
    a.bpm?.toStringAsFixed(0),
    b.bpm?.toStringAsFixed(0),
    numerico: true,
  );
  int porCompasso(SongSummary a, SongSummary b) => comVazios(a.time, b.time);
  int porTitulo(SongSummary a, SongSummary b) => porTexto(a.titulo, b.titulo);

  int comparar(SongSummary a, SongSummary b) {
    switch (ordem) {
      case OrdemDaBiblioteca.artista:
        return porArtista(a, b) == 0 ? porTitulo(a, b) : porArtista(a, b);
      case OrdemDaBiblioteca.musica:
        return porTitulo(a, b);
      case OrdemDaBiblioteca.tom:
        return porTom(a, b) == 0 ? porTitulo(a, b) : porTom(a, b);
      case OrdemDaBiblioteca.andamento:
        return porBpm(a, b) == 0 ? porTitulo(a, b) : porBpm(a, b);
      case OrdemDaBiblioteca.compasso:
        return porCompasso(a, b) == 0 ? porTitulo(a, b) : porCompasso(a, b);
      case OrdemDaBiblioteca.ensaio:
        for (final passo in <int Function(SongSummary, SongSummary)>[
          porArtista,
          porTom,
          porBpm,
          porCompasso,
        ]) {
          final r = passo(a, b);
          if (r != 0) return r;
        }
        return porTitulo(a, b);
    }
  }

  copia.sort(comparar);
  return copia;
}
