/// O que mudou entre duas versões de uma cifra, **em palavras** (E-016, F4.4):
/// “Tom de G para A”, “Refrão: 3 acordes trocados”. Quem lê não precisa conhecer
/// ChordPro.
///
/// Compara o conteúdo, não o texto: as partes casam pelo nome e pela letra, as
/// palavras casam entre si, e o acorde é o da palavra em que está.
library;

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/stage/cifra_editavel.dart';

/// Um par de linhas que mudou. Sem [antes], a linha é nova; sem [depois], saiu.
typedef LinhaMudada = ({LinhaEditavel? antes, LinhaEditavel? depois});

/// O que mudou em uma parte da música.
class MudancaDaParte {
  MudancaDaParte({this.antes, this.depois});

  /// A parte como era e como ficou. Sem [antes], é nova; sem [depois], saiu.
  final SecaoEditavel? antes;
  final SecaoEditavel? depois;

  bool mudouDeLugar = false;
  int trocados = 0;
  int novos = 0;
  int tirados = 0;
  int movidos = 0;
  int palavras = 0;
  int linhasNovas = 0;
  int linhasTiradas = 0;
  final List<LinhaMudada> linhas = <LinhaMudada>[];

  bool get mudouDeNome =>
      antes != null && depois != null && antes!.name != depois!.name;

  bool get vazia =>
      antes != null &&
      depois != null &&
      !mudouDeNome &&
      !mudouDeLugar &&
      linhas.isEmpty;
}

/// O que mudou na cifra inteira.
class MudancasDaCifra {
  const MudancasDaCifra(this.dados, this.partes, {required this.noTomNovo});

  /// `key`, `tempo`… com o valor de antes e o de depois.
  final Map<String, (String?, String?)> dados;
  final List<MudancaDaParte> partes;

  /// Os acordes todos andaram junto com o tom: não contam um por um.
  final bool noTomNovo;

  bool get vazia => dados.isEmpty && partes.isEmpty;
}

/// O que muda ao ir da cifra [antes] à [depois], as duas em ChordPro.
MudancasDaCifra mudancasDaCifra(String antes, String depois) {
  final a = CifraEditavel.parse(antes);
  final b = CifraEditavel.parse(depois);
  final dados = <String, (String?, String?)>{
    for (final chave in <String>{...a.metadata.keys, ...b.metadata.keys})
      if (a.metadata[chave] != b.metadata[chave])
        chave: (a.metadata[chave], b.metadata[chave]),
  };
  final pares = _casarPartes(a.sections, b.sections);
  final exatas = _comparar(pares, 0);
  final passo = _passoDoTom(dados['key']);
  if (passo == 0) return MudancasDaCifra(dados, exatas, noTomNovo: false);
  final noTom = _comparar(pares, passo);
  // Quem só corrigiu o nome do tom deixou os acordes onde estavam.
  final acompanhou = _acordesMudados(noTom) < _acordesMudados(exatas);
  return MudancasDaCifra(
    dados,
    acompanhou ? noTom : exatas,
    noTomNovo: acompanhou,
  );
}

int _acordesMudados(List<MudancaDaParte> partes) =>
    partes.fold(0, (soma, p) => soma + p.trocados);

final RegExp _nota = RegExp(r'^([A-G])([#b♯♭]?)');

int? _classe(String acorde) {
  final achado = _nota.firstMatch(acorde.trim());
  if (achado == null) return null;
  final base = const <String, int>{
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  }[achado.group(1)]!;
  return (base +
          switch (achado.group(2)) {
            '#' || '♯' => 1,
            'b' || '♭' => -1,
            _ => 0,
          }) %
      12;
}

int _passoDoTom((String?, String?)? tom) {
  final de = _classe(tom?.$1 ?? '');
  final para = _classe(tom?.$2 ?? '');
  return de == null || para == null ? 0 : (para - de) % 12;
}

/// `true` quando [depois] é [antes] andado [passo] semitons.
bool _mesmoAcorde(String antes, String depois, int passo) {
  if (passo == 0) return antes == depois;
  final a = antes.split('/');
  final d = depois.split('/');
  if (a.length != d.length) return false;
  for (var i = 0; i < a.length; i++) {
    final ca = _classe(a[i]);
    final cd = _classe(d[i]);
    if (ca == null || cd == null) {
      if (a[i] != d[i]) return false;
    } else if ((ca + passo) % 12 != cd ||
        a[i].replaceFirst(_nota, '') != d[i].replaceFirst(_nota, '')) {
      return false;
    }
  }
  return true;
}

typedef _Par = ({SecaoEditavel? antes, SecaoEditavel? depois, bool movida});

