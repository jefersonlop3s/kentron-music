import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:io' show Platform;

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/comunidade_page.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/enviar_a_banda.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/leitor_de_qr.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/votacao_de_emergencia.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// A tela **Banda** (ADR-0037, fatia E): criar a banda, convidar por QR, decidir
/// os pedidos de entrada, ver quem está na banda, passar a condução, designar o
/// sucessor, sair.
///
/// Nada aqui toca a rede nem o cofre: tudo passa pela [BandaDaTela] (o
/// [BandaNoApp] no app; uma banda falsa no teste). A tela **traduz** o estado e
/// os erros; quem decide é o controlador.
class BandaPage extends StatelessWidget {
  const BandaPage({
    super.key,
    this.banda,
    this.lerQr = lerQrComACamera,
    this.cameraDisponivel,
    this.nomeDoAparelhoPadrao,
  });

  /// A banda desta tela. Sem ela, usa a do app ([BandaScope]).
  final BandaDaTela? banda;

  /// Como o QR é lido (o teste injeta um leitor sem câmera).
  final LeitorDeQr lerQr;

  /// `null`: a plataforma decide ([leitorDeQrDisponivel]).
  final bool? cameraDisponivel;

  /// O nome sugerido ao aparelho (`null`: o nome da máquina).
  final String? nomeDoAparelhoPadrao;

  String get _nomeSugerido {
    final dado = nomeDoAparelhoPadrao;
    if (dado != null) {
      return cortarEmBytes(semFormatoInvisivel(dado), nomeDoAparelhoMaxBytes);
    }
    try {
      // O nome da máquina pode passar do limite ("MacBook Pro de Jeferson ...").
      return cortarEmBytes(
        semFormatoInvisivel(Platform.localHostname),
        nomeDoAparelhoMaxBytes,
      );
    } on Object {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final b = banda ?? BandaScope.maybeOf(context);
    return AreaPrincipal(
      tela: TelaPrincipal.banda,
      appBar: KentronAppBar(titulo: l10n.navBand),
      body: b == null
          ? const SizedBox.shrink()
          : ListenableBuilder(
              listenable: b,
              builder: (context, _) => _Corpo(
                banda: b,
                lerQr: lerQr,
                cameraDisponivel: cameraDisponivel ?? leitorDeQrDisponivel,
                nomeSugerido: _nomeSugerido,
              ),
            ),
    );
  }
}

/// A frase do idioma do usuário para uma falha da banda.
String textoDaFalha(CoreL10n l10n, Object erro) {
  if (erro is ErroDePareamento) {
    return switch (erro.falha) {
      FalhaDaBanda.convite => l10n.bandaFalhaConvite,
      FalhaDaBanda.recusado => l10n.bandaFalhaRecusado,
      FalhaDaBanda.semRede => l10n.bandaFalhaSemRede,
      FalhaDaBanda.inalcancavel => l10n.bandaFalhaInalcancavel,
      FalhaDaBanda.jaNoGrupo => l10n.bandaFalhaJaNoGrupo,
      FalhaDaBanda.limiteDeGrupos => l10n.bandaFalhaLimiteDeGrupos,
      FalhaDaBanda.jaNaBanda => l10n.bandaFalhaJaNaBanda,
      FalhaDaBanda.pedidoVencido => l10n.bandaFalhaPedidoVencido,
      FalhaDaBanda.naoAprovado => l10n.bandaFalhaNaoAprovado,
      FalhaDaBanda.soLider => l10n.bandaFalhaSoLider,
      FalhaDaBanda.semNome => l10n.bandaFalhaSemNome,
      FalhaDaBanda.conexaoCaiu => l10n.bandaFalhaConexao,
      FalhaDaBanda.outra => l10n.comumNaoDeuCerto,
    };
  }
  if (erro is ErroDeCofre) return l10n.bandaCofreIndisponivel;
  return l10n.comumNaoDeuCerto;
}

/// Roda uma ação da banda; a falha vira uma faixa na tela, no idioma do usuário.
Future<void> _agir(BuildContext context, Future<void> Function() acao) async {
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  try {
    await acao();
  } on Object catch (erro) {
    avisarErro(
      mensageiro,
      textoDaFalha(l10n, erro),
      erro is ErroDePareamento ? erro.detalhe ?? erro.mensagem : erro,
    );
  }
}

/// O limite do nome do aparelho no núcleo (`NOME_DO_APARELHO_MAX`), em **bytes**.
const nomeDoAparelhoMaxBytes = 32;

/// O limite do nome da banda no núcleo (`NOME_DA_BANDA_MAX`), em **bytes**.
const nomeDaBandaMaxBytes = 48;

/// Corta [texto] em [max] bytes de UTF-8 sem partir uma letra ao meio. O núcleo
/// conta bytes, não letras: "Teclado da Zélia" tem 16 letras e 17 bytes, e um
/// nome só com acentos passa de 32 bytes bem antes de 32 letras. Sem este corte,
/// quem passa do limite só descobre depois de confirmar, numa faixa de erro.
String cortarEmBytes(String texto, int max) {
  if (utf8.encode(texto).length <= max) return texto;
  final saida = StringBuffer();
  var bytes = 0;
  for (final letra in texto.runes) {
    final tamanho = utf8.encode(String.fromCharCode(letra)).length;
    if (bytes + tamanho > max) break;
    bytes += tamanho;
    saida.writeCharCode(letra);
  }
  return saida.toString();
}

/// Os pontos de código de **formato** (categoria `Cf` do Unicode) que o núcleo
/// recusa num nome: os que invertem a ordem do texto ou somem na tela. É a mesma
/// tabela de `FORMATO_RECUSADO` em `crates/band_link/src/codec.rs`;
/// `tools/verificar_formato_unicode.py` confere as duas contra o Unicode. O U+200C
/// e o U+200D ficam de fora de propósito (emoji composto e escritas que os pedem).
const List<(int, int)> formatoRecusadoNoNome = <(int, int)>[
  (0x00AD, 0x00AD),
  (0x0600, 0x0605),
  (0x061C, 0x061C),
  (0x06DD, 0x06DD),
  (0x070F, 0x070F),
  (0x0890, 0x0891),
  (0x08E2, 0x08E2),
  (0x180E, 0x180E),
  (0x200B, 0x200B),
  (0x200E, 0x200F),
  (0x202A, 0x202E),
  (0x2060, 0x2064),
  (0x2066, 0x206F),
  (0xFEFF, 0xFEFF),
  (0xFFF9, 0xFFFB),
  (0x110BD, 0x110BD),
  (0x110CD, 0x110CD),
  (0x13430, 0x1343F),
  (0x1BCA0, 0x1BCA3),
  (0x1D173, 0x1D17A),
  (0xE0001, 0xE0001),
  (0xE0020, 0xE007F),
];

bool _recusadoNoNome(int ponto) {
  // Controle (categoria `Cc`): o que `char::is_control` do núcleo recusa.
  if (ponto <= 0x1F || (ponto >= 0x7F && ponto <= 0x9F)) return true;
  for (final (inicio, fim) in formatoRecusadoNoNome) {
    if (ponto >= inicio && ponto <= fim) return true;
  }
  return false;
}

/// [texto] sem o que o núcleo recusa num nome: controle e formato (um U+202E
/// inverteria a ordem do nome na lista dos outros músicos). O que sobra sempre
/// passa pelo núcleo no que toca a esses caracteres.
String semFormatoInvisivel(String texto) {
  final saida = StringBuffer();
  for (final ponto in texto.runes) {
    if (!_recusadoNoNome(ponto)) saida.writeCharCode(ponto);
  }
  return saida.toString();
}

/// Tira do campo o controle e o formato invisível, inclusive numa colagem (nome
/// copiado de uma página costuma trazer um espaço de largura zero).
class SemFormatoInvisivel extends TextInputFormatter {
  const SemFormatoInvisivel();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue antigo,
    TextEditingValue novo,
  ) {
    final limpo = semFormatoInvisivel(novo.text);
    if (limpo == novo.text) return novo;
    final ponta = novo.selection.extentOffset;
    final antes = ponta < 0 || ponta > novo.text.length
        ? limpo.length
        : semFormatoInvisivel(novo.text.substring(0, ponta)).length;
    return TextEditingValue(
      text: limpo,
      selection: TextSelection.collapsed(offset: antes),
    );
  }
}

