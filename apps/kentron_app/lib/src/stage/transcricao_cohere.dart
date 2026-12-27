import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// O **Cohere Transcribe 2.0** (ADR-0072) — Nano 450M (desktop/mobile) e 2B
/// (opcional desktop) em ONNX int8 via `ort`.
///
/// **Experimental e em branch apartada (`opencode/adocao-cohere-asr`):** o
/// Whisper segue como reserva até os portões fecharem. O Nano fica em
/// `<raizDoApp>/cohere/nano` (`kentron-cohere-transcribe-2.0-nano-onnx`) e o
/// 2B em `<raizDoApp>/cohere/2b` (`kentron-cohere-transcribe-2.0-onnx`), ambos
/// de repositórios públicos próprios, revisão pinada, Apache-2.0, com sha256
/// conferido antes de instalar.
const List<String> idiomasDoCohere = <String>['pt', 'en', 'es', 'auto'];

/// Pasta canônica do conjunto ONNX int8 do Cohere Nano na pasta de dados.
String pastaDoModeloCohere() => '${raizDoApp()}/cohere/nano';

/// Pasta canônica do conjunto ONNX int8 do Cohere 2B (desktop).
String pastaDoModeloCohere2B() => '${raizDoApp()}/cohere/2b';

/// `true` quando os sete arquivos do conjunto estão na pasta do modelo.
Future<bool> modeloCohereNanoPronto() =>
    cohereNanoPronto(raiz: raizDoApp());

/// Os arquivos do conjunto Cohere Nano que faltam na pasta de dados.
Future<List<String>> arquivosDoCohereNanoFaltando() =>
    cohereNanoFaltando(raiz: raizDoApp());

/// Transcreve o áudio com o Cohere Nano local.
///
/// Devolve texto, palavras com início/fim em segundos e os avisos do alinhador
/// (ex.: refinamento de fronteira caiu nas âncoras CTC). `idioma` é `pt`, `en`,
/// `es` ou `auto` (detecção pelo prompt oficial `<|unklang|>`). Falha alto
/// quando falta arquivo, o idioma não é oferecido ou a inferência/alinhamento
/// falha.
Future<({String texto, List<PalavraTempo> palavras, List<String> avisos})>
transcreverComCohere(String caminhoAudio, {String idioma = 'pt'}) async {
  final resultado = await transcreverCohere(
    raiz: raizDoApp(),
    audio: caminhoAudio,
    idioma: idioma,
  );
  return (
    texto: resultado.texto,
    palavras: resultado.palavras,
    avisos: resultado.avisos,
  );
}

/// Transcreve o áudio com o **Cohere Transcribe 2.0 (2B)** local (opcional
/// desktop). Mesmo contrato do Nano: texto, palavras com tempo e avisos.
Future<({String texto, List<PalavraTempo> palavras, List<String> avisos})>
transcreverComCohere2B(
  String caminhoAudio, {
  String idioma = 'auto',
}) async {
  final resultado = await transcreverCohere2B(
    raiz: raizDoApp(),
    audio: caminhoAudio,
    idioma: idioma,
  );
  return (
    texto: resultado.texto,
    palavras: resultado.palavras,
    avisos: resultado.avisos,
  );
}
