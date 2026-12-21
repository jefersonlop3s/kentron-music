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

/// O tipo do grupo (ADR-0063): banda, coral ou conjunto. É só rótulo de exibição;
/// o protocolo e o cofre continuam chamando o grupo de banda (`banda_id`, `estado.<id>`).
enum TipoDeGrupo {
  banda,
  coral,
  conjunto;

  static TipoDeGrupo de(Object? valor) {
    if (valor == null) return TipoDeGrupo.banda;
    for (final TipoDeGrupo tipo in values) {
      if (tipo.name == valor) return tipo;
    }
    throw const FormatException('tipo de grupo desconhecido');
  }
}

/// Chaves do cofre da banda (sem o prefixo `kentron.banda.`, que o [CofreDoSistema] põe).
const String chaveDoAparelho = 'aparelho';
const String chaveDoIndiceDeBandas = 'indice';
const String chaveDoEstadoLegado = 'estado';
String chaveDoEstadoDaBanda(String bandaId) => 'estado.$bandaId';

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
    this.portaDaAncora,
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
       nome = null,
       portaDaAncora = null;

  final PapelGuardado papel;

  /// O nome da banda, que o `host` da ponte não expõe (a âncora o guarda aqui;
  /// o membro o lê da filiação).
  final String? nome;
  final Uint8List? host;
  final Uint8List? filiacao;
  final Uint8List? copia;
  final String? ip;
  final int? porta;

  /// A porta UDP/TCP em que a âncora deste vínculo escuta (ADR-0063). `null` nos
  /// registros antigos (ou quando a porta é efêmera, 0 nos testes).
  final int? portaDaAncora;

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
        if (portaDaAncora != null) 'porta_ancora': portaDaAncora,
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
          final portaAncora = json['porta_ancora'];
          if (host == null ||
              host.isEmpty ||
              nome is! String ||
              (portaAncora != null &&
                  (portaAncora is! int ||
                      portaAncora < 0 ||
                      portaAncora > 65535))) {
            throw const FormatException();
          }
          return BandaGuardada.ancora(
            host: host,
            nome: nome,
            portaDaAncora: portaAncora as int?,
          );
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


/// Um vínculo do aparelho com um grupo (ADR-0063): o que o índice guarda de cada
/// banda/coral, sem nenhum segredo.
class VinculoDaBanda {
  const VinculoDaBanda({
    required this.bandaId,
    required this.nome,
    this.tipo = TipoDeGrupo.banda,
    required this.papel,
    required this.vistoEm,
  });

  /// O `banda_id` em hexadecimal minúsculo: exatamente 32 dígitos.
  final String bandaId;
  final String nome;
  final TipoDeGrupo tipo;
  final PapelGuardado papel;
  final int vistoEm;

  static final RegExp _id = RegExp(r'^[0-9a-f]{32}$');

  static bool idValido(String valor) => _id.hasMatch(valor);

  VinculoDaBanda copiar({
    String? nome,
    TipoDeGrupo? tipo,
    PapelGuardado? papel,
    int? vistoEm,
  }) => VinculoDaBanda(
    bandaId: bandaId,
    nome: nome ?? this.nome,
    tipo: tipo ?? this.tipo,
    papel: papel ?? this.papel,
    vistoEm: vistoEm ?? this.vistoEm,
  );

  Map<String, Object?> paraJson() => <String, Object?>{
    'banda_id': bandaId,
    'nome': nome,
    'tipo': tipo.name,
    'papel': papel.name,
    'visto_em': vistoEm,
  };

  static VinculoDaBanda deJson(Object? bruto) {
    if (bruto is! Map<String, dynamic>) throw const FormatException();
    final bandaId = bruto['banda_id'];
    final nome = bruto['nome'];
    final tipo = bruto['tipo'];
    final papel = bruto['papel'];
    final vistoEm = bruto['visto_em'];
    if (bandaId is! String ||
        !idValido(bandaId) ||
        nome is! String ||
        nome.trim().isEmpty ||
        nome.length > 200 ||
        papel is! String ||
        vistoEm is! int ||
        vistoEm < 0) {
      throw const FormatException();
    }
    final papelLido = PapelGuardado.values
        .where((p) => p.name == papel)
        .firstOrNull;
    if (papelLido == null) throw const FormatException();
    return VinculoDaBanda(
      bandaId: bandaId,
      nome: nome,
      tipo: TipoDeGrupo.de(tipo),
      papel: papelLido,
      vistoEm: vistoEm,
    );
  }
}

