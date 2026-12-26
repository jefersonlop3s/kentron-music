import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart'
    show EntradaAgenda, SongSummary, listarBiblioteca;
import 'package:kentron_app/src/rust/revisoes.dart' show ClasseDaRecebida;
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/busca_de_musicas.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/estado_da_cifra.dart';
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

/// Os grupos escolhidos para o envio (ADR-0063, item 5): com um grupo só, ele
/// mesmo; com vários, o seletor com escolha múltipla (padrão: o ativo). `null`
/// quando o músico cancelou.
Future<List<CifrasDaBanda>?> _escolherGrupos(
  BuildContext? dialogo,
  CoreL10n l10n,
  BandasDaTela bandas,
  CifrasDaBanda cifrasAtiva,
) async {
  final grupos = bandas.grupos;
  if (grupos.length <= 1) return <CifrasDaBanda>[cifrasAtiva];
  if (dialogo == null) return <CifrasDaBanda>[cifrasAtiva];
  final selecionados = <String>{
    if (bandas.grupoAtivoId != null) bandas.grupoAtivoId!,
  };
  final ok = await showDialog<bool>(
    context: dialogo,
    builder: (contexto) => StatefulBuilder(
      builder: (contexto, setState) => AlertDialog(
        title: Text(l10n.bandaEnviarParaGruposTitulo),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.bandaEnviarParaGruposAjuda),
              const SizedBox(height: 8),
              for (final g in grupos)
                CheckboxListTile(
                  key: Key('enviar-grupo-${g.bandaId}'),
                  value: selecionados.contains(g.bandaId),
                  title: Text(g.nome),
                  subtitle: Text(
                    g.ehAncora ? l10n.bandaEhAncora : l10n.bandaEhMembro,
                  ),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      selecionados.add(g.bandaId);
                    } else {
                      selecionados.remove(g.bandaId);
                    }
                  }),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: Text(l10n.comumCancelar),
          ),
          FilledButton(
            key: const Key('enviar-grupos-confirmar'),
            onPressed: selecionados.isEmpty
                ? null
                : () => Navigator.of(contexto).pop(true),
            child: Text(l10n.bandaEnviarParaGruposConfirmar),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  final alvos = <CifrasDaBanda>[];
  for (final g in grupos) {
    if (!selecionados.contains(g.bandaId)) continue;
    final c = bandas.cifrasDoGrupo(g.bandaId);
    if (c != null) alvos.add(c);
  }
  return alvos;
}

/// Manda a obra [id] e diz, numa frase, o que houve.
Future<void> enviarObraAaBanda(
  BuildContext context,
  CifrasDaBanda cifras,
  String id,
) {
  final banda = BandaScope.leitura(context);
  return _enviarObra(
    ScaffoldMessenger.of(context),
    CoreL10n.of(context),
    cifras,
    id,
    bandas: banda is BandasDaTela ? banda : null,
    dialogo: Navigator.of(context, rootNavigator: true).context,
  );
}

/// O envio sem [BuildContext]: o que a tela precisa já veio na mão, porque o
/// toque da oferta pode chegar depois de a tela que a fez ter fechado.
Future<void> enviarObraSemContexto(
  ScaffoldMessengerState mensageiro,
  CoreL10n l10n,
  CifrasDaBanda cifras,
  String id,
) => _enviarObra(mensageiro, l10n, cifras, id);

Future<void> _enviarObra(
  ScaffoldMessengerState mensageiro,
  CoreL10n l10n,
  CifrasDaBanda cifras,
  String id, {
  BandasDaTela? bandas,
  BuildContext? dialogo,
}) async {
  String frase;
  try {
    final alvos = bandas == null
        ? <CifrasDaBanda>[cifras]
        : await _escolherGrupos(dialogo, l10n, bandas, cifras);
    if (alvos == null) return;
    if (alvos.isEmpty) {
      frase = l10n.bandaCifrasSemContato;
    } else {
      final respostas = <RespostaDoEnvio>[];
      for (final c in alvos) {
        respostas.add(await c.enviarObra(id));
      }
      final falhou = respostas
          .where((r) => !r.ok)
          .map((r) => r.motivo)
          .firstOrNull;
      if (falhou == null && respostas.every((r) => r.ok)) {
        frase = alvos.length == 1
            ? l10n.bandaCifraEnviada
            : l10n.bandaCifraEnviadaAosGrupos(alvos.length);
      } else {
        frase = _porQueNaoFoi(l10n, falhou);
      }
    }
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
  final banda = BandaScope.leitura(context);
  final bandas = banda is BandasDaTela ? banda : null;
  final cifras = banda?.cifras;
  final dialogo = Navigator.of(context, rootNavigator: true).context;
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
              onPressed: () => unawaited(
                _enviarObra(
                  mensageiro,
                  l10n,
                  cifras,
                  id,
                  bandas: bandas,
                  dialogo: dialogo,
                ),
              ),
            ),
    ),
  );
}

