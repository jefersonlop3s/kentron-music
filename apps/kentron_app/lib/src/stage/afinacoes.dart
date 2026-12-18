/// O catálogo de **afinações** do violão (E-005 F5.1/F5.2).
///
/// A frequência é **dado da apresentação**: as duas telas que precisam da
/// afinação (o afinador e o dicionário de posições) passam as cordas soltas em Hz
/// e o motor decide (ADR-0026). O catálogo não vive no motor — ele é da tela.
library;

import 'package:core_l10n/core_l10n.dart';

/// Uma **corda-alvo** de uma afinação: o rótulo (view) e a frequência (dado).
class CordaAlvo {
  const CordaAlvo(this.rotulo, this.hz);
  final String rotulo;
  final double hz;
}

/// Uma **afinação**: identificador (para o texto no ARB) e as cordas, grave→aguda.
class Afinacao {
  const Afinacao(this.id, this.cordas);
  final String id;
  final List<CordaAlvo> cordas;
}

/// Catálogo de afinações do violão. O motor mede/desenha; a tela rotula.
const List<Afinacao> kAfinacoes = <Afinacao>[
  Afinacao('e_standard', <CordaAlvo>[
    CordaAlvo('E2', 82.406_89),
    CordaAlvo('A2', 110.0),
    CordaAlvo('D3', 146.832_38),
    CordaAlvo('G3', 195.997_72),
    CordaAlvo('B3', 246.941_65),
    CordaAlvo('E4', 329.627_56),
  ]),
  Afinacao('eb', <CordaAlvo>[
    CordaAlvo('E♭2', 77.781_75),
    CordaAlvo('A♭2', 103.826_17),
    CordaAlvo('D♭3', 138.591_32),
    CordaAlvo('G♭3', 184.997_21),
    CordaAlvo('B♭3', 233.081_88),
    CordaAlvo('E♭4', 311.126_98),
  ]),
  Afinacao('drop_d', <CordaAlvo>[
    CordaAlvo('D2', 73.416_19),
    CordaAlvo('A2', 110.0),
    CordaAlvo('D3', 146.832_38),
    CordaAlvo('G3', 195.997_72),
    CordaAlvo('B3', 246.941_65),
    CordaAlvo('E4', 329.627_56),
  ]),
  Afinacao('dadgad', <CordaAlvo>[
    CordaAlvo('D2', 73.416_19),
    CordaAlvo('A2', 110.0),
    CordaAlvo('D3', 146.832_38),
    CordaAlvo('G3', 195.997_72),
    CordaAlvo('A3', 220.0),
    CordaAlvo('D4', 293.664_77),
  ]),
];

/// O nome da afinação no idioma do app.
String nomeDaAfinacao(CoreL10n l10n, String id) => switch (id) {
  'eb' => l10n.afinacaoMeioTom,
  'drop_d' => l10n.afinacaoDropD,
  'dadgad' => l10n.afinacaoDadgad,
  _ => l10n.afinacaoEStandard,
};