/// Limita o campo a [max] bytes de UTF-8; o que passa é cortado, inclusive numa
/// colagem.
class LimiteDeBytes extends TextInputFormatter {
  const LimiteDeBytes(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue antigo,
    TextEditingValue novo,
  ) {
    final cortado = cortarEmBytes(novo.text, max);
    if (cortado == novo.text) return novo;
    return TextEditingValue(
      text: cortado,
      selection: TextSelection.collapsed(offset: cortado.length),
    );
  }
}

class _Corpo extends StatelessWidget {
  const _Corpo({
    required this.banda,
    required this.lerQr,
    required this.cameraDisponivel,
    required this.nomeSugerido,
  });

  final BandaDaTela banda;
  final LeitorDeQr lerQr;
  final bool cameraDisponivel;
  final String nomeSugerido;

  @override
  Widget build(BuildContext context) {
    if (!banda.restaurada) {
      return const Center(child: CircularProgressIndicator());
    }
    final bandas = banda is BandasDaTela ? banda as BandasDaTela : null;
    final filhos = <Widget>[
      if (banda.saida != null) _AvisoDeSaida(banda: banda),
      if (banda.erro != null) _AvisoDeErro(banda: banda),
      if (bandas != null)
        _ListaDeGrupos(
          bandas: bandas,
          lerQr: lerQr,
          cameraDisponivel: cameraDisponivel,
          nomeSugerido: nomeSugerido,
        ),
      if (bandas != null) const SizedBox(height: 12),
      if (banda.entrada != null)
        _CartaoDeEspera(entrada: banda.entrada!)
      else if (bandas != null && banda.papel == PapelNaBanda.nenhum)
        const SizedBox.shrink()
      else
        ...switch (banda.papel) {
          PapelNaBanda.nenhum => <Widget>[
            _CartaoSemBanda(
              banda: banda,
              lerQr: lerQr,
              cameraDisponivel: cameraDisponivel,
              nomeSugerido: nomeSugerido,
            ),
          ],
          PapelNaBanda.ancora => <Widget>[
            _CabecalhoDaBanda(banda: banda),
            const SizedBox(height: 12),
            _CartaoDeConvite(banda: banda),
            const SizedBox(height: 12),
            if (banda.pedidos.isEmpty) ...<Widget>[
              const _CartaoSemPedidos(),
              const SizedBox(height: 12),
            ],
            _CartaoDeMembros(banda: banda),
            const SizedBox(height: 12),
            CartaoDeCifras(banda: banda),
            const SizedBox(height: 16),
            _AcaoDeSaida(
              chave: const Key('banda-encerrar'),
              rotulo: CoreL10n.of(context).bandaEncerrar,
              aoTocar: () => _encerrar(context, banda),
            ),
          ],
          PapelNaBanda.membro => <Widget>[
            _CabecalhoDaBanda(banda: banda),
            if (banda.souSucessor) ...<Widget>[
              const SizedBox(height: 12),
              _CartaoDoSucessor(banda: banda),
            ],
            if (banda.votacao != null && banda.votacao!.aberta) ...<Widget>[
              const SizedBox(height: 12),
              _CartaoDeVotacao(banda: banda, vista: banda.votacao!),
            ] else if (banda.souSucessor) ...<Widget>[
              const SizedBox(height: 12),
              _CartaoAbrirVotacao(banda: banda),
            ],
            const SizedBox(height: 12),
            _CartaoDeMembros(banda: banda),
            const SizedBox(height: 12),
            CartaoDeCifras(banda: banda),
            const SizedBox(height: 16),
            _AcaoDeSaida(
              chave: const Key('banda-sair'),
              rotulo: CoreL10n.of(context).bandaSair,
              aoTocar: () => _sair(context, banda),
            ),
          ],
        },
    ];
    final naPorta = banda.papel == PapelNaBanda.ancora && banda.entrada == null
        ? banda.pedidos
        : const <PedidoVisto>[];
    // Com letra grande, um pedido só já pede mais que a metade da tela.
    final parte = _letraGrande(context) ? 0.85 : 0.55;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: LayoutBuilder(
          builder: (context, area) => Column(
            children: <Widget>[
              if (naPorta.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: area.maxHeight * parte,
                  ),
                  child: _PedidosNoTopo(banda: banda, pedidos: naPorta),
                ),
              Expanded(
                key: const Key('banda-lista'),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    ...filhos,
                    const SizedBox(height: 12),
                    const _AtalhoDasPessoas(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quem toca com a gente e as formações: a lista que o evento usa.
class _AtalhoDasPessoas extends StatelessWidget {
  const _AtalhoDasPessoas();

  @override
  Widget build(BuildContext context) => KentronCard(
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      child: ListTile(
        key: const Key('banda-pessoas'),
        minTileHeight: 56,
        leading: const Icon(Icons.contacts_outlined),
        title: Text(
          CoreL10n.of(context).comunidadeTitulo,
          style: KentronType.bodyMd,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => const ComunidadePage()),
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------ meus grupos

class _ListaDeGrupos extends StatelessWidget {
  const _ListaDeGrupos({
    required this.bandas,
    required this.lerQr,
    required this.cameraDisponivel,
    required this.nomeSugerido,
  });

  final BandasDaTela bandas;
  final LeitorDeQr lerQr;
  final bool cameraDisponivel;
  final String nomeSugerido;

  String _tipo(CoreL10n l10n, TipoDeGrupo tipo) => switch (tipo) {
    TipoDeGrupo.banda => l10n.bandaTipoBanda,
    TipoDeGrupo.coral => l10n.bandaTipoCoral,
    TipoDeGrupo.conjunto => l10n.bandaTipoConjunto,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final grupos = bandas.grupos;
    return KentronCard(
      key: const Key('banda-grupos'),
      destaque: grupos.isEmpty,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          KentronSectionTitle(l10n.bandaGruposTitulo.toUpperCase()),
          const SizedBox(height: 8),
          Text(l10n.bandaGruposCorpo, style: KentronType.bodyMd),
          if (grupos.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final g in grupos)
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  key: Key('banda-grupo-${g.bandaId}'),
                  contentPadding: EdgeInsets.zero,
                  selected: g.ativa,
                  leading: Icon(
                    g.tipo == TipoDeGrupo.coral
                        ? Icons.groups_outlined
                        : Icons.queue_music_outlined,
                    color: g.ativa
                        ? KentronColors.secondary
                        : KentronColors.outline,
                  ),
                  title: Text(g.nome, style: KentronType.titleMd),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        KentronTag(_tipo(l10n, g.tipo)),
                        KentronTag(
                          g.ehAncora ? l10n.bandaEhAncora : l10n.bandaEhMembro,
                        ),
                        KentronTag(l10n.bandaGrupoMembros(g.membros)),
                        if (g.ativa)
                          KentronTag(l10n.bandaGrupoAtivo, destaque: true),
                      ],
                    ),
                  ),
                  trailing: g.ativa
                      ? const Icon(
                          Icons.check_circle,
                          color: KentronColors.secondary,
                        )
                      : null,
                  onTap: g.ativa
                      ? null
                      : () => _agir(
                          context,
                          () => bandas.selecionarGrupo(g.bandaId),
                        ),
                ),
              ),
            if (grupos.any((g) => g.erro != null))
              for (final g in grupos.where((g) => g.erro != null))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FraseDeErro(
                    l10n.comumNaoDeuCerto,
                    key: Key('banda-grupo-erro-${g.bandaId}'),
                    detalhe: g.erro!,
                  ),
                ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                key: const Key('banda-criar-grupo'),
                onPressed: () => _criarGrupo(context, bandas, nomeSugerido),
                icon: const Icon(Icons.add),
                label: Text(l10n.bandaCriarGrupoAcao),
              ),
              OutlinedButton.icon(
                key: const Key('banda-entrar-grupo'),
                onPressed: () => _entrar(
                  context,
                  bandas,
                  lerQr,
                  cameraDisponivel,
                  nomeSugerido,
                  bandas: bandas,
                ),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(l10n.bandaEntrarOutroGrupoAcao),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ avisos

class _AvisoDeSaida extends StatelessWidget {
  const _AvisoDeSaida({required this.banda});

  final BandaDaTela banda;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final texto = banda.saida == MotivoDaSaida.removido
        ? l10n.bandaSaidaRemovido
        : l10n.bandaSaidaSuperada;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: KentronCard(
        destaque: true,
        child: Row(
          key: const Key('banda-aviso-saida'),
          children: <Widget>[
            const Icon(Icons.info_outline, color: KentronColors.secondary),
            const SizedBox(width: 12),
            Expanded(child: Text(texto, style: KentronType.bodyMd)),
            TextButton(
              onPressed: banda.reconhecerSaida,
              child: Text(l10n.acaoFechar),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvisoDeErro extends StatelessWidget {
  const _AvisoDeErro({required this.banda});

  final BandaDaTela banda;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final texto = banda.erroDoCofre
        ? l10n.bandaCofreIndisponivel
        : l10n.comumNaoDeuCerto;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: KentronCard(
        child: Column(
          key: const Key('banda-aviso-erro'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            FraseDeErro(texto, detalhe: banda.erro ?? texto),
            Wrap(
              alignment: WrapAlignment.end,
              children: <Widget>[
                if (banda.papel == PapelNaBanda.nenhum && banda.erroDoCofre)
                  TextButton(
                    key: const Key('banda-esquecer'),
                    onPressed: () => _agir(context, banda.esquecer),
                    child: Text(l10n.bandaEsquecer),
                  ),
                TextButton(
                  onPressed: banda.limparErro,
                  child: Text(l10n.acaoFechar),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ sem banda e espera

class _CartaoSemBanda extends StatelessWidget {
  const _CartaoSemBanda({
    required this.banda,
    required this.lerQr,
    required this.cameraDisponivel,
    required this.nomeSugerido,
  });

  final BandaDaTela banda;
  final LeitorDeQr lerQr;
  final bool cameraDisponivel;
  final String nomeSugerido;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return KentronCard(
      destaque: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.bandaSemBandaTitulo, style: KentronType.headlineSm),
          const SizedBox(height: 8),
          Text(l10n.bandaSemBandaCorpo, style: KentronType.bodyMd),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                key: const Key('banda-criar'),
                onPressed: () => _criar(context, banda, nomeSugerido),
                icon: const Icon(Icons.add),
                label: Text(l10n.bandaCriarAcao),
              ),
              OutlinedButton.icon(
                key: const Key('banda-entrar'),
                onPressed: () => _entrar(
                  context,
                  banda,
                  lerQr,
                  cameraDisponivel,
                  nomeSugerido,
                ),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(l10n.bandaEntrarAcao),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartaoDeEspera extends StatelessWidget {
  const _CartaoDeEspera({required this.entrada});

  final EntradaEmCurso entrada;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final codigo = entrada.codigo;
    return KentronCard(
      destaque: true,
      child: Column(
        key: const Key('banda-espera'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.bandaAguardandoTitulo, style: KentronType.headlineSm),
          const SizedBox(height: 8),
          if (codigo == null) ...<Widget>[
            Text(l10n.bandaAguardandoSemCodigo, style: KentronType.bodyMd),
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ] else ...<Widget>[
            Text(l10n.bandaAguardandoCorpo, style: KentronType.bodyMd),
            const SizedBox(height: 16),
            Center(
              child: Text(
                codigo,
                key: const Key('banda-codigo'),
                style: KentronType.displayLg.copyWith(
                  fontFamily: KentronType.mono,
                  letterSpacing: 10,
                  color: KentronColors.secondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ banda

class _CabecalhoDaBanda extends StatelessWidget {
  const _CabecalhoDaBanda({required this.banda});

  final BandaDaTela banda;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return KentronCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  banda.nomeDaBanda,
                  key: const Key('banda-nome'),
                  style: KentronType.headlineMd,
                ),
                const SizedBox(height: 4),
                Text(
                  banda.papel == PapelNaBanda.ancora
                      ? l10n.bandaPapelAncora
                      : l10n.bandaPapelMembro,
                  style: KentronType.labelMd.copyWith(
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          KentronTag(
            l10n.bandaMembrosContagem(banda.membros.length),
            destaque: true,
          ),
        ],
      ),
    );
  }
}

class _CartaoDeConvite extends StatelessWidget {
  const _CartaoDeConvite({required this.banda});

  final BandaDaTela banda;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final convite = banda.convite;
    return KentronCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          KentronSectionTitle(l10n.bandaConvidarTitulo.toUpperCase()),
          Text(l10n.bandaConvidarCorpo, style: KentronType.bodyMd),
          const SizedBox(height: 12),
          if (convite == null)
            FilledButton.icon(
              key: const Key('banda-gerar-convite'),
              onPressed: () =>
                  _agir(context, () => banda.convidar().then((_) {})),
              icon: const Icon(Icons.qr_code_2),
              label: Text(l10n.bandaGerarConvite),
            )
          else ...<Widget>[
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
            const SizedBox(height: 8),
            Center(
              child: Text(
                l10n.bandaConviteExpira(_hora(context, convite)),
                key: const Key('banda-convite-expira'),
                style: KentronType.labelMd,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const Key('banda-copiar-convite'),
                  onPressed: () => _copiar(context, convite.texto),
                  icon: const Icon(Icons.copy),
                  label: Text(l10n.bandaCopiarConvite),
                ),
                TextButton(
                  key: const Key('banda-encerrar-convite'),
                  onPressed: () => _agir(context, banda.encerrarConvite),
                  child: Text(l10n.bandaEncerrarConvite),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _hora(BuildContext context, ConviteGerado convite) {
    final quando = DateTime.fromMillisecondsSinceEpoch(
      convite.expiraEm.toInt() * 1000,
    );
    return MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(quando));
  }
}

bool _letraGrande(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.3;

class _CartaoSemPedidos extends StatelessWidget {
  const _CartaoSemPedidos();

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return KentronCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          KentronSectionTitle(l10n.bandaPedidosTitulo.toUpperCase()),
          Text(
            l10n.bandaSemPedidos,
            key: const Key('banda-sem-pedidos'),
            style: KentronType.bodyMd.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Quem está na porta, preso no topo da tela Banda (E-016 F0.8). Na lista, o QR
/// aberto empurrava o "Aprovar" para 1.268 px, numa tela de 851.
class _PedidosNoTopo extends StatelessWidget {
  const _PedidosNoTopo({required this.banda, required this.pedidos});

  final BandaDaTela banda;
  final List<PedidoVisto> pedidos;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: const Key('banda-pedidos'),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    child: KentronCard(
      destaque: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (i, pedido) in pedidos.indexed) ...<Widget>[
            if (i > 0) const Divider(height: 24),
            _Pedido(banda: banda, pedido: pedido, comAjuda: i == 0),
          ],
        ],
      ),
    ),
  );
}

class _Pedido extends StatelessWidget {
  _Pedido({required this.banda, required this.pedido, required this.comAjuda})
    : super(key: Key('banda-pedido-${pedido.id}'));

  final BandaDaTela banda;
  final PedidoVisto pedido;

  /// A regra do número vai uma vez, no primeiro da fila.
  final bool comAjuda;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final nome = Text(
      l10n.bandaPedidoQuerEntrar(pedido.nome),
      style: KentronType.titleMd,
    );
    // O líder confere este número com o músico antes de aprovar (A-2, A-3).
    final codigo = Text(
      pedido.codigo,
      key: Key('banda-pedido-codigo-${pedido.id}'),
      semanticsLabel: l10n.bandaPedidoCodigo(pedido.codigo.split('').join(' ')),
      style: KentronType.headlineLg.copyWith(
        fontFamily: KentronType.mono,
        color: KentronColors.secondary,
        letterSpacing: 3,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Quem usa leitor de tela sabe do pedido na hora, sem procurar.
        Semantics(
          liveRegion: true,
          child: _letraGrande(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[nome, codigo],
                )
              : Row(
                  children: <Widget>[
                    Expanded(child: nome),
                    const SizedBox(width: 12),
                    codigo,
                  ],
                ),
        ),
        if (comAjuda)
          Text(
            l10n.bandaPedidoAjuda,
            style: KentronType.bodyMd.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 8),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          spacing: 8,
          children: <Widget>[
            TextButton(
              key: Key('banda-recusar-${pedido.id}'),
              onPressed: () => _agir(context, () => banda.recusar(pedido.id)),
              child: Text(l10n.bandaRecusar),
            ),
            FilledButton(
              key: Key('banda-aprovar-${pedido.id}'),
              onPressed: () {
                unawaited(HapticFeedback.lightImpact());
                unawaited(_agir(context, () => banda.aprovar(pedido.id)));
              },
              child: Text(l10n.bandaAprovar),
            ),
          ],
        ),
      ],
    );
  }
}

class _CartaoDeMembros extends StatelessWidget {
  const _CartaoDeMembros({required this.banda});

  final BandaDaTela banda;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final ehAncora = banda.papel == PapelNaBanda.ancora;
    return KentronCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: KentronSectionTitle(l10n.bandaMembrosTitulo.toUpperCase()),
          ),
          for (final m in banda.membros)
            _LinhaDoMembro(banda: banda, membro: m, ehAncora: ehAncora),
        ],
      ),
    );
  }
}

enum _AcaoDoMembro { condutor, sucessor, remover }

class _LinhaDoMembro extends StatelessWidget {
  const _LinhaDoMembro({
    required this.banda,
    required this.membro,
    required this.ehAncora,
  });

  final BandaDaTela banda;
  final MembroVisto membro;
  final bool ehAncora;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final souEu = membro.chave == banda.minhaChave;
    final conduz = membro.ehHost
        ? banda.condutor == null
        : banda.condutor == membro.chave;
    final sucessor = ehAncora
        ? banda.sucessores.contains(membro.chave)
        : (souEu && banda.souSucessor);
    final comMenu = ehAncora && !souEu && !membro.ehHost;
    return ListTile(
      key: Key('banda-membro-${membro.chave}'),
      leading: Icon(
        membro.ehHost ? Icons.hub_outlined : Icons.person_outline,
        color: conduz ? KentronColors.secondary : KentronColors.outline,
      ),
      title: Text(membro.nome, style: KentronType.titleMd),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            if (souEu) KentronTag(l10n.bandaVoce),
            if (membro.ehHost) KentronTag(l10n.bandaEhAncora),
            if (conduz) KentronTag(l10n.bandaEhCondutor, destaque: true),
            if (sucessor) KentronTag(l10n.bandaEhSucessor),
          ],
        ),
      ),
      trailing: comMenu
          ? PopupMenuButton<_AcaoDoMembro>(
              key: Key('banda-menu-${membro.chave}'),
              onSelected: (acao) => _executar(context, acao, conduz, sucessor),
              itemBuilder: (_) => <PopupMenuEntry<_AcaoDoMembro>>[
                PopupMenuItem<_AcaoDoMembro>(
                  key: const Key('banda-acao-condutor'),
                  value: _AcaoDoMembro.condutor,
                  child: Text(
                    conduz
                        ? l10n.bandaDevolverCondutor
                        : l10n.bandaTornarCondutor,
                  ),
                ),
                PopupMenuItem<_AcaoDoMembro>(
                  key: const Key('banda-acao-sucessor'),
                  value: _AcaoDoMembro.sucessor,
                  child: Text(
                    sucessor
                        ? l10n.bandaDesfazerSucessor
                        : l10n.bandaDesignarSucessor,
                  ),
                ),
                PopupMenuItem<_AcaoDoMembro>(
                  key: const Key('banda-acao-remover'),
                  value: _AcaoDoMembro.remover,
                  child: Text(l10n.bandaRemover),
                ),
              ],
            )
          : null,
    );
  }

  Future<void> _executar(
    BuildContext context,
    _AcaoDoMembro acao,
    bool conduz,
    bool sucessor,
  ) async {
    final l10n = CoreL10n.of(context);
    switch (acao) {
      case _AcaoDoMembro.condutor:
        await _agir(
          context,
          () => banda.definirCondutor(conduz ? null : membro.chave),
        );
      case _AcaoDoMembro.sucessor:
        final atuais = banda.sucessores;
        if (sucessor) {
          final restantes = atuais
              .where((String c) => c != membro.chave)
              .toList(growable: false);
          await _agir(context, () => banda.designarSucessores(restantes));
          return;
        }
        // Designar leva a confiança da âncora ao substituto (C-4): a tela diz
        // isso antes, em vez de deixar o líder descobrir depois.
        final ok = await _confirmar(
          context,
          titulo: l10n.bandaDesignarSucessor,
          corpo: l10n.bandaSucessorAviso,
          confirmar: l10n.bandaDesignarConfirmar,
          chave: 'banda-confirmar-sucessor',
        );
        if (ok && context.mounted) {
          await _agir(
            context,
            () => banda.designarSucessores(<String>[...atuais, membro.chave]),
          );
        }
      case _AcaoDoMembro.remover:
        final ok = await _confirmar(
          context,
          titulo: l10n.bandaRemoverTitulo(membro.nome),
          corpo: l10n.bandaRemoverCorpo,
          confirmar: l10n.bandaRemoverConfirmar,
          chave: 'banda-confirmar-remover',
        );
        if (ok && context.mounted) {
          await _agir(context, () => banda.remover(membro.chave));
        }
    }
  }
}

class _CartaoAbrirVotacao extends StatelessWidget {
  const _CartaoAbrirVotacao({required this.banda});

  final BandaDaTela banda;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return KentronCard(
      destaque: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.bandaVotacaoTitulo, style: KentronType.titleMd),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('banda-votacao-abrir'),
            onPressed: () =>
                _agir(context, () => banda.abrirVotacaoDeEmergencia()),
            icon: const Icon(Icons.how_to_vote_outlined),
            label: Text(l10n.bandaVotacaoAbrir),
          ),
        ],
      ),
    );
  }
}

class _CartaoDeVotacao extends StatelessWidget {
  const _CartaoDeVotacao({required this.banda, required this.vista});

  final BandaDaTela banda;
  final VotacaoDaBandaVista vista;

  String _nome(String chave) {
    for (final m in banda.membros) {
      if (m.chave == chave) return m.nome;
    }
    return chave.length >= 8 ? chave.substring(0, 8) : chave;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final eleito = vista.eleito;
    return KentronCard(
      destaque: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.bandaVotacaoTitulo, style: KentronType.titleMd),
          const SizedBox(height: 8),
          Text(
            l10n.bandaVotacaoStatus('${vista.votos}', '${vista.quorum}'),
            style: KentronType.labelSm,
          ),
          if (vista.erro != null) ...<Widget>[
            const SizedBox(height: 6),
            FraseDeErro(
              vista.erro == votacaoSemCandidato
                  ? l10n.bandaVotacaoSemCandidato
                  : l10n.comumNaoDeuCerto,
              detalhe: vista.erro!,
            ),
          ],
          if (eleito != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(l10n.bandaVotacaoEleito(_nome(eleito))),
            if (eleito == banda.minhaChave && banda.souSucessor) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('banda-votacao-assumir'),
                onPressed: () async {
                  final ok = await _confirmar(
                    context,
                    titulo: l10n.bandaAssumir,
                    corpo: l10n.bandaAssumirCorpo,
                    confirmar: l10n.bandaAssumirConfirmar,
                    chave: 'banda-confirmar-assumir-voto',
                  );
                  if (ok && context.mounted) {
                    await _agir(context, banda.assumir);
                  }
                },
                icon: const Icon(Icons.swap_horiz),
                label: Text(l10n.bandaAssumir),
              ),
            ],
          ] else if (vista.prazoEsgotado) ...<Widget>[
            const SizedBox(height: 8),
            Text(l10n.bandaVotacaoPrazoEsgotado),
          ] else ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                for (final candidato in vista.candidatos)
                  ChoiceChip(
                    key: Key('banda-votacao-candidato-$candidato'),
                    label: Text(_nome(candidato)),
                    selected: vista.meuVoto == candidato,
                    onSelected: (_) =>
                        _agir(context, () => banda.votarNaVotacao(candidato)),
                  ),
              ],
            ),
            if (vista.empatados.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(l10n.bandaVotacaoEmpate),
              if (vista.lider == banda.minhaChave)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final candidato in vista.empatados)
                      OutlinedButton(
                        key: Key('banda-votacao-desempate-$candidato'),
                        onPressed: () => _agir(
                          context,
                          () => banda.desempatarVotacao(candidato),
                        ),
                        child: Text(_nome(candidato)),
                      ),
                  ],
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _CartaoDoSucessor extends StatelessWidget {
  const _CartaoDoSucessor({required this.banda});

  final BandaDaTela banda;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return KentronCard(
      destaque: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.bandaVoceESucessor,
            key: const Key('banda-voce-e-sucessor'),
            style: KentronType.titleMd,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('banda-assumir'),
            onPressed: () async {
              final ok = await _confirmar(
                context,
                titulo: l10n.bandaAssumir,
                corpo: l10n.bandaAssumirCorpo,
                confirmar: l10n.bandaAssumirConfirmar,
                chave: 'banda-confirmar-assumir',
              );
              if (ok && context.mounted) await _agir(context, banda.assumir);
            },
            icon: const Icon(Icons.swap_horiz),
            label: Text(l10n.bandaAssumir),
          ),
        ],
      ),
    );
  }
}

class _AcaoDeSaida extends StatelessWidget {
  const _AcaoDeSaida({
    required this.chave,
    required this.rotulo,
    required this.aoTocar,
  });

  final Key chave;
  final String rotulo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        key: chave,
        onPressed: aoTocar,
        style: TextButton.styleFrom(foregroundColor: KentronColors.error),
        child: Text(rotulo),
      ),
    );
  }
}

