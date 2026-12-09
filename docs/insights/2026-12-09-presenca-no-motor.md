# Presença de escuta no motor: medida no stem real (2026-12-09)

O A/B do dono validou **+6 dB em 1,2–5 kHz** para o teclado (3/3 músicas com
teclado). Faltava **aplicar** — e o `just_audio` não resolve: o
`DarwinAudioEffect` é **mixin vazio** (medido hoje), então iOS e web não têm EQ.

## 1. O que foi implementado

`mir_engine::presenca` — um **peaking** de um estágio (RBJ audio EQ cookbook),
centrado na **média geométrica** de 1,2 k e 5 k (**2 449 Hz**), com largura de
**2,06 oitavas** (a banda validada) e o ganho pedido no centro. Um estágio só, e
não uma soma de bandas: a curva é descrita por três números que o dono ouviu.

- **Estéreo preservado** canal a canal (filtrar o mono destruiria a imagem).
- **Ganho 0 devolve o áudio intacto** — desligado não pode alterar amostra.
- **Sem clipar**: se o realce passar de 1,0, o resultado inteiro é atenuado só o
  suficiente para o pico ficar em 0,98.
- `aplicar_em_arquivo` grava o realce **ao lado** (`<stem>_presenca.wav`); o
  arquivo do stem continua **cru**, como manda a ADR-0033.

## 2. Medido no stem real (`11/teclado.wav`)

LTAS por banda de oitava, cru × com presença:

| banda | cru | com presença | delta |
|---|---|---|---|
| 125 Hz | 17,9 | 17,9 | **+0,0** |
| 250 Hz | 24,9 | 25,0 | +0,1 |
| 500 Hz | 17,8 | 18,3 | +0,5 |
| **1 kHz** | 11,0 | 13,0 | **+2,0** |
| **2 kHz** | 1,7 | 6,6 | **+4,9** |
| **4 kHz** | −15,6 | −10,5 | **+5,1** |
| 8 kHz | −34,0 | −32,2 | +1,8 |
| 16 kHz | −53,0 | −52,7 | +0,3 |

O pico cai entre 2 e 4 kHz (onde a banda está centrada) e o grave fica
**intacto** — é a curva do A/B, agora medida no material, não só no sintético do
teste.

## 3. Onde cada caminho vale

| alvo | caminho | provado como |
|---|---|---|
| Android, iOS, web | **render no núcleo** → arquivo `_presenca.wav` | 5 testes de unidade + 1 da ponte (arquivo, estéreo, banda) + 1 de widget (caminho aberto) |
| Android, opcional | **EQ do sistema** (`AndroidEqualizer`) | **não medido**: as bandas são **do aparelho** e não caem em 2,45 kHz — a curva não é a validada. É opção explícita, e a tela **desliga o toggle** se o efeito não aplicar, em vez de fingir |

O padrão é o render do núcleo em todos os alvos. O EQ do sistema existe no
Android porque o dono pediu os dois caminhos; ele **não** substitui a curva
validada.
