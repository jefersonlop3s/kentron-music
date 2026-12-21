/// O aviso depois de gravar uma cifra (ADR-0040, fatia 3): diz o que a gravação
/// fez e, quando dá, oferece **um toque** para desfazer.
///
/// Quem decide é o [ResultadoDaCifra] que o escritor da ponte devolve, e **só ele**:
/// a tela não adivinha pelo que a lista da biblioteca dizia antes. Assim a mensagem
/// "a cifra foi salva" deixa de ser dita quando a cifra gerada ficou guardada ao
/// lado da do músico.
library;

import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/enviar_a_banda.dart';
import 'package:material_ui/material_ui.dart';

/// O que a gravação fez com a cifra da obra.
enum SituacaoDaGravacao {
  /// A obra não tinha cifra: esta é a primeira. Não há o que desfazer.
  primeira,

  /// A cifra nova passou a ser a em uso e a de antes **ficou guardada**: o toque
  /// volta a ela.
  trocada,

  /// A cifra ficou **guardada ao lado**, e a que o músico usa continua em uso (a
  /// gerada nunca troca trabalho humano): o toque passa a usar a guardada.
  aoLado,

  /// O texto já era a cifra em uso: nada mudou.
  jaEmUso,

  /// A obra não tinha cifra e o texto também não tem: só os dados mudaram.
  semCifra,
}

/// A situação e a revisão a que o toque leva ([alvo], vazio quando não há toque).
class AvisoDaCifra {
  const AvisoDaCifra(this.situacao, [this.alvo]);

  final SituacaoDaGravacao situacao;
  final String? alvo;

  @override
  bool operator ==(Object other) =>
      other is AvisoDaCifra && other.situacao == situacao && other.alvo == alvo;

  @override
  int get hashCode => Object.hash(situacao, alvo);

  @override
  String toString() => 'AvisoDaCifra($situacao, $alvo)';
}

/// Traduz o resultado de uma gravação no que a tela diz.
///
/// A ordem das perguntas importa: sem cifra não há revisão a avisar; uma revisão
/// que **não** ficou em uso é a que está ao lado; só então se olha se havia uma
/// anterior a que voltar.
AvisoDaCifra avisoDaGravacao(ResultadoDaCifra resultado) {
  if (resultado.efeito == EfeitoDaGravacao.semCifra) {
    return const AvisoDaCifra(SituacaoDaGravacao.semCifra);
  }
  if (!resultado.emUso) {
    return AvisoDaCifra(SituacaoDaGravacao.aoLado, resultado.rev);
  }
  final anterior = resultado.revAnterior;
  if (anterior != null) {
    return AvisoDaCifra(SituacaoDaGravacao.trocada, anterior);
  }
  if (resultado.efeito == EfeitoDaGravacao.repetida) {
    return const AvisoDaCifra(SituacaoDaGravacao.jaEmUso);
  }
  return const AvisoDaCifra(SituacaoDaGravacao.primeira);
}

/// A função que move a revisão em uso; injetável para o teste não ir à ponte.
typedef UsarRevisaoDaCifra =
    Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
      required String rev,
    });