/// Quanto duas letras têm em comum, de 0 a 1.
double _letraEmComum(SecaoEditavel a, SecaoEditavel b) {
  List<String> palavras(SecaoEditavel s) => <String>[
    for (final p in palavrasComAcordes(s.lines))
      // A linha sem letra conta pelos acordes dela.
      p.texto.isEmpty
          ? p.acordes.map((x) => x.chord).join(' ')
          : p.texto.toLowerCase(),
  ];
  final de = palavras(a);
  final para = palavras(b);
  if (de.isEmpty && para.isEmpty) return 1;
  final sobra = List<String>.of(para);
  final comuns = de.where(sobra.remove).length;
  return 2 * comuns / (de.length + para.length);
}

List<_Par> _casarPartes(List<SecaoEditavel> a, List<SecaoEditavel> b) {
  double nota(int i, int j) {
    final comum = _letraEmComum(a[i], b[j]);
    if (a[i].name == b[j].name) return 1 + comum;
    return comum >= 0.5 ? comum : -1;
  }

  final n = a.length;
  final m = b.length;
  final notas = <List<double>>[
    for (var i = 0; i < n; i++) <double>[for (var j = 0; j < m; j++) nota(i, j)],
  ];
  final t = List<List<double>>.generate(
    n + 1,
    (_) => List<double>.filled(m + 1, 0),
  );
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      final casa = notas[i][j] + t[i + 1][j + 1];
      final pula = t[i + 1][j] > t[i][j + 1] ? t[i + 1][j] : t[i][j + 1];
      t[i][j] = casa > pula ? casa : pula;
    }
  }
  final doDepois = List<int>.filled(m, -1);
  final soltas = <int>[];
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    if (t[i][j] == notas[i][j] + t[i + 1][j + 1]) {
      doDepois[j++] = i++;
    } else if (t[i][j] == t[i + 1][j]) {
      soltas.add(i++);
    } else {
      j++;
    }
  }
  while (i < n) {
    soltas.add(i++);
  }
  final movidas = <int>{};
  for (var k = 0; k < m; k++) {
    if (doDepois[k] >= 0) continue;
    final mesma = soltas.where(
      (s) => a[s].name == b[k].name && _letraEmComum(a[s], b[k]) >= 0.5,
    );
    if (mesma.isEmpty) continue;
    doDepois[k] = mesma.first;
    soltas.remove(mesma.first);
    movidas.add(k);
  }
  return <_Par>[
    for (var k = 0; k < m; k++)
      (
        antes: doDepois[k] < 0 ? null : a[doDepois[k]],
        depois: b[k],
        movida: movidas.contains(k),
      ),
    for (final s in soltas) (antes: a[s], depois: null, movida: false),
  ];
}

List<MudancaDaParte> _comparar(List<_Par> pares, int passo) =>
    <MudancaDaParte>[
      for (final par in pares) _compararParte(par, passo),
    ].where((p) => !p.vazia).toList();

MudancaDaParte _compararParte(_Par par, int passo) {
  final m = MudancaDaParte(antes: par.antes, depois: par.depois)
    ..mudouDeLugar = par.movida;
  final velhas = par.antes?.lines ?? const <LinhaEditavel>[];
  final novas = par.depois?.lines ?? const <LinhaEditavel>[];
  if (par.antes == null || par.depois == null) {
    m.linhas.addAll(<LinhaMudada>[
      for (final l in velhas) (antes: l, depois: null),
      for (final l in novas) (antes: null, depois: l),
    ]);
    return m;
  }
  final a = palavrasComAcordes(velhas);
  final b = palavrasComAcordes(novas);
  final par2 = casarPalavras(a, b);
  final doDepois = List<int>.filled(b.length, -1);
  // De que linha antiga cada linha nova veio: a que lhe deu a primeira palavra.
  final origem = List<int>.filled(novas.length, -1);
  final viveu = List<bool>.filled(velhas.length, false);
  for (var i = 0; i < a.length; i++) {
    if (par2[i] < 0) continue;
    doDepois[par2[i]] = i;
    viveu[a[i].linha] = true;
    final linha = b[par2[i]].linha;
    if (origem[linha] < 0) origem[linha] = a[i].linha;
  }
  final tocadas = <int>{};
  final velhasTocadas = <int>{};

  for (var i = 0; i < a.length; i++) {
    if (par2[i] < 0) {
      if (viveu[a[i].linha]) {
        m.palavras++;
        m.tirados += a[i].acordes.length;
        velhasTocadas.add(a[i].linha);
      }
      continue;
    }
    final nova = b[par2[i]];
    final antesDe = m.trocados + m.novos + m.tirados + m.movidos + m.palavras;
    if (a[i].texto != nova.texto) m.palavras++;
    _compararAcordes(a[i], nova, passo, m);
    if (m.trocados + m.novos + m.tirados + m.movidos + m.palavras != antesDe) {
      tocadas.add(nova.linha);
    }
  }
  for (var j = 0; j < b.length; j++) {
    if (doDepois[j] >= 0 || origem[b[j].linha] < 0) continue;
    m.palavras++;
    m.novos += b[j].acordes.length;
    tocadas.add(b[j].linha);
  }

  final mostradas = <int>{};
  var proxima = 0;
  void sairamAte(int limite) {
    for (; proxima < limite; proxima++) {
      if (!viveu[proxima]) {
        m.linhasTiradas++;
        m.linhas.add((antes: velhas[proxima], depois: null));
      }
    }
  }

  for (var l = 0; l < novas.length; l++) {
    final de = origem[l];
    if (de < 0) {
      m.linhasNovas++;
      m.linhas.add((antes: null, depois: novas[l]));
      continue;
    }
    sairamAte(de);
    if (tocadas.contains(l) || velhasTocadas.contains(de)) {
      m.linhas.add((
        antes: mostradas.add(de) ? velhas[de] : null,
        depois: novas[l],
      ));
    }
  }
  sairamAte(velhas.length);
  return m;
}

