import 'dart:async';

import 'package:flutter/foundation.dart';

/// O estado da **sessão de palco** para o músico (E-006 F2.6).
///
/// A sessão é **local** — o líder é o próprio aparelho — e o mesh (ADR-0035) a
/// alimenta: o seguidor aplica a posição do líder por `aplicarRemoto`, e os
/// controles são os mesmos. Ela tem a posição canônica, o desligar/reSync e a
/// pausa.
enum EstadoDaSessao { sincronizado, livre, pausado }

/// A sessão: a ordem das músicas, a posição **canônica** (a da banda) e a
/// posição **local** (o que o músico está lendo).
///
/// - **Sincronizado:** a local segue a canônica; andar move as duas (o líder).
/// - **Livre:** a local anda sozinha; a canônica fica onde está.
/// - **Pausado:** a canônica congela; a local pode andar; retomar volta à
///   canônica e sincroniza.
class SessaoDePalco extends ChangeNotifier {
  SessaoDePalco({required List<String> musicas, int atual = 0})
    : _musicas = List<String>.unmodifiable(musicas),
      _canonico = musicas.isEmpty ? 0 : atual.clamp(0, musicas.length - 1),
      _local = musicas.isEmpty ? 0 : atual.clamp(0, musicas.length - 1);

  final List<String> _musicas;
  int _canonico;
  int _local;
  EstadoDaSessao _estado = EstadoDaSessao.sincronizado;
  int? _contagem;
  Timer? _relogioContagem;
  bool _emRede = false;

  List<String> get musicas => _musicas;

  /// Há rede com a banda. Sem ela a sessão é só deste aparelho: não há com quem
  /// estar sincronizado, nem de quem sair.
  bool get emRede => _emRede;

  /// Liga ou desliga a rede. Ao desligar vale o que está na tela: sem banda não
  /// há pausa, contagem nem lugar para onde voltar.
  void mudarRede({required bool ligada}) {
    if (_emRede == ligada) return;
    _emRede = ligada;
    if (!ligada) {
      _cancelarContagem();
      _canonico = _local;
      _estado = EstadoDaSessao.sincronizado;
    }
    notifyListeners();
  }

  /// O que o músico está lendo agora.
  int get local => _local;
  String? get musicaLocal => _musicas.isEmpty ? null : _musicas[_local];

  /// A posição da banda (a canônica).
  int get canonico => _canonico;
  String? get musicaDaSessao => _musicas.isEmpty ? null : _musicas[_canonico];

  EstadoDaSessao get estado => _estado;
  bool get temAnterior => _local > 0;
  bool get temProxima => _local < _musicas.length - 1;
  bool get pausado => _estado == EstadoDaSessao.pausado;
  bool get livre => _estado == EstadoDaSessao.livre;
  bool get sincronizado => _estado == EstadoDaSessao.sincronizado;

  /// A contagem regressiva para retomar **com todos** (segundos restantes), ou
  /// `null` quando não há contagem. No líder ela decrementa num timer local; no
  /// seguidor vem nas mensagens do líder (1 Hz) e não é puxada em `livre`.
  int? get contagem => _contagem;

  void proxima() => _mover(1);
  void anterior() => _mover(-1);

  void _mover(int passo) => irPara(_local + passo);

  /// Vai direto a uma música da lista (E-016, F1.7).
  void irPara(int novo) {
    if (novo < 0 || novo >= _musicas.length) return;
    _local = novo;
    // Sincronizado = o líder andou; a canônica acompanha. Livre/pausado = o
    // músico anda a leitura, sem mexer na posição da banda.
    if (_estado == EstadoDaSessao.sincronizado) _canonico = novo;
    notifyListeners();
  }

  /// Pausa a sessão para o músico; a canônica não anda.
  void pausar() {
    _cancelarContagem();
    if (_estado == EstadoDaSessao.pausado) return;
    _estado = EstadoDaSessao.pausado;
    notifyListeners();
  }

  /// Sai do sync: anda sozinho, a canônica fica onde a banda está.
  void desligarSync() {
    _cancelarContagem();
    if (_estado == EstadoDaSessao.livre) return;
    _estado = EstadoDaSessao.livre;
    notifyListeners();
  }

  /// Volta para a posição da banda e sincroniza (o "ReSync").
  void reSync() {
    _cancelarContagem();
    _local = _canonico;
    _estado = EstadoDaSessao.sincronizado;
    notifyListeners();
  }

  /// Retoma a sessão pausada, voltando para a canônica (sync geral local).
  void retomar() {
    _cancelarContagem();
    _local = _canonico;
    _estado = EstadoDaSessao.sincronizado;
    notifyListeners();
  }

  /// Retoma a sessão pausada **com contagem regressiva para todos**: o líder
  /// conta [segundos] publicando o número pelo mesh; ao zerar retoma e
  /// sincroniza. Só existe quando há música; o intervalo mínimo é 1 s.
  void retomarParaTodos({int segundos = 4}) {
    if (_musicas.isEmpty) return;
    _relogioContagem?.cancel();
    _contagem = segundos.clamp(1, 10);
    _estado = EstadoDaSessao.pausado;
    notifyListeners();
    _relogioContagem = Timer.periodic(const Duration(seconds: 1), (_) {
      final atual = _contagem;
      if (atual == null) {
        _relogioContagem?.cancel();
        _relogioContagem = null;
        return;
      }
      if (atual > 1) {
        _contagem = atual - 1;
        notifyListeners();
        return;
      }
      _relogioContagem?.cancel();
      _relogioContagem = null;
      _contagem = null;
      retomar();
    });
  }

  void _cancelarContagem() {
    _relogioContagem?.cancel();
    _relogioContagem = null;
    _contagem = null;
  }

  @override
  void dispose() {
    _relogioContagem?.cancel();
    super.dispose();
  }

  /// Atualiza só a posição da **banda** (usado pelo seguidor da rede quando o
  /// músico está **livre**: ele não é puxado, mas sabe onde a banda está).
  void registrarCanonica(int indice) {
    if (indice < 0 || indice >= _musicas.length) return;
    _canonico = indice;
    notifyListeners();
  }

  /// Aplica a posição que veio do líder: a canônica sempre; a leitura em
  /// **sincronizado** e em **pausado** — a pausa/retomada do líder é a **sync
  /// geral** ("retomar com todos"). Só o estado **Livre** mantém a autonomia:
  /// quem desligou o sync não é puxado de volta.
  void aplicarRemoto(int indice, {bool pausado = false, int? contagem}) {
    if (indice < 0 || indice >= _musicas.length) return;
    _canonico = indice;
    if (_estado == EstadoDaSessao.livre) {
      notifyListeners();
      return;
    }
    _local = indice;
    if (contagem != null && contagem > 0) {
      _contagem = contagem;
      _estado = EstadoDaSessao.pausado;
    } else {
      _contagem = null;
      _estado = pausado ? EstadoDaSessao.pausado : EstadoDaSessao.sincronizado;
    }
    notifyListeners();
  }
}
