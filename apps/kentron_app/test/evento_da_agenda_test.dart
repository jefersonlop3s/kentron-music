import 'dart:ui' show Locale;

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/evento_da_agenda.dart';

void main() {
  test(
    'o texto canônico leva capo, BPM, compasso, medley e nota de transição',
    () {
      const evento = EventoAgenda(
        id: 'culto-f11',
        nome: 'Culto F1.1',
        data: '2026-12-21',
        tipo: 'culto',
        execucoes: <ExecucaoAgenda>[
          ExecucaoAgenda(
            songId: 'santo',
            titulo: 'Santo',
            tom: 'D',
            capo: 2,
            bpm: 72,
            compasso: '6/8',
            medley: true,
            notaTransicao: 'Ponte direta em Em',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
          ExecucaoAgenda(
            songId: 'arranjo-coral',
            titulo: 'Santo (arranjo)',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        participantes: <ParticipanteAgenda>[],
        core: 'falso 0.0.0',
      );
      final texto = eventoParaTexto(evento);
      final lido = EventoRecebido.ler(texto);
      expect(lido, isNotNull);
      expect(lido!.paraTexto(), texto);
      final primeira = lido.execucoes.first;
      expect(primeira.capo, 2);
      expect(primeira.bpm, 72);
      expect(primeira.compasso, '6/8');
      expect(primeira.medley, true);
      expect(primeira.notaTransicao, 'Ponte direta em Em');
      // Ausente é não declarado: não vira 0/false no texto.
      final segunda = lido.execucoes.last;
      expect(segunda.capo, isNull);
      expect(segunda.bpm, isNull);
      expect(segunda.compasso, isNull);
      expect(segunda.medley, isNull);
      expect(segunda.notaTransicao, isNull);
      expect(texto.contains('"capo":0'), isFalse);
    },
  );

  test('texto antigo (sem os campos da F1.1) continua canônico', () {
    const antigo =
        '{"id":"culto-1","nome":"Culto","data":null,"tipo":"culto",'
        '"execucoes":[{"song_id":"santo","versao":null,"tom":"D",'
        '"atribuicoes":[]}],"participantes":[]}';
    final lido = EventoRecebido.ler(antigo);
    expect(lido, isNotNull);
    expect(lido!.paraTexto(), antigo);
  });

  test('campo da F1.1 fora do intervalo é recusado na leitura', () {
    const invalido =
        '{"id":"a","nome":"A","data":null,"tipo":null,'
        '"execucoes":[{"song_id":"santo","versao":null,"tom":null,'
        '"capo":13,"atribuicoes":[]}],"participantes":[]}';
    expect(EventoRecebido.ler(invalido), isNull);
    const bpmRuim =
        '{"id":"a","nome":"A","data":null,"tipo":null,'
        '"execucoes":[{"song_id":"santo","versao":null,"tom":null,'
        '"bpm":10,"atribuicoes":[]}],"participantes":[]}';
    expect(EventoRecebido.ler(bpmRuim), isNull);
  });

  test('as linhas legíveis mostram os campos novos', () {
    const evento = EventoAgenda(
      id: 'culto-f11',
      nome: 'Culto F1.1',
      execucoes: <ExecucaoAgenda>[
        ExecucaoAgenda(
          songId: 'santo',
          titulo: 'Santo',
          tom: 'D',
          capo: 2,
          bpm: 72,
          compasso: '6/8',
          medley: true,
          notaTransicao: 'Ponte direta',
          atribuicoes: <AtribuicaoAgenda>[],
        ),
      ],
      participantes: <ParticipanteAgenda>[],
      core: 'falso 0.0.0',
    );
    final texto = eventoParaTexto(evento);
    expect(
      linhasLegiveisDoEvento(
        lookupCoreL10n(const Locale('pt')),
        texto,
        nomes: const <String, String>{'santo': 'Santo'},
      ),
      contains(
        'Música: Santo · tom D · capo 2 · 72 BPM · 6/8 · medley · '
        'passagem: Ponte direta',
      ),
    );
    expect(
      linhasLegiveisDoEvento(lookupCoreL10n(const Locale('es')), texto),
      contains(startsWith('Canción: santo · tono D')),
      reason: 'na língua da tela; sem nome conhecido, fica o id',
    );
  });
}
