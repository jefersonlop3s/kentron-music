import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';

/// O peso da transcrição polifônica (Basic Pitch, 230 KB, Apache-2.0): estado,
/// download com retomada e instalação. O app baixa; a ponte Rust confere o
/// sha256 e só então promove o arquivo para `<biblioteca>/modelos/basic_pitch/`.
///
/// O caminho de download é o mesmo do separador (ADR-0027): `Range` para
/// retomar, `.part` ao lado do destino final, origem oficial pinada no
/// commit e hash conferido no Rust. Como o arquivo é pequeno, a barra de
/// progresso fica discreta; o contrato de erro é o mesmo.
Future<PesosInfo> informacoesPesoPolifonicoNaBiblioteca() =>
    informacoesPesoPolifonico(baseDir: bibliotecaDir());

/// Instala um peso já presente em disco (o caminho "sem rede").
Future<PesosInfo> instalarPesoPolifonicoDoArquivo(String caminho) =>
    instalarPesoPolifonico(baseDir: bibliotecaDir(), arquivo: caminho);

/// Baixa e instala o peso na biblioteca, com `info` e `instalar` injetáveis
/// para o teste exercitar o download contra um servidor local sem FFI.
Future<PesosInfo> baixarEInstalarPesoPolifonico({
  void Function(ProgressoDoDownload)? aoProgredir,
  PesosInfo? info,
  Future<PesosInfo> Function(String arquivo)? instalar,
}) async {
  final atual = info ?? await informacoesPesoPolifonicoNaBiblioteca();
  if (atual.instalado) return atual;
  return baixarEInstalarPesos(
    info: atual,
    caminhoParcial: '${atual.caminho}.part',
    aoProgredir: aoProgredir,
    instalar:
        instalar ??
        (arquivo) =>
            instalarPesoPolifonico(baseDir: bibliotecaDir(), arquivo: arquivo),
  );
}
