import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:kentron_app/src/stage/tela_acesa_nativa.dart'
    if (dart.library.js_interop) 'package:kentron_app/src/stage/tela_acesa_web.dart';

/// A tela que usa isto não apaga sozinha enquanto está aberta (E-016 F0.2).
///
/// Vale para Palco, Ensaio e projeção: quem toca fica minutos sem encostar no
/// aparelho. Ao sair da última delas, ou quando o app some da frente, a tela
/// volta a apagar no tempo do aparelho.
///
/// Se o sistema recusar, a tela segue funcionando e só apaga como antes; a
/// recusa vai para o registro do app, não para a pessoa no meio da música.
mixin MantemTelaAcesa<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    _Guarda.instancia.entrou();
  }

  @override
  void dispose() {
    _Guarda.instancia.saiu();
    super.dispose();
  }
}

/// Segura a tela acesa durante um trabalho longo, como a separação de stems:
/// com a tela apagada, o Android pode parar o app no meio. Devolve o que solta;
/// chamar de novo não faz nada.
VoidCallback segurarTelaAcesa() {
  _Guarda.instancia.entrou();
  var segurando = true;
  return () {
    if (!segurando) return;
    segurando = false;
    _Guarda.instancia.saiu();
  };
}

/// Conta as telas abertas e os trabalhos em curso: do Ensaio se abre o Palco
/// por cima, e fechar o Palco não pode apagar o Ensaio.
class _Guarda {
  _Guarda._();
  static final _Guarda instancia = _Guarda._();

  int _telas = 0;
  bool _naFrente = true;
  bool _acesa = false;
  AppLifecycleListener? _vida;

  void entrou() {
    _telas++;
    if (_telas == 1) {
      _naFrente = true;
      // `hidden`, e não `inactive`: no computador, a projeção segue visível
      // quando outra janela tem o foco.
      _vida = AppLifecycleListener(
        onHide: () => _aFrente(false),
        onShow: () => _aFrente(true),
      );
    }
    _ajustar();
  }

  void saiu() {
    _telas--;
    if (_telas == 0) {
      _vida?.dispose();
      _vida = null;
    }
    _ajustar();
  }

  void _aFrente(bool sim) {
    _naFrente = sim;
    _ajustar();
  }

  void _ajustar() {
    final quer = _telas > 0 && _naFrente;
    if (quer == _acesa) return;
    _acesa = quer;
    unawaited(_pedir(quer));
  }

  Future<void> _pedir(bool acesa) async {
    try {
      await pedirTelaAcesa(acesa);
    } on Object catch (erro) {
      debugPrint('tela acesa ($acesa) recusada pelo sistema: $erro');
    }
  }
}
