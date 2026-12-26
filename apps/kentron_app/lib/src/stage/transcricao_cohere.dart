import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// O **Cohere Transcribe 2.0 Nano** (ADR-0072) — modelo ONNX int8 em `ort`.
///
/// **Experimental e em branch apartada (`opencode/adocao-cohere-asr`):** o
/// Whisper segue como padrão do app até os portões fecharem. Os pesos ficam em
/// `<raizDoApp>/cohere/nano` (fora do repositório); a origem de download dos
/// artefatos derivados ainda depende de decisão do dono (ADR-0072).
const List<String> idiomasDoCohere = <String>['pt', 'en', 'es'];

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
/// (ex.: refinamento de fronteira caiu nas âncoras CTC). `idioma` é `pt`, `en`
/// ou `es` — o mesmo conjunto do Whisper experimental. Falha alto quando falta
/// arquivo, o idioma não é oferecido ou a inferência/alinhamento falha.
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
