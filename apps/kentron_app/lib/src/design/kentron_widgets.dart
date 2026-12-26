import 'dart:math' as math;

import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'kentron_theme.dart';

/// O kit visual do **produto** — os mesmos tokens da prévia (ADR-0024), agora
/// como widgets reutilizáveis.
///
/// O tema (`KentronTheme`) já era do produto, mas cada tela montava o seu
/// `AppBar`, os seus cartões e as suas métricas à mão: o resultado era um app
/// genérico em volta de um tema bom (medido em 2026-12-10 — `home_page` era um
/// `AppBar(title: Text('Kentron'))` com uma coluna centralizada). A regra aqui é
/// a mesma da prévia: **nenhum estilo solto na tela** — se existe nesta classe, a
/// tela usa; se não existe, não deve existir na tela.

/// A marca: caixa esmeralda com o glifo de onda, o nome e o ponto dourado.
class KentronLogo extends StatelessWidget {
  const KentronLogo({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: KentronColors.primaryContainer,
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.graphic_eq,
            size: 18,
            color: KentronColors.primary,
          ),
        ),
        if (!compact) ...<Widget>[
          const SizedBox(width: 10),
          Text(
            'Kentron',
            style: KentronType.titleMd.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 6),
          // O ponto dourado é a assinatura; texto de tagline não entra no
          // código (só a marca é exceção à regra do ARB).
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsets.only(top: 8),
            decoration: const BoxDecoration(
              color: KentronColors.secondary,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ],
    );
  }
}

/// A barra de topo do produto: a saída, o **nome da tela** e as ações.
///
/// O nome é obrigatório e aparece em toda largura (E-016 F0.11): até 2026-12-25,
/// abaixo de 430 px, só o logotipo ficava, e treze telas não diziam onde a
/// pessoa estava. A marca mora no menu; na barra, só onde não há menu nem volta.
class KentronAppBar extends StatelessWidget implements PreferredSizeWidget {
  const KentronAppBar({
    super.key,
    required this.titulo,
    this.detalhe,
    this.actions,
  });

  /// O nome da tela, igual ao do menu.
  final String titulo;

  /// Uma linha embaixo do nome.
  final String? detalhe;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: KentronColors.surfaceAlt,
        border: Border(bottom: BorderSide(color: KentronColors.borderSubtle)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: <Widget>[
              // O menu hambúrguer mora aqui: o `AppBar` do Material o desenhava
              // sozinho, e trocar a barra sem trazê-lo deixou a navegação sem
              // porta (o teste de widget pegou em 2026-12-10).
              Builder(
                builder: (context) {
                  final navigator = Navigator.of(context);
                  // Rota empilhada (Importar, Backup, Ensaio): **voltar** é o
                  // caminho de saída. Sem isto, no desktop não havia como
                  // voltar — o sistema não tem gesto/botão de voltar (bug
                  // reportado pelo dono em 2026-12-11).
                  // `impliesAppBarDismissal`, como no `AppBar`: com um diálogo
                  // aberto, `canPop` também é verdadeiro. Girar o aparelho nessa
                  // hora trocava o menu por uma seta que esvaziava a tela.
                  if (ModalRoute.of(context)?.impliesAppBarDismissal ?? false) {
                    return IconButton(
                      tooltip: CoreL10n.of(context).comumVoltar,
                      onPressed: navigator.maybePop,
                      icon: const Icon(Icons.arrow_back),
                    );
                  }
                  if (!Scaffold.of(context).hasDrawer) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: KentronLogo(),
                    );
                  }
                  // `DrawerButton` é o botão padrão do Material (e é o tipo que
                  // os testes e a acessibilidade esperam); desenhá-lo à mão dava
                  // um ícone parecido e nenhum `DrawerButton`.
                  return const DrawerButton();
                },
              ),
              Expanded(child: NomeDaTela(titulo, detalhe: detalhe)),
              ...?actions,
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

/// Uma escolha entre poucas opções, todas à vista: botões lado a lado, com 48 px
/// de altura e a largura da tela. O nome que não cabe diminui, não corta.
class EscolhaEmLinha<T extends Object> extends StatelessWidget {
  const EscolhaEmLinha({
    super.key,
    required this.opcoes,
    required this.valor,
    required this.aoEscolher,
  });

