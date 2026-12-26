import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart' show ConviteGerado;
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

/// Manda [texto] pelo compartilhar do sistema. [origem] é o botão: o iPad abre a
/// folha presa a ele.
typedef EnviarMensagem = Future<void> Function(String texto, Rect? origem);

Future<void> enviarPeloSistema(String texto, Rect? origem) => SharePlus.instance
    .share(ShareParams(text: texto, sharePositionOrigin: origem));

/// O convite dentro de [texto], que pode ser a mensagem inteira. Sem convite,
/// devolve o texto como veio e o núcleo diz que não serve.
String conviteNoTexto(String texto) =>
    RegExp(r'kentron://\S+').firstMatch(texto)?.group(0) ?? texto.trim();

/// O convite: o QR, para quem está perto, e a mensagem, para quem não está.
///
/// Fica aberto enquanto a banda entra. Quem pede aparece em [pedidos], no alto,
/// sem tirar o QR da frente do próximo. Fecha quando o convite acaba.
class ConvitePage extends StatefulWidget {
  const ConvitePage({
    super.key,
    required this.banda,
    required this.pedidos,
    this.enviar = enviarPeloSistema,
  });

  final BandaDaTela banda;

  /// Quem está na porta, com “Aprovar”; vazio quando não há ninguém.
  final WidgetBuilder pedidos;
  final EnviarMensagem enviar;

  @override
  State<ConvitePage> createState() => _ConvitePageState();
}

class _ConvitePageState extends State<ConvitePage> {
  bool _fechando = false;
  bool _copiado = false;
  Object? _erro;

  @override
  void initState() {
    super.initState();
    widget.banda.addListener(_aoMudar);
  }

  @override
  void dispose() {
    widget.banda.removeListener(_aoMudar);
    super.dispose();
  }

  void _aoMudar() {
    if (!mounted || _fechando) return;
    if (widget.banda.convite != null) return setState(() {});
    _fechando = true;
    final rota = ModalRoute.of(context);
    if (rota != null && rota.isActive) Navigator.of(context).removeRoute(rota);
  }

  Future<void> _fazer(Future<void> Function() acao) async {
    try {
      await acao();
      if (mounted) setState(() => _erro = null);
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = erro);
    }
  }

  Future<void> _copiar(String texto) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (mounted) setState(() => _copiado = true);
  }

  String _hora(ConviteGerado convite) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(
          DateTime.fromMillisecondsSinceEpoch(convite.expiraEm.toInt() * 1000),
        ),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final convite = widget.banda.convite;
    if (convite == null) return const SizedBox.shrink();
    final conteudo = ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Center(
          child: Container(
            padding: const EdgeInsets.all(12),
            color: const Color(0xFFFFFFFF),
            child: QrImageView(
              key: const Key('banda-qr'),
              data: convite.texto,
              size: 232,
              backgroundColor: const Color(0xFFFFFFFF),
              errorCorrectionLevel: QrErrorCorrectLevel.M,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.bandaConviteExpira(_hora(convite)),
          key: const Key('banda-convite-expira'),
          textAlign: TextAlign.center,
          style: KentronType.bodyMd,
        ),
        const SizedBox(height: 16),
        Builder(
          builder: (botao) => FilledButton.icon(
            key: const Key('banda-enviar-convite'),
            onPressed: () {
              final caixa = botao.findRenderObject() as RenderBox?;
              unawaited(
                _fazer(
                  () => widget.enviar(
                    l10n.bandaConviteMensagem(
                      widget.banda.nomeDaBanda,
                      convite.texto,
                    ),
                    caixa == null
                        ? null
                        : caixa.localToGlobal(Offset.zero) & caixa.size,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.share_outlined),
            label: Text(l10n.bandaEnviarPorMensagem),
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: <Widget>[
            TextButton.icon(
              key: const Key('banda-copiar-convite'),
              onPressed: () => _copiar(convite.texto),
              icon: Icon(_copiado ? Icons.check : Icons.copy),
              label: Text(
                _copiado ? l10n.bandaConviteCopiado : l10n.bandaCopiarConvite,
              ),
            ),
            TextButton(
              key: const Key('banda-encerrar-convite'),
              style: TextButton.styleFrom(foregroundColor: KentronColors.error),
              onPressed: () => _fazer(widget.banda.encerrarConvite),
              child: Text(l10n.bandaEncerrarConvite),
            ),
          ],
        ),
        if (_erro != null)
          FraseDeErro(l10n.comumNaoDeuCerto, detalhe: '$_erro'),
      ],
    );
    return Scaffold(
      appBar: KentronAppBar(
        titulo: l10n.bandaConvitePara(widget.banda.nomeDaBanda),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: LayoutBuilder(
            builder: (context, area) => Column(
              children: <Widget>[
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: area.maxHeight * 0.55),
                  child: widget.pedidos(context),
                ),
                Expanded(child: conteudo),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
