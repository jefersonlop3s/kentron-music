import 'dart:math' as math;

import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:material_ui/material_ui.dart';

/// A classe de altura (0–11) de uma nota escrita como `C`, `F#`, `Bb` (aceita
/// também `♯`/`♭`). Texto fora desse formato devolve `null` — a tela não
/// inventa tecla.
int? classeDeNota(String nota) {
  final limpa = nota.trim();
  if (limpa.isEmpty) return null;
  const bases = <String, int>{
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };
  final base = bases[limpa[0].toUpperCase()];
  if (base == null) return null;
  var desvio = 0;
  if (limpa.length > 1) {
    final acidente = limpa.substring(1);
    if (acidente == '#' || acidente == '♯') {
      desvio = 1;
    } else if (acidente == 'b' || acidente == '♭') {
      desvio = -1;
    } else {
      return null;
    }
  }
  return (base + desvio + 12) % 12;
}

const List<int> _classesBrancas = <int>[0, 2, 4, 5, 7, 9, 11];
const List<String> _nomesBrancos = <String>['C', 'D', 'E', 'F', 'G', 'A', 'B'];
const List<int> _classesPretas = <int>[1, 3, 6, 8, 10];
const List<String> _nomesPretos = <String>['C#', 'D#', 'F#', 'G#', 'A#'];

/// As cinco pretas ficam depois da branca de mesmo índice nesta lista.
const List<int> _brancaAntesDaPreta = <int>[0, 1, 3, 4, 5];

/// O acorde no **teclado**: uma oitava (C4–B4) com as classes de altura que o
/// motor entregou acesas.
///
/// A fundamental usa a cor de destaque e as demais notas do acorde usam a cor
/// primária; as teclas fora do acorde ficam neutras. É a mesma composição de
/// `AcordeComPosicoes.notas` (fundamental, terça, quinta…), não uma previsão de
/// voicing: o teclado mostra **quais notas** tocar, não em que oitava.
class TecladoDoAcorde extends StatelessWidget {
  const TecladoDoAcorde({
    super.key,
    required this.notas,
    required this.raiz,
    this.baixo,
    this.largura = 182,
    this.altura = 96,
  });

  final List<NotaDoAcorde> notas;
  final String raiz;

  /// O baixo depois da barra (`G/A`), que pode não ser nota do acorde.
  final String? baixo;
  final double largura;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final classes = <int>{};
    final rotulos = <int, String>{};
    for (final nota in <String>[?baixo, for (final nota in notas) nota.nota]) {
      final classe = classeDeNota(nota);
      if (classe == null) continue;
      classes.add(classe);
      rotulos[classe] = nota;
    }
    final raizClasse = classeDeNota(raiz);
    final larguraBranca = largura / 7;
    final larguraPreta = larguraBranca * 0.62;
    final alturaPreta = altura * 0.62;

    Widget tecla({
      required Key chave,
      required int classe,
      required bool preta,
      required String rotulo,
    }) {
      final destacada = classes.contains(classe);
      final eRaiz = raizClasse == classe;
      final cor = eRaiz
          ? cores.secondary
          : (destacada
                ? cores.primary
                : (preta ? const Color(0xFF16191C) : const Color(0xFFECEFF1)));
      final corTexto = eRaiz
          ? cores.onSecondary
          : (destacada
                ? cores.onPrimary
                : (preta ? Colors.white : const Color(0xFF1A1D20)));
      return Container(
        key: chave,
        decoration: BoxDecoration(
          color: cor,
          border: Border.all(
            color: preta
                ? const Color(0xFF0B0D0F)
                : cores.outlineVariant.withValues(alpha: 0.65),
            width: 1,
          ),
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(preta ? 2 : 3),
            bottomRight: Radius.circular(preta ? 2 : 3),
          ),
          boxShadow: preta
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.bottomCenter,
        padding: const EdgeInsets.only(bottom: 4),
        child: !preta || destacada
            ? Text(
                rotulo,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: TextStyle(
                  color: corTexto,
                  fontFamily: KentronType.sans,
                  fontSize: math.max(12, larguraBranca * .3),
                  fontWeight: destacada || eRaiz
                      ? FontWeight.bold
                      : FontWeight.w500,
                  height: 1,
                ),
              )
            : null,
      );
    }

    return SizedBox(
      width: largura,
      height: altura,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          for (var i = 0; i < 7; i++)
            Positioned(
              left: i * larguraBranca,
              top: 0,
              width: larguraBranca,
              height: altura,
              child: tecla(
                chave: ValueKey<String>('teclado-nota-${_nomesBrancos[i]}'),
                classe: _classesBrancas[i],
                preta: false,
                rotulo: rotulos[_classesBrancas[i]] ?? _nomesBrancos[i],
              ),
            ),
          for (var i = 0; i < 5; i++)
            Positioned(
              left:
                  (_brancaAntesDaPreta[i] + 1) * larguraBranca -
                  larguraPreta / 2,
              top: 0,
              width: larguraPreta,
              height: alturaPreta,
              child: tecla(
                chave: ValueKey<String>('teclado-nota-${_nomesPretos[i]}'),
                classe: _classesPretas[i],
                preta: true,
                rotulo: rotulos[_classesPretas[i]] ?? _nomesPretos[i],
              ),
            ),
        ],
      ),
    );
  }
}