  /// O valor, a chave do botão e o nome escrito nele.
  final List<(T, String, String)> opcoes;
  final T valor;
  final ValueChanged<T> aoEscolher;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
    expandedInsets: EdgeInsets.zero,
    showSelectedIcon: false,
    style: SegmentedButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      // Escolha é verde: o tema do Material pintaria a escolhida de dourado.
      selectedBackgroundColor: KentronColors.primaryContainer,
      selectedForegroundColor: KentronColors.textPrimary,
      textStyle: const TextStyle(
        fontFamily: KentronType.sans,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
    segments: <ButtonSegment<T>>[
      for (final (opcao, chave, nome) in opcoes)
        ButtonSegment<T>(
          value: opcao,
          label: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(nome, key: Key(chave), maxLines: 1),
          ),
        ),
    ],
    selected: <T>{valor},
    onSelectionChanged: (escolha) => aoEscolher(escolha.first),
  );
}

/// O nome da tela na barra, **sempre inteiro**: quebra em duas linhas quando
/// precisa e só diminui quando nem assim cabe. Nunca termina em reticências.
///
/// Numa tela que é de uma música, o nome é o da música, e o [detalhe], embaixo,
/// diz o que se faz ali (“Estudo”).
class NomeDaTela extends StatelessWidget {
  const NomeDaTela(this.nome, {super.key, this.detalhe});

  final String nome;
  final String? detalhe;