/// O índice de vínculos no cofre (`kentron.banda.indice`): a lista de bandas/corais
/// deste aparelho e qual é o grupo ativo. Sem segredos; o estado de cada vínculo
/// fica em `estado.<banda_id>`.
class IndiceDeBandas {
  const IndiceDeBandas({this.vinculos = const <VinculoDaBanda>[], this.ativa});

  final List<VinculoDaBanda> vinculos;
  final String? ativa;

  /// Teto de vínculos por aparelho (ADR-0063).
  static const int maxVinculos = 32;
  static const int _versao = 1;

  VinculoDaBanda? vinculo(String bandaId) {
    for (final v in vinculos) {
      if (v.bandaId == bandaId) return v;
    }
    return null;
  }

  bool contem(String bandaId) => vinculo(bandaId) != null;

  IndiceDeBandas comVinculo(VinculoDaBanda novo, {String? ativa}) {
    final lista = <VinculoDaBanda>[
      for (final v in vinculos)
        if (v.bandaId != novo.bandaId) v,
      novo,
    ];
    return IndiceDeBandas(vinculos: lista, ativa: ativa ?? this.ativa);
  }

  IndiceDeBandas semVinculo(String bandaId) {
    final lista = <VinculoDaBanda>[
      for (final v in vinculos)
        if (v.bandaId != bandaId) v,
    ];
    var novaAtiva = ativa;
    if (novaAtiva == bandaId) {
      novaAtiva = lista.isEmpty ? null : lista.first.bandaId;
    }
    return IndiceDeBandas(vinculos: lista, ativa: novaAtiva);
  }

  IndiceDeBandas comAtiva(String? bandaId, {int? vistoEm}) {
    if (bandaId != null && !contem(bandaId)) {
      throw ArgumentError('grupo $bandaId não está no índice');
    }
    final lista = <VinculoDaBanda>[
      for (final v in vinculos)
        if (bandaId != null && v.bandaId == bandaId && vistoEm != null)
          v.copiar(vistoEm: vistoEm)
        else
          v,
    ];
    return IndiceDeBandas(vinculos: lista, ativa: bandaId);
  }

  IndiceDeBandas comPapel(String bandaId, PapelGuardado papel, {int? vistoEm}) {
    final lista = <VinculoDaBanda>[
      for (final v in vinculos)
        if (v.bandaId == bandaId)
          v.copiar(papel: papel, vistoEm: vistoEm ?? v.vistoEm)
        else
          v,
    ];
    return IndiceDeBandas(vinculos: lista, ativa: ativa);
  }

  Uint8List codificar() => Uint8List.fromList(
    utf8.encode(
      jsonEncode(<String, Object?>{
        'v': _versao,
        if (ativa != null) 'ativa': ativa,
        'vinculos': <Object?>[for (final v in vinculos) v.paraJson()],
      }),
    ),
  );

  static IndiceDeBandas decodificar(Uint8List bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, dynamic> || json['v'] != _versao) {
        throw const FormatException();
      }
      final listaBruta = json['vinculos'];
      if (listaBruta is! List || listaBruta.length > maxVinculos) {
        throw const FormatException();
      }
      final lista = <VinculoDaBanda>[];
      final vistos = <String>{};
      for (final item in listaBruta) {
        final v = VinculoDaBanda.deJson(item);
        if (!vistos.add(v.bandaId)) throw const FormatException();
        lista.add(v);
      }
      final ativa = json['ativa'];
      if (ativa != null && (ativa is! String || !vistos.contains(ativa))) {
        throw const FormatException();
      }
      return IndiceDeBandas(vinculos: lista, ativa: ativa as String?);
    } on ErroDeCofre {
      rethrow;
    } on Object {
      throw const ErroDeCofre('o índice das bandas guardado não é legível');
    }
  }
}
