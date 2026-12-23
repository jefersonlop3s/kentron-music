# Prévia de telas (mock) — ADR-0024

Este diretório é a **prévia navegável** do app que o brief de frontend
(2026-11-30) desenha. Ele **não é o produto**: é o artefato descartável de
revisão do desenho (ADR-0023, proposta) e o alvo visual das frentes de
integração (E-005/E-006). A decisão e as regras estão na
[ADR-0024](../../../../../docs/adr/0024-previa-de-telas-em-mock.md).

## Como rodar

```sh
cd apps/kentron_app
flutter run -t lib/main_preview.dart
```

A entrada abre direto na **barra de 5 abas** — `Biblioteca · Estudo · Banda ·
Agenda · Palco` (o onboarding saiu do mock quando virou tela real no app). O
ícone de grade na barra superior abre o **índice de telas**: as famílias que
**ainda** estão em mock, mais o cartão "Já no app, com dado real" com as que
saíram. No app real, o mesmo fluxo é alcançável pelo botão **“Prévia de telas
(mock)”** da `HomeScreen`.

**Saíram da prévia pela ADR-0024 §4** (a E-005 ligou ao dado real): importação
de áudio (F1.2), biblioteca, leitor clássico, estudo, dicionário de acordes,
agenda, onboarding e banda (E-006). As abas do shell continuam existindo — elas são o desenho da navegação
(ADR-0023) — e mostram um aviso honesto no lugar do mock.

## Regras (o que a prévia não pode)

- **Zero FFI**: nada aqui importa `lib/src/rust/` nem o `kentron_ffi`.
- **Zero letra de terceiro**: as frases cantadas são inventadas e rotuladas
  (`letra de exemplo`); o teste `a prévia não carrega letra de terceiro`
  reprova se um fragmento proibido aparecer.
- **Zero número do motor sem rótulo**: telemetria exibida é *fixture*
  identificada como exemplo.
- **pt-BR hardcoded é dívida declarada**: a fase de l10n (strings → ARB com
  paridade nos 3 idiomas) é o portão para uma tela *virar produto* (F7 da
  [E-004](../../../../../docs/epics/E-004-previa-navegavel-das-telas.md)).
- **Remoção**: quando uma tela for ligada ao dado real, a versão da prévia sai
  no mesmo commit que a substitui (ADR-0024 §4).

## Onde vive o quê

```
lib/src/preview/
  (o tema vive em `lib/src/design/kentron_theme.dart` — é do app, não da prévia)
  models.dart                modelos de apresentação (não tocam o domínio)
  mock_data.dart             fixtures rotuladas
  widgets/common.dart        componentes do design (top bar, nav, chord card, cue, fader…)
  screens/                   as famílias que ainda são mock (4 famílias: palco, workstation, projeção & FOH, ajustes)
  shell.dart                 barra de 5 abas
  preview_root.dart          shell direto (sem MaterialApp próprio)
```

Fontes do design (IBM Plex + JetBrains Mono, SIL OFL): `assets/fonts/`.
