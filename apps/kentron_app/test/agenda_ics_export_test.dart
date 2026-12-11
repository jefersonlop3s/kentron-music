//! O nome do arquivo `.ics` — dois exports no mesmo dia não se sobrescrevem.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/agenda_ics_export.dart';

void main() {
  test('o nome do .ics carrega a data', () {
    expect(nomeDoIcs(DateTime(2026, 12, 11)), 'agenda-2026-12-11.ics');
    expect(nomeDoIcs(DateTime(2027, 1, 5)), 'agenda-2027-01-05.ics');
  });
}
