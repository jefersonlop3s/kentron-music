import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// O **Cohere Transcribe 2.0 Nano** (ADR-0072) — modelo ONNX int8 em `ort`.
///
/// **Experimental e em branch apartada (`opencode/adocao-cohere-asr`):** o
/// Whisper segue como reserva até os portões fecharem. Os pesos ficam em
/// `<raizDoApp>/cohere/nano` (fora do repositório), baixados do repositório
/// público `jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx` (revisão
/// pinada, Apache-2.0) e conferidos por sha256 antes de instalar.
const List<String> idiomasDoCohere = <String>['pt', 'en', 'es', 'auto'];

/// Pasta canônica do conjunto ONNX int8 do Cohere Nano na pasta de dados.
String pastaDoModeloCohere() => '${raizDoApp()}/cohere/nano';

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