// ------------------------------------------------------------ diálogos

Future<bool> _confirmar(
  BuildContext context, {
  required String titulo,
  required String corpo,
  required String confirmar,
  required String chave,
}) async {
  final l10n = CoreL10n.of(context);
  final resposta = await showDialog<bool>(
    context: context,
    builder: (dialogo) => AlertDialog(
      title: Text(titulo),
      content: Text(corpo),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogo).pop(false),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          key: Key(chave),
          onPressed: () => Navigator.of(dialogo).pop(true),
          child: Text(confirmar),
        ),
      ],
    ),
  );
  return resposta ?? false;
}

Future<void> _encerrar(BuildContext context, BandaDaTela banda) async {
  final l10n = CoreL10n.of(context);
  final ok = await _confirmar(
    context,
    titulo: l10n.bandaEncerrar,
    corpo: l10n.bandaEncerrarCorpo,
    confirmar: l10n.bandaEncerrarConfirmar,
    chave: 'banda-confirmar-encerrar',
  );
  if (ok && context.mounted) await _agir(context, banda.encerrarBanda);
}

Future<void> _sair(BuildContext context, BandaDaTela banda) async {
  final l10n = CoreL10n.of(context);
  final ok = await _confirmar(
    context,
    titulo: l10n.bandaSair,
    corpo: l10n.bandaSairCorpo,
    confirmar: l10n.bandaSairConfirmar,
    chave: 'banda-confirmar-sair',
  );
  if (ok && context.mounted) await _agir(context, banda.sair);
}

