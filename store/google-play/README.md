# Ficha da Google Play — recursos gráficos

Arquivos prontos para a seção **Grow users → Store presence → Main store listing → Graphics** do Play Console. As especificações foram conferidas na ajuda oficial ([Add preview assets to showcase your app](https://support.google.com/googleplay/android-developer/answer/9866151)) em 2026-12-22.

## O que enviar

| Campo do Play Console | Arquivo | Especificação | Status |
|---|---|---|---|
| **App icon** (ícone do aplicativo) | [`icone-512.png`](icone-512.png) | 512 × 512 px · PNG 32-bit com canal alfa · até 1 MB | 2,6 KB · RGBA · quadrado cheio (a Play aplica o canto arredondado) |
| **Feature graphic** (gráfico de recursos) | [`grafico-de-recursos-1024x500.png`](grafico-de-recursos-1024x500.png) | 1024 × 500 px · PNG 24-bit sem alfa ou JPEG | 24-bit RGB, sem alfa · texto e marca no centro |
| **Phone screenshots** (capturas de telefone) | [`screenshots/`](screenshots) — 10 arquivos | 2 a 8 · 1080 × 1920 px (9:16) · PNG 24-bit sem alfa · até 8 MB cada | 1080 × 1920 · RGB · ~86–194 KB cada |
| **Large screens / PC** (Chromebook e tablets) | [`screenshots-pc/`](screenshots-pc) — 7 arquivos | mínimo 4 · 16:9 paisagem · 1080–7680 px por lado · PNG 24-bit sem alfa | 1920 × 1080 · RGB · ~64–106 KB cada |

**Telefone:** o Play Console aceita no máximo **8** capturas de telefone, e há **10** arquivos. Sugestão de envio: `01` → `02` → `03` → `10` → `04` → `05` → `07` → `09` (ficam como alternativas `06-dicionario-de-acordes` e `08-ajustes`). A `10-partitura` usa uma música inventada, desenhada pelo núcleo do app.

**PC / telas grandes:** o Play Console de apps traz a seção **Large screens** (Chromebook e tablets); não há um campo separado chamado "PC" para apps Android comuns (o "PC" do Google Play é o programa de jogos). Use os 7 arquivos de `screenshots-pc/` na seção de telas grandes — todos em 1920 × 1080 (16:9), com o layout largo do app (barra inferior de navegação). Se o seu Console exibir um bloco "PC", são estes os arquivos.

### Textos alternativos (alt text, até 140 caracteres)

- **App icon:** Ícone do Kentron: quadrado verde-esmeralda com símbolo de onda sonora em verde-claro.
- **Feature graphic:** Kentron Music Hub: repertório, estudo e palco para bandas e equipes de louvor. Cifras, setlists, ensaio, palco e banda em rede local.
- **01-biblioteca:** Tela Biblioteca do Kentron com lista de músicas, artistas e ícones de cifra e áudio.
- **02-leitor-de-cifra:** Tela do leitor de cifra do Kentron mostrando acordes sobre a letra, tom G e compasso 4/4.
- **03-estudo:** Tela Estudo do Kentron com player, andamento em BPM, loop A-B, palhetada e diagramas de acordes.
- **04-agenda:** Tela Agenda do Kentron com culto e ensaio, datas, quantidade de músicas e participantes.
- **05-banda:** Tela Banda do Kentron com convite por QR Code e músicos conectados à rede local.
- **06-dicionario-de-acordes:** Tela Dicionário de acordes do Kentron com notas do acorde G e posições no braço do violão.
- **07-onboarding:** Tela de importação de repertório do onboarding do Kentron com áudio, cifra, pasta de músicas e planilha.
- **08-ajustes:** Tela de Ajustes do Kentron com idioma da interface, acidentes das cifras e sistema de notação.
- **09-inicio:** Tela Início do Kentron com resumo da biblioteca, da agenda e o atalho para importar áudio.
- **10-partitura:** Tela Partitura do Kentron com voz e baixo, acordes sobre a pauta e o aviso de revisão.

### Alt texts das capturas de PC / telas grandes

- **PC 01-biblioteca:** Tela Biblioteca do Kentron em tela larga, com tabela de músicas, artistas e barra de navegação inferior.
- **PC 02-leitor-de-cifra:** Tela do leitor de cifra do Kentron em tela larga, com acordes sobre a letra, tom G e compasso 4/4.
- **PC 03-estudo:** Tela Estudo do Kentron em tela larga com player, andamento, loop A-B, palhetada e diagramas de acordes.
- **PC 04-agenda:** Tela Agenda do Kentron em tela larga com cultos e ensaios, datas, músicas e participantes.
- **PC 05-banda:** Tela Banda do Kentron em tela larga com convite por QR Code, pedidos de entrada e músicos.
- **PC 06-inicio:** Tela Início do Kentron em tela larga com resumo da biblioteca, agenda e atalho de importar áudio.
- **PC 07-ajustes:** Tela de Ajustes do Kentron em tela larga com idioma, acidentes das cifras e sistema de notação.

A descrição breve e a descrição completa estão em [`descricao-pt-br.md`](descricao-pt-br.md).

## Política de Privacidade (link da ficha)

No Play Console, em **App content → Privacy policy**, use:

```text
https://github.com/jefersonlop3s/kentron-music/blob/main/docs/legal/politica-de-privacidade.md
```

O arquivo-fonte é `docs/legal/politica-de-privacidade.md`. O endereço já está público na `main` do `origin` (blob e raw conferidos em 2026-12-23). A versão em texto puro equivalente é `https://raw.githubusercontent.com/jefersonlop3s/kentron-music/main/docs/legal/politica-de-privacidade.md`.

## Marca e ícones do app

O ícone do app é a própria marca do produto — a caixa esmeralda (`#10694E`) com o glifo de onda (`Icons.graphic_eq`, `#87D6B5`) do `KentronLogo` em `apps/kentron_app/lib/src/design/kentron_widgets.dart`; antes, os ícones das plataformas ainda eram o logo padrão do Flutter. Os arquivos-fonte ficam em `apps/kentron_app/assets/brand/`:

- `icone-mestre-1024.png` — quadrado cheio, opaco (ícone da loja, iOS e web);
- `icone-arredondado-1024.png` — cantos arredondados com transparência (Android legado, macOS, Windows, favicon);
- `icone-adaptativo-frente-432.png` — camada de frente do ícone adaptativo Android (fundo transparente, glifo na zona segura);
- `icone-monocromatico-432.png` — camada monocromática do ícone adaptativo (Android 13+).

A partir deles foram atualizados os ícones de Android (legado + `mipmap-anydpi-v26/ic_launcher.xml` com cor de fundo `#10694E` + camadas frente/monocromática), iOS (sem canal alfa), macOS, web e Windows (`.ico` multi-tamanho).

## Como regerar

As fontes da marca, o ícone da loja, o gráfico de recursos e as capturas de telefone (1080×1920) e de PC/telas grandes (1920×1080) são gerados pelo teste de widget (fontes e telas reais do app, sem a faixa DEBUG):

```bash
cd apps/kentron_app
flutter test test/loja_google_play_test.dart --dart-define=CAPTURAS_LOJA=true
```

O teste grava PNGs RGBA em `assets/brand/` e em `store/google-play/`. Para cumprir o “24-bit PNG sem alfa” do gráfico e das capturas, remova o canal alfa depois de regerar:

```bash
for f in ../../store/google-play/grafico-de-recursos-1024x500.png ../../store/google-play/screenshots/*.png ../../store/google-play/screenshots-pc/*.png; do
  ffmpeg -y -loglevel error -i "$f" -pix_fmt rgb24 "$f.rgb.png" && mv "$f.rgb.png" "$f"
done
```

Os dados das capturas são fictícios (títulos, artistas, pessoas e letras inventados); nenhum áudio toca e nenhuma cifra real de terceiro é exibida. As capturas de telefone mostram as telas reais do app em 360 × 640 dp a 3×; as de PC/telas grandes, em 1280 × 720 dp a 1,5× (1920 × 1080).