  @override
  Widget build(BuildContext context) {
    // O mesmo teto que o `AppBar` do Material dá ao título.
    final letra = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.34);
    // O `Text` herda o que o estilo não diz, como o espaço entre letras. A medida
    // precisa da mesma herança, senão a palavra quebra no meio por 2 px.
    final herdado = DefaultTextStyle.of(context).style;
    final base = herdado.merge(KentronType.titleLg).copyWith(
      color: herdado.color,
    );
    // Com o detalhe, a letra do Palco: duas linhas de nome e uma de detalhe
    // somam os 56 px da barra.
    final estilo = detalhe == null
        ? base
        : base.copyWith(fontSize: 16, height: 1.25);
    return Semantics(
      header: true,
      // O leitor de tela diz o nome ao abrir. No iPhone e no Mac quem anuncia a
      // rota é o sistema, como no `AppBar`.
      namesRoute: switch (Theme.of(context).platform) {
        TargetPlatform.iOS || TargetPlatform.macOS => null,
        _ => true,
      },
      child: LayoutBuilder(
        builder: (context, limites) {
          final medida = TextPainter(
            text: TextSpan(text: nome, style: estilo),
            textScaler: letra,
            textDirection: Directionality.of(context),
          )..layout();
          // Uma palavra só não quebra no meio: a linha tem pelo menos a largura
          // da palavra mais longa, e o conjunto encolhe.
          final largura = math.max(
            limites.maxWidth,
            medida.minIntrinsicWidth.ceilToDouble(),
          );
          medida.dispose();
          // O `AppBar` não limita a altura do título: sem o teto, a terceira
          // linha sairia da barra.
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.min(limites.maxHeight, kToolbarHeight),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox(
                width: largura,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      nome,
                      style: estilo,
                      textScaler: letra,
                      softWrap: true,
                      overflow: TextOverflow.visible,
                    ),
                    if (detalhe case final texto?)
                      Text(
                        texto,
                        style: KentronType.labelSm,
                        textScaler: letra,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Uma ação da barra de topo. O [nome] é a dica do ícone e o texto no menu.
class AcaoDaBarra {
  const AcaoDaBarra({
    required this.chave,
    required this.icone,
    required this.nome,
    required this.fazer,
    this.fixa = false,
    this.recolhida = false,
    this.separada = false,
  });

  final Key chave;
  final IconData icone;
  final String nome;

  /// `null` desliga a ação, sem tirá-la do lugar.
  final VoidCallback? fazer;

  /// Fica na barra também no celular: a ação que mais se usa na tela.
  final bool fixa;

  /// Fica no menu também na tela larga: a que quase não se usa ou apaga.
  final bool recolhida;

  /// Vem depois de um traço no menu: a que apaga.
  final bool separada;
}

/// As ações da barra: ícones quando a tela é larga; no celular, o menu “Mais
/// opções”, com o nome escrito, e o espaço fica para o nome da tela.
List<Widget> acoesDaBarra(
  BuildContext context,
  List<AcaoDaBarra> acoes, {
  required Key chaveDoMenu,
}) {
  final larga = MediaQuery.sizeOf(context).width >= 600;
  bool naBarra(AcaoDaBarra a) => !a.recolhida && (larga || a.fixa);
  final noMenu = acoes.where((a) => !naBarra(a)).toList();
  return <Widget>[
    for (final a in acoes)
      if (naBarra(a))
        IconButton(
          key: a.chave,
          tooltip: a.nome,
          onPressed: a.fazer,
          icon: Icon(a.icone),
        ),
    if (noMenu.isNotEmpty)
      PopupMenuButton<VoidCallback>(
        key: chaveDoMenu,
        tooltip: CoreL10n.of(context).stageMore,
        onSelected: (fazer) => fazer(),
        itemBuilder: (_) => <PopupMenuEntry<VoidCallback>>[
          for (final a in noMenu) ...<PopupMenuEntry<VoidCallback>>[
            if (a.separada && a != noMenu.first) const PopupMenuDivider(),
            PopupMenuItem<VoidCallback>(
              key: a.chave,
              value: a.fazer,
              enabled: a.fazer != null,
              child: Row(
                children: <Widget>[
                  Icon(a.icone),
                  const SizedBox(width: 12),
                  Flexible(child: Text(a.nome)),
                ],
              ),
            ),
          ],
        ],
      ),
  ];
}

/// A ação da tela, sempre à vista: fica embaixo do que rola e acima do teclado.
/// Vai no fim de uma `Column`, depois de um `Expanded` — em
/// `bottomNavigationBar` o teclado a cobriria.
class KentronRodape extends StatelessWidget {
  const KentronRodape({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: KentronColors.surfaceContainerLow,
      border: Border(top: BorderSide(color: KentronColors.borderSubtle)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: child,
      ),
    ),
  );
}

/// Rótulo de seção: mono, caixa alta, espaçado — o "kicker" do design.
class KentronSectionTitle extends StatelessWidget {
  const KentronSectionTitle(this.titulo, {super.key, this.trailing});

  final String titulo;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              titulo,
              style: KentronType.labelSm.copyWith(
                letterSpacing: 1.4,
                color: KentronColors.outline,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Cartão padrão: superfície baixa, borda sutil, raio 10.
class KentronCard extends StatelessWidget {
  const KentronCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.destaque = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Borda esmeralda: o cartão de **ação principal** da tela.
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: destaque
              ? KentronColors.primaryContainer
              : KentronColors.borderSubtle,
        ),
      ),
      child: child,
    );
  }
}

/// Métrica: rótulo mono em caixa alta, valor em mono grande, detalhe opcional.
class KentronMetric extends StatelessWidget {
  const KentronMetric({
    super.key,
    required this.rotulo,
    required this.valor,
    this.detalhe,
    this.cor,
  });

  final String rotulo;
  final String valor;
  final String? detalhe;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // **Sem** `toUpperCase`: o rótulo é texto do ARB, e transformá-lo no
        // código quebra a tradução (o teste pegou 'fora do tom' × 'FORA DO TOM'
        // em 2026-12-10). O ar de "ficha" vem do mono e do espaçamento.
        Text(
          rotulo,
          style: KentronType.labelSm.copyWith(
            fontSize: 10,
            letterSpacing: 0.8,
            color: KentronColors.outline,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          valor,
          style: KentronType.notationMd.copyWith(
            color: cor ?? KentronColors.textPrimary,
          ),
        ),
        if (detalhe != null) ...<Widget>[
          const SizedBox(height: 2),
          Text(detalhe!, style: KentronType.labelSm.copyWith(fontSize: 10)),
        ],
      ],
    );
  }
}

/// O marco dos estados vazios: glifo em caixa, para a tela de primeiro uso não
/// ser um ícone solto no meio do nada.
class KentronEmptyMark extends StatelessWidget {
  const KentronEmptyMark({super.key, required this.icone});

