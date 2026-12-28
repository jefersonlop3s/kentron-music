import 'dart:async';
import 'dart:convert';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/escala_da_agenda.dart';
import 'package:kentron_app/src/stage/circulo_de_quintas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart'
    show CifrasDaBanda;
import 'package:kentron_app/src/stage/busca_de_musicas.dart';
import 'package:kentron_app/src/stage/comunidade_page.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/enviar_a_banda.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/escolher_musicas_page.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart' show estiloDaAgenda;
import 'package:kentron_app/src/stage/funcoes_da_banda.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/musica_no_editor.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento_page.dart';
import 'package:kentron_app/src/stage/sair_sem_salvar.dart';
import 'package:material_ui/material_ui.dart';

/// Assinatura de quem grava o evento: ponte no app, dublê no teste.
typedef SalvarEvento =
    Future<EventoAgenda> Function({
      required String baseDir,
      required String id,
      required String nome,
      String? data,
      String? tipo,
      String? horaInicio,
      String? horaFim,
      String? linksReuniao,
      String? ancora,
      String? substitutos,
      required List<EntradaAgenda> execucoes,
      required List<ParticipanteAgenda> participantes,
    });

/// Assinatura de quem lista a biblioteca para o seletor de obra.
typedef ListarObras = Future<List<SongSummary>> Function(String baseDir);

/// Grava o evento pelo núcleo. Função de topo porque a tela a recebe por
/// injeção: dublê nos testes herméticos, ponte no app real (mesmo padrão do
/// leitor e da agenda).
Future<EventoAgenda> salvarEventoNoNucleo({
  required String baseDir,
  required String id,
  required String nome,
  String? data,
  String? tipo,
  String? horaInicio,
  String? horaFim,
  String? linksReuniao,
  String? ancora,
  String? substitutos,
  required List<EntradaAgenda> execucoes,
  required List<ParticipanteAgenda> participantes,
}) => salvarEventoAgenda(
  baseDir: baseDir,
  id: id,
  nome: nome,
  data: data,
  tipo: tipo,
  horaInicio: horaInicio,
  horaFim: horaFim,
  linksReuniao: linksReuniao,
  ancora: ancora,
  substitutos: substitutos,
  execucoes: execucoes,
  participantes: participantes,
);

/// Lista as obras da biblioteca para escolher. O erro do núcleo sobe para a
/// tela: biblioteca ilegível **não** vira lista vazia.
Future<List<SongSummary>> listarObrasDaBiblioteca(String baseDir) =>
    listarBiblioteca(baseDir: baseDir);

/// O relógio da tela. Existe como função de topo para o id do evento novo ser
/// reproduzível no teste.
DateTime agora() => DateTime.now();

/// O id do evento novo: o slug do nome, a data dele (ou a de hoje) e a hora em
/// que foi criado. A hora separa dois eventos de mesmo nome no mesmo dia, como o
/// culto da manhã e o da noite: sem ela, o segundo gravava por cima do primeiro.
/// O núcleo só aceita um id que sirva de nome de arquivo.
String idDoEvento(String nome, String? data, DateTime agora) {
  final slug = nome
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  String par(int valor) => valor.toString().padLeft(2, '0');
  final dia = data == null || data.isEmpty
      ? '${agora.year}${par(agora.month)}${par(agora.day)}'
      : data;
  return '${slug.isEmpty ? 'evento' : slug}-$dia'
      '-${par(agora.hour)}${par(agora.minute)}${par(agora.second)}';
}

/// Monta (ou edita) um evento da agenda: nome, data, tipo e as execuções.
///
/// Grava de verdade pelo núcleo (`salvar_evento_agenda`): o evento só muda no
/// disco quando "Salvar evento" é acionado. Sem [evento] é um evento novo, com
/// id de [idDoEvento]; com [evento], edita o que já existe — mesmo id, mesmo
/// arquivo.
class AgendaEditorPage extends StatefulWidget {
  const AgendaEditorPage({
    super.key,
    this.evento,
    this.acrescentar,
    this.diretorioBase,
    this.salvar = salvarEventoNoNucleo,
    this.carregarBiblioteca = listarObrasDaBiblioteca,
    this.carregarComunidade = listarComunidade,
    this.tons = keyChoices,
    this.relogio = agora,
  });

  /// O evento a editar. `null` = evento novo.
  final EventoAgenda? evento;

  /// Uma música que já entra no fim do evento, ainda por salvar.
  final SongSummary? acrescentar;

  /// Diretório base da biblioteca e da agenda. Default: o do app.
  final String? diretorioBase;

  /// Como o evento é gravado. Default: núcleo Rust.
  final SalvarEvento salvar;

  /// De onde vem a lista de obras do seletor. Default: núcleo Rust.
  final ListarObras carregarBiblioteca;

  /// As pessoas e formações cadastradas neste aparelho.
  final Future<ComunidadeVista> Function({required String baseDir})
  carregarComunidade;

  /// Os tons oferecidos em cada execução. Default: núcleo Rust.
  final Future<List<String>> Function() tons;

  /// O relógio do id do evento novo. Injetável para o teste ser determinístico.
  final DateTime Function() relogio;

  @override
  State<AgendaEditorPage> createState() => _AgendaEditorPageState();
}

class _AgendaEditorPageState extends State<AgendaEditorPage> {
  late final TextEditingController _nome;
  late final TextEditingController _data;
  late final TextEditingController _horaInicio;
  late final TextEditingController _horaFim;
  late final TextEditingController _linksReuniao;
  String? _ancora;
  String? _substituto1;
  String? _substituto2;
  String? _tipo;
  final List<ExecucaoEditavel> _execucoes = <ExecucaoEditavel>[];
  final List<_ParticipanteEditavel> _participantes = <_ParticipanteEditavel>[];

