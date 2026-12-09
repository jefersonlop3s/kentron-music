import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:io' show Platform;
import 'dart:math' as math;

import '../rust/bridge.dart';
import 'player_engine.dart';

/// Os **cinco stems** do produto (ADR-0033): bateria, baixo, voz, teclado e
/// cordas.
///
/// Bateria, baixo e voz vêm **como o separador os entrega** — não se tocam.
/// `teclado` é a soma `piano + other` (órgão, piano, pads, strings) e `cordas`
/// é a guitarra/violão.
///
/// **Portões medidos:** (a) quando o stem de teclado **não é teclado** — a regra
/// de identidade leu `Corda`, é vazamento de corda/voz — a tela o entrega
/// **mudo por padrão**, com a opção de ouvir e um aviso; (b) quando o stem de
/// cordas contém teclado, a tela avisa. O ganho e a presença de escuta vêm
/// medidos da ponte e não alteram o arquivo.
class GruposDeStems extends StatefulWidget {
  const GruposDeStems({
    super.key,
    required this.grupos,
    this.motor,
    this.renderPresenca,
  });

  final Grupos grupos;

  /// Fábrica do motor de áudio — os testes injetam um dublê que não toca som.
  final PlayerEngine Function()? motor;

  /// Render da presença no **núcleo** (`aplicarPresenca`). Os testes injetam
  /// para não escrever disco; em produção vai direto para a ponte.
  final Future<String> Function(String entrada, String saida, double db)?
      renderPresenca;

  @override
  State<GruposDeStems> createState() => _GruposDeStemsState();
}

class _GruposDeStemsState extends State<GruposDeStems> {
  late bool _ouvirTeclado;
  late final PlayerEngine _motor;
  int? _tocando;
  bool _pausado = false;
  bool _presenca = false;
  bool _eqNativo = false;

  @override
  void initState() {
    super.initState();
    // Sem teclado detectado, começa mudo; o dono pode pedir para ouvir.
    _ouvirTeclado = widget.grupos.avisoTeclado == null;
    _motor = (widget.motor ?? JustAudioEngine.new)();
  }

  @override
  void dispose() {
    _motor.liberar();
    super.dispose();
  }

  /// Render da presença quando não há dublê: é a ponte Rust que grava o WAV.
  static Future<String> _renderNoNucleo(
    String entrada,
    String saida,
    double db,
  ) async {
    await aplicarPresenca(entrada: entrada, saida: saida, ganhoDb: db);
    return saida;
  }

  /// O arquivo que o player abre: o **cru**, ou o render com a presença ao lado.
  ///
  /// O render é o caminho que vale nos três alvos (o `just_audio` não tem EQ no
  /// iOS); o equalizador do sistema, no Android, é opção explícita e não muda o
  /// arquivo.
  Future<String> _fonte(String caminho, double presencaDb) async {
    if (!_presenca || presencaDb <= 0) {
      return caminho;
    }
    if (_eqNativo && Platform.isAndroid) {
      return caminho;
    }
    final saida = caminho.replaceFirst(
      RegExp(r'\.wav$', caseSensitive: false),
      '_presenca.wav',
    );
    final render = widget.renderPresenca ?? _renderNoNucleo;
    return render(caminho, saida, presencaDb);
  }

  /// Toca o stem `indice`. Um motor só: abrir troca a fonte.
  Future<void> _alternar(int indice, String caminho, double volume) async {
    if (_tocando == indice) {
      if (_pausado) {
        await _motor.tocar();
        if (mounted) setState(() => _pausado = false);
      } else {
        await _motor.pausar();
        if (mounted) setState(() => _pausado = true);
      }
      return;
    }
    if (mounted) {
      setState(() {
        _tocando = indice;
        _pausado = false;
      });
    }
    // A presença é só do teclado (índice 3) — o A/B que a validou foi o dele.
    final presencaDb =
        indice == 3 ? widget.grupos.presencaTecladoDb : 0.0;
    final querNativo =
        _presenca && presencaDb > 0 && _eqNativo && Platform.isAndroid;
    final fonte = await _fonte(caminho, presencaDb);
    await _motor.abrir(fonte);
    final nativo = querNativo
        ? await _motor.definirPresenca(ativa: true, db: presencaDb)
        : false;
    if (querNativo && !nativo && mounted) {
      // O aparelho não tem efeito aplicável: a tela reflete isso em vez de
      // mostrar um toggle ligado que não faz nada.
      setState(() => _eqNativo = false);
    }
    if (!querNativo || !nativo) {
      await _motor.definirPresenca(ativa: false, db: 0);
    }
    await _motor.definirVolume(volume);
    await _motor.tocar();
  }

