import 'dart:ffi';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';

/// Pede ao sistema que a tela não apague (`true`) ou devolve o tempo dele.
///
/// Android, iOS e macOS atendem pelo canal nativo; o Windows, por uma função do
/// próprio sistema. O Linux ainda não tem caminho.
Future<void> pedirTelaAcesa(bool acesa) async {
  switch (defaultTargetPlatform) {
    case TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.macOS:
      await canalNativo.invokeMethod<void>('manterTelaAcesa', acesa);
    case TargetPlatform.windows:
      _noWindows(acesa);
    case TargetPlatform.linux || TargetPlatform.fuchsia:
      break;
  }
}

/// `SetThreadExecutionState`: o pedido vale até ser trocado e some se o app
/// fechar. Zero na volta é recusa.
void _noWindows(bool acesa) {
  const continuo = 0x80000000;
  const sistema = 0x00000001;
  const tela = 0x00000002;
  final pedir = DynamicLibrary.open('kernel32.dll')
      .lookupFunction<Uint32 Function(Uint32), int Function(int)>(
        'SetThreadExecutionState',
      );
  if (pedir(acesa ? continuo | sistema | tela : continuo) == 0) {
    throw StateError('SetThreadExecutionState devolveu 0');
  }
}