  /// Muda junto com quem toca, para a tela [_quemToca] se refazer.
  final ValueNotifier<int> _pessoas = ValueNotifier<int>(0);

  /// A música com os campos à vista: uma por vez.
  ExecucaoEditavel? _aberta;

  /// Removidas que ainda podem voltar por “Desfazer”.
  final List<ExecucaoEditavel> _removidas = <ExecucaoEditavel>[];
  List<String> _tons = const <String>[];
  bool _salvando = false;
  String? _recusa;
  String? _erroDosTons;
  String? _erroDoNucleo;

  /// O evento como está no disco. Outro [_retrato] é mudança por salvar.
  late String _retratoSalvo;
  bool _mudou = false;

  /// O que já foi gravado sem sair do editor: quem o abriu recebe na volta.
  EventoAgenda? _gravado;

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  bool get _editando => widget.evento != null;

  /// Tudo o que [_gravar] grava, em texto. Campo novo no evento entra aqui também.
  String _retrato() => jsonEncode(<Object?>[
    for (final campo in _campos) campo.text.trim(),
    <Object?>[_tipo, _ancora, _substituto1, _substituto2],
    for (final execucao in _execucoes)
      <Object?>[
        execucao.songId,
        execucao.tom,
        execucao.capo,
        execucao.medley,
        for (final campo in execucao.campos) campo.text.trim(),
        for (final MapEntry(:key, :value) in execucao.atribuicoes.entries)
          if (value.isNotEmpty) <String>[key, ...value.toList()..sort()],
      ],
    for (final pessoa in _participantes)
      if (pessoa.nome.text.trim().isNotEmpty)
        <String>[for (final campo in pessoa.campos) campo.text.trim()],
  ]);

  List<TextEditingController> get _campos => <TextEditingController>[
    _nome,
    _data,
    _horaInicio,
    _horaFim,
    _linksReuniao,
  ];

  /// Digitar só reconstrói a tela quando ela passa de igual a mudada, ou volta.
  void _ouvir(List<TextEditingController> campos) {
    for (final campo in campos) {
      campo.addListener(() {
        if (mounted && (_retrato() != _retratoSalvo) != _mudou) {
          setState(() {});
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    final EventoAgenda? evento = widget.evento;
    _nome = TextEditingController(text: evento?.nome ?? '');
    _data = TextEditingController(text: evento?.data ?? '');
    _horaInicio = TextEditingController(text: evento?.horaInicio ?? '');
    _horaFim = TextEditingController(text: evento?.horaFim ?? '');
    _linksReuniao = TextEditingController(text: evento?.linksReuniao ?? '');
    _ancora = evento?.ancora;
    final subs = (evento?.substitutos ?? '')
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    _substituto1 = subs.isNotEmpty ? subs[0] : null;
    _substituto2 = subs.length > 1 ? subs[1] : null;
    _tipo = evento?.tipo;
    for (final ExecucaoAgenda execucao
        in evento?.execucoes ?? const <ExecucaoAgenda>[]) {
      _execucoes.add(
        ExecucaoEditavel(
          songId: execucao.songId,
          titulo: execucao.titulo,
          versao: execucao.versao,
          tom: execucao.tom,
          capo: execucao.capo,
          bpm: execucao.bpm,
          compasso: execucao.compasso,
          medley: execucao.medley == true,
          notaTransicao: execucao.notaTransicao,
          atribuicoes: <String, Set<String>>{
            for (final AtribuicaoAgenda atribuicao in execucao.atribuicoes)
              atribuicao.papel: atribuicao.nomes.toSet(),
          },
        ),
      );
    }
    for (final ParticipanteAgenda pessoa
        in evento?.participantes ?? const <ParticipanteAgenda>[]) {
      _participantes.add(
        _ParticipanteEditavel(
          nome: TextEditingController(text: pessoa.nome),
          papeis: TextEditingController(text: pessoa.papeis.join(', ')),
        ),
      );
    }
    _retratoSalvo = _retrato();
    if (widget.acrescentar case final musica?) _execucoes.add(_nova(musica));
    _ouvir(_campos);
    _execucoes.map((execucao) => execucao.campos).forEach(_ouvir);
    _participantes.map((pessoa) => pessoa.campos).forEach(_ouvir);
    _carregarTons();
  }

  @override
  void dispose() {
    _nome.dispose();
    _data.dispose();
    _horaInicio.dispose();
    _horaFim.dispose();
    _linksReuniao.dispose();
    _pessoas.dispose();
    for (final execucao in <ExecucaoEditavel>[..._execucoes, ..._removidas]) {
      execucao.dispose();
    }
    for (final _ParticipanteEditavel pessoa in _participantes) {
      pessoa.dispose();
    }
    super.dispose();
  }

  /// Os tons do seletor vêm do núcleo. Sem eles a tela não inventa uma lista: o
  /// motivo aparece na tela, e o tom continua podendo ficar sem declaração.
  Future<void> _carregarTons() async {
    try {
      final tons = await widget.tons();
      if (!mounted) return;
      setState(() => _tons = tons);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroDosTons = '$erro');
    }
  }

  Future<void> _escolherData() async {
    final DateTime hoje = widget.relogio();
    final DateTime atual = DateTime.tryParse(_data.text.trim()) ?? hoje;
    final DateTime? escolhida = await showDatePicker(
      context: context,
      initialDate: atual,
      firstDate: DateTime(hoje.year - 20),
      lastDate: DateTime(hoje.year + 5),
    );
    if (escolhida == null || !mounted) return;
    setState(() => _data.text = dataIso(escolhida));
  }

  Future<void> _escolherHora(TextEditingController controller) async {
    final minutos = minutosDeHora(controller.text.trim());
    final inicial = minutos == null
        ? const TimeOfDay(hour: 19, minute: 0)
        : TimeOfDay(hour: minutos ~/ 60, minute: minutos % 60);
    final escolhida = await showTimePicker(
      context: context,
      initialTime: inicial,
    );
    if (escolhida == null || !mounted) return;
    final hora = escolhida.hour.toString().padLeft(2, '0');
    final minuto = escolhida.minute.toString().padLeft(2, '0');
    setState(() => controller.text = '$hora:$minuto');
  }

  static ExecucaoEditavel _nova(SongSummary musica) => ExecucaoEditavel(
    songId: musica.id,
    titulo: nomeDaMusica(musica),
    tom: musica.key,
  );

  /// Escolhe músicas na biblioteca e as acrescenta, na ordem em que foram
  /// marcadas.
  ///
  /// O tom começa no que a biblioteca declara hoje para cada uma, e quem monta o
  /// evento decide se muda.
  Future<void> _adicionarMusicas() async {
    final escolhidas = await Navigator.of(context).push<List<SongSummary>>(
      MaterialPageRoute<List<SongSummary>>(
        builder: (_) => EscolherMusicasPage(
          carregar: () => widget.carregarBiblioteca(_diretorio),
          jaEscolhidas: <String>{
            for (final execucao in _execucoes) execucao.songId,
          },
        ),
      ),
    );
    if (escolhidas == null || !mounted) return;
    final novas = <ExecucaoEditavel>[
      for (final musica in escolhidas) _nova(musica),
    ];
    novas.map((execucao) => execucao.campos).forEach(_ouvir);
    setState(() => _execucoes.addAll(novas));
  }

  void _removerExecucao(int indice) {
    final l10n = CoreL10n.of(context);
    final removida = _execucoes[indice];
    setState(() {
      _execucoes.removeAt(indice);
      _removidas.add(removida);
      _aberta = null;
    });
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.agendaMusicaRemovida(removida.nome)),
          persist: false,
          action: SnackBarAction(
            label: l10n.comumDesfazer,
            onPressed: () {
              if (!mounted || !_removidas.remove(removida)) return;
              setState(
                () => _execucoes.insert(
                  indice.clamp(0, _execucoes.length),
                  removida,
                ),
              );
            },
          ),
        ),
      );
  }

