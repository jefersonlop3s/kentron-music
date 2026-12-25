import 'dart:js_interop';
import 'dart:js_interop_unsafe';

JSObject? _trava;

/// Pede ao navegador que a tela não apague (Screen Wake Lock).
///
/// Só existe em página segura (https ou localhost). O navegador solta a trava
/// quando a aba some; quem chama pede de novo quando ela volta.
Future<void> pedirTelaAcesa(bool acesa) async {
  final anterior = _trava;
  _trava = null;
  if (anterior != null) {
    await anterior.callMethod<JSPromise<JSAny?>>('release'.toJS).toDart;
  }
  if (!acesa) return;
  final navegador = globalContext.getProperty<JSObject>('navigator'.toJS);
  final wakeLock = navegador.getProperty<JSObject?>('wakeLock'.toJS);
  if (wakeLock == null) {
    throw UnsupportedError('este navegador não mantém a tela acesa');
  }
  _trava = await wakeLock
      .callMethod<JSPromise<JSObject>>('request'.toJS, 'screen'.toJS)
      .toDart;
}
