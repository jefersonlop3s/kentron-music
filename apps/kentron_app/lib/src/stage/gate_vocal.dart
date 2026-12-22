import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../rust/bridge.dart';
import 'biblioteca_dir.dart';
import 'perfil_vocal.dart';

/// O gate de presença vocal: a razão **vocal/mix** por quadro.
///
/// Medido em 2026-12-08: a 03 (instrumental) tem fração válida **0,005** e a
/// 06/07/09 (com voz) **0,44–0,52**; o `frases_vocais`/trim por banda piora as
/// 9 (29 → 41/42) e não separa a 03. A razão separa — e usa o `htdemucs_ft`
/// que o app já instala (`mixarStems` + o vocal), sem modelo novo.
///
/// A regra: um quadro é **válido** quando a voz separada tem RMS acima do piso
/// (2% do p95) **e** a razão vocal/mix passa de 0,25. Se menos de 10% dos
/// quadros forem válidos, a janela é instrumental — a transcrição não roda.

/// O que o gate devolve: a decisão e a fração de quadros válidos (para a UI e
/// para o teste).
class ResultadoGate {
  const ResultadoGate({
    required this.presente,
    required this.fracao,
    this.perfil,
  });

  final bool presente;
  final double fracao;

  /// Onde há voz **no tempo** — o transcritor decide por trecho com isto.
  final PerfilVocal? perfil;

  @override
  String toString() =>
      'ResultadoGate(presente: $presente, fracao: ${fracao.toStringAsFixed(3)})';
}

/// Erro do gate: WAV que não é PCM 16-bit, taxa/canais divergentes ou arquivo
/// ilegível. Falha em voz alta; a tela mostra o motivo.
class GateVocalErro implements Exception {
  const GateVocalErro(this.mensagem);
  final String mensagem;

  @override
  String toString() => mensagem;
}

/// Avalia o **Stems** já separado: renderiza o mixdown (o mesmo do Estudo) e
/// compara com o vocal. É o caminho do app — o ft já instalado.
Future<ResultadoGate> avaliarVozDoStems(
  Stems stems,
  String caminhoAudio,
) async {
  final mix = await mixarStems(
    baseDir: bibliotecaDir(),
    caminhoAudio: caminhoAudio,
    canais: <CanalDeMix>[
      CanalDeMix(caminho: stems.bateria, ganho: 1),
      CanalDeMix(caminho: stems.baixo, ganho: 1),
      CanalDeMix(caminho: stems.outros, ganho: 1),
      CanalDeMix(caminho: stems.voz, ganho: 1),
      CanalDeMix(caminho: stems.guitarra, ganho: 1),
      CanalDeMix(caminho: stems.piano, ganho: 1),
    ],
  );
  return vocalPresente(vocal: stems.voz, mix: mix);
}

/// A regra pura: lê o vocal e o mix (PCM 16-bit) e decide.
///
/// [limiar] é a fração mínima de quadros válidos (0,1 medido). O piso é 2% do
/// p95 da voz, para não contar o vazamento baixo do separador.
ResultadoGate vocalPresente({
  required String vocal,
  required String mix,
  double limiar = 0.1,
}) {
  final v = _Wav16.ler(vocal);
  final m = _Wav16.ler(mix);
  if (v.taxa != m.taxa) {
    throw GateVocalErro(
      'vocal e mix com taxas diferentes: ${v.taxa} Hz × ${m.taxa} Hz',
    );
  }
  final quadros = min(v.quadros, m.quadros);
  final janela = max(1, (0.05 * v.taxa).round());
  final salto = max(1, (0.01 * v.taxa).round());
  if (quadros < janela) {
    return const ResultadoGate(presente: false, fracao: 0);
  }
  final rv = <double>[];
  final rm = <double>[];
  for (var inicio = 0; inicio + janela <= quadros; inicio += salto) {
    var sv = 0.0;
    var sm = 0.0;
    for (var q = inicio; q < inicio + janela; q++) {
      final a = v.amostraMedia(q);
      final b = m.amostraMedia(q);
      sv += a * a;
      sm += b * b;
    }
    rv.add(sqrt(sv / janela));
    rm.add(sqrt(sm / janela));
  }
  if (rv.isEmpty) return const ResultadoGate(presente: false, fracao: 0);
  final ordenado = List<double>.from(rv)..sort();
  final p95 = ordenado[(0.95 * (ordenado.length - 1)).floor()];
  final piso = max(1e-4, 0.02 * p95);
  var validos = 0;
  final valido = List<bool>.filled(rv.length, false);
  for (var i = 0; i < rv.length; i++) {
    if (rv[i] > piso && rv[i] / (rm[i] + 1e-9) > 0.25) {
      validos++;
      valido[i] = true;
    }
  }
  final fracao = validos / rv.length;
  return ResultadoGate(
    presente: fracao >= limiar,
    fracao: fracao,
    perfil: perfilDeQuadros(
      valido: valido,
      saltoMs: (1000 * salto / v.taxa).round().clamp(1, 1000000),
    ),
  );
}