Future<void> _copiar(BuildContext context, String texto) async {
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  await Clipboard.setData(ClipboardData(text: texto));
  mensageiro.showSnackBar(SnackBar(content: Text(l10n.bandaConviteCopiado)));
}

Future<void> _criar(
  BuildContext context,
  BandaDaTela banda,
  String nomeSugerido,
) async {
  final dados = await showDialog<(String, String, TipoDeGrupo)>(
    context: context,
    builder: (_) => _DialogoDeCriar(nomeSugerido: nomeSugerido),
  );
  if (dados == null || !context.mounted) return;
  await _agir(
    context,
    () => banda.criar(nomeDaBanda: dados.$1, nomeDoAparelho: dados.$2),
  );
}

Future<void> _criarGrupo(
  BuildContext context,
  BandasDaTela bandas,
  String nomeSugerido,
) async {
  final dados = await showDialog<(String, String, TipoDeGrupo)>(
    context: context,
    builder: (_) => _DialogoDeCriar(nomeSugerido: nomeSugerido, comTipo: true),
  );
  if (dados == null || !context.mounted) return;
  await _agir(
    context,
    () => bandas.criarGrupo(
      nome: dados.$1,
      nomeDoAparelho: dados.$2,
      tipo: dados.$3,
    ),
  );
}