  /// O stem mais forte toca em 1,0; os outros entram atenuados pela diferença
  /// de LUFS — é o preset de escuta do ADR-0033 (ganho positivo vira atenuação
  /// relativa, que o `just_audio` aceita).
  static double _volume(double ganho, double maior) =>
      math.pow(10, (ganho - maior) / 20).toDouble().clamp(0.0, 1.0);

  /// `+10 dB` — o ganho de escuta, com uma casa.
  static String _db(double valor) =>
      '${valor >= 0 ? '+' : ''}${valor.toStringAsFixed(1).replaceAll('.', ',')} dB';

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final g = widget.grupos;
    final tecladoMudo = g.avisoTeclado != null && !_ouvirTeclado;
    final linhas = <(String, String, double)>[
      (l10n.stemsBateria, g.drums, g.ganhos.drums),
      (l10n.stemsBaixo, g.baixo, g.ganhos.baixo),
      (l10n.stemsVoz, g.voz, g.ganhos.voz),
      (
        tecladoMudo ? '${l10n.stemsTeclado} — ${l10n.stemsMudo}' : l10n.stemsTeclado,
        g.teclado,
        g.ganhos.teclado,
      ),
      (l10n.stemsCordas, g.cordas, g.ganhos.cordas),
    ];
    final tema = Theme.of(context);
    final maior = linhas.map((l) => l.$3).reduce(math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.stemsCincoTitulo, style: tema.textTheme.titleMedium),
        const SizedBox(height: 4),
        for (var i = 0; i < linhas.length; i++)
          Builder(builder: (context) {
            final (rotulo, caminho, ganho) = linhas[i];
            final mudo = i == 3 && tecladoMudo;
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: IconButton(
                tooltip: mudo ? l10n.stemsAvisoTeclado : l10n.stemsOuvirMesmoAssim,
                icon: Icon(
                  _tocando == i && !_pausado
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                ),
                onPressed: mudo
                    ? null
                    : () => _alternar(i, caminho, _volume(ganho, maior)),
              ),
              title: Text(ganho > 0 ? '$rotulo · ${_db(ganho)}' : rotulo),
              subtitle: Text(
                caminho,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }),
        if (g.avisoTeclado != null)
          _Aviso(
            tema: tema,
            texto: l10n.stemsAvisoTeclado,
            acao: Row(
              children: [
                Checkbox(
                  value: _ouvirTeclado,
                  onChanged: (v) => setState(() => _ouvirTeclado = v ?? false),
                ),
                Text(
                  l10n.stemsOuvirMesmoAssim,
                  style: TextStyle(color: tema.colorScheme.onErrorContainer),
                ),
              ],
            ),
          ),
        if (g.avisoCordas != null)
          _Aviso(tema: tema, texto: l10n.stemsAvisoCordas),
        if (g.presencaTecladoDb > 0) ...[
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _presenca,
            onChanged: (v) => setState(() => _presenca = v),
            title: Text(
              '${l10n.stemsPresencaTitulo} '
              '+${g.presencaTecladoDb.toStringAsFixed(0)} dB',
            ),
            subtitle: Text(l10n.stemsPresencaNota),
          ),
          if (_presenca && Platform.isAndroid)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _eqNativo,
              onChanged: (v) => setState(() => _eqNativo = v ?? false),
              title: Text(l10n.stemsPresencaEqSistema),
            ),
        ],
      ],
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.tema, required this.texto, this.acao});

  final ThemeData tema;
  final String texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tema.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, color: tema.colorScheme.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(color: tema.colorScheme.onErrorContainer),
                ),
              ),
            ],
          ),
          if (acao != null) acao!,
        ],
      ),
    );
  }
}
