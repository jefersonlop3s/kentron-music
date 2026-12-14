/// O **cofre** da banda (ADR-0037, fatia E): onde as chaves e o estado da banda
/// ficam no aparelho.
///
/// A ponte devolve o segredo em claro (`paraOCofre`) e diz, no próprio nome, que
/// ele **nunca** vai para log, preferência ou arquivo comum. Este arquivo é o
/// único lugar do app que o grava, e só o grava no cofre do sistema (Keychain no
/// iOS e no macOS, Keystore no Android, o cofre do Windows e o chaveiro do
/// Linux). Se o cofre não responde, a banda **não funciona** neste aparelho: não
/// existe plano B em arquivo (um segredo em disco desfaria o que a cifra da
/// sessão garante).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// O cofre não respondeu, ou o que ele devolveu não é o que este app grava.
class ErroDeCofre implements Exception {
  const ErroDeCofre(this.mensagem);

  final String mensagem;

  @override
  String toString() => 'ErroDeCofre: $mensagem';
}

/// Um cofre de bytes por chave. O app guarda poucas chaves e valores pequenos
/// (a identidade do aparelho e o estado da banda).
abstract class CofreDeSegredos {
  Future<Uint8List?> ler(String chave);

  Future<void> gravar(String chave, Uint8List valor);

  Future<void> apagar(String chave);
}

/// Um cofre que vive na memória do processo: **só** para teste e para a prévia.
/// Nada é gravado; fechar o app apaga tudo.
class CofreEmMemoria implements CofreDeSegredos {
  final Map<String, Uint8List> _valores = <String, Uint8List>{};

  /// Quantas chaves há (o teste confere que "esquecer" apaga de verdade).
  int get total => _valores.length;

  Iterable<String> get chaves => _valores.keys;

  @override
  Future<Uint8List?> ler(String chave) async {
    final valor = _valores[chave];
    return valor == null ? null : Uint8List.fromList(valor);
  }

  @override
  Future<void> gravar(String chave, Uint8List valor) async {
    _valores[chave] = Uint8List.fromList(valor);
  }

  @override
  Future<void> apagar(String chave) async {
    _valores.remove(chave);
  }
}

/// O cofre do sistema (`flutter_secure_storage`). O valor vai em base64 porque o
/// pacote guarda texto.
///
/// No macOS usa o chaveiro **legado** (`usesDataProtectionKeychain: false`): o
/// do perfil de proteção de dados exige o entitlement `keychain-access-groups`,
/// que exige perfil de provisionamento, e com ele o app só abriria no Mac que o
/// compilou. O legado guarda o que é do próprio app sem nada disso.
class CofreDoSistema implements CofreDeSegredos {
  CofreDoSistema({FlutterSecureStorage? armazem})
    : _armazem =
          armazem ??
          const FlutterSecureStorage(
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  final FlutterSecureStorage _armazem;

  static const String _prefixo = 'kentron.banda.';

  String _nome(String chave) => '$_prefixo$chave';

  @override
  Future<Uint8List?> ler(String chave) async {
    final String? texto;
    try {
      texto = await _armazem.read(key: _nome(chave));
    } on Object catch (erro) {
      throw ErroDeCofre('o cofre do sistema não respondeu: $erro');
    }
    if (texto == null) return null;
    try {
      return base64Decode(texto);
    } on FormatException {
      throw ErroDeCofre('o valor guardado em "$chave" não é legível');
    }
  }

  @override
  Future<void> gravar(String chave, Uint8List valor) async {
    try {
      await _armazem.write(key: _nome(chave), value: base64Encode(valor));
    } on Object catch (erro) {
      throw ErroDeCofre('o cofre do sistema não gravou: $erro');
    }
  }

  @override
  Future<void> apagar(String chave) async {
    try {
      await _armazem.delete(key: _nome(chave));
    } on Object catch (erro) {
      throw ErroDeCofre('o cofre do sistema não apagou: $erro');
    }
  }
}

/// O que o aparelho é na banda quando o app abre de novo.
enum PapelGuardado { ancora, membro }

/// O estado durável da banda neste aparelho: **um registro só**, para que gravar
/// seja tudo ou nada (um aparelho nunca fica com a filiação nova e a rota velha).
///
/// A âncora guarda o `host` (o estado inteiro da banda). O membro guarda a
/// `filiacao`, a rota da âncora (`ip:porta`) e, se foi designado sucessor, a
/// `copia` do estado da âncora que a sondagem mantém em dia.
class BandaGuardada {
  const BandaGuardada.ancora({
    required Uint8List this.host,
    required String this.nome,
  }) : papel = PapelGuardado.ancora,
       filiacao = null,
       copia = null,
       ip = null,
       porta = null;