Future<void> _entrar(
  BuildContext context,
  BandaDaTela banda,
  LeitorDeQr lerQr,
  bool cameraDisponivel,
  String nomeSugerido, {
  BandasDaTela? bandas,
}) async {
  final dados = await showDialog<(String, String, TipoDeGrupo)>(
    context: context,
    builder: (_) => _DialogoDeEntrar(
      lerQr: lerQr,
      cameraDisponivel: cameraDisponivel,
      nomeSugerido: nomeSugerido,
      comTipo: bandas != null,
    ),
  );
  if (dados == null || !context.mounted) return;
  // O pedido fica aberto até o líder decidir: o cartão de espera mostra o código
  // enquanto isso e a falha (recusa, rede) volta como faixa.
  await _agir(
    context,
    () => bandas != null
        ? bandas.entrarEmGrupo(
            convite: dados.$1,
            nomeDoAparelho: dados.$2,
            tipo: dados.$3,
          )
        : banda.entrar(convite: dados.$1, nomeDoAparelho: dados.$2),
  );
}

class _DialogoDeCriar extends StatefulWidget {
  const _DialogoDeCriar({required this.nomeSugerido, this.comTipo = false});

  final String nomeSugerido;
  final bool comTipo;

  @override
  State<_DialogoDeCriar> createState() => _DialogoDeCriarState();
}

