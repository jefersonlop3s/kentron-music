import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart' show ParticipanteAgenda;
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:material_ui/material_ui.dart';

/// As funções da banda (ADR-0038, emenda 2): o que cada um faz e, com isso, o que
/// o Palco mostra. O nome da função é a identidade dela; é ele que viaja na agenda.

String _chave(String nome) => nome.trim().toLowerCase();

/// Se os dois nomes são a mesma função.
bool mesmaFuncao(String a, String b) => _chave(a) == _chave(b);

List<Funcao> _separar(String nomes, {required bool canta}) => <Funcao>[
  for (final nome in nomes.split(','))
    if (nome.trim().isNotEmpty) Funcao(nome: nome.trim(), canta: canta),
];

/// As mais conhecidas, que já vêm na tabela.
List<Funcao> funcoesProntas(CoreL10n l10n) => <Funcao>[
  ..._separar(l10n.funcoesQueCantam, canta: true),
  ..._separar(l10n.funcoesQueTocam, canta: false),
];

/// As prontas em todos os idiomas: a agenda pode vir de quem usa o app em outro.
final Map<String, bool> _cantaPronta = <String, bool>{
  for (final idioma in CoreL10n.supportedLocales)
    for (final funcao in funcoesProntas(lookupCoreL10n(idioma)))
      _chave(funcao.nome): funcao.canta,
};

/// A tabela que a pessoa vê: a da banda, ou as prontas enquanto ninguém mexeu nela.
/// O que alguém já faz entra sempre: nenhuma função digitada antes se perde.
List<Funcao> tabelaDeFuncoes(CoreL10n l10n, ComunidadeVista? vista) {
  final tabela = <Funcao>[...?vista?.funcoes];
  if (vista?.funcoes == null) tabela.addAll(funcoesProntas(l10n));
  for (final pessoa in vista?.pessoas ?? const <Pessoa>[]) {
    for (final nome in pessoa.funcoes) {
      if (tabela.any((funcao) => mesmaFuncao(funcao.nome, nome))) continue;
      tabela.add(
        Funcao(nome: nome, canta: _cantaPronta[_chave(nome)] ?? false),
      );
    }
  }
  return tabela;
}

/// Se quem faz [papeis] só canta. Na dúvida (sem função, ou com uma que ninguém
/// conhece) é não: quem toca nunca pode ficar sem os acordes.
bool soCanta(Iterable<String> papeis, List<Funcao> tabela) {
  bool canta(String papel) =>
      tabela
          .where((funcao) => mesmaFuncao(funcao.nome, papel))
          .firstOrNull
          ?.canta ??
      _cantaPronta[_chave(papel)] ??
      false;
  final ditos = papeis.where((papel) => papel.trim().isNotEmpty);
  return ditos.isNotEmpty && ditos.every(canta);
}

/// O que a pessoa faz quando ninguém escolheu outra coisa. Cadastro antigo pode
/// não ter a principal: vale a primeira.
String? funcaoPadrao(Pessoa pessoa) =>
    pessoa.principal ?? pessoa.funcoes.firstOrNull;

/// Quem toca no evento; sem função escolhida, com a principal de cada um.
List<ParticipanteAgenda> participantesComPadrao(
  List<ParticipanteAgenda> participantes,
  List<Pessoa> pessoas,
) => <ParticipanteAgenda>[
  for (final participante in participantes)
    if (participante.papeis.isNotEmpty)
      participante
    else
      ParticipanteAgenda(
        nome: participante.nome,
        papeis: <String>[
          ?pessoas
              .where((pessoa) => mesmaFuncao(pessoa.nome, participante.nome))
              .map(funcaoPadrao)
              .firstOrNull,
        ],
      ),
];

/// O que a pessoa pediu ao fechar o [EditarFuncao].
typedef FuncaoEditada = ({Funcao funcao, bool excluir});

/// Cadastra ou muda uma função: o nome e se quem a faz só canta.
class EditarFuncao extends StatefulWidget {
  const EditarFuncao({
    super.key,
    this.atual,
    this.usadaPor = const <String>[],
    this.outras = const <Funcao>[],
  });

  /// `null` cadastra uma função.
  final Funcao? atual;

  /// Quem a faz. Com alguém aqui ela não pode ser excluída.
  final List<String> usadaPor;

  /// As outras da tabela, cujo nome não se repete.
  final List<Funcao> outras;

  @override
  State<EditarFuncao> createState() => _EditarFuncaoState();
}

class _EditarFuncaoState extends State<EditarFuncao> {
  late final _nome = TextEditingController(text: widget.atual?.nome ?? '');
  late bool _canta = widget.atual?.canta ?? false;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  bool get _repetida =>
      widget.outras.any((funcao) => mesmaFuncao(funcao.nome, _nome.text));

  void _pronto({bool excluir = false}) {
    final nome = _nome.text.trim();
    if (!excluir && (nome.isEmpty || _repetida)) return;
    Navigator.of(context).pop<FuncaoEditada>((
      funcao: Funcao(nome: nome, canta: _canta),
      excluir: excluir,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final atual = widget.atual;
    return AlertDialog(
      scrollable: true,
      title: Text(atual?.nome ?? l10n.funcoesNova),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            key: const Key('funcao-nome'),
            controller: _nome,
            autofocus: atual == null,
            decoration: InputDecoration(
              labelText: l10n.funcaoNome,
              hintText: l10n.pessoaFuncaoExemplo,
              helperText: atual == null ? null : l10n.funcaoRenomearAjuda,
              helperMaxLines: 3,
              errorText: _repetida ? l10n.funcaoRepetida : null,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _pronto(),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('funcao-so-canta'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.funcaoSoCanta),
            subtitle: Text(l10n.funcaoSoCantaAjuda),
            value: _canta,
            onChanged: (sim) => setState(() => _canta = sim),
          ),
          if (atual != null && widget.usadaPor.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(l10n.funcaoEmUso(widget.usadaPor.join(', '))),
            )
          else if (atual != null)
            TextButton.icon(
              key: const Key('funcao-excluir'),
              style: TextButton.styleFrom(foregroundColor: KentronColors.error),
              onPressed: () => _pronto(excluir: true),
              icon: const Icon(Icons.delete_outline),
              label: Text(l10n.funcaoExcluir),
            ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          key: const Key('funcao-salvar'),
          onPressed: _nome.text.trim().isEmpty || _repetida ? null : _pronto,
          child: Text(atual == null ? l10n.pessoaAdicionar : l10n.comumSalvar),
        ),
      ],
    );
  }
}
