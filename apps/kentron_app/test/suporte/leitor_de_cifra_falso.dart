//! O leitor de cifra dos testes de tela: entende só o ChordPro simples, para a tela
//! não depender do núcleo. A leitura de verdade, nas duas formas, está provada em
//! `crates/notation_bundle/src/texto_colado.rs` e, pela ponte, em `bridge_test.dart`.
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/colar_cifra_page.dart';

String? _dado(String texto, String chave) =>
    RegExp('\\{$chave: *([^}]*)\\}').firstMatch(texto)?.group(1);

final _acorde = RegExp(r'\[([A-G][^\]]*)\]');

LeitorDeCifra leitorFalso({String? tomDosAcordes}) => LeitorDeCifra(
  reconhecer: ({required String texto}) async {
    if (texto.trim().isEmpty) throw StateError('texto vazio');
    final tom = _dado(texto, 'key');
    return CifraReconhecida(
      chordpro: texto,
      titulo: _dado(texto, 'title') ?? '',
      artista: _dado(texto, 'artist'),
      tom: tom ?? tomDosAcordes,
      tomDeduzido: tom == null && tomDosAcordes != null,
      acordes: <String?>{
        for (final m in _acorde.allMatches(texto)) m.group(1),
      }.length,
    );
  },
  comDados:
      ({
        required String chordpro,
        required String titulo,
        required String artista,
        required String tom,
      }) async =>
          '{title: $titulo}\n'
          '${artista.isEmpty ? '' : '{artist: $artista}\n'}'
          '${tom.isEmpty ? '' : '{key: $tom}\n'}'
          '${chordpro.replaceAll(RegExp(r'\{(title|artist|key):[^}]*\}\n?'), '')}',
  ler: ({required String input}) async => SongDetail(
    title: _dado(input, 'title') ?? '',
    core: 'falso',
    sections: <SongSection>[
      SongSection(
        lines: <SongLine>[
          for (final linha in input.split('\n'))
            if (linha.trim().isNotEmpty && !linha.startsWith('{'))
              _linha(linha),
        ],
      ),
    ],
  ),
);

SongLine _linha(String linha) {
  final marcas = <ChordMark>[];
  var tirados = 0;
  for (final m in _acorde.allMatches(linha)) {
    marcas.add(ChordMark(position: m.start - tirados, chord: m.group(1)!));
    tirados += m.end - m.start;
  }
  return SongLine(text: linha.replaceAll(_acorde, ''), chords: marcas);
}
