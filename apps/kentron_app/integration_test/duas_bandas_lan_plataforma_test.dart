//! Prova em **LAN real** de várias bandas por músico (ADR-0063): o mesmo
//! aparelho (Motorola) é **âncora de uma banda A** e **membro de outra banda B**
//! cuja âncora roda no macOS, cada uma com id, estado e caixa próprios.
//!
//! Dois processos, dois papéis por `--dart-define`:
//!
//!   # no macOS (âncora de B; via Terminal para ter Rede Local)
//!   flutter test integration_test/duas_bandas_lan_plataforma_test.dart -d macos \
//!     --dart-define=DUAS_BANDAS_PAPEL=host \
//!     --dart-define=DUAS_BANDAS_IP=192.168.6.130
//!
//!   # no aparelho físico, depois que o host imprimir DUAS_BANDAS_CONVITE=
//!   flutter test integration_test/duas_bandas_lan_plataforma_test.dart -d <serial> --no-uninstall \
//!     --dart-define=DUAS_BANDAS_PAPEL=convidado \
//!     --dart-define=DUAS_BANDAS_CONVITE=<texto do convite>
//!
//! O host cria a banda B, mostra o convite, aprova o pedido que chega pela LAN
//! e confere que o membro entrou. O convidado cria a banda A (fica âncora),
//! entra em B pelo convite (fica membro) e alterna o grupo ativo conferindo o
//! papel em cada vínculo. O cofre é em memória e o diretório é temporário
//! dentro do sandbox (não toca nos dados do dono).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';

const String _papel = String.fromEnvironment('DUAS_BANDAS_PAPEL');
const String _convite = String.fromEnvironment('DUAS_BANDAS_CONVITE');
const String _ip = String.fromEnvironment(
  'DUAS_BANDAS_IP',
  defaultValue: '127.0.0.1',
);

Future<void> _esperar(
  bool Function() condicao, {
  required String motivo,
  Duration limite = const Duration(seconds: 60),
}) async {
  final fim = DateTime.now().add(limite);
  while (!condicao()) {
    if (DateTime.now().isAfter(fim)) {
      fail('tempo esgotado esperando: $motivo');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

BandasNoApp _abrirBandas(String base, {required InternetAddress endereco}) =>
    BandasNoApp(
      cofre: CofreEmMemoria(),
      enderecosLocais: () async => <InternetAddress>[endereco],
      portaDaAncora: 0,
      portaDoFarol: null,
      intervaloDoPainel: const Duration(milliseconds: 80),
      intervaloDaCopia: const Duration(milliseconds: 400),
      intervaloDeOla: const Duration(milliseconds: 200),
      esperaDaAprovacao: const Duration(minutes: 2),
      intervaloDasCifras: const Duration(hours: 1),
      aceitarAtualizacaoDaBanda: () async => false,
      diretorioDaBiblioteca: () => base,
    );

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets(
    'duas bandas na LAN com o mesmo músico âncora de A e membro de B',
    (tester) async {
      final temp = await Directory.systemTemp.createTemp('duas-bandas-lan');
      addTearDown(() async {
        if (temp.existsSync()) await temp.delete(recursive: true);
      });

      if (_papel == 'host') {
        final bandas = _abrirBandas(temp.path, endereco: InternetAddress(_ip));
        addTearDown(bandas.fechar);
        await bandas.restaurar();
        await bandas.criarGrupo(
          nome: 'Banda B LAN',
          nomeDoAparelho: 'Mac Host',
          tipo: TipoDeGrupo.banda,
        );
        final convite = await bandas.convidar();
        // ignore: avoid_print
        print('DUAS_BANDAS_CONVITE=${convite.texto}');
        await _esperar(
          () => bandas.pedidos.isNotEmpty,
          motivo: 'o pedido do celular chegar pela LAN',
        );
        final pedido = bandas.pedidos.last;
        await bandas.aprovar(pedido.id);
        await _esperar(
          () => bandas.membros.length >= 2,
          motivo: 'o membro aprovado aparecer na lista do host',
        );
        final idB = bandas.grupoAtivoId!;
        expect(bandas.papel, PapelNaBanda.ancora);
        expect(bandas.grupos.single.bandaId, idB);
        // ignore: avoid_print
        print(
          'DUAS_BANDAS_HOST_OK banda=${idB.substring(0, 8)} '
          'membros=${bandas.membros.length} pedido=${pedido.nome}',
        );
        await Future<void>.delayed(const Duration(seconds: 2));
        return;
      }

      if (_papel != 'convidado') {
        fail('DUAS_BANDAS_PAPEL deve ser host ou convidado, veio "$_papel"');
      }
      if (_convite.isEmpty) {
        fail('falta --dart-define=DUAS_BANDAS_CONVITE=<convite do host>');
      }
      final bandas = _abrirBandas(
        temp.path,
        endereco: InternetAddress.loopbackIPv4,
      );
      addTearDown(bandas.fechar);
      await bandas.restaurar();

      // 1) Primeiro o mesmo aparelho é âncora da banda A.
      await bandas.criarGrupo(
        nome: 'Banda A LAN',
        nomeDoAparelho: 'Moto Edge',
        tipo: TipoDeGrupo.banda,
      );
      final idA = bandas.grupoAtivoId!;
      expect(bandas.papel, PapelNaBanda.ancora);
      expect(bandas.grupos, hasLength(1));

      // 2) Depois entra na banda B (âncora no macOS) pela LAN e vira membro.
      await bandas.entrarEmGrupo(
        convite: _convite,
        nomeDoAparelho: 'Moto Edge',
        tipo: TipoDeGrupo.banda,
      );
      final idB = bandas.grupoAtivoId!;
      expect(idB, isNot(idA));
      expect(bandas.grupos, hasLength(2));

      final a = bandas.grupos.firstWhere((g) => g.bandaId == idA);
      final b = bandas.grupos.firstWhere((g) => g.bandaId == idB);
      expect(a.papel, PapelGuardado.ancora, reason: 'continua âncora de A');
      expect(b.papel, PapelGuardado.membro, reason: 'é membro da B do host');

      // 3) Alternar o grupo ativo troca o papel que o app exibe.
      await bandas.selecionarGrupo(idA);
      expect(bandas.papel, PapelNaBanda.ancora);
      expect(bandas.nomeDaBanda, 'Banda A LAN');
      await bandas.selecionarGrupo(idB);
      expect(bandas.papel, PapelNaBanda.membro);
      expect(bandas.nomeDaBanda, 'Banda B LAN');
      await bandas.selecionarGrupo(idA);

      // ignore: avoid_print
      print(
        'DUAS_BANDAS_LAN_OK bandaA=${idA.substring(0, 8)} '
        'bandaB=${idB.substring(0, 8)} papeis=ancora+membro',
      );
    },
  );
}
