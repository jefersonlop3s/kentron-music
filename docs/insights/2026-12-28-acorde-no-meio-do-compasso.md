# Acorde no meio do compasso (2026-12-28)

**Decisão do dono:** *"Não façamos nada, apenas escreva o insight. Não vamos
gastar energia com isso agora."* Nada foi mudado no motor.

## O caso, do palco

Blues de 12 compassos em lá: `A7 A7 A7 A7 | D7 D7 A7 A7 | E7 D7 A7 E7`. No
compasso 12, *"na metade do compasso coloco um F7 e volto para o E7, resolvendo
em A"*: é o `V → V# → V → I`, com a tensão durando parte de um compasso. O dono
vê utilidade nisso também para riffs.

## O que o motor faz hoje

- **Cifra:** um acorde por compasso
  ([ADR-0073](../adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md),
  decisão aceita). A revisão também descarta o micro-acorde do detector
  ([ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md)).
- **Partitura:** divide o compasso em duas metades quando o baixo confirma a
  fundamental de cada uma.
- **Texto da cifra só de acordes:** não tem barra de compasso e junta acordes
  repetidos; dois acordes num compasso apareceriam como um compasso cada.

## Medido

**Turnaround sintético** (compassos de 2 s em 4/4: `E7`; `E7 E7 F7 E7`; `A7`): a
cifra escreve `E` nos dois primeiros e `A` no terceiro; o `F7` some e a partitura
não divide o compasso. O exemplo não passa pelo detector, por isso sai sem a
sétima.

**24 músicas** (4336 compassos, stems sem a bateria):

| Sinal | Compassos | Quanto vale |
|---|---|---|
| Divisão em metades com o baixo (a da partitura) | 64 (1%) | 37 em *Infinitamente Mais* (Resgate), quase sempre `B \| F#`; não conferido de ouvido |
| Detector por croma com duas fundamentais | 38% | Alto demais para ser todo real; não serve de prova |

## Se um dia voltar

1. **Meio compasso na cifra:** levar à cifra o que a partitura já divide.
   Precisa de barra de compasso no texto e de emenda à ADR-0073. Estimativa:
   cerca de 1 h de trabalho do agente.
2. **Passagem de um tempo** (o `E7 F7 E7`): detecção nova por tempo, que aceite
   o acorde cercado pelo mesmo acorde e separe *blue note*, riff e solo.
   Estimativa: 3 a 5 h, mais o ouvido do dono. Antes, uma música em que ele
   saiba onde estão as passagens.

**Riff não é acorde:** riff de notas soltas pertence à partitura e à tablatura,
que já escrevem as notas de cada instrumento; na cifra entra a passagem de
acordes.
