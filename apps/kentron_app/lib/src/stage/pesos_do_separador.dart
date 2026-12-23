import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// O peso do separador: estado, download com retomada e instalação (ADR-0027).
///
/// O **download** é do app (Dart), porque precisa de progresso e de retomada; a
/// **conferência** é da ponte (Rust), que já usa o mesmo sha256 antes de
/// separar. O app nunca decide que um arquivo é o modelo: ele baixa, e o Rust
/// recusa o que não confere.
///
/// Regras medidas na origem (2026-12-01) e que este código respeita:
/// - a URL `resolve` responde **302** para uma URL **assinada** — nunca é
///   cacheada; cada tentativa recomeça por ela;
/// - o destino aceita **`Range`** (`206` + `content-range`), então o download
///   grava em `.part` e continua de onde parou;
/// - se o servidor **não** honrar `Range` (200 ou 416), o arquivo recomeça do
///   zero — e quem observa é avisado (`retomado = false`), porque "recomeçou"
///   não pode passar por "continuou".

/// Onde o download parcial vive, ao lado do destino final.
const nomeDoParcial = 'htdemucs_6s.onnx.part';

/// O progresso do download, em bytes.
class ProgressoDoDownload {
  const ProgressoDoDownload({
    required this.recebidos,
    required this.total,
    required this.retomado,
  });

  /// Bytes já no `.part` (inclui o que veio de tentativas anteriores).
  final int recebidos;

  /// Total esperado — do `content-length`/`content-range` da origem.
  final int total;

  /// `true` quando esta tentativa **continuou** um `.part` em vez de recomeçar.
  final bool retomado;

  double get fracao => total <= 0 ? 0 : (recebidos / total).clamp(0.0, 1.0);
}

/// O que pode dar errado no caminho do peso — sempre com o motivo do servidor
/// ou do hasher, nunca "deu erro".
class PesosDoSeparadorErro implements Exception {
  const PesosDoSeparadorErro(this.mensagem);
  final String mensagem;

  @override
  String toString() => mensagem;
}

/// O estado do peso no aparelho (instalado, quanto pesa, de onde vem).
Future<PesosInfo> informacoesDosPesosNaBiblioteca() =>
    informacoesDosPesos(baseDir: bibliotecaDir());

/// O aviso de memória: se o aparelho está abaixo dos ~4 GB livres
/// recomendados, a tela **avisa** com os números e orienta a liberar memória —
/// sem desligar o botão nem impedir a tentativa (ADR-0062; decisão do dono em
/// 2026-12-20: o separador de stems só avisa, não limita).
///
/// No Android lê `ActivityManager.MemoryInfo.availMem` pelo canal
/// `kentron/memoria` (o número oficial do sistema, em vez de só
/// `/proc/meminfo`); se o canal não responder (testes/hermético), cai na
/// leitura da ponte. A política de 4 GiB continua no motor.
Future<MemoriaParaSeparar> diagnosticoDeMemoriaDoAparelho() async {
  if (Platform.isAndroid) {
    try {
      final dados = await _canalMemoriaAndroid.invokeMapMethod<String, Object?>(
        'memoryInfo',
      );
      final disponivel = dados?['availMem'];
      if (disponivel is int) {
        return await avaliarMemoria(disponivelBytes: BigInt.from(disponivel));
      }
    } on PlatformException {
      // Canal indisponível: mantém o fallback da ponte.
    } on MissingPluginException {
      // Ambiente de teste sem o plugin Android.
    }
  }
  return diagnosticoDeMemoria();
}

const MethodChannel _canalMemoriaAndroid = MethodChannel('kentron/memoria');

/// Marcador deixado pelo Rust enquanto a separação real está em andamento
/// (`<base_dir>/.separacao_em_andamento`). Se o Android matar o processo
/// (LMK/OOM), o arquivo fica e a próxima abertura avisa que a tentativa foi
/// interrompida; em sucesso/erro capturado o Rust o remove.
const nomeMarcadorSeparacaoEmAndamento = '.separacao_em_andamento';

/// Lê e **consome** o marcador de separação interrompida (devolve `true` uma
/// única vez, se existia). Falha de leitura não derruba a tela.
Future<bool> consumirSeparacaoInterrompidaNaBiblioteca() async {
  if (kIsWeb) return false;
  final arquivo = File(
    '${bibliotecaDir()}/$nomeMarcadorSeparacaoEmAndamento',
  );
  try {
    if (!await arquivo.exists()) return false;
    await arquivo.delete();
    return true;
  } on Object {
    return false;
  }
}

/// Instala um peso que o usuário já tem em disco (o caminho "sem rede").
Future<PesosInfo> instalarPesosDoArquivo(String caminho) =>
    instalarPesos(baseDir: bibliotecaDir(), arquivo: caminho);

/// Baixa e instala o peso **na biblioteca** — o caminho de produção.
Future<PesosInfo> baixarEInstalarPesosNaBiblioteca({
  void Function(ProgressoDoDownload)? aoProgredir,
}) async {
  final info = await informacoesDosPesosNaBiblioteca();
  return baixarEInstalarPesos(
    info: info,
    caminhoParcial: '${bibliotecaDir()}/modelos/$nomeDoParcial',
    aoProgredir: aoProgredir,
    instalar: instalarPesosDoArquivo,
  );
}

