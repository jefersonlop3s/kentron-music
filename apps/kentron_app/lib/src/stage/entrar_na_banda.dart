import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart' show lerConvite;
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/convite_da_banda.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:material_ui/material_ui.dart';

/// De que banda é um convite. Lança quando o texto não é convite.
typedef BandaDoConvite = String Function(String convite);

String bandaDoConvite(String convite) => lerConvite(texto: convite).bandaNome;

/// Quem ainda não está em banda nenhuma: para que serve e os dois caminhos. O
/// convite vem primeiro, porque só uma pessoa por banda cria.
class ComecarNaBanda extends StatelessWidget {
  const ComecarNaBanda({
    super.key,
    required this.cameraDisponivel,
    required this.aoLerQr,
    required this.aoColar,
    required this.aoCriar,
  });

  final bool cameraDisponivel;
  final VoidCallback aoLerQr;
  final VoidCallback aoColar;
  final VoidCallback aoCriar;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Column(
      key: const Key('banda-comecar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l10n.bandaSemBandaTitulo, style: KentronType.headlineSm),
        const SizedBox(height: 8),
        Text(l10n.bandaSemBandaCorpo, style: KentronType.bodyMd),
        const SizedBox(height: 20),
        KentronCard(
          destaque: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.bandaRecebiConvite, style: KentronType.titleMd),
              const SizedBox(height: 4),
              Text(l10n.bandaRecebiConviteAjuda, style: KentronType.bodyMd),
              const SizedBox(height: 16),
              if (cameraDisponivel) ...<Widget>[
                FilledButton.icon(
                  key: const Key('banda-ler-qr'),
                  onPressed: aoLerQr,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(l10n.bandaLerQrTitulo),
                ),
                const SizedBox(height: 4),
                TextButton(
                  key: const Key('banda-colar-convite'),
                  onPressed: aoColar,
                  child: Text(l10n.bandaColarConvite),
                ),
              ] else
                FilledButton.icon(
                  key: const Key('banda-colar-convite'),
                  onPressed: aoColar,
                  icon: const Icon(Icons.content_paste),
                  label: Text(l10n.bandaColarConvite),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        KentronCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.bandaVouConduzir, style: KentronType.titleMd),
              const SizedBox(height: 4),
              Text(l10n.bandaVouConduzirAjuda, style: KentronType.bodyMd),
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('banda-criar'),
                onPressed: aoCriar,
                child: Text(l10n.bandaCriarAcao),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// O convite colado. Se já está na área de transferência, entra sem perguntar;
/// senão, um campo para o texto. `null` é desistência.
Future<String?> colarConvite(BuildContext context) async {
  String? copiado;
  try {
    copiado = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
  } on Object {
    copiado = null;
  }
  if (copiado != null && copiado.contains('kentron://')) {
    return conviteNoTexto(copiado);
  }
  if (!context.mounted) return null;
  final texto = await showDialog<String>(
    context: context,
    builder: (_) => const _DialogoDeColar(),
  );
  return texto == null ? null : conviteNoTexto(texto);
}

class _DialogoDeColar extends StatefulWidget {
  const _DialogoDeColar();

  @override
  State<_DialogoDeColar> createState() => _DialogoDeColarState();
}

class _DialogoDeColarState extends State<_DialogoDeColar> {
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return AlertDialog(
      title: Text(l10n.bandaColarConvite),
      content: TextField(
        key: const Key('banda-campo-convite'),
        controller: _texto,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(
          labelText: l10n.bandaConviteDica,
          helperText: l10n.bandaConviteColarAjuda,
          helperMaxLines: 3,
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          key: const Key('banda-colar-continuar'),
          onPressed: _texto.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(_texto.text),
          child: Text(l10n.onboardingContinue),
        ),
      ],
    );
  }
}

/// Depois do convite: só o nome, e o pedido sai. A mesma tela mostra o número que
/// a pessoa diz a quem a convidou. Fecha com `true` quando a pessoa entrou.
class EntrarNaBandaPage extends StatefulWidget {
  const EntrarNaBandaPage({
    super.key,
    required this.banda,
    required this.convite,
    required this.nomeDaBanda,
    required this.nomeSugerido,
    required this.lembrarNome,
  });

  final BandaDaTela banda;
  final String convite;
  final String nomeDaBanda;
  final String nomeSugerido;
  final ValueChanged<String> lembrarNome;

  @override
  State<EntrarNaBandaPage> createState() => _EntrarNaBandaPageState();
}

class _EntrarNaBandaPageState extends State<EntrarNaBandaPage> {
  late final _nome = TextEditingController(text: widget.nomeSugerido);
  bool _pedindo = false;
  Object? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  /// O pedido fica aberto até alguém decidir. Se a pessoa saiu desta tela, a
  /// Banda mostra o número, e a recusa aparece no rodapé.
  Future<void> _pedir() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final nome = _nome.text.trim();
    final banda = widget.banda;
    setState(() {
      _pedindo = true;
      _erro = null;
    });
    widget.lembrarNome(nome);
    try {
      await (banda is BandasDaTela
          ? banda.entrarEmGrupo(convite: widget.convite, nomeDoAparelho: nome)
          : banda.entrar(convite: widget.convite, nomeDoAparelho: nome));
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (erro) {
      if (erro is ErroDePareamento && erro.falha == FalhaDaBanda.desistiu) {
        if (mounted) Navigator.of(context).pop(false);
        mensageiro.showSnackBar(
          SnackBar(content: Text(l10n.bandaPedidoCancelado)),
        );
        return;
      }
      if (mounted) {
        setState(() {
          _pedindo = false;
          _erro = erro;
        });
        return;
      }
      avisarErro(
        mensageiro,
        textoDaFalha(l10n, erro),
        detalheDaFalha(erro),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(titulo: l10n.bandaEntrarTitulo),
      bottomNavigationBar: _pedindo
          ? null
          : KentronRodape(
              child: FilledButton(
                key: const Key('banda-entrar-confirmar'),
                onPressed: _nome.text.trim().isEmpty ? null : _pedir,
                child: Text(l10n.bandaEntrarConfirmar),
              ),
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text(
                widget.nomeDaBanda,
                key: const Key('banda-do-convite'),
                textAlign: TextAlign.center,
                style: KentronType.headlineSm,
              ),
              const SizedBox(height: 20),
              if (_pedindo)
                ListenableBuilder(
                  listenable: widget.banda,
                  builder: (_, _) => CartaoDeEspera(
                    entrada: widget.banda.entrada ?? const EntradaEmCurso(),
                    aoCancelar: widget.banda.desistirDaEntrada,
                  ),
                )
              else ...<Widget>[
                TextField(
                  key: const Key('banda-campo-nome-do-aparelho'),
                  controller: _nome,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: const <TextInputFormatter>[
                    SemFormatoInvisivel(),
                    LimiteDeBytes(nomeDoAparelhoMaxBytes),
                  ],
                  decoration: InputDecoration(
                    labelText: l10n.bandaNomeDoAparelho,
                    helperText: l10n.bandaNomeAjuda,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (_nome.text.trim().isNotEmpty) unawaited(_pedir());
                  },
                ),
                if (_erro case final erro?)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FraseDeErro(
                      textoDaFalha(l10n, erro),
                      detalhe: detalheDaFalha(erro),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// O texto técnico de uma falha da banda, para “Ver detalhe”.
String detalheDaFalha(Object erro) =>
    erro is ErroDePareamento ? erro.detalhe ?? erro.mensagem : '$erro';

/// O pedido em curso, com o número que os dois aparelhos mostram igual.
class CartaoDeEspera extends StatelessWidget {
  const CartaoDeEspera({
    super.key,
    required this.entrada,
    required this.aoCancelar,
  });

  final EntradaEmCurso entrada;
  final VoidCallback aoCancelar;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final codigo = entrada.codigo;
    return KentronCard(
      destaque: true,
      child: Column(
        key: const Key('banda-espera'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            codigo == null
                ? l10n.bandaAguardandoSemCodigo
                : l10n.bandaAguardandoTitulo,
            textAlign: TextAlign.center,
            style: KentronType.titleMd,
          ),
          if (codigo == null) ...<Widget>[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ] else ...<Widget>[
            const SizedBox(height: 12),
            Text(
              codigo,
              key: const Key('banda-codigo'),
              semanticsLabel: codigo.split('').join(' '),
              textAlign: TextAlign.center,
              style: KentronType.displayLg.copyWith(
                fontFamily: KentronType.mono,
                letterSpacing: 10,
                color: KentronColors.secondary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.bandaAguardandoCorpo,
              textAlign: TextAlign.center,
              style: KentronType.bodyMd,
            ),
          ],
          const SizedBox(height: 12),
          TextButton(
            key: const Key('banda-cancelar-pedido'),
            onPressed: aoCancelar,
            child: Text(l10n.bandaCancelarPedido),
          ),
        ],
      ),
    );
  }
}