void _compararAcordes(
  PalavraComAcordes antes,
  PalavraComAcordes depois,
  int passo,
  MudancaDaParte m,
) {
  final a = List<AcordeEditavel>.of(antes.acordes);
  final d = List<AcordeEditavel>.of(depois.acordes);
  int dentro(AcordeEditavel x, PalavraComAcordes p) => x.position - p.inicio;
  void casar(bool Function(AcordeEditavel, AcordeEditavel) serve, void Function()? conta) {
    for (final x in List<AcordeEditavel>.of(a)) {
      final y = d.where((y) => serve(x, y)).firstOrNull;
      if (y == null) continue;
      a.remove(x);
      d.remove(y);
      conta?.call();
    }
  }

  bool igual(AcordeEditavel x, AcordeEditavel y) =>
      _mesmoAcorde(x.chord, y.chord, passo) && x.articulacao == y.articulacao;
  // A palavra que mudou de tamanho leva o acorde: a posição só conta na mesma.
  casar(
    (x, y) =>
        igual(x, y) &&
        (antes.texto != depois.texto ||
            dentro(x, antes) == dentro(y, depois)),
    null,
  );
  casar(igual, () => m.movidos++);
  casar((_, _) => true, () => m.trocados++);
  m
    ..tirados += a.length
    ..novos += d.length;
}

/// As frases, da que mais importa no palco para a que menos importa.
List<String> frasesDasMudancas(CoreL10n l10n, MudancasDaCifra m) {
  String valor(String? v) => (v ?? '').isEmpty ? '—' : v!;
  final frases = <String>[];
  var nome = false;
  var outros = false;
  final chaves = m.dados.keys.toList();
  for (final chave in <String>[
    ...<String>['key', 'tempo', 'time', 'capo'].where(chaves.remove),
    ...chaves,
  ]) {
    final (de, para) = m.dados[chave]!;
    switch (chave) {
      case 'key':
        frases.add(l10n.mudancaTom(valor(de), valor(para)));
      case 'tempo':
        frases.add(l10n.mudancaAndamento(valor(de), valor(para)));
      case 'time':
        frases.add(l10n.mudancaCompasso(valor(de), valor(para)));
      case 'capo':
        frases.add(l10n.mudancaCapotraste(valor(de), valor(para)));
      case 'title' || 'artist':
        nome = true;
      default:
        outros = true;
    }
  }
  for (final p in m.partes) {
    frases.add(_fraseDaParte(l10n, p));
  }
  if (nome) frases.add(l10n.mudancaNome);
  if (outros) frases.add(l10n.mudancaOutrosDados);
  return frases;
}

String _fraseDaParte(CoreL10n l10n, MudancaDaParte p) {
  String nomeDe(SecaoEditavel s) => s.name ?? l10n.mudancaSemNome;
  final antes = p.antes;
  final depois = p.depois;
  if (antes == null) return l10n.mudancaParteNova(nomeDe(depois!));
  if (depois == null) return l10n.mudancaParteTirada(nomeDe(antes));
  final oQue = <String>[
    if (p.mudouDeLugar) l10n.mudancaParteMovida,
    if (p.trocados > 0) l10n.mudancaAcordesTrocados(p.trocados),
    if (p.novos > 0) l10n.mudancaAcordesNovos(p.novos),
    if (p.tirados > 0) l10n.mudancaAcordesTirados(p.tirados),
    if (p.movidos > 0) l10n.mudancaAcordesMovidos(p.movidos),
    if (p.palavras > 0) l10n.mudancaPalavras(p.palavras),
    if (p.linhasNovas > 0) l10n.mudancaLinhasNovas(p.linhasNovas),
    if (p.linhasTiradas > 0) l10n.mudancaLinhasTiradas(p.linhasTiradas),
  ].join(', ');
  if (p.mudouDeNome) {
    final nome = l10n.mudancaParteRenomeada(nomeDe(antes), nomeDe(depois));
    return oQue.isEmpty ? nome : '$nome: $oQue';
  }
  return l10n.mudancaNaParte(nomeDe(depois), oQue);
}
