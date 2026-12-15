import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';
import 'package:material_ui/material_ui.dart';

/// "Enviar à banda" (ADR-0039): a ação que a leitura e a agenda oferecem, e o
/// cartão da tela Banda com o que chegou. A tela **traduz**; quem decide o que
/// entra na biblioteca é o [AplicadorDeCifras].

/// A função de cifras da banda **se** o aparelho está numa banda; as telas só
/// mostram a ação quando ela existe. Inscreve a tela: a ação aparece quando a
/// banda é restaurada.
CifrasDaBanda? cifrasDaBandaDaTela(BuildContext context) =>
    BandaScope.maybeOf(context)?.cifras;

String _porQueNaoFoi(CoreL10n l10n, MotivoDaRecusa? motivo) =>
    motivo == MotivoDaRecusa.grandeDemais
    ? l10n.bandaEnvioGrande
    : l10n.bandaEnvioRecusado;

/// Manda a obra [id] e diz, numa frase, o que houve.
Future<void> enviarObraAaBanda(
  BuildContext context,
  CifrasDaBanda cifras,
  String id,
) => _enviarObra(
  ScaffoldMessenger.of(context),
  CoreL10n.of(context),
  cifras,
  id,
);

/// O envio sem [BuildContext]: o que a tela precisa já veio na mão, porque o
/// toque da oferta pode chegar depois de a tela que a fez ter fechado.
Future<void> _enviarObra(
  ScaffoldMessengerState mensageiro,
  CoreL10n l10n,
  CifrasDaBanda cifras,
  String id,
) async {
  String frase;
  try {
    final r = await cifras.enviarObra(id);
    frase = r.ok ? l10n.bandaCifraEnviada : _porQueNaoFoi(l10n, r.motivo);
  } on Object {
    frase = l10n.bandaCifrasSemContato;
  }
  mensageiro.showSnackBar(SnackBar(content: Text(frase)));
}

/// A oferta ao **salvar** uma cifra nova (ADR-0039, regra 3): diz [frase], o que
/// o músico já veria, e, **se o aparelho está numa banda**, acrescenta ali o
/// botão "Enviar à banda" para a obra [id]. **Nunca envia sozinho**: o envio é o
/// toque do músico, e a barra some sem enviar se ele não tocar.
///
/// Fora de uma banda a frase sai como sempre, sem botão. O botão manda a obra
/// como ela está **no toque**, e a tela que ofereceu pode já ter fechado.
void dizerEOferecerEnvio(BuildContext context, String frase, String id) {
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  final cifras = BandaScope.leitura(context)?.cifras;
  mensageiro.showSnackBar(
    SnackBar(
      content: Text(frase),
      duration: Duration(seconds: cifras == null ? 4 : 10),
      // Barra com botão **fica** por padrão; esta é uma oferta, não um aviso que
      // espera resposta: sem toque ela se vai, e nada foi enviado.
      persist: false,
      action: cifras == null
          ? null
          : SnackBarAction(
              key: const Key('oferta-enviar-a-banda'),
              label: l10n.bandaEnviarCifra,
              onPressed: () =>
                  unawaited(_enviarObra(mensageiro, l10n, cifras, id)),
            ),
    ),
  );
}

/// Manda o evento [id] com as obras dele e diz o que houve.
Future<void> enviarEventoAaBanda(
  BuildContext context,
  CifrasDaBanda cifras,
  String id,
) async {
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  String frase;
  try {
    final r = await cifras.enviarEvento(id);
    if (r.completo) {
      frase = l10n.bandaEventoEnviado;
    } else if (r.evento.ok) {
      frase = l10n.bandaEventoEnviadoParcial(r.obrasRecusadas.length);
    } else {
      frase = _porQueNaoFoi(l10n, r.evento.motivo);
    }
  } on Object {
    frase = l10n.bandaCifrasSemContato;
  }
  mensageiro.showSnackBar(SnackBar(content: Text(frase)));
}

/// O cartão "Cifras da banda" da tela Banda: o que chegou, o que ficou como
/// está porque é diferente do que o aparelho tem, e o botão de buscar agora.
class CartaoDeCifras extends StatelessWidget {
  const CartaoDeCifras({super.key, required this.banda});

  final BandaDaTela banda;

  String _quem(String chave) {
    for (final MembroVisto m in banda.membros) {
      if (m.chave == chave) return m.nome;
    }
    return chave.length > 8 ? chave.substring(0, 8) : chave;
  }

  @override
  Widget build(BuildContext context) {
    final cifras = banda.cifras;
    if (cifras == null) return const SizedBox.shrink();
    final l10n = CoreL10n.of(context);
    return ListenableBuilder(
      listenable: cifras,
      builder: (BuildContext context, Widget? _) {
        final novas = cifras.novas;
        final retidas = cifras.retidas;
        return KentronCard(
          key: const Key('banda-cifras'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              KentronSectionTitle(l10n.bandaCifrasTitulo.toUpperCase()),
              const SizedBox(height: 8),
              if (novas.isEmpty && retidas.isEmpty && cifras.aguardando == 0)
                Text(l10n.bandaCifrasNada, key: const Key('banda-cifras-nada'))
              else ...<Widget>[
                if (novas.isNotEmpty)
                  Text(
                    l10n.bandaCifrasRecebidas(novas.length),
                    key: const Key('banda-cifras-recebidas'),
                  ),
                for (final Recebido r in novas.take(5))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      l10n.bandaCifrasDe(r.envio.id, _quem(r.envio.autor)),
                      style: KentronType.labelSm,
                    ),
                  ),
                if (retidas.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    l10n.bandaCifrasRetidas(retidas.length),
                    key: const Key('banda-cifras-retidas'),
                  ),
                  for (final Recebido r in retidas.take(5))
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        l10n.bandaCifrasDe(r.envio.id, _quem(r.envio.autor)),
                        style: KentronType.labelSm,
                      ),
                    ),
                ],
                if (cifras.aguardando > 0) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    l10n.bandaCifrasAguardando(cifras.aguardando),
                    key: const Key('banda-cifras-aguardando'),
                  ),
                ],
              ],
              if (cifras.erro != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  l10n.bandaCifrasSemContato,
                  key: const Key('banda-cifras-erro'),
                  style: KentronType.labelSm,
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('banda-cifras-buscar'),
                onPressed: cifras.buscarAgora,
                icon: const Icon(Icons.sync),
                label: Text(l10n.bandaCifrasBuscar),
              ),
            ],
          ),
        );
      },
    );
  }
}
