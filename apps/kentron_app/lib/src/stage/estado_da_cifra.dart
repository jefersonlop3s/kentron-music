/// O estado declarado da cifra no ChordPro (`{cifra_estado: ...}`).
///
/// O músico pode avançar da etapa **Cifra** sem confirmar: a cifra fica
/// **em revisão** na biblioteca e viaja com essa marca para a banda. A marca
/// vive no próprio texto canônico (uma diretiva ChordPro), então qualquer
/// aparelho que leia a mesma cifra mostra o mesmo estado.
library;

/// Valor de `{cifra_estado:}` quando a cifra foi aceita só para continuar.
const String cifraEmRevisaoValor = 'em_revisao';

final RegExp _linhaDoEstado = RegExp(
  r'^\s*\{cifra_estado\s*:[^}]*\}\s*$',
  multiLine: true,
);

/// `true` quando o ChordPro carrega a marca de cifra em revisão.
bool textoDaCifraEmRevisao(String chordpro) =>
    RegExp(
      r'^\s*\{cifra_estado\s*:\s*em_revisao\s*\}\s*$',
      multiLine: true,
    ).hasMatch(chordpro);

/// Devolve o ChordPro com a marca de revisão **ligada ou desligada**.
///
/// A diretiva é removida antes de ser (re)inserida no topo, para não duplicar
/// nem deixar duas marcas contraditórias. Sem `emRevisao`, o texto fica como
/// estava, menos qualquer marca antiga.
String definirEstadoDaCifra(String chordpro, {required bool emRevisao}) {
  final linhas = chordpro.split('\n');
  final semMarca = linhas
      .where((linha) => !_linhaDoEstado.hasMatch(linha))
      .toList(growable: false);
  if (!emRevisao) return semMarca.join('\n');
  return '{cifra_estado: $cifraEmRevisaoValor}\n${semMarca.join('\n')}';
}