/// Diz, no rodapé, o que a gravação de [resultado] fez com a cifra de [id], com o
/// toque que a desfaz. **Devolve `true` quando disse algo**; nos casos `primeira` e
/// `semCifra` devolve `false` e quem chamou diz o que sempre disse ("importada",
/// "dados salvos"), porque ali não há nada a desfazer.
///
/// [aoMudar] roda depois de um toque que moveu a revisão em uso (a tela recarrega
/// a lista); pode chegar depois de a tela ter fechado, então quem o passa confere
/// se ainda está montada.
///
/// **A oferta de enviar à banda segue a revisão em uso** (ADR-0040, fatia 4): quando
/// o aparelho está numa banda e a cifra que acabou de gravar passou a ser a em uso
/// (`trocada`), a barra leva o botão "Enviar à banda"; quando ela ficou ao lado, não
/// há o que oferecer, e a oferta vem no toque que a passa a usar.
bool mostrarAvisoDaGravacao(
  BuildContext context, {
  required ResultadoDaCifra resultado,
  required String id,
  required String titulo,
  Future<void> Function()? aoMudar,
  UsarRevisaoDaCifra usar = usarRevisaoDaCifra,
}) {
  final aviso = avisoDaGravacao(resultado);

  // O toque pode vir depois de a tela que avisou ter fechado: o que ele precisa
  // já está na mão.
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  final diretorio = bibliotecaDir();
  final alvo = aviso.alvo;
  final banda = BandaScope.leitura(context);
  final bandas = banda is BandasDaTela ? banda : null;
  final cifras = banda?.cifras;
  final dialogo = Navigator.of(context, rootNavigator: true).context;

  final String frase;
  final String? rotuloDoToque;
  final String fraseDoToque;
  switch (aviso.situacao) {
    case SituacaoDaGravacao.trocada:
      frase = l10n.revisaoAvisoTrocada(titulo);
      rotuloDoToque = l10n.revisaoAcaoVoltar;
      fraseDoToque = l10n.revisaoVoltouParaAnterior;
    case SituacaoDaGravacao.aoLado:
      frase = l10n.revisaoAvisoAoLado(titulo);
      rotuloDoToque = l10n.revisaoAcaoUsarGerada;
      fraseDoToque = l10n.revisaoUsandoGerada;
    case SituacaoDaGravacao.jaEmUso:
      frase = l10n.revisaoAvisoJaEmUso(titulo);
      rotuloDoToque = null;
      fraseDoToque = '';
    case SituacaoDaGravacao.primeira || SituacaoDaGravacao.semCifra:
      return false;
  }

  // Só a troca deixa uma cifra **nova** em uso; a repetida e a ao lado não.
  final oferecer =
      cifras != null && aviso.situacao == SituacaoDaGravacao.trocada;

  mensageiro.showSnackBar(
    SnackBar(
      content: oferecer
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(frase),
                botaoDaOfertaDeEnvio(
                  mensageiro: mensageiro,
                  l10n: l10n,
                  cifras: cifras,
                  id: id,
                  bandas: bandas,
                  dialogo: dialogo,
                ),
              ],
            )
          : Text(frase),
      duration: const Duration(seconds: 10),
      // Uma barra com botão **fica** até alguém tocar; este é um aviso que se vai
      // sozinho, e o que ele guardou continua no histórico.
      persist: false,
      action: alvo == null || rotuloDoToque == null
          ? null
          : SnackBarAction(
              label: rotuloDoToque,
              onPressed: () async {
                try {
                  await usar(baseDir: diretorio, id: id, rev: alvo);
                  await aoMudar?.call();
                  // Passar a usar a gerada deixa uma cifra nova em uso: a oferta
                  // vem aqui (voltar à anterior não é cifra nova para a banda).
                  if (cifras != null &&
                      aviso.situacao == SituacaoDaGravacao.aoLado) {
                    mensageiro.showSnackBar(
                      SnackBar(
                        content: Text(fraseDoToque),
                        duration: const Duration(seconds: 10),
                        persist: false,
                        action: SnackBarAction(
                          key: const Key('oferta-enviar-a-banda'),
                          label: l10n.bandaEnviarCifra,
                          onPressed: () => unawaited(
                            enviarObraSemContexto(mensageiro, l10n, cifras, id),
                          ),
                        ),
                      ),
                    );
                  } else {
                    mensageiro.showSnackBar(
                      SnackBar(content: Text(fraseDoToque)),
                    );
                  }
                } on Object catch (erro) {
                  mensageiro.showSnackBar(
                    SnackBar(content: Text(l10n.comumErro('$erro'))),
                  );
                }
              },
            ),
    ),
  );
  return true;
}
