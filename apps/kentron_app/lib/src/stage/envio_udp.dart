/// O envio UDP que o soquete do Dart exige: **um datagrama que o soquete não
/// aceitou agora espera pelo aviso de escrita, em vez de se perder**.
///
/// `RawDatagramSocket.send` devolve 0 quando o datagrama **não** saiu. No macOS
/// isso só acontece quando o envio falha (e o soquete cai logo depois): lá o 0 é
/// falha do destino, na hora, e a fila **não adia nada** ([adiarZero] falso). No
/// **Windows** acontece também com o soquete saudável: depois de um envio, o
/// seguinte, de imediato, devolve 0 até chegar o evento de escrita. Medido em
/// 2026-12-14 numa VM Windows 11: três destinos, 900 envios em sequência, 582
/// devolveram 0 e dois dos destinos receberam 4 e 14 de 300; com a fila abaixo
/// chegaram os 900 (e uma rajada de 300 sem pausa). Quem tratava o 0 como falha
/// do destino esquecia o par; com um só destino por vez ninguém notava, mas a
/// âncora que repassa o estado a 7 músicos perdia quase tudo.
///
/// A fila preserva a ordem, tem teto (o mais antigo sai primeiro) e distingue as
/// duas causas do 0: um 0 no meio de uma sequência só pede o próximo aviso; se o
/// **primeiro** envio de um aviso de escrita é recusado [recusasAteFalhar] vezes
/// seguidas, o soquete estava pronto e recusou, então o destino é ruim (falha).
/// Um destino que o Dart não consegue alcançar (um IPv6 num soquete IPv4, uma
/// rede que sumiu) devolve 0 **e derruba o soquete** em seguida, no Windows como
/// no macOS (medido): quando o soquete cai, o datagrama que ele recusou por
/// último é o culpado ([aoSoqueteCair]); o resto da fila continua no soquete novo.
library;

import 'dart:collection';
import 'dart:io' show InternetAddress, Platform;

/// Um envio cru: devolve os bytes escritos (0 = não saiu); pode lançar.
typedef EnvioBruto =
    int Function(List<int> bytes, InternetAddress endereco, int porta);

class _Pendente {
  _Pendente(this.bytes, this.endereco, this.porta);

  final List<int> bytes;
  final InternetAddress endereco;
  final int porta;

  /// Quantas vezes seguidas o soquete o recusou como primeiro envio de um aviso.
  int recusas = 0;

  /// O soquete já devolveu 0 para ele ao menos uma vez (se o soquete cair
  /// agora, a suspeita é dele).
  bool recusado = false;
}

class FilaDeEnvio {
  FilaDeEnvio({
    required EnvioBruto enviar,
    required void Function() pedirAviso,
    void Function(InternetAddress endereco, int porta, List<int> bytes)?
    aoFalhar,
    this.limite = 512,
    this.recusasAteFalhar = 3,
    bool? adiarZero,
  }) : adiarZero = adiarZero ?? Platform.isWindows,
       _enviar = enviar,
       _pedirAviso = pedirAviso,
       _aoFalhar = aoFalhar;

  /// Se o 0 do `send` é o soquete ocupado (Windows): o datagrama espera o aviso
  /// de escrita. Falso, o 0 é falha do destino, na hora (macOS, onde o soquete
  /// cai logo depois). Por padrão, só no Windows.
  final bool adiarZero;

  /// Quantos datagramas esperam, no máximo; passando disso, o mais antigo sai.
  final int limite;

  /// Quantos avisos seguidos o soquete pode recusar o mesmo datagrama antes de
  /// a fila dar o destino por ruim.
  final int recusasAteFalhar;

  final EnvioBruto _enviar;
  final void Function() _pedirAviso;
  final void Function(InternetAddress endereco, int porta, List<int> bytes)?
  _aoFalhar;
  final Queue<_Pendente> _fila = Queue<_Pendente>();
  int _adiados = 0;
  int _perdidos = 0;
  int _falhas = 0;

  /// Quantos envios o soquete adiou (devolveu 0 e foram para a fila).
  int get adiados => _adiados;

  /// Quantos datagramas esperam agora.
  int get pendentes => _fila.length;

  /// Quantos saíram da fila sem enviar por estourar o [limite].
  int get perdidos => _perdidos;

  /// Quantos a fila deu por falha do destino.
  int get falhas => _falhas;

  /// Manda ou enfileira. `false` só se o envio lançou (destino ruim); `true` se
  /// saiu **ou** ficou na fila para o próximo aviso de escrita.
  bool enviar(List<int> bytes, InternetAddress endereco, int porta) {
    var recusado = false;
    try {
      // Com a fila andando, quem chega entra atrás: a ordem se mantém.
      if (_fila.isEmpty) {
        if (_enviar(bytes, endereco, porta) > 0) return true;
        if (!adiarZero) return false;
        recusado = true;
      }
    } on Object {
      return false;
    }
    _adiados += 1;
    if (_fila.length >= limite) {
      _fila.removeFirst();
      _perdidos += 1;
    }
    _fila.add(_Pendente(bytes, endereco, porta)..recusado = recusado);
    _pedirAviso();
    return true;
  }

  /// O soquete avisou que pode escrever: esvazia o que der.
  void aoPoderEscrever() {
    var primeiro = true;
    while (_fila.isNotEmpty) {
      final pendente = _fila.first;
      var escritos = -1;
      try {
        escritos = _enviar(pendente.bytes, pendente.endereco, pendente.porta);
      } on Object {
        // Fica em -1: falha do destino.
      }
      if (escritos > 0) {
        _fila.removeFirst();
        primeiro = false;
        continue;
      }
      if (escritos == 0) {
        // O soquete aceita um por aviso: espera o próximo. Recusar já o primeiro
        // de um aviso, vezes seguidas, é o soquete pronto dizendo não.
        pendente.recusado = true;
        if (primeiro) pendente.recusas += 1;
        if (!primeiro || pendente.recusas < recusasAteFalhar) {
          _pedirAviso();
          return;
        }
      }
      // Lançou, ou foi recusado com o soquete pronto: o destino é ruim.
      _fila.removeFirst();
      _falhas += 1;
      _aoFalhar?.call(pendente.endereco, pendente.porta, pendente.bytes);
    }
  }

  /// O soquete caiu (o Dart o derruba depois de um envio que falha): se o
  /// datagrama que ele recusou por último ainda espera, é o destino dele que é
  /// ruim. O resto da fila segue, no soquete novo ([retomar]).
  void aoSoqueteCair() {
    if (_fila.isEmpty || !_fila.first.recusado) return;
    final culpado = _fila.removeFirst();
    _falhas += 1;
    _aoFalhar?.call(culpado.endereco, culpado.porta, culpado.bytes);
  }

  /// O soquete novo está de pé: o que sobrou na fila pede o aviso de escrita.
  void retomar() {
    if (_fila.isNotEmpty) _pedirAviso();
  }

  /// Descarta o que espera (o transporte foi fechado).
  void limpar() => _fila.clear();
}
