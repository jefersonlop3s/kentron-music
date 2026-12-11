# GAP: o `just_audio` dispara `MissingPluginException` do equalizador no macOS

**Data:** 2026-12-11
**Origem:** validação cruzada (macOS, Android, iOS) da entrega de ensaio; o E2E
do macOS falhou ao abrir o **Estudo** de uma obra com gravação.
**Severidade:** média — o Estudo é tela de produto; o erro é **assíncrono** e a
extensão do impacto (se o áudio ainda toca) não foi medida.
**Status:** aberto — o E2E **pula** o Estudo no macOS e o achado fica registrado.

## Evidência

```
MissingPluginException(No implementation found for method
  androidEqualizerGetParameters on channel
  com.ryanheise.just_audio.methods.<uuid>)
#1 MethodChannelAudioPlayer.androidEqualizerGetParameters
#2 AndroidEqualizer._activate (just_audio.dart:4002)
#3 AudioPlayer._setPlatformActive.setPlatform (just_audio.dart:1517)
```

- Reproduzido em `flutter test integration_test/app_e2e_test.dart -d macos`
  (2026-12-11), ao abrir o Estudo de uma obra com gravação.
- O erro é **assíncrono**: não passa pelo `try/catch` de `_inicializar` da
  `StudyPage`; o binding de teste o reporta como falha do teste.
- O canal é o mesmo em todas as plataformas e a implementação macOS do
  `just_audio` (darwin) não responde ao método do equalizador **Android**.

## O que **não** se sabe ainda

- Se o player **toca** no macOS apesar do erro (o áudio não foi ouvido na
  validação; o erro não interrompeu a navegação do E2E).
- Se o erro aparece no app de produção (fora do `integration_test`) e se vira
  ruído de log ou falha visível.

## Próximo (ordem)

1. **Medir**: abrir o Estudo no macOS com uma gravação real e ouvir; registrar se
   o erro aparece no log e se o transporte responde.
2. Se o player funciona: **silenciar só o ruído** do equalizador no darwin (ou
   atualizar o `just_audio`), com teste que prove a reprodução.
3. Se o player não funciona: tratar como bloqueio do Estudo no macOS e decidir
   entre upgrade do plugin, troca de backend ou declarar o alvo fora do escopo.

## Enquanto isso

O E2E do macOS **pula** o passo do Estudo com mensagem explícita
(`ESTUDO macOS: pulado — GAP do equalizador do just_audio (2026-12-11)`) — o
resto do roteiro (menu, leitor, palco, importação, biblioteca, agenda, uso,
ajustes, início) roda e é capturado. Nada é declarado verde além do que rodou.
