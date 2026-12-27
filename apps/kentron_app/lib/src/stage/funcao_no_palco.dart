import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/funcoes_da_banda.dart';
import 'package:kentron_app/src/stage/quem_sou.dart';
import 'package:material_ui/material_ui.dart';

/// O evento que abriu o Palco. É dele que sai a função de cada um naquele dia.
class EventoNoPalco extends InheritedWidget {
  const EventoNoPalco({super.key, required this.evento, required super.child});

  final EventoAgenda evento;

  static EventoAgenda? de(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EventoNoPalco>()?.evento;

  @override
  bool updateShouldNotify(EventoNoPalco antigo) => antigo.evento != evento;
}

/// Em que músicas a pessoa deste aparelho só canta (ADR-0038, emenda 2).
@immutable
class OndeSoCanto {
  const OndeSoCanto({this.noPerfil = false, this.noEvento});

  /// Fora de evento: tudo o que ela faz é cantar.
  final bool noPerfil;

  /// Num evento em que ela toca, uma resposta por música, **pela posição**: a
  /// mesma música pode vir duas vezes, com gente diferente em cada uma.
  final List<bool>? noEvento;

  bool em(int posicao) => noEvento?.elementAtOrNull(posicao) ?? noPerfil;
}

/// Junta quem a pessoa é, o que ela faz e o que o evento pede dela.
OndeSoCanto ondeSoCanto({
  required CoreL10n l10n,
  required ComunidadeVista vista,
  EventoAgenda? evento,
  String? raiz,
}) {
  final tabela = tabelaDeFuncoes(l10n, vista);
  final eu = quemSouEntre(vista.pessoas.map((p) => p.nome), raiz: raiz);
  final pessoa = vista.pessoas.where((p) => p.nome == eu).firstOrNull;
  final noPerfil = soCanta(pessoa?.funcoes ?? const <String>[], tabela);
  final nome = evento == null
      ? null
      : quemSouEntre(evento.participantes.map((p) => p.nome), raiz: raiz);
  if (evento == null || nome == null) return OndeSoCanto(noPerfil: noPerfil);

  final padrao = pessoa == null ? null : funcaoPadrao(pessoa);
  final noDia = evento.participantes.firstWhere((p) => p.nome == nome).papeis;
  final papeis = noDia.isEmpty ? <String>[?padrao] : noDia;
  // A escala da música vence a do dia; fora dela, a pessoa segue com a do dia.
  List<String> naMusica(ExecucaoAgenda execucao) {
    final dela = <String>[
      for (final atribuicao in execucao.atribuicoes)
        if (atribuicao.nomes.any((n) => mesmaFuncao(n, nome))) atribuicao.papel,
    ];
    return dela.isEmpty ? papeis : dela;
  }

  return OndeSoCanto(
    noPerfil: noPerfil,
    noEvento: <bool>[
      for (final execucao in evento.execucoes)
        soCanta(naMusica(execucao), tabela),
    ],
  );
}

/// De onde vem [OndeSoCanto]; injetável para o teste ser hermético.
typedef LerOndeSoCanto =
    Future<OndeSoCanto> Function(
      CoreL10n l10n,
      String diretorio,
      EventoAgenda? evento,
    );

/// Lê do aparelho. Sem conseguir, ninguém “só canta”: a cifra completa aparece.
Future<OndeSoCanto> lerOndeSoCantoNoAparelho(
  CoreL10n l10n,
  String diretorio,
  EventoAgenda? evento,
) async {
  try {
    final vista = await listarComunidade(baseDir: diretorio);
    return ondeSoCanto(l10n: l10n, vista: vista, evento: evento);
  } on Object {
    return const OndeSoCanto();
  }
}

/// Se há letra para mostrar. Sem nenhuma, só a cifra faz sentido.
bool temLetra(List<SongSection> secoes) =>
    secoes.any((secao) => secao.lines.any(_ehLetra));

bool _ehLetra(SongLine linha) =>
    linha.text.trim().isNotEmpty && !linha.text.contains('---');

/// A música sem os acordes. O trecho sem letra continua na lista, só com o nome
/// ([instrumental] quando não tem um): quem canta precisa saber que ele vem.
List<SongSection> soALetra(
  List<SongSection> secoes, {
  required String instrumental,
}) => <SongSection>[
  for (final secao in secoes)
    if (secao.lines.isNotEmpty || (secao.name ?? '').isNotEmpty)
      if (secao.lines.where(_ehLetra).toList() case final letra)
        SongSection(
          name: letra.isEmpty && (secao.name ?? '').isEmpty
              ? instrumental
              : secao.name,
          lines: <SongLine>[
            for (final linha in letra)
              SongLine(
                // O espaço que abria lugar para o acorde não serve mais.
                text: linha.text.trim().replaceAll(RegExp(' {2,}'), ' '),
                chords: const <ChordMark>[],
              ),
          ],
        ),
];
