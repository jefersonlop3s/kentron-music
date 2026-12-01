# GAP: o separador estoura a memória no aparelho (pico ~5 GB para uma faixa de 168 s)

**Data:** 2026-12-01
**Origem:** Prova em dispositivo do caminho completo da E-005 (`instalar o peso → separar`) em Android 16 arm64
**Severidade:** **Bloqueante** para o aceite (a) da E-005 no aparelho — o download e a instalação funcionam; a **separação** roda uma vez e é **morta pelo sistema** na repetição, mesmo com 6 GB de RAM no emulador.
**Status:** **Aberto** — medido, com causa provável localizada no motor; **não corrigido**.

---

## Metodologia

O teste de integração `apps/kentron_app/integration_test/pesos_e_stems_real_test.dart` faz, dentro do app: consulta o estado do peso → **baixa da origem oficial** (136.428.532 bytes, sha256 conferido) → **separa** uma gravação real do dono (`HINO 092`, MP3 48 kHz, **167,8 s**, 5.240.169 bytes, empurrada para o app storage) → confere os 6 stems em disco.

```bash
adb push "<hino>.mp3" /data/local/tmp/audio.mp3
adb shell run-as com.kentron.kentron_app cp /data/local/tmp/audio.mp3 files/audio.mp3
flutter test integration_test/pesos_e_stems_real_test.dart -d emulator-5554 -DREAL_AUDIO=audio.mp3
```

Memória amostrada por `adb shell dumpsys meminfo com.kentron.kentron_app` durante a execução, e o motivo da morte lido no `logcat` (`lowmemorykiller`).

## Achados (medidos)

| execução | aparelho | resultado |
|---|---|---|
| 1ª | emulador **2 GB** | download **OK em 24 s**; separação **morta** — `lowmemorykiller: Kill 'com.kentron.kentron_app' … to free **1.183.084 kB rss**, **1.559.544 kB swap**` |
| 2ª | emulador **6 GB** | download **OK em 30 s**; separação **OK em 116 s** (`htdemucs_6s`, `cache=false`, 6 stems escritos) |
| 3ª | emulador **6 GB** | download **OK em 36 s**; separação **morta** — `to free **3.117.656 kB rss**, **2.507.120 kB swap**`; **pico de PSS amostrado: 5.226.441 kB** (Native Heap **2.803.883 kB**) |

⇒ **A separação passa de 5 GB** para uma faixa de 168 s e é **marginal** em 6 GB: uma execução completa, outra morta. Não é "o emulador é pequeno": é o consumo do motor.

## Causa provável (no código, não suposto)

`crates/mir_engine/src/stems_onnx.rs` mantém tudo em memória até o fim:

1. **`saidas` = 6 buffers do tamanho da faixa inteira** (`total * N_CANAIS` em `f32`). Para 168 s a 44,1 kHz estéreo: **~59 MB por stem**, ~355 MB pelos seis.
2. **`resultado` clona cada stem** (`saidas[s].clone()`), duplicando o que já existia: **+355 MB** só de cópia.
3. **O áudio é duplicado em dois canais** no `preparar_audio` (o motor é mono; o modelo pede 2 entradas) e a saída carrega `N_CANAIS = 2` — se o consumidor usa um canal, **metade da saída é desperdício**.
4. **A sessão `ort`** do `htdemucs_6s` soma cerca de **1 GB** de ativações (medido no host: ~1,1 GB de RAM), e o overlap-add aloca janelas por segmento.

O que explica os 5,2 GB é a soma: sessão + 6 saídas + a cópia das 6 saídas + o áudio decodificado + o buffer de entrada duplicado.

## Direção da correção (a medir depois)

1. **Sem `clone`**: devolver por movimento (`saidas` consumido), o que já corta ~355 MB neste caso.
2. **Escrever cada stem em disco por segmento** (o consumidor — a ponte — só precisa dos caminhos): elimina os 6 buffers de faixa inteira, que é a maior parcela.
3. **Mono de ponta a ponta** onde o segundo canal não é usado: corta ~50% da saída.
4. **Declarar o requisito** enquanto não houver correção: a tela deve **recusar** a separação quando a memória disponível não sustentar, com mensagem clara — hoje o app é **morto pelo sistema sem dizer nada** (o pior modo de falha).
5. Opcional: modelo com menos memória (quantização) ou separação no host.

## O que **já** está provado (e não depende deste GAP)

- **download real no aparelho**: 136.428.532 bytes em **24–36 s**, `retomado=false`, sha256 conferido;
- **instalação**: o arquivo vai para `<app>/…/.kentron/library/modelos/htdemucs_6s.onnx` e o estado fica `instalado`;
- **separação quando a memória alcança**: 6 stems em **116 s** para 168 s de áudio (≈1,4× o tempo real no emulador arm64), com hash e separador declarados.

## Evidência bruta

```
lowmemorykiller: Kill 'com.kentron.kentron_app' (3590), uid 10213, oom_score_adj 0
  to free 1183084kB rss, 1559544kB swap   # emulador 2 GB

lowmemorykiller: Kill 'com.kentron.kentron_app' (5006), uid 10214, oom_score_adj 0
  to free 3117656kB rss, 2507120kB swap   # emulador 6 GB, 3ª execução
PICO_PSS_KB=5226441   # amostragem por dumpsys meminfo
```
