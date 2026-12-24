/// A **âncora da banda** (ADR-0037, emenda 2) como um objeto só: o transporte UDP
/// da sessão (relé do condutor, comandos, vigília) e o servidor TCP do pareamento
/// (entrada, renovação, saída e cópia do sucessor) **na mesma porta**, ligados um
/// ao outro.
///
/// O que o app (a tela da âncora) precisa fica aqui: [convidar] (o texto do QR),
/// [pedidosVivos] e [novosPedidos] (o que o líder decide), [aprovar] e [recusar]
/// (a decisão do próprio aparelho da âncora), [definirCondutor], [rebaixada]. A
/// decisão de **outro** membro (um comando aprovar ou recusar) chega pelo
/// transporte e é levada ao músico que pediu pelo servidor, sem a tela mexer.
///
/// Também faz o papel de [TransporteDeSessao] da âncora: o `PublicadorDeSessao`
/// só enxerga isso.
library;

import 'dart:async';
import 'dart:io';

import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/ponte_int64.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/transporte_da_banda.dart';

class AncoraDaBanda implements TransporteDeSessao {
  AncoraDaBanda._(this.host, this.transporte, this.servidor, this._agora);

  /// O estado da banda (do chamador: ele o guarda no cofre quando [aoPersistir]
  /// roda).
  final HostDaBanda host;

  /// O lado UDP: a sessão.
  final TransporteDoLider transporte;

  /// O lado TCP: o pareamento e a cópia.
  final ServidorDePareamento servidor;
  final int Function() _agora;

  /// Abre a âncora na [porta] (a mesma em UDP e em TCP; 0 em teste). Os
  /// parâmetros são os de [TransporteDoLider.abrir] e de
  /// [ServidorDePareamento.abrir].
  static Future<AncoraDaBanda> abrir({
    required HostDaBanda host,
    int porta = TransporteDoLider.portaPadrao,
    InternetAddress? enderecoDoPareamento,
    Future<void> Function()? aoPersistir,
    void Function()? aoRebaixar,
    Duration toleranciaDoCondutor = const Duration(milliseconds: 500),
    Duration verificacaoDoCondutor = const Duration(milliseconds: 100),
    bool reaberturaDoCofre = false,
    int Function() agora = agoraEmSegundos,
    CaixaDeCifras? caixa,
    Duration esperaDoAck = const Duration(seconds: 5),
    int maximoDeConexoes = 24,
    int maximoPorEndereco = 6,
    LimitesDoOuvinte limites = const LimitesDoOuvinte(),
  }) async {
    // Com porta 0 (testes), o UDP escolhe um efêmero e o TCP precisa do mesmo
    // número. O TCP pode estar em TIME_WAIT ou ocupado por outra ponta da
    // suíte; tenta outro par em vez de falhar na criação. Com porta fixa (o
    // app) não há retry: a porta é a do QR/do firewall e falhar alto é o certo.
    final tentativas = porta == 0 ? 10 : 1;
    Object? ultimoErro;
    StackTrace? ultimaPilha;
    for (var tentativa = 0; tentativa < tentativas; tentativa++) {
      ServidorDePareamento? servidor;
      final transporte = await TransporteDoLider.abrir(
        host: host,
        porta: porta,
        aoPersistir: aoPersistir,
        aoDecidirPedido: (decisao) async {
          final aberto = servidor;
          if (aberto == null) return;
          await aberto.entregarDecisao(
            pedidoId: decisao.pedido,
            pedinte: decisao.pedinte,
            resposta: decisao.bytes,
            aprovado: decisao.aprovado,
          );
        },
        aoRebaixar: () {
          aoRebaixar?.call();
          unawaited(servidor?.fechar());
        },
        toleranciaDoCondutor: toleranciaDoCondutor,
        verificacaoDoCondutor: verificacaoDoCondutor,
        // As chaves giram uma vez só; se o TCP falhar e houver nova tentativa,
        // a rotação já foi persistida e não se repete.
        reaberturaDoCofre: reaberturaDoCofre && tentativa == 0,
        agora: agora,
      );
      try {
        servidor = await ServidorDePareamento.abrir(
          host: host,
          caixa: caixa,
          // O QR traz uma porta só: a do UDP da sessão é também a do TCP do pareamento.
          porta: transporte.portaLocal,
          endereco: enderecoDoPareamento,
          agora: agora,
          aoPersistir: aoPersistir,
          aoEntrar: transporte.semear,
          esperaDoAck: esperaDoAck,
          maximoDeConexoes: maximoDeConexoes,
          maximoPorEndereco: maximoPorEndereco,
          limites: limites,
        );
        return AncoraDaBanda._(host, transporte, servidor, agora);
      } on SocketException catch (erro, pilha) {
        await transporte.fechar();
        ultimoErro = erro;
        ultimaPilha = pilha;
        if (tentativa + 1 >= tentativas) {
          Error.throwWithStackTrace(erro, pilha);
        }
      } on Object {
        await transporte.fechar();
        rethrow;
      }
    }
    Error.throwWithStackTrace(ultimoErro!, ultimaPilha!);
  }

  /// A porta (UDP da sessão e TCP do pareamento).
  int get porta => transporte.portaLocal;

  /// Esta âncora foi substituída por uma de geração maior e não opera mais.
  bool get rebaixada => transporte.rebaixada;