  /// Reordena a lista de músicas do evento (F1.2).
  void _reordenarExecucoes(int antigo, int novo) {
    if (antigo == novo) return;
    setState(() {
      final movida = _execucoes.removeAt(antigo);
      _execucoes.insert(novo, movida);
    });
  }

  /// Transpõe o tom de **todas** as músicas do evento em [semitons] (F1.2),
  /// validando pelo círculo de quintas: execução sem tom declarado continua sem
  /// tom, e tom fora do círculo (ou cujo resultado não cabe nos tons da tela)
  /// fica como veio — não se inventa um tom. A grafia segue o círculo da tela
  /// (`Db`, `Eb`, `Ab`, `Bb`), a mesma de `key_choices`.
  void _transporTodas(int semitons) {
    setState(() {
      for (final execucao in _execucoes) {
        final tom = execucao.tom?.trim();
        if (tom == null || tom.isEmpty) continue;
        final transposto = transporTomNoCirculo(tom, semitons, aceitos: _tons);
        if (transposto == null) continue;
        execucao.tom = transposto;
      }
    });
  }

  /// As pessoas e a tabela de funções deste aparelho.
  ComunidadeVista? _comunidade;

  List<Pessoa> get _cadastradas => _comunidade?.pessoas ?? const <Pessoa>[];

  /// Quem toca, como vai para a agenda: sem função escolhida, a principal da
  /// pessoa (ADR-0038, emenda 2). Vai escrita, porque quem recebe a agenda pode
  /// não ter o cadastro.
  List<ParticipanteAgenda> get _quemTocaNoEvento =>
      participantesComPadrao(<ParticipanteAgenda>[
        for (final pessoa in _participantes)
          if (pessoa.nome.text.trim().isNotEmpty)
            ParticipanteAgenda(
              nome: pessoa.nome.text.trim(),
              papeis: pessoa.funcoes,
            ),
      ], _cadastradas);

  void _adicionarParticipante() {
    final pessoa = _ParticipanteEditavel(
      nome: TextEditingController(),
      papeis: TextEditingController(),
    );
    _ouvir(pessoa.campos);
    _mudarPessoas(() => _participantes.add(pessoa));
  }

  /// A linha de quem toca, com a função principal da pessoa. Quem monta o evento
  /// põe as outras, se naquele dia ela fizer mais de uma.
  _ParticipanteEditavel _participanteDe(Pessoa pessoa) {
    final novo = _ParticipanteEditavel(
      nome: TextEditingController(text: pessoa.nome),
      papeis: TextEditingController(text: funcaoPadrao(pessoa) ?? ''),
    );
    _ouvir(novo.campos);
    return novo;
  }

  /// Lê as pessoas cadastradas, para escolher por toque. Se não der, a tela
  /// segue com nome digitado; “Carregar formação” é que mostra a falha.
  Future<void> _lerPessoas() async {
    try {
      final vista = await widget.carregarComunidade(baseDir: _diretorio);
      if (mounted) _mudarPessoas(() => _comunidade = vista);
    } on Object {
      return;
    }
  }

