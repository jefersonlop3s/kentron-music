import 'dart:convert';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/desenho_da_partitura.dart';
import 'package:kentron_app/src/rust/partitura_da_obra.dart';
import 'package:kentron_app/src/stage/ajuste_local.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/partitura_da_banda.dart';

/// Lê a partitura guardada com a música; `null` quando ela não tem.
typedef LerPartitura = Future<String?> Function(String id);

/// Se a música tem partitura, para a tela decidir se mostra o botão.
typedef TemPartitura = bool Function(String id);

/// Desenha a partitura em blocos SVG. [parte] é a posição na lista de partes
/// (sem ela, a grade inteira) e [largura], em espaços de pauta.
typedef DesenharNotacao =
    Future<List<String>> Function(String musicxml, int? parte, double largura);

Future<List<String>> desenharNoNucleo(
  String musicxml,
  int? parte,
  double largura,
) => desenharPartitura(musicxml: musicxml, parte: parte, largura: largura);

Future<String?> lerPartituraNaBiblioteca(String id) =>
    lerPartituraDaObra(baseDir: bibliotecaDir(), id: id);

/// Sem o núcleo carregado, como nos testes de tela, o botão não aparece.
bool temPartituraNaBiblioteca(String id) {
  try {
    return temPartituraDaObra(baseDir: bibliotecaDir(), id: id);
  } on Object {
    return false;
  }
}

Future<void> abrirPartitura(
  BuildContext context, {
  required String id,
  required String titulo,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => PartituraPage(id: id, titulo: titulo),
  ),
);

/// Os nomes das partes, na ordem em que a partitura as declara.
List<String> partesDaPartitura(String musicxml) => <String>[
  for (final parte in RegExp(
    r'<part-name[^>]*>([^<]*)</part-name>',
  ).allMatches(musicxml))
    parte.group(1)!.replaceAll('&amp;', '&'),
];

/// A partitura da banda de uma música desenhada na tela, inteira ou uma parte,
/// com o aviso de que foi gerada sozinha e o arquivo para revisar num editor de
/// partituras.
class PartituraPage extends StatefulWidget {
  const PartituraPage({
    super.key,
    required this.id,
    required this.titulo,
    this.ler = lerPartituraNaBiblioteca,
    this.desenhar = desenharNoNucleo,
    this.entregar = entregarPartitura,
    this.abrirFora = abrirPartituraFora,
    this.raizDosAjustes,
  });

  final String id;
  final String titulo;
  final LerPartitura ler;
  final DesenharNotacao desenhar;
  final EntregarPartitura entregar;
  final AbrirPartituraFora abrirFora;

  /// Onde fica o `ajustes.json`; só o teste troca.
  final String? raizDosAjustes;

  @override
  State<PartituraPage> createState() => _PartituraPageState();
}

/// Distância entre duas linhas da pauta, em pontos da tela, do menor ao maior.
const List<double> _tamanhos = <double>[5.5, 7, 8.5, 10.5, 13];

/// Largura sobre altura, do cabeçalho do SVG.
double _proporcao(String svg) {
  final medida = RegExp(
    r' width="([0-9.]+)" height="([0-9.]+)"',
  ).firstMatch(svg);
  final largura = double.tryParse(medida?.group(1) ?? '') ?? 0;
  final altura = double.tryParse(medida?.group(2) ?? '') ?? 0;
  return largura > 0 && altura > 0 ? largura / altura : 4;
}

const String _ajusteDaParte = 'partituraParte';
const String _ajusteDoTamanho = 'partituraTamanho';

class _PartituraPageState extends State<PartituraPage> {
  late final Future<String?> _partitura = widget.ler(widget.id);

  /// O nome da parte escolhida; `null` é a grade inteira. Vale para as outras
  /// músicas: quem toca baixo abre no baixo.
  String? _parte;
  int _tamanho = 1;

  (String, int?, double)? _pedido;
  Future<List<String>>? _desenho;

  @override
  void initState() {
    super.initState();
    final parte = lerAjuste(_ajusteDaParte, raiz: widget.raizDosAjustes);
    if (parte is String) _parte = parte;
    final tamanho = lerAjuste(_ajusteDoTamanho, raiz: widget.raizDosAjustes);
    if (tamanho is int && tamanho >= 0 && tamanho < _tamanhos.length) {
      _tamanho = tamanho;
    }
  }

  void _escolher(String chave, Object? valor) {
    try {
      gravarAjuste(chave, valor, raiz: widget.raizDosAjustes);
    } on Object catch (erro) {
      // Sem disco a escolha vale só nesta tela.
      debugPrint('ajuste $chave não gravado: $erro');
    }
  }

  /// O mesmo pedido não desenha de novo.
  Future<List<String>> _desenhar(String musicxml, int? parte, double largura) {
    final pedido = (musicxml, parte, largura);
    if (_pedido != pedido) {
      _pedido = pedido;
      // `sync`: a falha que sai na hora também vira aviso na tela.
      _desenho = Future<List<String>>.sync(
        () => widget.desenhar(musicxml, parte, largura),
      );
    }
    return _desenho!;
  }