class _DialogoDeCriarState extends State<_DialogoDeCriar> {
  final _banda = TextEditingController();
  late final TextEditingController _aparelho = TextEditingController(
    text: widget.nomeSugerido,
  );
  TipoDeGrupo _tipo = TipoDeGrupo.banda;

  @override
  void dispose() {
    _banda.dispose();
    _aparelho.dispose();
    super.dispose();
  }

  bool get _valido =>
      _banda.text.trim().isNotEmpty && _aparelho.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return AlertDialog(
      title: Text(
        widget.comTipo ? l10n.bandaCriarGrupoTitulo : l10n.bandaCriarTitulo,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (widget.comTipo) ...<Widget>[
            DropdownButtonFormField<TipoDeGrupo>(
              key: const Key('banda-tipo-grupo'),
              initialValue: _tipo,
              decoration: InputDecoration(labelText: l10n.bandaTipoGrupo),
              items: <DropdownMenuItem<TipoDeGrupo>>[
                DropdownMenuItem(
                  value: TipoDeGrupo.banda,
                  child: Text(l10n.bandaTipoBanda),
                ),
                DropdownMenuItem(
                  value: TipoDeGrupo.coral,
                  child: Text(l10n.bandaTipoCoral),
                ),
                DropdownMenuItem(
                  value: TipoDeGrupo.conjunto,
                  child: Text(l10n.bandaTipoConjunto),
                ),
              ],
              onChanged: (v) => setState(() => _tipo = v ?? _tipo),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const Key('banda-campo-nome-da-banda'),
            controller: _banda,
            autofocus: true,
            inputFormatters: const <TextInputFormatter>[
              SemFormatoInvisivel(),
              LimiteDeBytes(nomeDaBandaMaxBytes),
            ],
            decoration: InputDecoration(labelText: l10n.bandaNomeDaBanda),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('banda-campo-nome-do-aparelho'),
            controller: _aparelho,
            inputFormatters: const <TextInputFormatter>[
              SemFormatoInvisivel(),
              LimiteDeBytes(nomeDoAparelhoMaxBytes),
            ],
            decoration: InputDecoration(labelText: l10n.bandaNomeDoAparelho),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          key: const Key('banda-criar-confirmar'),
          onPressed: _valido
              ? () => Navigator.of(
                  context,
                ).pop((_banda.text.trim(), _aparelho.text.trim(), _tipo))
              : null,
          child: Text(l10n.bandaCriarConfirmar),
        ),
      ],
    );
  }
}

