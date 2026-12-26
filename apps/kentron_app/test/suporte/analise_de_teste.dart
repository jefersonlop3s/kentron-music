import 'package:kentron_app/src/rust/bridge.dart';

/// Uma análise de mentira: 4/4 a 120 BPM (compasso de 2 s), com o que o teste
/// quiser em cima.
ResumoAnalise analiseDeTeste({
  List<NotaLinhaBaixo> linhaBaixo = const <NotaLinhaBaixo>[],
  List<TrechoAcorde> acordes = const <TrechoAcorde>[],
  List<SecaoAnalise> secoes = const <SecaoAnalise>[],
  int batidas = 4,
  double compassoS = 2,
  double inicioS = 0,
  bool confiavel = true,
}) => ResumoAnalise(
  duracaoS: 60,
  taxa: 44100,
  afinacaoCents: 0,
  bpm: 120,
  compasso: CompassoResumo(
    batidas: batidas,
    nomeSugerido: confiavel ? '$batidas/4' : null,
    compassoS: compassoS,
    inicioS: inicioS,
    confiavel: confiavel,
    alternativas: const <String>[],
    margem: .2,
    confianca: .6,
    margemDobra: .2,
  ),
  tonalidade: const TonalidadeResumo(
    nome: 'G',
    segundaNome: 'Em',
    correlacao: .9,
    margem: .2,
    fragil: false,
  ),
  consenso: true,
  abstencoes: const <AbstencaoResumo>[],
  tercaCobertura: .7,
  acordes: acordes,
  secoes: secoes,
  dynamics: const DynamicsResumo(lufs: -14, lraLu: 6, picoDbfs: -1),
  baixo: const <BaixoTrecho>[],
  linhaBaixo: linhaBaixo,
  textura: const <TexturaTrechoResumo>[],
  motor: 'mir_engine 0.1.0',
  hashEntrada: 'a' * 64,
  metadados: const <String, String>{},
);

NotaLinhaBaixo notaDoBaixo(double inicio, double fim, String nota) =>
    NotaLinhaBaixo(
      inicioS: inicio,
      fimS: fim,
      midi: 40,
      nota: nota,
      confianca: .9,
      sustentacao: .6,
    );
