//! O acervo inventado das medições de UX: 313 músicas, 79 com gravação, e oito
//! eventos em volta de hoje. Títulos, artistas e letras foram criados para isto.
import 'dart:io';
import 'dart:typed_data';

import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';

import '../../test/suporte/banda_falsa.dart';
import '../../test/suporte/cifras_falsas.dart';

/// “Rua da Estação”, a única música com letra inteira.
const String rua = 'obra-025';

const _nomes = <String>[
  'Manhã', 'Rua', 'Varanda', 'Maré', 'Estrada', 'Janela', 'Quintal', 'Farol', //
  'Cidade', 'Chuva', 'Vento', 'Porto', 'Noite', 'Ponte', 'Jardim', 'Caminho',
  'Céu', 'Rio', 'Fogueira', 'Lua', 'Serra', 'Casa', 'Praça', 'Trilha',
];
const _fins = <String>[
  'de Quinta', 'da Estação', 'de Terra', 'de Dezembro', 'sem Fim', 'do Sul', //
  'de Vidro', 'Distante', 'de Domingo', 'do Meio', 'de Volta', 'Adiante',
  'de Papel', 'ao Longe', 'de Sal', 'de Outubro',
];
const _artistas = <String>[
  'Banda Quintal', 'Trio Maré', 'Ana Lume', 'Coletivo Aurora', 'Os Vizinhos', //
  'Duo Varanda', 'Nélio Prado', 'Bia Farias', 'Roda de Sábado', 'Quarteto Cais',
];
const _tons = <String>['G', 'C', 'D', 'E', 'A', 'F', 'Am', 'Em', 'Bb', 'Dm'];

const _ruaDaEstacao = '''
{title: Rua da Estação}
{artist: Banda Quintal}
{key: G}
{time: 4/4}
{tempo: 96}

[Verso 1]
[G]Eu deixei a janela aberta [D/F#]pra ouvir o trem passar
[Em]Cada vagão leva um pedaço [C]do que eu não soube falar
[G]Na calçada a chuva fina [D/F#]foi lavando a minha pressa
[Em]Quem espera na estação [C]já conhece essa con[D]versa

[Refrão]
[C]Fica mais um [D]pouco, a noite é [G]nossa [Em]
[C]Deixa o relógio [D]errar de pro[G]pósito
[C]Fica mais um [D]pouco, a rua é [Em]longa
E eu guar[Am7]dei pra você o melhor do ca[D4]minho [D]

[Verso 2]
[G]O café ficou na mesa [D/F#]e o jornal de anteontem
[Em]Eu contei todas as luzes [C]que acendiam lá no monte
[G]Se a saudade tem horário [D/F#]ela chega sem atraso
[Em]Senta aqui do meu lado [C]e me conta o teu re[D]trato

[Ponte]
[Am7]E se amanhã não tiver [Bm7]trem
[C]A gente vai a pé, tudo [D]bem
[Am7]O que é nosso não tem hora de che[D4]gar [D]

[Final]
[C]Fica mais um [D]pouco, a noite é [G]nossa
''';

/// O relógio das telas: hoje, às 18:30.
DateTime relogio() {
  final h = DateTime.now();
  return DateTime(h.year, h.month, h.day, 18, 30);
}

/// O dia a [dias] de hoje, como `AAAA-MM-DD`.
String emDias(int dias) {
  final h = relogio();
  return DateTime(h.year, h.month, h.day + dias).toString().substring(0, 10);
}

/// O próximo culto, daqui a três dias.
final String diaDoCulto = emDias(3);
final String culto = 'culto-da-manh-$diaDoCulto';

