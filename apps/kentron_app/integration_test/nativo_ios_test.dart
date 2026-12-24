//! Prova do **canal nativo iOS** (`kentron/nativo`, ADR-0067/0068) no
//! simulador: o ICS pendente é nulo e o calendário do aparelho grava o evento
//! pelo EventKit, com a permissão concedida ao simulador
//! (`xcrun simctl privacy <udid> grant calendar com.kentron.kentronApp`).
//!
//!   flutter test integration_test/nativo_ios_test.dart -d <simulador>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('canal nativo iOS responde e grava no calendário', (
    tester,
  ) async {
    final ics = await canalNativo.invokeMethod<String?>('consumirIcsRecebido');
    expect(ics, isNull, reason: 'sem .ics pendente no iOS');

    final agora = DateTime.now().millisecondsSinceEpoch;
    final ok = await adicionarEventoNoCalendario(
      titulo: 'Kentron — prova do canal nativo iOS',
      descricao: 'Evento de teste do EventKit',
      diaInteiro: false,
      inicioMs: agora + 3600000,
      fimMs: agora + 7200000,
    );
    expect(ok, isTrue, reason: 'EventKit gravou o evento no calendário padrão');
  });
}
