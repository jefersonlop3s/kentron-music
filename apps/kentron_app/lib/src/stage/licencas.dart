/// Licenças de terceiros que acompanham o bundle (E-016 / GAP das fontes e o
/// modelo da ADR-0075).
///
/// A SIL OFL 1.1 exige que o texto da licença acompanhe cada cópia das fontes
/// IBM Plex Sans/Serif e JetBrains Mono. O arquivo `assets/fonts/OFL.txt` vai no
/// bundle (pubspec) e entra no `LicenseRegistry` para a página nativa de
/// licenças (`showLicensePage`) exibi-lo junto com os pacotes.
library;

import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;

/// Caminho do texto OFL empacotado no app.
const String caminhoDaLicencaDasFontes = 'assets/fonts/OFL.txt';

/// Famílias de fontes cujo texto OFL acompanha o app.
const List<String> fontesComOfl = <String>[
  'IBM Plex Sans',
  'IBM Plex Serif',
  'JetBrains Mono',
];

/// A licença MIT do rastreador de batidas empacotado (ADR-0075).
const String caminhoDaLicencaDoRastreador =
    'assets/models/LICENSE-beat_this.txt';

/// O nome com que ele aparece na lista de licenças.
const String rastreadorComMit = 'Beat This!';

/// Licença e aviso de quem desenha a partitura na tela (Apache-2.0), que entra
/// compilado no núcleo e por isso a lista de pacotes não mostra sozinha.
const String caminhoDaLicencaDoDesenho =
    'assets/licenses/LICENSE-stand-engraver.txt';

/// O nome com que ele aparece na lista de licenças.
const String desenhoDaPartitura = 'stand-engraver';

bool _registradas = false;

/// Registra a licença das fontes no `LicenseRegistry` uma única vez por
/// processo. Chamada no `main` antes do `runApp`, e pelos testes de licença.
void registrarLicencasDoApp() {
  if (_registradas) return;
  _registradas = true;
  LicenseRegistry.addLicense(() async* {
    final texto = await rootBundle.loadString(caminhoDaLicencaDasFontes);
    yield LicenseEntryWithLineBreaks(fontesComOfl, texto);
    yield LicenseEntryWithLineBreaks(const <String>[
      rastreadorComMit,
    ], await rootBundle.loadString(caminhoDaLicencaDoRastreador));
    yield LicenseEntryWithLineBreaks(const <String>[
      desenhoDaPartitura,
    ], await rootBundle.loadString(caminhoDaLicencaDoDesenho));
  });
}
