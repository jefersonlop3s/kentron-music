# O que prometemos, e onde a promessa está (2026-12-10)

Confronto entre a **promessa escrita** e o **estado medido**. As fontes são
[ADR-0002](../adr/0002-primeira-release-cifra-e-projecao.md) e o
[ROADMAP](../ROADMAP.md) — não a memória da sessão.

## 1. A promessa, nas palavras do projeto

- **A primeira release pública é o R1**: leitor `.cho` / `.musicxml` / `.atex`,
  transposição, notação em **4 sistemas**, setlist local, estilos, **exportação
  OpenLyrics/Holyrics**, **Browser Source do OBS** (controle manual), idiomas da
  faixa 1 (**pt-BR, en-US, es-419**). **Sem rede.**
- **Portão do R1**: *"uma igreja piloto usa no culto, offline, em pt-BR ou
  es-419."*
- **Teste fechado da Google Play** (12 testadores por 14 dias) **deve começar
  durante o R1**.
- **O MIR entra como experimento no desktop** assim que o spike S1 passar, **sem
  bloquear o R1**. Rede, palco e MIR ficam para R2, R3 e R4.

## 2. O estado medido, item por item

| promessa | estado | evidência |
|---|---|---|
| leitor `.cho` / `.musicxml` / `.atex` | ✅ | R1-A e R1.1 (128 testes de formato) |
| transposição | ✅ | quatro sistemas, testes de propriedade |
| notação em 4 sistemas | ✅ | R1-A entregue |
| setlist local | ✅ | agenda + biblioteca em disco |
| estilos | ✅ | tema do produto (`KentronTheme`) |
| **exportação OpenLyrics/Holyrics** | ✅ **2026-12-10** | OpenLyrics 0.9 + **JSON do Holyrics**, import **validado pelo dono** |
| Browser Source do OBS | ✅ | piloto automatizado |
| pt-BR / en-US / es-419 | ⚠️ **estrutura** | 474 mensagens nos três, 0 placeholders divergentes — **revisão por falante nativo não feita** |
| **sem rede** | ✅ | local-first; nenhuma dependência de servidor |
| **igreja piloto usa no culto** | ❌ **não aconteceu** | o ensaio operacional está *"pronto, não executado"*; o piloto foi **automatizado** (VM + OBS), não uma igreja |
| **teste fechado da Play (12×14)** | ❌ **não começou** | nenhuma publicação; versão `0.1.0-alpha.1` nos manifestos |
| **MIR como experimento que não bloqueia o R1** | ⚠️ **cumpriu a letra, não o espírito** | o MIR **não bloqueou** o código do R1 — mas consumiu a maior parte do esforço e virou produto (nível 1 validado) **antes** de o R1 passar no portão |

## 3. O veredito do confronto

**A engenharia do R1 está entregue.** O que **não** está entregue é o que a ADR
chama de portão: **uma igreja usando, offline, num culto**. E a consequência
prática é dura:

1. **Não há release.** A promessa é "a primeira release pública é o R1"; hoje há
   `0.1.0-alpha.1` nos manifestos e **nada publicado**.
2. **O teste fechado da Play não começou** — e ele deveria ter começado *durante*
   o R1, não depois.
3. **O MIR andou mais que o portão.** A ADR previu o MIR como experimento que
   **não bloqueia**; ele não bloqueou o código, mas **ocupou a frente** enquanto o
   portão (igreja, loja, revisão nativa) seguia aberto.

## 4. O que a promessa exige agora

Em ordem, e sem MIR no caminho:

1. **Revisão nativa pt/en/es** (o único item de R1-R1-D que falta e não depende de
   terceiro; precisa de falante).
2. **Portão da igreja**: uma equipe de mídia usa o app **offline** num culto e
   relata. É o critério que a ADR escreveu e que **nenhum commit substitui**.
3. **Publicação** (faixa fechada da Play, 12×14) — só depois do portão.
4. **MIR volta ao lugar que a ADR lhe deu**: experimento, até o portão fechar.

## 5. O que **não** é dívida da promessa

- **Nível 2 dos stems, estrutura (F 0,33), 1b**: são R4, e o R4 é **depois** do
  R1. O que existe ali é **experimento medido**, com os limites declarados — não
  promessa quebrada.
- **R2/R3/R5**: nunca prometidos para esta release.

**Conclusão em uma frase:** prometemos um R1 que uma igreja usa no culto, offline;
entregamos **a engenharia do R1 e um MIR a mais** — falta o que só o uso real
prova.
