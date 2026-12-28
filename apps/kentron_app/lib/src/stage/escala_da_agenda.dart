import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';

/// A escala do **evento** por papel: os nomes dos participantes que declaram
/// aquele papel, na ordem em que foram cadastrados. A comparação de nomes é
/// insensível a maiúsculas/minúsculas (o editor já recorta assim ao salvar).
Map<String, List<String>> escalaDoEvento(
  List<ParticipanteAgenda> participantes,
) {
  final porPapel = <String, List<String>>{};
  for (final pessoa in participantes) {
    final nome = pessoa.nome.trim();
    if (nome.isEmpty) continue;
    for (final papel in pessoa.papeis) {
      final limpo = papel.trim();
      if (limpo.isEmpty) continue;
      final lista = porPapel.putIfAbsent(limpo, () => <String>[]);
      if (!lista.any((n) => n.toLowerCase() == nome.toLowerCase())) {
        lista.add(nome);
      }
    }
  }
  return porPapel;
}

/// O resumo de um papel na escala **desta música**, com o substituto explícito.
///
/// O substituto é derivado — a escala do evento não muda: quando a música troca
/// quem estava no papel (sai um nome da escala do evento e entra outro), o
/// resumo diz `papel: quem toca (substitui quem saiu)`. Reduzir a lista sem
/// entrar ninguém (só Ana canta nesta música) ou acrescentar um segundo nome
/// não é substituição e não ganha a nota.
String resumoDoPapelNaMusica({
  required String papel,
  required Iterable<String> nomes,
  required Iterable<String> evento,
  required CoreL10n l10n,
}) {
  final selecionados = nomes.toList(growable: false);
  final base = evento.toList(growable: false);
  final baseMin = base.map((n) => n.toLowerCase()).toSet();
  final selMin = selecionados.map((n) => n.toLowerCase()).toSet();
  final adicionados = selecionados.any(
    (n) => !baseMin.contains(n.toLowerCase()),
  );
  final removidos = base
      .where((n) => !selMin.contains(n.toLowerCase()))
      .toList(growable: false);
  final nota = adicionados && removidos.isNotEmpty
      ? ' (${l10n.agendaScaleSubstitui(removidos.join(', '))})'
      : '';
  return '$papel: ${selecionados.join(', ')}$nota';
}

/// O resumo inteiro da escala por música, na ordem dos papéis gravados. Vazio
/// quando a música não tem escala própria (vale a do evento).
List<String> resumoDaEscalaDaMusica({
  required Map<String, Set<String>> atribuicoes,
  required List<ParticipanteAgenda> participantes,
  required CoreL10n l10n,
}) {
  final evento = escalaDoEvento(participantes);
  return <String>[
    for (final entrada in atribuicoes.entries)
      if (entrada.value.isNotEmpty)
        resumoDoPapelNaMusica(
          papel: entrada.key,
          nomes: entrada.value,
          evento: evento[entrada.key] ?? const <String>[],
          l10n: l10n,
        ),
  ];
}

/// O que a pessoa [nome] toca em cada música do evento, na ordem das execuções.
///
/// Sem escala própria na música, valem os papéis dela no evento; com escala
/// própria, valem os papéis em que o nome foi escalado nela (vazio = não toca).
/// É a leitura local de "neste culto/ensaio/evento você toca…", conforme o tipo da agenda (E-012 B1), sem perfil global
/// nem regras de liderança: o nome é o participante que o próprio evento declara.
/// [participantes] troca a lista do evento pela que já tem a função padrão.
Map<String, List<String>> papeisDaPessoaNoEvento({
  required EventoAgenda evento,
  required String nome,
  List<ParticipanteAgenda>? participantes,
}) {
  final alvo = nome.trim().toLowerCase();
  final participante = (participantes ?? evento.participantes)
      .where((ParticipanteAgenda p) => p.nome.trim().toLowerCase() == alvo)
      .firstOrNull;
  final papeisDoEvento = participante?.papeis ?? const <String>[];
  return <String, List<String>>{
    for (final ExecucaoAgenda execucao in evento.execucoes)
      execucao.songId: execucao.atribuicoes.isEmpty
          ? papeisDoEvento
          : <String>[
              for (final AtribuicaoAgenda atribuicao in execucao.atribuicoes)
                if (atribuicao.nomes.any(
                  (String n) => n.trim().toLowerCase() == alvo,
                ))
                  atribuicao.papel,
            ],
  };
}