  const BandaGuardada.membro({
    required Uint8List this.filiacao,
    required String this.ip,
    required int this.porta,
    this.copia,
  }) : papel = PapelGuardado.membro,
       host = null,
       nome = null;

  final PapelGuardado papel;

  /// O nome da banda, que o `host` da ponte não expõe (a âncora o guarda aqui;
  /// o membro o lê da filiação).
  final String? nome;
  final Uint8List? host;
  final Uint8List? filiacao;
  final Uint8List? copia;
  final String? ip;
  final int? porta;

  static const int _versao = 1;

  /// A mesma banda com outra filiação (a que a renovação da chave trouxe).
  BandaGuardada comFiliacao(Uint8List nova) => BandaGuardada.membro(
    filiacao: nova,
    ip: ip!,
    porta: porta!,
    copia: copia,
  );

  /// A mesma banda com outra cópia do estado da âncora (`null` apaga).
  BandaGuardada comCopia(Uint8List? nova) => BandaGuardada.membro(
    filiacao: filiacao!,
    ip: ip!,
    porta: porta!,
    copia: nova,
  );

  Uint8List codificar() => Uint8List.fromList(
    utf8.encode(
      jsonEncode(<String, Object?>{
        'v': _versao,
        'papel': papel.name,
        if (host != null) 'host': base64Encode(host!),
        if (nome != null) 'nome': nome,
        if (filiacao != null) 'filiacao': base64Encode(filiacao!),
        if (copia != null) 'copia': base64Encode(copia!),
        if (ip != null) 'ip': ip,
        if (porta != null) 'porta': porta,
      }),
    ),
  );

  /// Lê o registro. Qualquer coisa fora do formato, da versão ou da forma de cada
  /// papel (âncora sem `host`; membro sem filiação ou sem rota) é erro: o app
  /// não adivinha o que um registro estranho quis dizer.
  static BandaGuardada decodificar(Uint8List bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, dynamic>) throw const FormatException();
      if (json['v'] != _versao) throw const FormatException();
      Uint8List? campo(String nome) {
        final valor = json[nome];
        if (valor == null) return null;
        if (valor is! String) throw const FormatException();
        return base64Decode(valor);
      }

      switch (json['papel']) {
        case 'ancora':
          final host = campo('host');
          final nome = json['nome'];
          if (host == null || host.isEmpty || nome is! String) {
            throw const FormatException();
          }
          return BandaGuardada.ancora(host: host, nome: nome);
        case 'membro':
          final filiacao = campo('filiacao');
          final ip = json['ip'];
          final porta = json['porta'];
          if (filiacao == null ||
              filiacao.isEmpty ||
              ip is! String ||
              ip.isEmpty ||
              porta is! int ||
              porta <= 0 ||
              porta > 65535) {
            throw const FormatException();
          }
          return BandaGuardada.membro(
            filiacao: filiacao,
            ip: ip,
            porta: porta,
            copia: campo('copia'),
          );
        default:
          throw const FormatException();
      }
    } on Object {
      throw const ErroDeCofre('o estado da banda guardado não é legível');
    }
  }
}