/// O botão da oferta para quem já tem outra ação na barra (o "Voltar" do aviso):
/// uma barra só leva uma ação, então este vai **no conteúdo**, sob a frase.
Widget botaoDaOfertaDeEnvio({
  required ScaffoldMessengerState mensageiro,
  required CoreL10n l10n,
  required CifrasDaBanda cifras,
  required String id,
  BandasDaTela? bandas,
  BuildContext? dialogo,
}) => TextButton(
  key: const Key('oferta-enviar-a-banda'),
  onPressed: () => unawaited(
    _enviarObra(
      mensageiro,
      l10n,
      cifras,
      id,
      bandas: bandas,
      dialogo: dialogo,
    ),
  ),
  child: Text(l10n.bandaEnviarCifra),
);

/// A oferta de enviar a obra [id] quando a cifra que **passou a ser a em uso** é
/// nova para a banda (ADR-0040, fatia 4): a oferta segue a revisão que o músico
/// usa, não o caminho por onde ela chegou. **Só no aparelho que está numa banda**:
/// fora dela não diz nada (a tela já disse o que tinha a dizer). Nunca envia
/// sozinho.
void oferecerEnvioDaEmUso(BuildContext context, String frase, String id) {
  if (BandaScope.leitura(context)?.cifras == null) return;
  dizerEOferecerEnvio(context, frase, id);
}

/// Manda o evento [id] com as obras dele e diz o que houve.
Future<void> enviarEventoAaBanda(
  BuildContext context,
  CifrasDaBanda cifras,
  String id,
) async {
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  final banda = BandaScope.leitura(context);
  final bandas = banda is BandasDaTela ? banda : null;
  final dialogo = Navigator.of(context, rootNavigator: true).context;
  String frase;
  try {
    final alvos = bandas == null
        ? <CifrasDaBanda>[cifras]
        : await _escolherGrupos(dialogo, l10n, bandas, cifras);
    if (alvos == null) return;
    if (alvos.isEmpty) {
      frase = l10n.bandaCifrasSemContato;
    } else {
      var recusadas = 0;
      var eventosOk = 0;
      MotivoDaRecusa? motivo;
      for (final c in alvos) {
        final r = await c.enviarEvento(id);
        recusadas += r.obrasRecusadas.length;
        if (r.evento.ok) {
          eventosOk += 1;
        } else {
          motivo ??= r.evento.motivo;
        }
      }
      if (eventosOk == alvos.length && recusadas == 0) {
        frase = l10n.bandaEventoEnviado;
      } else if (eventosOk > 0) {
        frase = l10n.bandaEventoEnviadoParcial(recusadas);
      } else {
        frase = _porQueNaoFoi(l10n, motivo);
      }
    }
  } on Object {
    frase = l10n.bandaCifrasSemContato;
  }
  mensageiro.showSnackBar(SnackBar(content: Text(frase)));
}

/// O cartão "Cifras da banda" da tela Banda: o que chegou, o que ficou como
/// está porque é diferente do que o aparelho tem, e o botão de buscar agora.
class CartaoDeCifras extends StatelessWidget {
  const CartaoDeCifras({
    super.key,
    required this.banda,
    this.carregarBiblioteca = listarBiblioteca,
  });

  final BandaDaTela banda;

  /// Dá nome às músicas de um evento recebido.
  final CarregarNomes carregarBiblioteca;

  String _quem(CoreL10n l10n, String chave) {
    for (final MembroVisto m in banda.membros) {
      if (m.chave == chave) return m.nome;
    }
    return l10n.bandaQuemSaiu;
  }

