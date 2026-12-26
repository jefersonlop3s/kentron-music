import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart' show estiloDaAgenda;
import 'package:material_ui/material_ui.dart';

/// Confere o pacote `.zip` de agenda sem escrever nada.
typedef ConferirPacoteAgenda =
    Future<PreviaDoPacoteAgenda> Function({
      required String baseDir,
      required String arquivo,
    });

/// Aplica o pacote: `substituir` são os conflitos escolhidos (`evento:<id>`,
/// `obra:<id>`); os demais ficam com a versão local.
typedef AplicarPacoteAgenda =
    Future<ResultadoDaImportacaoDaAgenda> Function({
      required String baseDir,
      required String arquivo,
      required List<String> substituir,
    });

Future<PreviaDoPacoteAgenda> conferirPacoteDaAgendaNoNucleo({
  required String baseDir,
  required String arquivo,
}) => agendaPacoteConferir(baseDir: baseDir, arquivo: arquivo);

Future<ResultadoDaImportacaoDaAgenda> aplicarPacoteDaAgendaNoNucleo({
  required String baseDir,
  required String arquivo,
  required List<String> substituir,
}) => agendaPacoteImportar(
  baseDir: baseDir,
  arquivo: arquivo,
  substituir: substituir,
);

/// A frase que resume o que a importação fez, para o aviso da agenda.
String mensagemDaImportacao(
  CoreL10n l10n,
  ResultadoDaImportacaoDaAgenda r,
) {
  final partes = <String>[
    if (r.eventoGravado) l10n.agendaImportEventDone,
    if (r.eventoMantido) l10n.agendaImportEventKept,
    if (r.eventoIgual) l10n.agendaImportEventSameDone,
    if (r.obrasEscritas.isNotEmpty)
      l10n.agendaImportWorksWritten(r.obrasEscritas.length),
    if (r.obrasMantidas.isNotEmpty)
      l10n.agendaImportWorksKept(r.obrasMantidas.length),
    if (r.obrasIguais.isNotEmpty)
      l10n.agendaImportWorksSame(r.obrasIguais.length),
  ];
  return partes.join(' ');
}

/// A tela de **importar agenda**: confere o pacote e mostra o que entra, o que
/// já é igual e o que conflita **antes** de escrever.
///
/// Conflito por id (evento ou obra) vira uma escolha explícita: manter local
/// (padrão) × substituir pela versão recebida. Pacote corrompido, obra que o
/// app não abre ou obra faltante desabilita o botão — nada é importado pela
/// metade.
class ImportarAgendaPage extends StatefulWidget {
  const ImportarAgendaPage({
    super.key,
    required this.arquivo,
    this.diretorioBase,
    this.conferir = conferirPacoteDaAgendaNoNucleo,
    this.aplicar = aplicarPacoteDaAgendaNoNucleo,
  });

  final String arquivo;
  final String? diretorioBase;
  final ConferirPacoteAgenda conferir;
  final AplicarPacoteAgenda aplicar;

  @override
  State<ImportarAgendaPage> createState() => _ImportarAgendaPageState();
}

