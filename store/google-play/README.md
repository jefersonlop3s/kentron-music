# Ficha da Google Play — recursos gráficos

Arquivos prontos para a seção **Grow users → Store presence → Main store listing → Graphics** do Play Console. As especificações foram conferidas na ajuda oficial ([Add preview assets to showcase your app](https://support.google.com/googleplay/android-developer/answer/9866151)) em 2026-12-22.

## O que enviar

| Campo do Play Console | Arquivo | Especificação | Status |
|---|---|---|---|
| **App icon** (ícone do aplicativo) | [`icone-512.png`](icone-512.png) | 512 × 512 px · PNG 32-bit com canal alfa · até 1 MB | 2,6 KB · RGBA · quadrado cheio (a Play aplica o canto arredondado) |
| **Feature graphic** (gráfico de recursos) | [`grafico-de-recursos-1024x500.png`](grafico-de-recursos-1024x500.png) | 1024 × 500 px · PNG 24-bit sem alfa ou JPEG | 24-bit RGB, sem alfa · texto e marca no centro |
| **Phone screenshots** (capturas de telefone) | [`screenshots/`](screenshots) — 8 arquivos | 2 a 8 · 1080 × 1920 px (9:16) · PNG 24-bit sem alfa · até 8 MB cada | enviar os 8, na ordem dos nomes |
| **Large screens** (tablets de 7" e 10", Chromebook) | [`screenshots-pc/`](screenshots-pc) — 6 arquivos | 16:9 · 1080–7680 px por lado · PNG 24-bit sem alfa | 1920 × 1080 |

As capturas são telas reais do app, tiradas num Android com o acervo inventado das medições de UX, dentro de uma moldura com a chamada de venda. Envie **os mesmos 6** nos campos de tablet de 7" e de 10".

### Textos alternativos (alt text, até 140 caracteres)

- **App icon:** Ícone do Kentron: quadrado verde-esmeralda com símbolo de onda sonora em verde-claro.
- **Feature graphic:** Kentron: do áudio à cifra, da cifra ao palco. Para bandas e equipes de louvor.
- **01-palco:** Cifra no palco, com o acorde sobre a sílaba, tom do dia e a próxima música.
- **02-importar-cifra:** Cifra lida de uma gravação, para conferir e salvar.
- **03-estudo-ouvir:** Estudo com a escolha do instrumento a ouvir, loop e andamento.
- **04-partitura:** Partitura da banda com voz, baixo e acordes.
- **05-banda-convite:** Convite por QR Code para entrar na banda.
- **06-evento:** Culto com a ordem das músicas, tom, andamento e quem toca.
- **07-dicionario:** Dicionário de acordes com diagramas de violão.
- **08-biblioteca:** Biblioteca de músicas com busca e filtros.

As de tela grande repetem o texto das de 01 a 06.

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

1. Tire as capturas num emulador Android (e, para a Microsoft Store, numa máquina Windows):

```bash
cd apps/kentron_app
flutter drive --driver=test_driver/loja.dart --target=integration_test/loja_capturas_test.dart \
  --dart-define=LOJA_TELAS=celular,tablet -d emulator-5554
# no Windows: set LOJA_SISTEMA=windows e --dart-define=LOJA_TELAS=pc -d windows
```

As imagens ficam em `build/loja/<sistema>/<formato>/`; copie as do Windows para `build/loja/windows/`.

2. Monte as artes, com os ícones de marca:

```bash
flutter test test/loja_google_play_test.dart --dart-define=CAPTURAS_LOJA=true
```

3. Tire o canal alfa, que a Play não aceita no gráfico nem nas capturas:

```bash
for f in ../../store/google-play/grafico-de-recursos-1024x500.png ../../store/google-play/screenshots*/*.png ../../store/microsoft-store/screenshots/*.png; do
  ffmpeg -y -loglevel error -i "$f" -pix_fmt rgb24 "$f.rgb.png" && mv "$f.rgb.png" "$f"
done
```

Os dados são inventados (títulos, artistas, pessoas e letras); nenhuma cifra de terceiro aparece.