  /// O nome do que chegou e, embaixo, o que é e de quem.
  Widget _linha(CoreL10n l10n, Recebido r) {
    final quem = _quem(l10n, r.envio.autor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(nomeDoEnvio(l10n, r.envio), style: KentronType.bodyMd),
        Text(
          <String>[
            r.envio.tipo == TipoDeEnvio.obra
                ? l10n.bandaChegouCifra(quem)
                : l10n.bandaChegouEvento(quem),
            if (textoDaCifraEmRevisao(r.envio.conteudo)) l10n.cifraEmRevisao,
          ].join(' · '),
          style: KentronType.labelSm,
        ),
      ],
    );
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
              Text(l10n.bandaCifrasTitulo, style: KentronType.titleMd),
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
                    padding: const EdgeInsets.only(top: 8),
                    child: _linha(l10n, r),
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
                      child: Row(
                        children: <Widget>[
                          Expanded(child: _linha(l10n, r)),
                          TextButton(
                            key: Key(
                              'banda-decidir-${r.envio.tipo.codigo}'
                              '-${r.envio.id}',
                            ),
                            onPressed: () => unawaited(
                              _decidir(
                                context,
                                cifras,
                                r,
                                _quem(l10n, r.envio.autor),
                                carregarBiblioteca,
                              ),
                            ),
                            child: Text(l10n.bandaDecidirBotao),
                          ),
                        ],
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

/// O nome da música ou do evento que vem no próprio envio; nunca o código dele.
String nomeDoEnvio(CoreL10n l10n, EnvioDeCifra envio) {
  final nome = envio.tipo == TipoDeEnvio.obra
      ? RegExp(
          r'\{\s*(?:title|t)\s*:\s*([^}]*)\}',
          caseSensitive: false,
        ).firstMatch(envio.conteudo)?.group(1)
      : EventoRecebido.ler(envio.conteudo)?.nome;
  final limpo = nome?.trim() ?? '';
  return limpo.isEmpty ? l10n.bandaCifraSemTitulo : limpo;
}

/// Lê a biblioteca deste aparelho.
typedef CarregarNomes =
    Future<List<SongSummary>> Function({required String baseDir});

/// Os nomes das músicas deste aparelho, para listar as de um evento. Se a
/// biblioteca não responde, a lista sai sem elas.
Future<Map<String, String>> _nomesDaBiblioteca(CarregarNomes carregar) async {
  try {
    final musicas = await carregar(baseDir: bibliotecaDir());
    return <String, String>{for (final m in musicas) m.id: nomeDaMusica(m)};
  } on Object {
    return const <String, String>{};
  }
}

/// O que o músico escolheu diante de uma versão da banda que difere da dele.
enum _Escolha { usarDaBanda, manterMinha }

/// A decisão sobre uma cifra (ou evento) **retida** (ADR-0039 §5): mostra a
/// versão dele e a da banda, lado a lado, e **só troca se ele mandar**. Fechar o
/// diálogo é "decidir depois": nada muda e o item segue na lista.
Future<void> _decidir(
  BuildContext context,
  CifrasDaBanda cifras,
  Recebido r,
  String quem,
  CarregarNomes carregar,
) async {
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  String? minha;
  try {
    minha = await cifras.minhaVersao(r);
  } on Object {
    minha = null;
  }
  final nomes = r.envio.tipo == TipoDeEnvio.obra
      ? const <String, String>{}
      : await _nomesDaBiblioteca(carregar);
  if (!context.mounted) return;
  final escolha = await showDialog<_Escolha>(
    context: context,
    builder: (BuildContext _) => _DialogoDaDecisao(
      l10n: l10n,
      recebido: r,
      quem: quem,
      minha: minha,
      nomes: nomes,
    ),
  );
  if (escolha == null) return;
  String frase;
  switch (escolha) {
    case _Escolha.manterMinha:
      try {
        // Na obra a decisão fica gravada no histórico dela: se não deu para gravar,
        // a cifra segue na lista e o músico é avisado, em vez de achar que decidiu.
        await cifras.manterMinha(r);
        frase = l10n.bandaDecidirMantida;
      } on Object {
        frase = l10n.bandaDecidirFalhou;
      }
    case _Escolha.usarDaBanda:
      try {
        final d = await cifras.usarDaBanda(
          r,
          sufixoDaCopia: l10n.bandaDecidirSufixoDaCopia,
        );
        final copia = d.copia;
        frase = switch (d.resultado) {
          ResultadoDaTroca.trocada =>
            copia != null
                ? l10n.bandaDecidirUsada(copia)
                : r.envio.tipo == TipoDeEnvio.obra
                ? l10n.bandaDecidirUsadaNoHistorico
                : l10n.bandaDecidirUsadaNoHistoricoEvento,
          ResultadoDaTroca.jaIgual => l10n.bandaDecidirJaIgual,
          ResultadoDaTroca.faltamObras => l10n.bandaDecidirFaltamObras(
            d.faltam.length,
          ),
          ResultadoDaTroca.falhou =>
            copia == null
                ? l10n.bandaDecidirFalhou
                : l10n.bandaDecidirFalhouComCopia(copia),
        };
      } on Object {
        frase = l10n.bandaDecidirFalhou;
      }
  }
  mensageiro.showSnackBar(SnackBar(content: Text(frase)));
}

/// O texto de uma versão como o músico lê: a cifra como está, ou o evento em
/// duas linhas (nome e data, e as cifras dele).
String _legivel(
  BuildContext context,
  TipoDeEnvio tipo,
  String texto,
  Map<String, String> nomes,
) {
  if (tipo == TipoDeEnvio.obra) return texto.trim();
  final evento = EventoRecebido.ler(texto);
  if (evento == null) return texto;
  final l10n = CoreL10n.of(context);
  final cabeca = <String>[
    evento.nome,
    ?dataDoEventoPorExtenso(context, evento.data),
  ].join(' · ');
  final obras = <String>[
    for (final EntradaAgenda e in evento.execucoes)
      nomes[e.songId] ?? l10n.bandaMusicaQueFalta,
  ].join(', ');
  return '$cabeca\n${l10n.bandaDecidirObrasDoEvento(obras)}';
}

class _DialogoDaDecisao extends StatelessWidget {
  const _DialogoDaDecisao({
    required this.l10n,
    required this.recebido,
    required this.quem,
    required this.minha,
    required this.nomes,
  });

  final CoreL10n l10n;
  final Recebido recebido;
  final String quem;

  /// A versão que o aparelho tem hoje, ou `null` se já não tem.
  final String? minha;

  /// Os nomes das músicas, pelo código com que o evento as guarda.
  final Map<String, String> nomes;

  @override
  Widget build(BuildContext context) {
    final envio = recebido.envio;
    final dela = minha;
    // De onde a versão da banda partiu (obra pela ADR-0040; evento pela ADR-0043).
    final daObra = envio.tipo == TipoDeEnvio.obra;
    final parentesco = switch (recebido.classe) {
      ClasseDaRecebida.atualizacao =>
        daObra
            ? l10n.bandaDecidirAtualizacao
            : l10n.bandaDecidirAtualizacaoEvento,
      ClasseDaRecebida.outroCaminho =>
        daObra
            ? l10n.bandaDecidirOutroCaminho
            : l10n.bandaDecidirOutroCaminhoEvento,
      _ => null,
    };
    return AlertDialog(
      key: const Key('banda-decidir'),
      title: Text(l10n.bandaDecidirTitulo),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.bandaDecidirExplica(nomeDoEnvio(l10n, envio), quem)),
            if (parentesco != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                parentesco,
                key: const Key('banda-decidir-parentesco'),
                style: KentronType.labelSm,
              ),
            ],
            const SizedBox(height: 12),
            _VersaoParaComparar(
              chave: const Key('banda-decidir-minha'),
              rotulo: l10n.bandaDecidirMinha,
              texto: dela == null
                  ? l10n.bandaDecidirSemMinha
                  : _legivel(context, envio.tipo, dela, nomes),
            ),
            const SizedBox(height: 12),
            _VersaoParaComparar(
              chave: const Key('banda-decidir-da-banda'),
              rotulo: l10n.bandaDecidirDaBanda,
              texto: _legivel(context, envio.tipo, envio.conteudo, nomes),
            ),
            if (dela != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                daObra
                    ? l10n.bandaDecidirAvisoHistorico
                    : l10n.bandaDecidirAvisoHistoricoEvento,
                key: const Key('banda-decidir-aviso'),
                style: KentronType.labelSm,
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('banda-decidir-depois'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.bandaDecidirDepois),
        ),
        TextButton(
          key: const Key('banda-decidir-manter'),
          onPressed: () => Navigator.of(context).pop(_Escolha.manterMinha),
          child: Text(l10n.bandaDecidirManterMinha),
        ),
        FilledButton(
          key: const Key('banda-decidir-usar'),
          onPressed: () => Navigator.of(context).pop(_Escolha.usarDaBanda),
          child: Text(l10n.bandaDecidirUsarDaBanda),
        ),
      ],
    );
  }
}

/// Uma das duas versões, num quadro que rola: a cifra pode ter 12 KiB.
class _VersaoParaComparar extends StatelessWidget {
  const _VersaoParaComparar({
    required this.chave,
    required this.rotulo,
    required this.texto,
  });

  final Key chave;
  final String rotulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(rotulo, style: KentronType.labelMd),
      const SizedBox(height: 4),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 140),
        child: SingleChildScrollView(
          child: Text(texto, key: chave, style: KentronType.labelSm),
        ),
      ),
    ],
  );
}
