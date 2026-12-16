//! Resultados de gravação de cifra para os testes de tela (ADR-0040, fatia 3).
//!
//! A tela decide o que diz pelo `ResultadoDaCifra` que o escritor da ponte devolve;
//! estes são os cinco que ele devolve, montados como o núcleo os monta (a prova de
//! que a ponte devolve exatamente isto está nos testes de `kentron_ffi`).
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';

SongSummary obraDeTeste(String id, String titulo, {int secoes = 0}) =>
    SongSummary(
      id: id,
      title: titulo,
      titulo: titulo,
      core: 'falso',
      sections: secoes,
      chords: const <String>[],
      temGravacao: false,
    );

/// A obra não tinha cifra: esta é a primeira revisão, em uso, sem pai.
ResultadoDaCifra resultadoDaPrimeira(String id, {String rev = 'rev-nova'}) =>
    ResultadoDaCifra(
      resumo: obraDeTeste(id, id, secoes: 1),
      efeito: EfeitoDaGravacao.criada,
      rev: rev,
      emUso: true,
      tinhaCifra: false,
    );

/// A cifra nova passou a ser a em uso; a de antes ficou guardada em [anterior].
ResultadoDaCifra resultadoDaTroca(
  String id, {
  String rev = 'rev-nova',
  String anterior = 'rev-antiga',
}) => ResultadoDaCifra(
  resumo: obraDeTeste(id, id, secoes: 1),
  efeito: EfeitoDaGravacao.criada,
  rev: rev,
  emUso: true,
  tinhaCifra: true,
  revAnterior: anterior,
);

/// A gerada ficou guardada ao lado; a do músico segue em uso.
ResultadoDaCifra resultadoAoLado(String id, {String rev = 'rev-gerada'}) =>
    ResultadoDaCifra(
      resumo: obraDeTeste(id, id, secoes: 1),
      efeito: EfeitoDaGravacao.criada,
      rev: rev,
      emUso: false,
      tinhaCifra: true,
    );

/// O texto já era a cifra em uso: nada novo, nada trocado.
ResultadoDaCifra resultadoJaEmUso(String id, {String rev = 'rev-em-uso'}) =>
    ResultadoDaCifra(
      resumo: obraDeTeste(id, id, secoes: 1),
      efeito: EfeitoDaGravacao.repetida,
      rev: rev,
      emUso: true,
      tinhaCifra: true,
    );

/// A obra não tinha cifra e o texto também não: só os dados mudaram.
ResultadoDaCifra resultadoSemCifra(String id) => ResultadoDaCifra(
  resumo: obraDeTeste(id, id),
  efeito: EfeitoDaGravacao.semCifra,
  emUso: false,
  tinhaCifra: false,
);
