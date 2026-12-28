import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:kentron_app/src/rust/bridge.dart';

/// O peso do rastreador de batidas, empacotado com o app (ADR-0075).
const String caminhoDoRastreadorDeBatidas =
    'assets/models/beat_this_small0.onnx';

/// Entrega o peso ao motor. Sem ele o andamento e o compasso continuam saindo,
/// só que pelo cálculo antigo: a falha é registrada e o app abre.
Future<void> carregarRastreadorDoApp() async {
  // Na web o motor não roda modelo.
  if (kIsWeb) return;
  try {
    final dados = await rootBundle.load(caminhoDoRastreadorDeBatidas);
    await carregarRastreadorDeBatidas(
      peso: dados.buffer.asUint8List(dados.offsetInBytes, dados.lengthInBytes),
    );
  } on Object catch (erro, pilha) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: erro,
        stack: pilha,
        context: ErrorDescription('ao carregar o rastreador de batidas'),
      ),
    );
  }
}