class _ImportarAgendaPageState extends State<ImportarAgendaPage> {
  PreviaDoPacoteAgenda? _previa;
  bool _carregando = true;
  bool _aplicando = false;
  String? _erro;
  final Set<String> _substituir = <String>{};

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _conferir();
  }

  Future<void> _conferir() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final previa = await widget.conferir(
        baseDir: _diretorio,
        arquivo: widget.arquivo,
      );
      if (!mounted) return;
      setState(() {
        _previa = previa;
        _substituir.clear();
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _previa = null;
        _erro = '$erro';
        _carregando = false;
      });
    }
  }

  Future<void> _aplicar() async {
    final previa = _previa;
    if (previa == null || !previa.podeAplicar || _aplicando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _aplicando = true);
    try {
      final r = await widget.aplicar(
        baseDir: _diretorio,
        arquivo: widget.arquivo,
        substituir: _substituir.toList()..sort(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(r);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _aplicando = false);
      avisarErro(mensageiro, fraseDoNucleo(l10n, erro, l10n.agendaImportFailed), erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.recebidoTitulo)),
      body: _corpo(l10n),
    );
  }

  Widget _corpo(CoreL10n l10n) {
    if (_carregando) return const Center(child: CircularProgressIndicator());
    if (_erro != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AreaDeErro(
            mensagem: fraseDoNucleo(
              l10n,
              _erro!,
              l10n.agendaImportCheckFailed,
            ),
            detalheTecnico: _erro!,
            onTentarNovamente: _conferir,
          ),
        ),
      );
    }
    final previa = _previa;
    if (previa == null) return const SizedBox.shrink();
    return Column(
      children: <Widget>[
        Expanded(child: _previaDoEvento(l10n, previa)),
        KentronRodape(
          child: Row(
            children: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.comumCancelar),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('agenda-importar-aplicar'),
                  onPressed: previa.podeAplicar && !_aplicando
                      ? _aplicar
                      : null,
                  child: Text(
                    _aplicando ? l10n.agendaImporting : l10n.recebidoReceber,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _previaDoEvento(CoreL10n l10n, PreviaDoPacoteAgenda previa) {
    final erro = KentronType.bodyMd.copyWith(color: KentronColors.error);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        Text(previa.eventoNome, style: KentronType.headlineSm),
        const SizedBox(height: 4),
        Text(
          <String>[
            ?dataDoEventoPorExtenso(context, previa.eventoData),
            ?previa.eventoHoraInicio,
            ?nomeDoTipoDeEvento(l10n, previa.eventoTipo),
          ].join(' · '),
          style: KentronType.bodyMd,
        ),
        // Primeiro o que impede de receber.
        if (previa.corrompidos.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            l10n.agendaImportCorrupted(previa.corrompidos.length),
            style: erro,
          ),
        ],
        if (previa.obrasRecusadas.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          FraseDeErro(
            l10n.agendaImportRefused(
              previa.obrasRecusadas
                  .map((ObraRecusadaVista o) => o.obra)
                  .join('; '),
            ),
            detalhe: previa.obrasRecusadas
                .map((ObraRecusadaVista o) => '${o.obra}: ${o.motivo}')
                .join('\n'),
          ),
        ],
        if (previa.obrasFaltantes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            l10n.agendaImportMissing(previa.obrasFaltantes.join(', ')),
            style: erro,
          ),
        ],
        const SizedBox(height: 12),
        switch (previa.eventoEstado) {
          EstadoDoEventoAgenda.novo => const SizedBox.shrink(),
          EstadoDoEventoAgenda.igual => Text(
            l10n.recebidoEventoIgual,
            style: KentronType.bodyMd,
          ),
          EstadoDoEventoAgenda.conflito => _escolha(
            l10n,
            'evento:${previa.eventoId}',
            l10n.recebidoEventoMudou,
          ),
        },
        const SizedBox(height: 12),
        KentronSectionTitle(l10n.setlistSongCount(previa.musicas.length)),
        for (final musica in previa.musicas) _musica(l10n, musica),
      ],
    );
  }

  /// O nome, o tom e o que a música muda aqui. Só a diferente pede escolha.
  Widget _musica(CoreL10n l10n, MusicaDoPacoteVista musica) {
    if (musica.estado == EstadoDoEventoAgenda.conflito) {
      return _escolha(
        l10n,
        'obra:${musica.id}',
        musica.titulo,
        detalhe: <String>[
          ?musica.tom,
          l10n.recebidoMusicaDiferente,
        ].join(' · '),
      );
    }
    final nova = musica.estado == EstadoDoEventoAgenda.novo;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(musica.titulo, style: KentronType.titleMd),
      subtitle: Text(
        <String>[
          ?musica.tom,
          nova ? l10n.recebidoMusicaNova : l10n.recebidoMusicaIgual,
        ].join(' · '),
        style: estiloDaAgenda.copyWith(
          color: nova ? KentronColors.primary : null,
        ),
      ),
    );
  }

  /// Desligado, fica o que é seu: o app não troca nada sem ser mandado.
  Widget _escolha(
    CoreL10n l10n,
    String chave,
    String titulo, {
    String? detalhe,
  }) {
    final trocar = _substituir.contains(chave);
    return SwitchListTile(
      key: Key('conflito-$chave'),
      contentPadding: EdgeInsets.zero,
      value: trocar,
      onChanged: (valor) => setState(
        () => valor ? _substituir.add(chave) : _substituir.remove(chave),
      ),
      title: Text(titulo, style: KentronType.titleMd),
      subtitle: Text(
        <String>[
          ?detalhe,
          trocar ? l10n.recebidoTrocar : l10n.recebidoFicaSua,
        ].join('\n'),
        style: estiloDaAgenda.copyWith(color: KentronColors.secondary),
      ),
    );
  }
}