/// Agrupa os quadros válidos (um por [saltoMs]) em intervalos de 500 ms: a
/// fração de quadros com voz em cada um. Função pura — é o que o teste prova.
PerfilVocal perfilDeQuadros({
  required List<bool> valido,
  required int saltoMs,
  int passoMs = 500,
}) {
  final porPasso = max(1, passoMs ~/ saltoMs);
  final fracoes = <double>[];
  for (var i = 0; i < valido.length; i += porPasso) {
    final fim = min(valido.length, i + porPasso);
    var n = 0;
    for (var k = i; k < fim; k++) {
      if (valido[k]) n++;
    }
    fracoes.add(n / (fim - i));
  }
  return PerfilVocal(passoMs: porPasso * saltoMs, fracoes: fracoes);
}

/// Leitor mínimo de WAV **PCM 16-bit** (o formato dos stems e do mixdown).
///
/// Não usa `dart:ffi`; o app já escreve/lê esses WAVs no núcleo. O leitor
/// percorre os chunks `fmt ` e `data` e devolve as amostras por canal.
class _Wav16 {
  _Wav16._({
    required this.taxa,
    required this.canais,
    required this.quadros,
    required Uint8List bytes,
    required int inicio,
  }) : _bd = ByteData.sublistView(bytes),
       _inicio = inicio;

  final int taxa;
  final int canais;
  final int quadros;
  final ByteData _bd;
  final int _inicio;

  double amostraMedia(int quadro) {
    var soma = 0;
    final base = _inicio + quadro * canais * 2;
    for (var c = 0; c < canais; c++) {
      soma += _bd.getInt16(base + c * 2, Endian.little);
    }
    return soma / canais;
  }

  static _Wav16 ler(String caminho) {
    final File arquivo = File(caminho);
    if (!arquivo.existsSync()) {
      throw GateVocalErro('WAV não encontrado: $caminho');
    }
    final bytes = arquivo.readAsBytesSync();
    if (bytes.length < 44) {
      throw GateVocalErro('WAV curto demais: $caminho');
    }
    final bd = ByteData.sublistView(bytes);
    if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(bytes.sublist(8, 12)) != 'WAVE') {
      throw GateVocalErro('não é WAV: $caminho');
    }
    int? taxa;
    int? canais;
    int? bits;
    int? inicio;
    int? tamanho;
    var off = 12;
    while (off + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(off, off + 4));
      final tam = bd.getUint32(off + 4, Endian.little);
      final corpo = off + 8;
      if (id == 'fmt ') {
        if (corpo + 16 > bytes.length) {
          throw GateVocalErro('fmt incompleto: $caminho');
        }
        final formato = bd.getUint16(corpo, Endian.little);
        if (formato != 1) {
          throw GateVocalErro('WAV não é PCM (formato $formato): $caminho');
        }
        canais = bd.getUint16(corpo + 2, Endian.little);
        taxa = bd.getUint32(corpo + 4, Endian.little);
        bits = bd.getUint16(corpo + 14, Endian.little);
      } else if (id == 'data') {
        inicio = corpo;
        tamanho = min(tam, bytes.length - corpo);
      }
      off = corpo + tam + (tam & 1);
      if (tam == 0) break;
    }
    if (taxa == null ||
        canais == null ||
        bits == null ||
        inicio == null ||
        tamanho == null) {
      throw GateVocalErro('WAV sem fmt/data: $caminho');
    }
    if (bits != 16) {
      throw GateVocalErro('$caminho: $bits bits por amostra; esperado 16');
    }
    final quadros = tamanho ~/ (2 * canais);
    return _Wav16._(
      taxa: taxa,
      canais: canais,
      quadros: quadros,
      bytes: bytes,
      inicio: inicio,
    );
  }
}
