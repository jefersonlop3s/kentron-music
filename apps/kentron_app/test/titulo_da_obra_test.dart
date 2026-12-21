//! A normalização de título (E-007 A2). A tabela é a mesma de
//! `crates/kentron_ffi/src/titulo.rs` (`CASOS`): se uma ponta mudar, a outra
//! tem de mudar junto — o teste dos dois lados é o que prende.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/titulo_da_obra.dart';

const List<(String, String, String)> _casos = <(String, String, String)>[
  ('Santo (Ao Vivo)', 'Santo', 'santo'),
  ('Santo (ao vivo)', 'Santo', 'santo'),
  ('Santo (Live)', 'Santo', 'santo'),
  ('Santo [Ao Vivo]', 'Santo', 'santo'),
  ('Santo - Ao Vivo', 'Santo', 'santo'),
  ('Santo – Live', 'Santo', 'santo'),
  ('Santo (Ao Vivo em Brasília)', 'Santo', 'santo'),
  ('Santo (Live at Hillsong)', 'Santo', 'santo'),
  ('Santo - Part. Ana Paula', 'Santo', 'santo'),
  ('Santo (Part. Ana Paula)', 'Santo', 'santo'),
  ('Santo (Participação Especial)', 'Santo', 'santo'),
  ('Santo - Part. Ana (Ao Vivo)', 'Santo', 'santo'),
  ('Santo (Ao Vivo) - Part. Ana', 'Santo', 'santo'),
  ('Ressuscita-me', 'Ressuscita-me', 'ressuscita me'),
  ('Aleluia (Hosana)', 'Aleluia (Hosana)', 'aleluia hosana'),
  ('Partitura de Amor', 'Partitura de Amor', 'partitura de amor'),
  ('Alive', 'Alive', 'alive'),
  ('Ao Vivo', 'Ao Vivo', 'ao vivo'),
  ('Live', 'Live', 'live'),
  ('Coração (Ao Vivo)', 'Coração', 'coracao'),
  ('  Só  Tu   És Santo  ', 'Só  Tu   És Santo', 'so tu es santo'),
  ('Santo (Acústico)', 'Santo (Acústico)', 'santo acustico'),
];

void main() {
  test('a tabela de casos é a mesma do Rust', () {
    for (final (entrada, semVersao, chave) in _casos) {
      expect(
        tituloSemVersao(entrada),
        semVersao,
        reason: 'sem versão: $entrada',
      );
      expect(chaveDeTitulo(entrada), chave, reason: 'chave: $entrada');
    }
  });

  test('título em outra escrita não vira chave vazia', () {
    expect(chaveDeTitulo('Господь (Live)'), 'господь');
    expect(chaveDeTitulo('שלום'), 'שלום');
  });
}
