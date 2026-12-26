import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

/// Diz se quem conduz a banda está publicando **agora**, sem entrar na sessão
/// (E-016, F1.4): só escuta. Não responde a nada, para quem conduz não contar
/// como acompanhante quem ainda não tocou em “Seguir”.
class QuemEstaNoPalco extends ChangeNotifier implements ValueListenable<bool> {
  QuemEstaNoPalco(this.banda, {this.silencio = const Duration(seconds: 3)}) {
    banda.addListener(_aoMudarBanda);
    _aoMudarBanda();
  }

  final BandaDaTela banda;

  /// Sem estado novo por este tempo, a sessão acabou ou a rede caiu.
  final Duration silencio;

  TransporteDeSessao? _transporte;
  StreamSubscription<String>? _assinatura;
  Timer? _calou;
  bool _aoVivo = false;

  /// A última música que quem conduz mostrou, e a posição dela na lista.
  String? get musica => _musica;
  int? get indice => _indice;
  String? _musica;
  int? _indice;

  @override
  bool get value => _aoVivo;

  void _aoMudarBanda() {
    final atual = banda.transporte;
    if (identical(atual, _transporte)) return;
    _transporte = atual;
    unawaited(_assinatura?.cancel());
    _assinatura = atual?.recebidas.listen(_aoReceber);
    _calou?.cancel();
    _mudar(aoVivo: false);
  }

  void _aoReceber(String texto) {
    final mensagem = MensagemDeSessao.decodificar(texto);
    if (mensagem == null || !mensagem.ehEstado) return;
    _calou?.cancel();
    _calou = Timer(silencio, () => _mudar(aoVivo: false));
    final virou =
        _musica != mensagem.musica || _indice != mensagem.indice;
    _musica = mensagem.musica;
    _indice = mensagem.indice;
    if (_aoVivo) {
      if (virou) notifyListeners();
    } else {
      _mudar(aoVivo: true);
    }
  }

  void _mudar({required bool aoVivo}) {
    if (aoVivo == _aoVivo) return;
    _aoVivo = aoVivo;
    notifyListeners();
  }

  @override
  void dispose() {
    banda.removeListener(_aoMudarBanda);
    unawaited(_assinatura?.cancel());
    _calou?.cancel();
    super.dispose();
  }
}

/// O nome de quem conduz a banda; sem condutor escolhido, é quem a criou.
String? quemConduz(BandaDaTela? banda) {
  if (banda == null) return null;
  final chave = banda.condutor;
  return banda.membros
          .where((m) => chave == null ? m.ehHost : m.chave == chave)
          .firstOrNull
          ?.nome ??
      chave;
}

/// “Ana está no palco · Seguir”, acima do rodapé.
class FaixaDeSeguir extends StatelessWidget {
  const FaixaDeSeguir({
    super.key,
    required this.nome,
    required this.cor,
    required this.onSeguir,
    required this.onDispensar,
  });

  /// `null` quando a banda não sabe o nome de quem conduz.
  final String? nome;
  final Color cor;
  final VoidCallback onSeguir;
  final VoidCallback onDispensar;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final quem = nome;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
      child: Row(
        children: <Widget>[
          Flexible(
            child: Semantics(
              liveRegion: true,
              child: Text(
                quem == null ? l10n.stageBandIsLive : l10n.stageIsLive(quem),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: cor, fontSize: 16),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Contornado: o botão cheio do Palco é o da próxima música.
          OutlinedButton(
            key: const Key('palco-seguir'),
            onPressed: onSeguir,
            style: OutlinedButton.styleFrom(minimumSize: const Size(96, 48)),
            child: Text(l10n.stageFollow),
          ),
          IconButton(
            key: const Key('palco-seguir-dispensar'),
            tooltip: l10n.stageFollowDismiss,
            onPressed: onDispensar,
            icon: Icon(Icons.close, color: cor),
          ),
        ],
      ),
    );
  }
}
