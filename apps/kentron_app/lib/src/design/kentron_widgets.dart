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

/// A barra de topo do produto: marca, o **destino atual** em mono e as ações.
///
/// Substitui o `AppBar(title: Text('Kentron'))` que cada tela repetia. O
/// subtítulo é o `/ destino` da prévia — em mono, discreto, elidido.
class KentronAppBar extends StatelessWidget implements PreferredSizeWidget {
  const KentronAppBar({super.key, this.subtitle, this.actions});

  final String? subtitle;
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
                  if (navigator.canPop()) {
                    return IconButton(
                      tooltip: CoreL10n.of(context).comumVoltar,
                      onPressed: () => navigator.pop(),
                      icon: const Icon(Icons.arrow_back),
                    );
                  }
                  final temMenu = Scaffold.of(context).hasDrawer;
                  if (!temMenu) {
                    return const SizedBox(width: 12);
                  }
                  // `DrawerButton` é o botão padrão do Material (e é o tipo que
                  // os testes e a acessibilidade esperam); desenhá-lo à mão dava
                  // um ícone parecido e nenhum `DrawerButton`.
                  return const DrawerButton();
                },
              ),
              // Em tela estreita, a marca vira o glifo (sem o nome): com as
              // ações do produto a barra não cabe (medido em 390 px, 2026-12-12).
              KentronLogo(
                compact: MediaQuery.sizeOf(context).width < 430,
              ),
              // Em tela estreita (telefone) a marca + as ações já ocupam a
              // barra: o destino entra só quando há largura para ele. Sem isso
              // ele sai truncado ("/ Bibliot…", visto no retrato de 2026-12-10).
              if (subtitle != null &&
                  MediaQuery.sizeOf(context).width >= 430) ...<Widget>[
                const SizedBox(width: 10),
                // A barra é **decorativa** e separada do texto: assim o nome da
                // tela continua sendo um texto próprio (o teste de widget o
                // procura inteiro, e a pessoa também lê melhor).
                const Text('/', style: KentronType.labelSm),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    subtitle!,
                    style: KentronType.labelSm,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                  ),
                ),
              ] else
                const Spacer(),
              ...?actions,
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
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
          fontSize: 10,
          letterSpacing: 0.6,
          color: cor,
        ),
      ),
    );
  }
}

/// Um fluxo **em etapas**, não em rolagem: cabeçalho com os passos, corpo da
/// etapa e rodapé com voltar/continuar.
///
/// O desenho vem do dono (2026-12-10): uma tela que precisa rolar para baixo
/// esconde o próximo passo. Cada etapa mostra **só o que ela resolve**, e a
/// seguinte só abre com a anterior concluída (`podeAvancar`).
class PassosDeFluxo extends StatelessWidget {
  const PassosDeFluxo({
    super.key,
    required this.rotulos,
    required this.atual,
    required this.child,
    this.podeAvancar = true,
    this.aoVoltar,
    this.aoAvancar,
    this.rotuloAvancar,
  });

  final List<String> rotulos;
  final int atual;
  final Widget child;

  /// `false` desabilita o Continuar: etapa incompleta não avança.
  final bool podeAvancar;
  final VoidCallback? aoVoltar;
  final VoidCallback? aoAvancar;
  final String? rotuloAvancar;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: <Widget>[
              for (var i = 0; i < rotulos.length; i++) ...<Widget>[
                _Marca(indice: i, atual: atual),
                if (i < rotulos.length - 1)
                  Expanded(
                    child: Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      color: i < atual
                          ? KentronColors.primaryContainer
                          : KentronColors.borderSubtle,
                    ),
                  ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${atual + 1}/${rotulos.length} · ${rotulos[atual]}',
              style: KentronType.labelSm.copyWith(letterSpacing: 1.2),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Expanded(child: child),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: <Widget>[
                if (aoVoltar != null)
                  TextButton(
                    onPressed: aoVoltar,
                    child: Text(
                      MaterialLocalizations.of(context).backButtonTooltip,
                    ),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: podeAvancar ? aoAvancar : null,
                  child: Text(rotuloAvancar ?? '›'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A bolinha de um passo: cheia (concluído/atual) ou vazia (futuro).
class _Marca extends StatelessWidget {
  const _Marca({required this.indice, required this.atual});

  final int indice;
  final int atual;

  @override
  Widget build(BuildContext context) {
    final feito = indice < atual;
    final agora = indice == atual;
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: feito || agora
            ? KentronColors.primaryContainer
            : KentronColors.surfaceContainer,
        border: Border.all(
          color: agora ? KentronColors.secondary : KentronColors.borderSubtle,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        feito ? '✓' : '${indice + 1}',
        style: KentronType.labelSm.copyWith(fontSize: 10),
      ),
    );
  }
}