/// Grava o acervo de exemplo em [acervo] pela ponte real.
Future<void> semear(String acervo) async {
  await garantirBiblioteca(baseDir: acervo);
  final ids = <String>[for (var n = 0; n < 313; n++) _id(n)];
  for (var n = 0; n < ids.length; n++) {
    final titulo = '${_nomes[n % _nomes.length]} ${_fins[n ~/ _nomes.length]}';
    final tom = _tons[(n * 3) % _tons.length];
    final compasso = n % 11 == 5 ? '6/8' : (n % 7 == 3 ? '3/4' : '4/4');
    await salvarNaBiblioteca(
      baseDir: acervo,
      id: ids[n],
      chordpro: ids[n] == rua
          ? _ruaDaEstacao
          : '{title: $titulo}\n'
                '{artist: ${_artistas[(n * 7) % _artistas.length]}}\n'
                '{key: $tom}\n{time: $compasso}\n'
                '{tempo: ${64 + (n * 5) % 80}}\n\n'
                '[Verso 1]\n[$tom]Uma linha de exemplo para a cifra\n'
                '[$tom]Outra linha de exemplo no mesmo tom\n',
    );
  }
  final pessoas = <String>[];
  for (final (nome, funcoes) in <(String, List<String>)>[
    ('Ana', <String>['voz']),
    ('Bruno', <String>['violão', 'voz']),
    ('Carla', <String>['teclado']),
    ('Davi', <String>['baixo']),
    ('Edu', <String>['bateria']),
  ]) {
    final pessoa = await salvarPessoa(
      baseDir: acervo,
      nome: nome,
      telefones: const <String>[],
      emails: const <String>[],
      funcoes: funcoes,
      lider: nome == 'Ana',
      administrador: false,
    );
    pessoas.add(pessoa.id);
  }
  await salvarFormacao(
    baseDir: acervo,
    bandaId: 'local',
    nome: 'Domingo',
    integrantes: pessoas,
  );
  final wav = File('${Directory(acervo).parent.path}/silencio.wav')
    ..writeAsBytesSync(_umSegundoDeSilencio());
  for (var n = 0; n < ids.length; n += 4) {
    await anexarGravacao(baseDir: acervo, versaoId: ids[n], caminho: wav.path);
  }
  for (final (slug, nome, dias, tipo, hora, musicas)
      in <(String, String, int, String, String, int)>[
        ('casamento', 'Casamento Ana e Bruno', 58, 'outro', '17:00', 9),
        for (final d in <int>[-25, -18, -11, -4, 3])
          ('culto-da-manh', 'Culto da manhã', d, 'culto', '10:00', 6),
        ('ensaio-geral', 'Ensaio geral', 2, 'ensaio', '19:30', 5),
        ('vigilia', 'Vigília de Ano Novo', 7, 'culto', '22:00', 8),
      ]) {
    await salvarEventoAgenda(
      baseDir: acervo,
      id: '$slug-${emDias(dias)}',
      nome: nome,
      data: emDias(dias),
      tipo: tipo,
      horaInicio: hora,
      execucoes: <EntradaAgenda>[
        const EntradaAgenda(
          songId: rua,
          tom: 'A',
          capo: 2,
          bpm: 92,
          compasso: '4/4',
          notaTransicao: 'segura o último acorde',
          atribuicoes: <AtribuicaoAgenda>[],
        ),
        for (var i = 1; i < musicas; i++)
          EntradaAgenda(
            songId: ids[i * 17],
            tom: _tons[i % _tons.length],
            bpm: 70 + i * 6,
            atribuicoes: const <AtribuicaoAgenda>[],
          ),
      ],
      participantes: const <ParticipanteAgenda>[
        ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
        ParticipanteAgenda(nome: 'Bruno', papeis: <String>['violão', 'voz']),
        ParticipanteAgenda(nome: 'Carla', papeis: <String>['teclado']),
        ParticipanteAgenda(nome: 'Davi', papeis: <String>['baixo']),
        ParticipanteAgenda(nome: 'Edu', papeis: <String>['bateria']),
      ],
    );
  }
}

String _id(int n) => 'obra-${n.toString().padLeft(3, '0')}';

Uint8List _umSegundoDeSilencio() {
  const taxa = 8000;
  final b = BytesBuilder();
  void texto(String t) => b.add(t.codeUnits);
  void u32(int v) =>
      b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void u16(int v) =>
      b.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
  texto('RIFF');
  u32(36 + taxa * 2);
  texto('WAVEfmt ');
  u32(16);
  u16(1);
  u16(1);
  u32(taxa);
  u32(taxa * 2);
  u16(2);
  u16(16);
  texto('data');
  u32(taxa * 2);
  b.add(Uint8List(taxa * 2));
  return b.toBytes();
}

/// Uma banda de cinco vista por quem lidera, com um pedido de entrada na fila.
BandasFalsa bandaDeExemplo() => BandasFalsa()
  ..papel = PapelNaBanda.ancora
  ..nomeDaBanda = 'Banda Quintal'
  ..minhaChave = 'aa11'
  ..condutor = 'aa11'
  ..possoPublicar = true
  ..grupoAtivoId = 'a' * 64
  ..grupos = <GrupoDaTela>[
    GrupoDaTela(
      bandaId: 'a' * 64,
      nome: 'Banda Quintal',
      tipo: TipoDeGrupo.banda,
      papel: PapelGuardado.ancora,
      ativa: true,
      membros: 5,
    ),
    GrupoDaTela(
      bandaId: 'b' * 64,
      nome: 'Coral da Praça',
      tipo: TipoDeGrupo.coral,
      papel: PapelGuardado.membro,
      ativa: false,
      membros: 12,
    ),
  ]
  ..membros = <MembroVisto>[
    membroDe('aa11', 'Notebook da Ana', ehHost: true),
    membroDe('bb22', 'Redmi do Bruno'),
    membroDe('cc33', 'iPhone da Carla'),
    membroDe('dd44', 'Moto do Davi'),
  ]
  ..cifras = (CifrasFalsas()
    ..mostrar(
      novas: <Recebido>[
        recebidoDe(
          'obra-012',
          DestinoDoRecebido.nova,
          autor: 'bb22',
          conteudo: '{title: Rio de Quinta}\n',
        ),
      ],
    ))
  ..convite = ConviteGerado(
    texto: 'kentron://banda/entrar?c=${'exemplo-' * 20}',
    expiraEm: DateTime.now().millisecondsSinceEpoch ~/ 1000 + 540,
  )
  ..pedidos = const <PedidoVisto>[
    PedidoVisto(id: 'p1', nome: 'Tablet do Edu', codigo: '4821', chave: 'ee55'),
  ];