class _DialogoDeEntrar extends StatefulWidget {
  const _DialogoDeEntrar({
    required this.lerQr,
    required this.cameraDisponivel,
    required this.nomeSugerido,
    this.comTipo = false,
  });

  final LeitorDeQr lerQr;
  final bool cameraDisponivel;
  final String nomeSugerido;
  final bool comTipo;

  @override
  State<_DialogoDeEntrar> createState() => _DialogoDeEntrarState();
}

class _DialogoDeEntrarState extends State<_DialogoDeEntrar> {
  final _convite = TextEditingController();
  late final TextEditingController _aparelho = TextEditingController(
    text: widget.nomeSugerido,
  );
  TipoDeGrupo _tipo = TipoDeGrupo.banda;

  @override
  void dispose() {
    _convite.dispose();
    _aparelho.dispose();
    super.dispose();
  }

  bool get _valido =>
      _convite.text.trim().isNotEmpty && _aparelho.text.trim().isNotEmpty;

  Future<void> _ler() async {
    final texto = await widget.lerQr(context);
    if (texto == null || !mounted) return;
    setState(() => _convite.text = texto.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return AlertDialog(
      title: Text(l10n.bandaEntrarTitulo),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (widget.comTipo) ...<Widget>[
              DropdownButtonFormField<TipoDeGrupo>(
                key: const Key('banda-tipo-grupo-entrar'),
                initialValue: _tipo,
                decoration: InputDecoration(labelText: l10n.bandaTipoGrupo),
                items: <DropdownMenuItem<TipoDeGrupo>>[
                  DropdownMenuItem(
                    value: TipoDeGrupo.banda,
                    child: Text(l10n.bandaTipoBanda),
                  ),
                  DropdownMenuItem(
                    value: TipoDeGrupo.coral,
                    child: Text(l10n.bandaTipoCoral),
                  ),
                  DropdownMenuItem(
                    value: TipoDeGrupo.conjunto,
                    child: Text(l10n.bandaTipoConjunto),
                  ),
                ],
                onChanged: (v) => setState(() => _tipo = v ?? _tipo),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              key: const Key('banda-campo-nome-do-aparelho'),
              controller: _aparelho,
              inputFormatters: const <TextInputFormatter>[
                SemFormatoInvisivel(),
                LimiteDeBytes(nomeDoAparelhoMaxBytes),
              ],
              decoration: InputDecoration(labelText: l10n.bandaNomeDoAparelho),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            if (widget.cameraDisponivel)
              OutlinedButton.icon(
                key: const Key('banda-ler-qr'),
                onPressed: _ler,
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(l10n.bandaLerQr),
              ),
            if (widget.cameraDisponivel) const SizedBox(height: 12),
            TextField(
              key: const Key('banda-campo-convite'),
              controller: _convite,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: l10n.bandaConviteDica,
                helperText: l10n.bandaConviteColarAjuda,
                helperMaxLines: 3,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          key: const Key('banda-entrar-confirmar'),
          onPressed: _valido
              ? () => Navigator.of(
                  context,
                ).pop((_convite.text.trim(), _aparelho.text.trim(), _tipo))
              : null,
          child: Text(l10n.bandaEntrarConfirmar),
        ),
      ],
    );
  }
}