  void _alternarPessoa(Pessoa pessoa, {required bool toca}) {
    final nome = pessoa.nome.trim().toLowerCase();
    _mudarPessoas(() {
      if (toca) {
        _participantes.add(_participanteDe(pessoa));
        return;
      }
      for (final linha in _participantes.toList()) {
        if (linha.nome.text.trim().toLowerCase() != nome) continue;
        _participantes.remove(linha);
        linha.dispose();
      }
    });
  }

  Future<void> _abrirPessoas(BuildContext tela) async {
    await Navigator.of(tela).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ComunidadePage(diretorioBase: _diretorio),
      ),
    );
    await _lerPessoas();
  }

  /// As funções da tabela para [pessoa] neste evento; as dela vêm primeiro.
  Future<void> _escolherFuncoes(_ParticipanteEditavel pessoa) {
    final l10n = CoreL10n.of(context);
    final nome = pessoa.nome.text.trim();
    final dela =
        _cadastradas
            .where((outra) => mesmaFuncao(outra.nome, nome))
            .firstOrNull
            ?.funcoes ??
        const <String>[];
    final opcoes = <String>[...dela];
    for (final outra in <String>[
      ...pessoa.funcoes,
      for (final funcao in tabelaDeFuncoes(l10n, _comunidade)) funcao.nome,
    ]) {
      if (!opcoes.any((o) => mesmaFuncao(o, outra))) opcoes.add(outra);
    }
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => StatefulBuilder(
        builder: (_, redesenhar) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: <Widget>[
              Text(
                nome.isEmpty
                    ? l10n.agendaEscolherFuncoes
                    : l10n.agendaFuncoesDe(nome),
                style: KentronType.titleMd,
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  for (final opcao in opcoes)
                    FilterChip(
                      key: Key('agenda-funcao-$opcao'),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      label: Text(opcao),
                      selected: pessoa.funcoes.any(
                        (f) => mesmaFuncao(f, opcao),
                      ),
                      onSelected: (sim) {
                        _mudarPessoas(
                          () => pessoa.papeis.text = <String>[
                            ...pessoa.funcoes.where(
                              (f) => !mesmaFuncao(f, opcao),
                            ),
                            if (sim) opcao,
                          ].join(', '),
                        );
                        redesenhar(() {});
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _removerParticipante(int indice) {
    _mudarPessoas(() => _participantes.removeAt(indice).dispose());
  }

  /// Os nomes da escala do evento, em minúsculas, para filtrar atribuições.
  Set<String> get _nomesDaEscala => _participantes
      .map((_ParticipanteEditavel pessoa) => pessoa.nome.text.trim())
      .where((String nome) => nome.isNotEmpty)
      .map((String nome) => nome.toLowerCase())
      .toSet();

  /// Os papéis declarados hoje pelos participantes (união, sem repetir).
  List<String> get _papeisDoEvento {
    final papeis = <String>{};
    for (final pessoa in _quemTocaNoEvento) {
      papeis.addAll(pessoa.papeis);
    }
    final lista = papeis.toList()
      ..sort(
        (String a, String b) => a.toLowerCase().compareTo(b.toLowerCase()),
      );
    return lista;
  }

  /// Abre a escala **desta música**: para cada papel, quem toca nela.
  Future<void> _editarEscala(int indice) async {
    final l10n = CoreL10n.of(context);
    final papeis = _papeisDoEvento;
    final nomes = _participantes
        .map((_ParticipanteEditavel pessoa) => pessoa.nome.text.trim())
        .where((String nome) => nome.isNotEmpty)
        .toList(growable: false);
    if (papeis.isEmpty || nomes.isEmpty) {
      // Sem ninguém escalado, o passo que falta é este.
      await _abrirQuemToca();
      return;
    }
    final selecao = <String, Set<String>>{
      for (final MapEntry<String, Set<String>> entrada
          in _execucoes[indice].atribuicoes.entries)
        entrada.key: entrada.value.toSet(),
    };
    final escalaEvento = escalaDoEvento(_quemTocaNoEvento);
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => StatefulBuilder(
        builder: (contexto, setDialogo) => AlertDialog(
          title: Text(l10n.agendaExecutionScale),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.agendaScaleAjuda,
                    style: Theme.of(contexto).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  for (final String papel in papeis) ...<Widget>[
                    Text(papel, style: Theme.of(contexto).textTheme.titleSmall),
                    Text(
                      l10n.agendaScaleNoEvento(
                        (escalaEvento[papel] ?? const <String>[]).join(' · '),
                      ),
                      style: Theme.of(contexto).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        for (final String nome in nomes)
                          FilterChip(
                            label: Text(nome),
                            selected: selecao[papel]?.contains(nome) ?? false,
                            onSelected: (bool marcado) {
                              setDialogo(() {
                                final conjunto = selecao.putIfAbsent(
                                  papel,
                                  () => <String>{},
                                );
                                if (marcado) {
                                  conjunto.add(nome);
                                } else {
                                  conjunto.remove(nome);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    if ((selecao[papel] ?? const <String>{})
                        .isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        resumoDoPapelNaMusica(
                          papel: papel,
                          nomes: selecao[papel]!,
                          evento: escalaEvento[papel] ?? const <String>[],
                          l10n: l10n,
                        ),
                        style: Theme.of(contexto).textTheme.labelMedium,
                      ),
                    ],
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogo).pop(false),
              child: Text(l10n.comumCancelar),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogo).pop(true),
              child: Text(l10n.comumSalvar),
            ),
          ],
        ),
      ),
    );
    if (confirmado != true || !mounted) return;
    setState(() {
      _execucoes[indice].atribuicoes = <String, Set<String>>{
        for (final MapEntry<String, Set<String>> entrada in selecao.entries)
          if (entrada.value.isNotEmpty) entrada.key: entrada.value,
      };
    });
  }

  /// Abre o histórico do evento (ADR-0043); se o músico voltar a outra versão,
  /// o editor fecha com o evento que o núcleo gravou para a agenda recarregar.
  Future<void> _abrirHistorico() async {
    final evento = _gravado ?? widget.evento;
    if (evento == null || !await _podeLargar() || !mounted) return;
    final salvo = await Navigator.of(context).push<EventoAgenda>(
      MaterialPageRoute<EventoAgenda>(
        builder: (_) => RevisoesDoEventoPage(evento: evento),
      ),
    );
    if (salvo != null && mounted) Navigator.of(context).pop(salvo);
  }

  /// Diz por que não gravou, embaixo, sempre à vista. [detalhe] é o texto do
  /// núcleo, quando a recusa veio dele; [em] é a música que precisa de conserto.
  bool _recusar(String motivo, {String? detalhe, ExecucaoEditavel? em}) {
    setState(() {
      _salvando = false;
      _recusa = em == null ? motivo : '${em.nome}: $motivo';
      _erroDoNucleo = detalhe;
      _aberta = em ?? _aberta;
    });
    return false;
  }

  Future<void> _salvar() async {
    // O evento salvo volta para a agenda: ela recarrega e mostra o que o núcleo
    // gravou, em vez de a tela adivinhar o resultado.
    if (await _gravar() && mounted) Navigator.of(context).pop(_gravado);
  }

  /// A banda recebe o que está na tela, não a versão de antes da mudança.
  Future<void> _enviar(CifrasDaBanda cifras) async {
    if (_mudou && !await _gravar()) return;
    if (!mounted) return;
    await enviarEventoAaBanda(context, cifras, widget.evento!.id);
  }

  /// Grava o que está na tela. `false` = não gravou, e o motivo está na página.
  Future<bool> _gravar() async {
    final CoreL10n l10n = CoreL10n.of(context);
    final String nome = _nome.text.trim();
    if (nome.isEmpty) {
      return _recusar(l10n.agendaNameRequired);
    }
    final String data = _data.text.trim();
    if (data.isNotEmpty && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(data)) {
      return _recusar(l10n.agendaDateInvalid);
    }
    final String horaInicio = _horaInicio.text.trim();
    final String horaFim = _horaFim.text.trim();
    if (horaInicio.isEmpty && horaFim.isNotEmpty) {
      return _recusar(l10n.agendaEndNeedsStart);
    }
    if (horaInicio.isNotEmpty) {
      if (data.isEmpty) {
        return _recusar(l10n.agendaTimeNeedsDate);
      }
      final int? inicio = minutosDeHora(horaInicio);
      if (inicio == null) {
        return _recusar(l10n.agendaTimeInvalid);
      }
      if (horaFim.isNotEmpty) {
        final int? fim = minutosDeHora(horaFim);
        if (fim == null) {
          return _recusar(l10n.agendaTimeInvalid);
        }
        if (fim <= inicio) {
          return _recusar(l10n.agendaEndAfterStart);
        }
      }
    }
    for (final ExecucaoEditavel execucao in _execucoes) {
      final String bpmTexto = execucao.bpm.text.trim();
      if (bpmTexto.isNotEmpty) {
        final int? bpm = int.tryParse(bpmTexto);
        if (bpm == null || bpm < 20 || bpm > 400) {
          return _recusar(l10n.agendaBpmInvalid, em: execucao);
        }
      }
      final String compasso = execucao.compasso.text.trim();
      if (compasso.isNotEmpty && !_compassoValido(compasso)) {
        return _recusar(l10n.agendaCompassoInvalid, em: execucao);
      }
    }

    setState(() {
      _salvando = true;
      _recusa = null;
    });
    try {
      final EventoAgenda salvo = await widget.salvar(
        baseDir: _diretorio,
        id: _editando
            ? widget.evento!.id
            : idDoEvento(nome, data.isEmpty ? null : data, widget.relogio()),
        nome: nome,
        data: data.isEmpty ? null : data,
        tipo: _tipo,
        horaInicio: horaInicio.isEmpty ? null : horaInicio,
        horaFim: horaFim.isEmpty ? null : horaFim,
        linksReuniao: _textoOuNulo(_linksReuniao.text),
        ancora: _ancora,
        substitutos: <String?>[
          _substituto1,
          _substituto2,
        ].whereType<String>().join('\n'),
        execucoes: _execucoes
            .map(
              (ExecucaoEditavel execucao) => EntradaAgenda(
                songId: execucao.songId,
                versao: _textoOuNulo(execucao.versao.text),
                tom: execucao.tom,
                capo: execucao.capo,
                bpm: int.tryParse(execucao.bpm.text.trim()),
                compasso: _textoOuNulo(execucao.compasso.text),
                medley: execucao.medley ? true : null,
                notaTransicao: _textoOuNulo(execucao.notaTransicao.text),
                // Só nomes que ainda estão na escala do evento: quem saiu da
                // escala não deixa atribuição pendurada, e o núcleo também
                // recusaria (fail-loud duplo).
                atribuicoes: execucao.atribuicoes.entries
                    .map(
                      (MapEntry<String, Set<String>> entrada) =>
                          AtribuicaoAgenda(
                            papel: entrada.key,
                            nomes: entrada.value
                                .where(
                                  (String nome) => _nomesDaEscala.contains(
                                    nome.toLowerCase(),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                    )
                    .where(
                      (AtribuicaoAgenda atribuicao) =>
                          atribuicao.nomes.isNotEmpty,
                    )
                    .toList(growable: false),
              ),
            )
            .toList(growable: false),
        participantes: _quemTocaNoEvento,
      );
      if (!mounted) return false;
      setState(() {
        _salvando = false;
        _gravado = salvo;
        _retratoSalvo = _retrato();
      });
      return true;
    } on Object catch (erro) {
      // Fail-loud: a recusa do núcleo aparece na tela com a mensagem, e o que
      // foi digitado continua ali para ser corrigido.
      return mounted &&
          _recusar(
            fraseDoNucleo(l10n, erro, l10n.agendaSaveFailed),
            detalhe: '$erro',
          );
    }
  }

  /// Com mudança por salvar, pergunta o que fazer com ela: salvar, descartar ou
  /// continuar. `true` = pode seguir sem ela.
  Future<bool> _podeLargar() async {
    if (!_mudou) return true;
    if (_salvando) return false;
    final CoreL10n l10n = CoreL10n.of(context);
    final saida = await perguntarAntesDeSair(
      context,
      titulo: l10n.agendaLeaveTitle,
      salvar: l10n.agendaSaveEvent,
    );
    if (saida == Saida.salvar && mounted) await _salvar();
    return saida == Saida.descartar;
  }

  Future<void> _tentarSair() async {
    if (await _podeLargar() && mounted) Navigator.of(context).pop(_gravado);
  }

  List<String> get _nomesParticipantes => _participantes
      .map((p) => p.nome.text.trim())
      .where((n) => n.isNotEmpty)
      .toSet()
      .toList(growable: false);

  Widget _seletorDePessoa({
    required String chave,
    required String rotulo,
    required String? valor,
    required ValueChanged<String?> aoMudar,
  }) {
    final nomes = _nomesParticipantes;
    final atual = nomes.contains(valor) ? valor : null;
    final l10n = CoreL10n.of(context);
    return PopupMenuButton<String?>(
      key: Key(chave),
      initialValue: atual,
      onSelected: aoMudar,
      itemBuilder: (_) => <PopupMenuEntry<String?>>[
        PopupMenuItem<String?>(value: null, child: Text(l10n.agendaSemAncora)),
        for (final nome in nomes)
          PopupMenuItem<String?>(value: nome, child: Text(nome)),
      ],
      child: InputDecorator(
        decoration: InputDecoration(labelText: rotulo, isDense: true),
        child: Text(atual ?? l10n.agendaSemAncora),
      ),
    );
  }

  Future<void> _carregarFormacao() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final vista = await widget.carregarComunidade(baseDir: _diretorio);
      if (!mounted) return;
      if (vista.formacoes.isEmpty) {
        mensageiro.showSnackBar(
          SnackBar(content: Text(l10n.comunidadeSemFormacoes)),
        );
        return;
      }
      final escolhida = await showDialog<Formacao>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(l10n.comunidadeCarregarFormacao),
          children: <Widget>[
            for (final f in vista.formacoes)
              SimpleDialogOption(
                onPressed: () => Navigator.of(ctx).pop(f),
                child: Text(f.nome),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.comumCancelar),
            ),
          ],
        ),
      );
      if (escolhida == null || !mounted) return;
      final pessoas = <String, Pessoa>{for (final p in vista.pessoas) p.id: p};
      // Soma à lista: quem já está nela fica como foi digitado.
      final jaNaLista = _nomesDaEscala;
      final novos = <_ParticipanteEditavel>[
        for (final id in escolhida.integrantes)
          if (pessoas[id] case final pessoa?
              when !jaNaLista.contains(pessoa.nome.trim().toLowerCase()))
            _participanteDe(pessoa),
      ];
      _mudarPessoas(() => _participantes.addAll(novos));
      mensageiro.showSnackBar(
        SnackBar(
          content: Text(l10n.agendaFormationAdded(novos.length)),
          persist: false,
          action: novos.isEmpty
              ? null
              : SnackBarAction(
                  label: l10n.comumDesfazer,
                  onPressed: () {
                    if (!mounted) return;
                    _mudarPessoas(
                      () => novos
                          .where(_participantes.remove)
                          .forEach((pessoa) => pessoa.dispose()),
                    );
                  },
                ),
        ),
      );
    } on Object catch (erro) {
      if (mounted) {
        avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    // Só um evento que já existe se envia: o novo ainda não está salvo.
    final CifrasDaBanda? cifras = _editando
        ? cifrasDaBandaDaTela(context)
        : null;
    _mudou = _retrato() != _retratoSalvo;
    final nomes = _nomesParticipantes;
    return PopScope(
      canPop: !_mudou && _gravado == null,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) return unawaited(_tentarSair());
        // “Desfazer” de uma música removida não faz sentido fora daqui.
        ScaffoldMessenger.of(context).clearSnackBars();
      },
      child: Scaffold(
        appBar: AppBar(
          title: NomeDaTela(
            _editando ? l10n.agendaEditEvent : l10n.agendaNewEvent,
          ),
          actions: <Widget>[
            ...acoesDaBarra(
              context,
              chaveDoMenu: const Key('agenda-editor-mais'),
              <AcaoDaBarra>[
                if (_editando)
                  AcaoDaBarra(
                    chave: const Key('agenda-historico'),
                    icone: Icons.history,
                    nome: l10n.eventoHistoricoTitulo,
                    fazer: _abrirHistorico,
                  ),
                if (cifras != null)
                  AcaoDaBarra(
                    chave: const Key('agenda-enviar-a-banda'),
                    icone: Icons.send_outlined,
                    nome: l10n.bandaEnviarEvento,
                    fazer: _salvando ? null : () => _enviar(cifras),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, end: 12),
              child: FilledButton(
                key: const Key('agenda-salvar'),
                onPressed: _salvando ? null : _salvar,
                child: Text(l10n.comumSalvar),
              ),
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  TextField(
                    controller: _nome,
                    autofocus: !_editando,
                    decoration: InputDecoration(
                      labelText: l10n.agendaEventName,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _EscolhaDaData(
                    data: _data.text.trim(),
                    hoje: widget.relogio(),
                    aoEscolher: (dia) => setState(
                      () => _data.text = dia == null ? '' : dataIso(dia),
                    ),
                    aoPedirOutra: _escolherData,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('agenda-hora-inicio'),
                          controller: _horaInicio,
                          keyboardType: TextInputType.datetime,
                          decoration: InputDecoration(
                            labelText: l10n.agendaEventStartTime,
                            hintText: l10n.agendaTimeHint,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('agenda-escolher-hora-inicio'),
                        tooltip: l10n.agendaEventStartTime,
                        onPressed: () => _escolherHora(_horaInicio),
                        icon: const Icon(Icons.schedule),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const Key('agenda-hora-fim'),
                          controller: _horaFim,
                          keyboardType: TextInputType.datetime,
                          decoration: InputDecoration(
                            labelText: l10n.agendaEventEndTime,
                            hintText: l10n.agendaTimeHint,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('agenda-escolher-hora-fim'),
                        tooltip: l10n.agendaEventEndTime,
                        onPressed: () => _escolherHora(_horaFim),
                        icon: const Icon(Icons.schedule),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Text(l10n.agendaEventType),
                      const SizedBox(width: 12),
                      DropdownButton<String>(
                        value: _tipo,
                        hint: Text(l10n.agendaEventType),
                        items: <DropdownMenuItem<String>>[
                          DropdownMenuItem<String>(
                            value: 'culto',
                            child: Text(l10n.agendaTypeService),
                          ),
                          DropdownMenuItem<String>(
                            value: 'ensaio',
                            child: Text(l10n.agendaTypeRehearsal),
                          ),
                          DropdownMenuItem<String>(
                            value: 'evento',
                            child: Text(l10n.agendaTypeEvent),
                          ),
                        ],
                        onChanged: (String? valor) =>
                            setState(() => _tipo = valor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l10n.agendaExecutions,
                          style: KentronType.titleMd,
                        ),
                      ),
                      if (_execucoes.isNotEmpty) ...<Widget>[
                        Text(l10n.agendaTransposeAll, style: estiloDaAgenda),
                        IconButton(
                          key: const Key('agenda-transpor-menos'),
                          tooltip: l10n.agendaTransposeDown,
                          onPressed: () => _transporTodas(-1),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        IconButton(
                          key: const Key('agenda-transpor-mais'),
                          tooltip: l10n.agendaTransposeUp,
                          onPressed: () => _transporTodas(1),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ],
                  ),
                  if (_execucoes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(l10n.agendaNoExecutions),
                    )
                  else
                    ReorderableListView.builder(
                      key: const Key('agenda-lista-execucoes'),
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: _execucoes.length,
                      onReorderItem: _reordenarExecucoes,
                      itemBuilder: (_, indice) => _musica(l10n, indice),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('agenda-adicionar-musicas'),
                      onPressed: _adicionarMusicas,
                      icon: const Icon(Icons.playlist_add),
                      label: Text(l10n.agendaAddExecution),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('agenda-links-reuniao'),
                    controller: _linksReuniao,
                    maxLines: 2,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: l10n.agendaEventLinks,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (_erroDosTons case final erro?)
                    FraseDeErro(l10n.agendaTonsFalhou, detalhe: erro),
                ],
              ),
            ),
            // Fora da rolagem: o motivo aparece onde quer que a pessoa esteja.
            if (_recusa case final recusa?)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: _erroDoNucleo != null
                      ? FraseDeErro(recusa, detalhe: _erroDoNucleo!)
                      : AreaDeErro(
                          mensagem: l10n.agendaSaveFailed,
                          motivo: recusa,
                        ),
                ),
              ),
            KentronRodape(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      nomes.isEmpty
                          ? l10n.agendaNinguemEscalado
                          : nomes.join(', '),
                      style: KentronType.bodyMd,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    key: const Key('agenda-quem-toca'),
                    onPressed: _abrirQuemToca,
                    child: Text(l10n.agendaParticipants),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _musica(CoreL10n l10n, int indice) {
    final musica = _execucoes[indice];
    return MusicaNoEditor(
      key: ValueKey<Object>(musica),
      musica: musica,
      aberta: identical(_aberta, musica),
      tons: _tons,
      alca: ReorderableDragStartListener(
        index: indice,
        child: Tooltip(
          message: l10n.agendaReorderHandle,
          child: const SizedBox.square(
            dimension: 48,
            child: Icon(Icons.drag_handle),
          ),
        ),
      ),
      onAbrir: () =>
          setState(() => _aberta = identical(_aberta, musica) ? null : musica),
      onRemover: () => _removerExecucao(indice),
      onMudar: (mudar) => setState(mudar),
      onEscala: () => _editarEscala(indice),
      participantes: _quemTocaNoEvento,
    );
  }

  /// Quem toca, com o aparelho principal e as reservas. É outra tela com o mesmo
  /// estado: nada se grava antes de “Salvar”.
  Future<void> _abrirQuemToca() async {
    unawaited(_lerPessoas());
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ListenableBuilder(
          listenable: _pessoas,
          builder: (context, _) => _quemToca(context),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Muda algo de quem toca e refaz as duas telas.
  void _mudarPessoas(VoidCallback mudar) {
    setState(mudar);
    _pessoas.value++;
  }

  Widget _quemToca(BuildContext tela) {
    final l10n = CoreL10n.of(tela);
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.agendaParticipants)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (_cadastradas.isNotEmpty) ...<Widget>[
            Text(l10n.agendaToqueEmQuemToca, style: KentronType.bodyMd),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                for (final pessoa in _cadastradas)
                  FilterChip(
                    key: Key('agenda-pessoa-${pessoa.id}'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    label: Text(pessoa.nome),
                    selected: _nomesDaEscala.contains(
                      pessoa.nome.trim().toLowerCase(),
                    ),
                    onSelected: (toca) => _alternarPessoa(pessoa, toca: toca),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (_participantes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(l10n.agendaNoParticipants),
            ),
          for (int indice = 0; indice < _participantes.length; indice++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _participantes[indice].nome,
                      decoration: InputDecoration(
                        labelText: l10n.agendaParticipantName,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _participantes[indice].papeis,
                      decoration: InputDecoration(
                        labelText: l10n.agendaParticipantRoles,
                        isDense: true,
                        suffixIcon: IconButton(
                          key: Key('agenda-funcoes-$indice'),
                          tooltip: l10n.agendaEscolherFuncoes,
                          onPressed: () =>
                              _escolherFuncoes(_participantes[indice]),
                          icon: const Icon(Icons.arrow_drop_down),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.comumExcluir,
                    onPressed: () => _removerParticipante(indice),
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
                ],
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              TextButton.icon(
                key: const Key('agenda-carregar-formacao'),
                onPressed: _carregarFormacao,
                icon: const Icon(Icons.groups_outlined),
                label: Text(l10n.comunidadeCarregarFormacao),
              ),
              TextButton.icon(
                onPressed: _adicionarParticipante,
                icon: const Icon(Icons.person_add_alt),
                label: Text(l10n.agendaAddParticipant),
              ),
              TextButton.icon(
                key: const Key('agenda-gerir-pessoas'),
                onPressed: () => _abrirPessoas(tela),
                icon: const Icon(Icons.contacts_outlined),
                label: Text(l10n.comunidadeTitulo),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _seletorDePessoa(
            chave: 'agenda-ancora',
            rotulo: l10n.agendaAncora,
            valor: _ancora,
            aoMudar: (v) => _mudarPessoas(() => _ancora = v),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _seletorDePessoa(
                  chave: 'agenda-substituto-1',
                  rotulo: l10n.agendaSubstituto1,
                  valor: _substituto1,
                  aoMudar: (v) => _mudarPessoas(() => _substituto1 = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _seletorDePessoa(
                  chave: 'agenda-substituto-2',
                  rotulo: l10n.agendaSubstituto2,
                  valor: _substituto2,
                  aoMudar: (v) => _mudarPessoas(() => _substituto2 = v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Quando é: os dois próximos domingos a um toque, ou outra data no calendário.
/// Tocar na data escolhida deixa o evento sem data (E-016 F2.7).
class _EscolhaDaData extends StatelessWidget {
  const _EscolhaDaData({
    required this.data,
    required this.hoje,
    required this.aoEscolher,
    required this.aoPedirOutra,
  });

  /// `AAAA-MM-DD`, ou vazio.
  final String data;
  final DateTime hoje;
  final ValueChanged<DateTime?> aoEscolher;
  final VoidCallback aoPedirOutra;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final ate = (DateTime.sunday - hoje.weekday) % 7;
    final domingos = <DateTime>[
      for (final semana in const <int>[0, 1])
        DateTime(hoje.year, hoje.month, hoje.day + ate + 7 * semana),
    ];
    final outra =
        data.isNotEmpty && !domingos.any((dia) => dataIso(dia) == data);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.agendaEventDate, style: KentronType.labelMd),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: <Widget>[
            for (final (i, dia) in domingos.indexed)
              ChoiceChip(
                key: Key('agenda-domingo-$i'),
                label: Text(
                  diaPorExtenso(context, dia, hoje: hoje, curta: true),
                ),
                selected: dataIso(dia) == data,
                onSelected: (marcado) => aoEscolher(marcado ? dia : null),
              ),
            ChoiceChip(
              key: const Key('agenda-outra-data'),
              avatar: outra ? null : const Icon(Icons.calendar_month, size: 18),
              label: Text(
                outra
                    ? dataDoEventoPorExtenso(
                        context,
                        data,
                        hoje: hoje,
                        curta: true,
                      )!
                    : l10n.agendaRepetirOutraData,
              ),
              selected: outra,
              onSelected: (marcado) =>
                  marcado ? aoPedirOutra() : aoEscolher(null),
            ),
          ],
        ),
        if (data.isNotEmpty)
          Text(
            l10n.agendaDataSemEscolha,
            style: KentronType.labelSm.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

String? _textoOuNulo(String? texto) {
  final String limpo = (texto ?? '').trim();
  return limpo.isEmpty ? null : limpo;
}

final RegExp _compassoValidoRe = RegExp(r'^([1-9]|1[0-2])/(1|2|4|8|16)$');

bool _compassoValido(String compasso) => _compassoValidoRe.hasMatch(compasso);

/// Um participante em edição: nome e papéis (texto separado por vírgula).
class _ParticipanteEditavel {
  _ParticipanteEditavel({required this.nome, required this.papeis});

  final TextEditingController nome;
  final TextEditingController papeis;

  List<String> get funcoes => <String>[
    for (final papel in papeis.text.split(','))
      if (papel.trim().isNotEmpty) papel.trim(),
  ];

  List<TextEditingController> get campos => <TextEditingController>[
    nome,
    papeis,
  ];

  void dispose() {
    nome.dispose();
    papeis.dispose();
  }
}
