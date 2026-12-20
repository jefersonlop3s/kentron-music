import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/instrumento_do_musico.dart';
import 'package:material_ui/material_ui.dart';

/// Os modelos viajam **empacotados** com o app (bundle), sob a licença
/// proprietária dos pesos (`models/LICENSE`); não há download em rede.
Future<List<int>>? _modeloPiano;
Future<List<int>>? _modeloQuatro;

/// Carrega os assets uma vez e classifica a gravação pela ponte.
///
/// O trabalho pesado (decodificar, extrair as 50 features e rodar os dois ONNX)
/// fica no Rust; aqui só se lê o asset e se repassa.
Future<MaterialResumo> classificarMaterialDaGravacao(String caminho) async {
  _modeloPiano ??= _carregar('assets/models/modelo_piano_preproc.onnx');
  _modeloQuatro ??= _carregar('assets/models/modelo_material_preproc.onnx');
  return classificarMaterial(
    caminho: caminho,
    modeloPiano: await _modeloPiano!,
    modeloQuatro: await _modeloQuatro!,
  );
}

Future<List<int>> _carregar(String chave) async {
  final dados = await rootBundle.load(chave);
  return dados.buffer.asUint8List(dados.offsetInBytes, dados.lengthInBytes);
}

/// O rótulo público: nylon e aço são **violão** (ADR-0019, emenda 2026-12-13);
/// o detalhe só aparece quando o motor tem evidência forte.
String rotuloDoMaterial(CoreL10n l10n, MaterialResumo material) {
  switch (material.publico) {
    case MaterialPublico.piano:
      return l10n.materialPiano;
    case MaterialPublico.violao:
      return switch (material.detalhe) {
        MaterialDetalhe.nylon =>
          '${l10n.materialViolao} (${l10n.materialDetalheNylon})',
        MaterialDetalhe.aco =>
          '${l10n.materialViolao} (${l10n.materialDetalheAco})',
        null => l10n.materialViolao,
      };
    case MaterialPublico.guitarra:
      return l10n.materialGuitarra;
    case MaterialPublico.indefinido:
      return l10n.materialIndefinido;
  }
}

/// O rótulo localizado de uma opção de **seu instrumento**.
String rotuloDoInstrumentoDoMusico(
  CoreL10n l10n,
  InstrumentoDoMusico instrumento,
) => switch (instrumento) {
  InstrumentoDoMusico.violao => l10n.materialViolao,
  InstrumentoDoMusico.guitarra => l10n.materialGuitarra,
  InstrumentoDoMusico.piano => l10n.materialPiano,
  InstrumentoDoMusico.teclado => l10n.materialTeclado,
  InstrumentoDoMusico.contrabaixo => l10n.materialContrabaixo,
  InstrumentoDoMusico.bateria => l10n.materialBateria,
  InstrumentoDoMusico.voz => l10n.materialVoz,
};

/// As duas hipóteses mais prováveis quando o motor **abstém** — nomes, não
/// porcentagens (as probabilidades não são calibradas).
List<String> candidatosDoMaterial(CoreL10n l10n, MaterialResumo material) {
  final itens = <(String, double)>[
    (l10n.materialPiano, material.piano),
    (l10n.materialViolao, material.violao),
    (l10n.materialGuitarra, material.guitarra),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return <String>[for (final item in itens.take(2)) item.$1];
}

/// A seção **Instrumento** do import: a medição do material da gravação e a
/// escolha de **seu instrumento** (o que o músico toca).
///
/// A classificação é sob demanda porque carrega 9,6 MB de pesos e roda dois
/// ONNX; a análise musical (BPM/tom) continua automática. A escolha do músico
/// é separada: a medição descreve o áudio, e o instrumento do músico é opcional
/// e persistido em `ajustes.json` pela tela.
class SecaoMaterial extends StatelessWidget {
  const SecaoMaterial({
    super.key,
    required this.material,
    required this.classificando,
    required this.erro,
    required this.onIdentificar,
    this.motivoMix,
    required this.instrumento,
    required this.onInstrumento,
    this.erroInstrumento,
    required this.l10n,
  });

  final MaterialResumo? material;
  final bool classificando;
  final String? erro;

  /// Quando o gate de mix barra o áudio: a razão medida (bateria/voz).
  final String? motivoMix;
  final VoidCallback onIdentificar;

  /// O instrumento do músico (escolha manual, `null` = ainda não escolhido).
  final InstrumentoDoMusico? instrumento;
  final ValueChanged<InstrumentoDoMusico> onInstrumento;
  final String? erroInstrumento;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          KentronSectionTitle(l10n.materialTitulo),
          const SizedBox(height: 8),
          if (classificando)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(),
            )
          else if (motivoMix != null) ...<Widget>[
            KentronSectionTitle(l10n.materialMix),
            const SizedBox(height: 4),
            Text(motivoMix!, style: texto.bodySmall),
          ] else if (material != null) ...<Widget>[
            Text(rotuloDoMaterial(l10n, material!), style: texto.headlineSmall),
            if (material!.publico == MaterialPublico.indefinido)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.materialCandidatos(
                    candidatosDoMaterial(l10n, material!).join(' · '),
                  ),
                  style: texto.bodySmall,
                ),
              ),
          ] else if (erro != null)
            Text(l10n.materialFalhou, style: texto.bodySmall)
          else
            OutlinedButton.icon(
              onPressed: onIdentificar,
              icon: const Icon(Icons.music_note_outlined),
              label: Text(l10n.materialIdentificar),
            ),
          const SizedBox(height: 16),
          Text(
            l10n.materialSeuInstrumento,
            style: texto.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              for (final opcao in kInstrumentosDoMusico)
                ChoiceChip(
                  key: ValueKey<String>(
                    'seu-instrumento-${idDoInstrumentoDoMusico(opcao)}',
                  ),
                  label: Text(rotuloDoInstrumentoDoMusico(l10n, opcao)),
                  selected: instrumento == opcao,
                  onSelected: (_) => onInstrumento(opcao),
                ),
            ],
          ),
          if (erroInstrumento != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.materialInstrumentoSalvarFalhou(erroInstrumento!),
                style: texto.bodySmall?.copyWith(color: cores.error),
              ),
            ),
        ],
      ),
    );
  }
}
