//! A fiação de `gerarCifraDaGravacaoDaObra` (ADR-0040 (h)): qual caminho decide
//! "sem gravação", "sem análise" e "gerou", com a raiz da biblioteca e a análise
//! da gravação certas — sem tocar ponte nem pasta real do usuário.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/library_page.dart';

import 'suporte/resultado_da_cifra.dart';

GravacaoDaVersao _gravacao({String hash = 'abc123'}) => GravacaoDaVersao(
  caminho: '/tmp/gravacao.wav',
  hash: hash,
  rotulo: 'ao vivo',
  existe: true,
);

ResumoAnalise _resumo() => const ResumoAnalise(
  duracaoS: 180,
  taxa: 44100,
  afinacaoCents: 0,
  bpm: 76,
  compasso: CompassoResumo(
    alternativas: <String>[],
    margem: 0,
    confianca: 0,
    margemDobra: 0,
    inicioS: 0,
    batidas: 4,
    nomeSugerido: '4/4',
    compassoS: 3.1,
    confiavel: true,
    avisoDeNivel: null,
  ),
  tonalidade: TonalidadeResumo(
    nome: 'G',
    segundaNome: null,
    correlacao: 0.9,
    margem: 0.4,
    fragil: false,
  ),
  consenso: true,
  tercaCobertura: 0.7,
  abstencoes: <AbstencaoResumo>[],
  acordes: <TrechoAcorde>[],
  secoes: <SecaoAnalise>[],
  dynamics: DynamicsResumo(lufs: -14, lraLu: 6, picoDbfs: -1),
  baixo: <BaixoTrecho>[],
  linhaBaixo: <NotaLinhaBaixo>[],
  textura: <TexturaTrechoResumo>[],
  motor: 'motor de teste',
  hashEntrada: 'abc123',
  metadados: <String, String>{},
);

void main() {
  late Directory raiz;

  setUp(() {
    raiz = Directory.systemTemp.createTempSync('kentron-gerar-cifra-');
    definirBibliotecaDirParaTeste(raiz.path);
  });

  tearDown(() {
    definirBibliotecaDirParaTeste(null);
    if (raiz.existsSync()) raiz.deleteSync(recursive: true);
  });

  test('sem gravação vinculada não lê análise nem tenta salvar', () async {
    var leuAnalise = false;
    var salvou = false;
    final saida = await gerarCifraDaGravacaoDaObra(
      'obra',
      lerGravacao: (_) async => null,
      lerAnaliseSalva: ({required String baseDir, required String hash}) async {
        leuAnalise = true;
        return null;
      },
      salvarCifra:
          ({
            required String baseDir,
            required String id,
            required ResumoAnalise resumo,
          }) async {
            salvou = true;
            return resultadoDaPrimeira(id);
          },
    );
    expect(saida.resultado, isNull);
    expect(saida.motivo, SemCifraDaGravacao.semGravacao);
    expect(leuAnalise, isFalse);
    expect(salvou, isFalse);
  });

  test('com gravação mas sem análise para no motivo semAnalise', () async {
    final hashes = <String>[];
    var salvou = false;
    final saida = await gerarCifraDaGravacaoDaObra(
      'obra',
      lerGravacao: (id) async {
        expect(id, 'obra');
        return _gravacao(hash: 'hash-da-gravacao');
      },
      lerAnaliseSalva: ({required String baseDir, required String hash}) async {
        expect(baseDir, raiz.path);
        hashes.add(hash);
        return null;
      },
      salvarCifra:
          ({
            required String baseDir,
            required String id,
            required ResumoAnalise resumo,
          }) async {
            salvou = true;
            return resultadoDaPrimeira(id);
          },
    );
    expect(hashes, <String>['hash-da-gravacao']);
    expect(saida.resultado, isNull);
    expect(saida.motivo, SemCifraDaGravacao.semAnalise);
    expect(salvou, isFalse);
  });

  test(
    'com gravação e análise gera a cifra na raiz e devolve o resultado',
    () async {
      final analise = _resumo();
      final chamadas = <String>[];
      final esperado = resultadoDaPrimeira('obra');
      final saida = await gerarCifraDaGravacaoDaObra(
        'obra',
        lerGravacao: (id) async {
          chamadas.add('lerGravacao:$id');
          return _gravacao(hash: 'hash-da-gravacao');
        },
        lerAnaliseSalva:
            ({required String baseDir, required String hash}) async {
              chamadas.add('lerAnalise:$baseDir:$hash');
              return AnaliseSalva(
                resumo: analise,
                caminhoAudio: '/tmp/gravacao.wav',
                hashEntrada: 'hash-da-gravacao',
                valida: true,
              );
            },
        salvarCifra:
            ({
              required String baseDir,
              required String id,
              required ResumoAnalise resumo,
            }) async {
              chamadas.add('salvar:$baseDir:$id');
              expect(resumo, same(analise));
              return esperado;
            },
      );
      expect(saida.resultado, same(esperado));
      expect(saida.motivo, isNull);
      expect(chamadas, <String>[
        'lerGravacao:obra',
        'lerAnalise:${raiz.path}:hash-da-gravacao',
        'salvar:${raiz.path}:obra',
      ]);
    },
  );
}