  /// O texto do QR: a banda, a rota `ip:porta` e um token de uso único com
  /// validade. Só vale com o convite aberto; [encerrarConvite] o fecha antes.
  String convidar({required String ip, int validadeEmSegundos = 600}) => host
      .convidar(
        agora: int64DaPonte(_agora()),
        validadeEmSegundos: int64DaPonte(validadeEmSegundos),
        ip: ip,
        porta: porta,
      )
      .texto;

  void encerrarConvite() => host.encerrarConvite();

  Stream<PedidoVisto> get novosPedidos => servidor.novosPedidos;

  List<PedidoVisto> pedidosVivos() => servidor.pedidosVivos();

  /// O líder, neste aparelho, aprova (o músico recebe a chave pela conexão que
  /// manteve aberta).
  Future<void> aprovar(String pedidoId) => servidor.aprovar(pedidoId);

  Future<void> recusar(String pedidoId) => servidor.recusar(pedidoId);

  /// Passa a condução a um membro (ou, com `null`, de volta a esta âncora).
  Future<void> definirCondutor(String? membro) =>
      transporte.definirCondutor(membro);

  /// Tira um membro da banda (apaga a chave do par dele e grava o estado) e
  /// descarta o que ele tinha mandado à caixa de cifras (N-19).
  Future<void> removerMembro(String membro) async {
    await transporte.removerMembro(membro);
    servidor.caixa.removerAutor(membro);
  }

  /// Designa (ou, com `null`, desfaz) o sucessor.
  Future<void> designarSucessor(String? membro) =>
      transporte.designarSucessor(membro);

  /// Designa até dois substitutos com cópia do estado (ADR-0069).
  Future<void> designarSucessores(List<String> membros) =>
      transporte.designarSucessores(membros);

  /// Dá capacidades (os bits da ponte) a um membro.
  Future<void> conceder(String membro, int capacidades) =>
      transporte.conceder(membro, capacidades);

  /// Liga o farol da sucessão (só a âncora **nova** o usa).
  void iniciarFarol({
    List<(InternetAddress, int)>? destinos,
    Duration intervalo = const Duration(seconds: 1),
    Duration duracao = const Duration(seconds: 60),
  }) => transporte.iniciarFarol(
    destinos: destinos,
    intervalo: intervalo,
    duracao: duracao,
  );

  /// Entrega a prova de geração à âncora antiga.
  Future<void> entregarProvaA(InternetAddress endereco, int porta) =>
      transporte.entregarProvaA(endereco, porta);

  @override
  void enviar(String dados) => transporte.enviar(dados);

  @override
  Stream<String> get recebidas => transporte.recebidas;

  @override
  Future<void> fechar() async {
    await servidor.fechar();
    await transporte.fechar();
  }
}

/// A **sucessora assume** (ADR-0037, emenda 2): com a cópia do estado que ela
/// guarda, vira a âncora, e a âncora antiga é avisada por uma prova assinada.
///
/// A passagem é **manual** (o líder decide, na tela): isto não monitora nada.
/// Quem chama grava o `host` novo no cofre ([aoPersistir]) e apaga a cópia.
///
/// [aoCriarHost] recebe o `host` assumido assim que ele existe (antes de qualquer
/// soquete abrir), para o chamador poder gravá-lo em [aoPersistir].
///
/// Os membros reencontram a âncora nova pelo farol: [AncoraDaBanda.iniciarFarol]
/// é ligado aqui. A âncora **antiga**, se ainda estiver de pé, recebe a prova de
/// geração em [enderecoDaAncoraAntiga] e para.
Future<AncoraDaBanda> assumirComoAncora({
  required CopiaDaAncora copia,
  required AparelhoDaBanda aparelho,
  required FiliacaoDaBanda filiacao,
  int porta = TransporteDoLider.portaPadrao,
  InternetAddress? enderecoDoPareamento,
  Future<void> Function()? aoPersistir,
  void Function()? aoRebaixar,
  (InternetAddress, int)? enderecoDaAncoraAntiga,
  List<(InternetAddress, int)>? destinosDoFarol,
  Duration intervaloDoFarol = const Duration(seconds: 1),
  Duration duracaoDoFarol = const Duration(seconds: 60),
  Duration toleranciaDoCondutor = const Duration(milliseconds: 500),
  Duration verificacaoDoCondutor = const Duration(milliseconds: 100),
  int Function() agora = agoraEmSegundos,
  void Function(HostDaBanda host)? aoCriarHost,
  CaixaDeCifras? caixa,
}) async {
  final novo = HostDaBanda.assumir(
    copia: copia,
    aparelho: aparelho,
    filiacao: filiacao,
  );
  // O app precisa do `host` já aqui: o [aoPersistir] roda antes de a âncora
  // voltar ao chamador, e é nele que o estado assumido vai ao cofre.
  aoCriarHost?.call(novo);
  final ancora = await AncoraDaBanda.abrir(
    host: novo,
    porta: porta,
    enderecoDoPareamento: enderecoDoPareamento,
    aoPersistir: aoPersistir,
    aoRebaixar: aoRebaixar,
    toleranciaDoCondutor: toleranciaDoCondutor,
    verificacaoDoCondutor: verificacaoDoCondutor,
    agora: agora,
    caixa: caixa,
  );
  // O estado assumido vai ao cofre antes de qualquer membro falar com ele.
  if (aoPersistir != null) await aoPersistir();
  ancora.iniciarFarol(
    destinos: destinosDoFarol,
    intervalo: intervaloDoFarol,
    duracao: duracaoDoFarol,
  );
  final antiga = enderecoDaAncoraAntiga;
  if (antiga != null) {
    unawaited(ancora.entregarProvaA(antiga.$1, antiga.$2));
  }
  return ancora;
}