  final IconData icone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: KentronColors.borderSubtle),
      ),
      alignment: Alignment.center,
      child: Icon(icone, size: 30, color: KentronColors.primary),
    );
  }
}

/// Etiqueta pequena: o que o motor lê, o estado de uma obra, o modo da tela.
/// Mono em caixa alta, borda sutil — a "ficha técnica" do design.
class KentronTag extends StatelessWidget {
  const KentronTag(this.texto, {super.key, this.destaque = false});

  final String texto;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final cor = destaque
        ? KentronColors.secondary
        : KentronColors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainer,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: destaque
              ? KentronColors.secondaryContainer
              : KentronColors.borderSubtle,
        ),
      ),
      child: Text(
        texto,
        style: KentronType.labelSm.copyWith(
          fontSize: 12,
          letterSpacing: 0,
          color: cor,
        ),
      ),
    );
  }
}

/// Um fluxo **em etapas**, não em rolagem: os passos no alto e o corpo da etapa.
/// Os botões vão no `bottomNavigationBar` da tela, em [BotoesDoFluxo].
///
/// O desenho vem do dono (2026-12-10): uma tela que precisa rolar para baixo
/// esconde o próximo passo. Cada etapa mostra **só o que ela resolve**.
class PassosDeFluxo extends StatelessWidget {
  const PassosDeFluxo({
    super.key,
    required this.rotulos,
    required this.atual,
    required this.child,
  });

  final List<String> rotulos;
  final int atual;
  final Widget child;

  @override
  Widget build(BuildContext context) => _NoMeio(
    child: Column(
      children: <Widget>[
        Semantics(
          container: true,
          excludeSemantics: true,
          label: '${atual + 1}/${rotulos.length} · ${rotulos[atual]}',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: <Widget>[
                for (var i = 0; i < rotulos.length; i++)
                  Expanded(
                    child: _Passo(
                      nome: rotulos[i],
                      feito: i <= atual,
                      agora: i == atual,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(child: child),
      ],
    ),
  );
}

/// Na tela larga o fluxo fica no meio: linha de 1.400 px não se lê.
class _NoMeio extends StatelessWidget {
  const _NoMeio({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: child,
    ),
  );
}

/// O pé de uma etapa: um botão cheio com o verbo dela e, no máximo, outra saída
/// ao lado, com menos peso. Voltar um passo é a seta da barra (E-016, F4.2).
///
/// Vai no `bottomNavigationBar`: assim o aviso do rodapé sobe em vez de cobrir o
/// botão. Fica acima do teclado.
class BotoesDoFluxo extends StatelessWidget {
  const BotoesDoFluxo({
    super.key,
    required this.verbo,
    required this.aoAvancar,
    this.outra,
  });

  final String verbo;

  /// `null` desabilita o botão: etapa incompleta não avança.
  final VoidCallback? aoAvancar;
  final Widget? outra;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: KentronRodape(
      child: _NoMeio(
        child: Row(
          spacing: 8,
          children: <Widget>[
            if (outra != null) Expanded(child: outra!),
            Expanded(
              child: FilledButton(
                key: const Key('fluxo-avancar'),
                onPressed: aoAvancar,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(verbo, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Um passo do fluxo: a barra cheia (feito ou atual) e o nome embaixo.
class _Passo extends StatelessWidget {
  const _Passo({required this.nome, required this.feito, required this.agora});

  final String nome;
  final bool feito;
  final bool agora;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: <Widget>[
      Container(
        height: 5,
        decoration: BoxDecoration(
          color: feito
              ? KentronColors.primary
              : KentronColors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          nome,
          style: KentronType.bodyMd.copyWith(
            fontSize: 13,
            fontWeight: agora ? FontWeight.w600 : FontWeight.w400,
            color: agora
                ? KentronColors.textPrimary
                : KentronColors.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );
}