/// O núcleo, com tudo injetável: `info` (URL, sha256, tamanho), o caminho do
/// `.part` e a instalação. É o que os testes exercitam contra um `HttpServer`
/// local — HTTP de verdade, sem FFI e sem rede externa.
Future<PesosInfo> baixarEInstalarPesos({
  required PesosInfo info,
  required String caminhoParcial,
  required Future<PesosInfo> Function(String caminho) instalar,
  void Function(ProgressoDoDownload)? aoProgredir,
  HttpClient? cliente,
}) async {
  if (info.instalado) return info;

  final parcial = File(caminhoParcial);
  await parcial.parent.create(recursive: true);

  var existente = await parcial.exists() ? await parcial.length() : 0;
  var recomecos = 0;
  if (existente >= info.bytes.toInt() && existente > 0) {
    // O `.part` já tem o tamanho final: só falta a conferência.
    return _instalarOuLimpar(parcial, instalar);
  }

  final http = cliente ?? HttpClient();
  try {
    // Duas tentativas no máximo: a segunda só existe quando a origem **não**
    // honra o `Range` — aí o download recomeça do zero, e isso é dito.
    while (recomecos < 2) {
      final retomado = existente > 0;
      final pedido = await http.getUrl(Uri.parse(info.url));
      pedido.followRedirects = true; // a origem responde 302 para o CDN
      pedido.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (existente > 0) {
        pedido.headers.set(HttpHeaders.rangeHeader, 'bytes=$existente-');
      }
      final resposta = await pedido.close();

      final recomecou = resposta.statusCode ==
              HttpStatus.requestedRangeNotSatisfiable ||
          (resposta.statusCode == HttpStatus.ok && existente > 0);
      if (recomecou && recomecos == 0) {
        await resposta.drain<void>();
        existente = 0;
        recomecos++;
        await parcial.writeAsBytes(const <int>[]);
        continue;
      }
      if (resposta.statusCode != HttpStatus.ok &&
          resposta.statusCode != HttpStatus.partialContent) {
        await resposta.drain<void>();
        throw PesosDoSeparadorErro(
          'a origem respondeu ${resposta.statusCode} ao pedir o peso',
        );
      }

      final restante = resposta.contentLength;
      final total = restante > 0 ? existente + restante : info.bytes.toInt();
      var recebidos = existente;
      var reportado = recebidos;
      final saida = parcial.openWrite(mode: FileMode.append);
      try {
        await for (final bloco in resposta) {
          saida.add(bloco);
          recebidos += bloco.length;
          // Um `setState` por bloco seria desperdício; 1/2 MB basta para a barra.
          if (recebidos - reportado >= 512 * 1024) {
            reportado = recebidos;
            aoProgredir?.call(
              ProgressoDoDownload(
                recebidos: recebidos,
                total: total,
                retomado: retomado,
              ),
            );
          }
        }
      } finally {
        await saida.flush();
        await saida.close();
      }
      aoProgredir?.call(
        ProgressoDoDownload(
          recebidos: recebidos,
          total: total,
          retomado: retomado,
        ),
      );

      if (recebidos < total) {
        throw PesosDoSeparadorErro(
          'o download parou em $recebidos de $total bytes — tente de novo '
          '(o parcial fica guardado para retomar)',
        );
      }
      return await _instalarOuLimpar(parcial, instalar);
    }
    throw const PesosDoSeparadorErro(
      'a origem não aceitou a retomada nem entregou o arquivo',
    );
  } on PesosDoSeparadorErro {
    rethrow;
  } on Object catch (erro) {
    // Falha de rede: o `.part` fica para a próxima tentativa retomar.
    throw PesosDoSeparadorErro('falha ao baixar o peso: $erro');
  } finally {
    if (cliente == null) http.close(force: true);
  }
}

/// Instala o parcial. Se o Rust **recusar** o hash, o arquivo completo é
/// descartado: retomar um arquivo inteiro e errado não conserta nada.
Future<PesosInfo> _instalarOuLimpar(
  File parcial,
  Future<PesosInfo> Function(String caminho) instalar,
) async {
  try {
    return await instalar(parcial.path);
  } on Object catch (erro) {
    if (await parcial.exists()) await parcial.delete();
    throw PesosDoSeparadorErro('o peso baixado foi recusado: $erro');
  }
}

/// Separa os stems de um áudio (com cache por hash, F2.1). Função de topo para
/// as telas receberem um dublê nos testes — o default é a ponte de verdade. Vive
/// aqui desde 2026-12-02: a importação **e** a biblioteca reabrem o Estudo, e as
/// duas precisam da mesma chamada.
Future<Stems> separarStemsNaBiblioteca(String caminho) =>
    separarStems(baseDir: bibliotecaDir(), caminho: caminho);

/// Separa os stems emitindo o progresso real por chunk (`0.0` a `1.0`).
/// Função de topo para a tela receber um dublê nos testes — o default é a
/// ponte de verdade.
Stream<ProgressoStems> separarStemsComProgressoNaBiblioteca(String caminho) =>
    separarStemsComProgresso(baseDir: bibliotecaDir(), caminho: caminho);

/// Agrupa os seis stems nos **cinco** do produto (ADR-0033). Função de topo
/// pelo mesmo motivo de `separarStemsNaBiblioteca`: a tela recebe um dublê nos
/// testes sem trocar a ponte.
Future<Grupos> agruparStemsNaBiblioteca(Stems stems) => agruparStems(stems: stems);

/// Exclui os stems guardados no cache desta gravação (o próximo separar/importar
/// refaz do zero). Função de topo para a tela receber um dublê nos testes.
Future<bool> excluirStemsNaBiblioteca(String caminho) =>
    excluirStems(baseDir: bibliotecaDir(), caminhoAudio: caminho);

/// Exclui um stem guardado pelo caminho relativo do catálogo (`stems/<hash>`),
/// sem precisar do áudio original — é o que a tela de Stems em Ajustes e a
/// lixeira da tela de Backup usam, inclusive para cache antigo/órfão.
Future<bool> excluirStemNaBiblioteca(String caminho) =>
    excluirStem(baseDir: bibliotecaDir(), caminho: caminho);