  String get _nomeDoArquivo =>
      '${widget.titulo.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-')}.musicxml';

  Future<void> _salvar(String musicxml) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      await widget.entregar(_nomeDoArquivo, utf8.encode(musicxml));
    } on Object catch (erro) {
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  Future<void> _abrirFora(String musicxml) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final abriu = await widget.abrirFora(
        _nomeDoArquivo,
        utf8.encode(musicxml),
      );
      if (!abriu) {
        mensageiro.showSnackBar(
          SnackBar(content: Text(l10n.partituraSemPrograma)),
        );
      }
    } on Object catch (erro) {
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  /// No iPhone a folha de compartilhar já abre e salva: uma ação basta.
  List<Widget> _acoes(CoreL10n l10n, String musicxml) =>
      acoesDaBarra(context, <AcaoDaBarra>[
        AcaoDaBarra(
          chave: const Key('partitura-abrir-fora'),
          icone: Icons.open_in_new,
          nome: l10n.partituraAbrirFora,
          fazer: () => _abrirFora(musicxml),
        ),
        if (defaultTargetPlatform != TargetPlatform.iOS)
          AcaoDaBarra(
            chave: const Key('partitura-salvar-arquivo'),
            icone: Icons.save_alt,
            nome: l10n.partituraSalvarArquivo,
            fazer: () => _salvar(musicxml),
          ),
      ], chaveDoMenu: const Key('partitura-mais'));

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return FutureBuilder<String?>(
      future: _partitura,
      builder: (context, lida) {
        final musicxml = lida.data;
        return Scaffold(
          appBar: AppBar(
            title: NomeDaTela(widget.titulo, detalhe: l10n.partituraTitulo),
            actions: musicxml == null ? null : _acoes(l10n, musicxml),
          ),
          body: switch (lida) {
            AsyncSnapshot(hasError: true) => Padding(
              padding: const EdgeInsets.all(16),
              child: FraseDeErro(
                l10n.partituraFalhou,
                detalhe: '${lida.error}',
              ),
            ),
            AsyncSnapshot(connectionState: ConnectionState.done)
                when musicxml == null =>
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.partituraNenhuma),
              ),
            _ when musicxml == null => const Center(
              child: CircularProgressIndicator(),
            ),
            _ => SafeArea(top: false, child: _conteudo(l10n, musicxml)),
          },
        );
      },
    );
  }

  Widget _conteudo(CoreL10n l10n, String musicxml) {
    final partes = partesDaPartitura(musicxml);
    final posicao = _parte == null ? -1 : partes.indexOf(_parte!);
    final parte = posicao < 0 ? null : posicao;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 16, right: 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: DropdownButton<int>(
                  key: const Key('partitura-parte'),
                  isExpanded: true,
                  itemHeight: null,
                  value: posicao,
                  items: <DropdownMenuItem<int>>[
                    DropdownMenuItem<int>(
                      value: -1,
                      child: Text(l10n.partituraTodas),
                    ),
                    for (var i = 0; i < partes.length; i++)
                      DropdownMenuItem<int>(value: i, child: Text(partes[i])),
                  ],
                  onChanged: (i) {
                    if (i == null) return;
                    setState(() => _parte = i < 0 ? null : partes[i]);
                    _escolher(_ajusteDaParte, _parte);
                  },
                ),
              ),
              _botaoDeTamanho(
                'partitura-menor',
                Icons.zoom_out,
                l10n.partituraMenor,
                -1,
              ),
              _botaoDeTamanho(
                'partitura-maior',
                Icons.zoom_in,
                l10n.partituraMaior,
                1,
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, limites) {
              final largura = ((limites.maxWidth - 16) / _tamanhos[_tamanho])
                  .clamp(20.0, 400.0)
                  .floorToDouble();
              return FutureBuilder<List<String>>(
                future: _desenhar(musicxml, parte, largura),
                builder: (context, desenho) => _pautas(l10n, desenho),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _botaoDeTamanho(String chave, IconData icone, String nome, int passo) {
    final novo = _tamanho + passo;
    return IconButton(
      key: Key(chave),
      tooltip: nome,
      icon: Icon(icone),
      onPressed: novo < 0 || novo >= _tamanhos.length
          ? null
          : () {
              setState(() => _tamanho = novo);
              _escolher(_ajusteDoTamanho, novo);
            },
    );
  }

  /// O aviso e, abaixo dele, os blocos da pauta, montados conforme aparecem.
  Widget _pautas(CoreL10n l10n, AsyncSnapshot<List<String>> desenho) {
    final cores = Theme.of(context).colorScheme;
    final blocos = desenho.connectionState == ConnectionState.done
        ? desenho.data
        : null;
    return ListView.builder(
      key: const Key('partitura-pautas'),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
      itemCount: 1 + (blocos?.length ?? 1),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Row(
              key: const Key('partitura-aviso'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.warning_amber, color: KentronColors.secondary),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.partituraAviso)),
              ],
            ),
          );
        }
        if (blocos != null) {
          // A altura sai do próprio bloco: a lista a sabe antes de o desenho
          // carregar e não pula enquanto se rola.
          return AspectRatio(
            key: Key('partitura-bloco-${i - 1}'),
            aspectRatio: _proporcao(blocos[i - 1]),
            child: SvgPicture.string(
              blocos[i - 1],
              theme: SvgTheme(currentColor: cores.onSurface),
            ),
          );
        }
        if (desenho.hasError) {
          return FraseDeErro(
            l10n.partituraDesenhoFalhou,
            detalhe: '${desenho.error}',
          );
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}
