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
| **MIR** | ✅ **produto, por decisão do dono (2026-12-10)** | *"MIR não é mais experimento… foi necessidade para o modo cifra × estudo"* — emenda na ADR-0002: o MIR sustenta a cifra em dois modos e é **escopo**, não spike. Os limites medidos dele são **dívida de produto**, não desvio |

## 3. O veredito do confronto

**A engenharia do R1 está entregue.** O que **não** está entregue é o que a ADR
chama de portão: **uma igreja usando, offline, num culto**. E a consequência
prática é dura:

1. **Não há release.** A promessa é "a primeira release pública é o R1"; hoje há
   `0.1.0-alpha.1` nos manifestos e **nada publicado**.
2. **O teste fechado da Play não começou** — e ele deveria ter começado *durante*
   o R1, não depois.
3. **O MIR não é desvio — é produto.** Correção do dono em 2026-12-10, com
   emenda na ADR-0002: o MIR deixou de ser experimento porque **sustenta o modo
   cifra × estudo** (player, stems, tom, andamento). Ele **não é a causa** de o
   portão estar aberto — e os limites medidos nele (estrutura F 0,33, 1b, nível 2)
   passam a ser **dívida de produto**, registrada, não assunto do R4.

## 3b. Correção do dono (2026-12-10): o portão pressupõe telas funcionais

> *"Sem telas funcionais, não tem o que ter de portão. Ele acontecerá, mas não
> como está."*

Isso muda a **leitura do portão**, não a promessa: o critério "uma igreja usa no
culto, offline" **não é avaliável** enquanto as telas não estiverem funcionais —
levar ao culto um app com tela pela metade não mede o produto, mede a obra. E o
dono declara que o portão **acontecerá, mas não na forma atual** — a forma será
redefinida quando as telas fecharem.

**Consequência de prioridade:** a frente agora é **telas funcionais**, e o portão
espera. O que está aberto nelas, medido nesta sessão:

| tela | o que falta para ser funcional |
|---|---|
| importação | fluxo em **etapas** (etapa 1 extraída; 2–5 pendentes), "detalhes técnicos" recolhido |
| biblioteca | cabeçalho de seção com contagem; indicador de áudio legível |
| leitor / estudo | não passaram pelo ciclo de retrato; estudo com player e stems |
| ajustes | diagnóstico de modelos (separador/Whisper) |
| agenda | cartão com data (feito); falta o resto do ciclo |
| geral | presença +6 dB só no motor — **não** no player (o `just_audio` não tem EQ) |

## 4. O que a promessa exige agora

Em ordem, e sem MIR no caminho:

1. **Telas funcionais** — a frente ativa, por decisão do dono. O portão não é
   avaliável antes disso.
2. **Revisão nativa pt/en/es** — não depende de terceiro além do falante.
3. **Portão**, **em forma a redefinir** quando as telas fecharem (o dono já
   declarou que não será como está).
4. **Publicação** (Play, 12×14) — depois do portão.
5. **MIR**: produto, com a dívida medida (F 0,33, 1b, nível 2) registrada e
   atacada quando as telas estiverem de pé.

## 5. O que mudou com a emenda do MIR (2026-12-10)

- **O MIR é promessa**, e os limites dele são **dívida de produto** com nome:
  estrutura **F 0,33**, **1b refutado** (ataque não separa), **nível 2** travado
  por material. Isso entra no `PENDING` como dívida de produto — não como "R4
  depois".
- **O que continua fora da promessa:** **R2/R3/R5** (rede, palco, lojas), nunca
  prometidos para esta release.
- **O portão não muda:** igreja no culto, offline. A emenda **não adia** o portão.

**Conclusão em uma frase:** prometemos um R1 que uma igreja usa no culto, offline;
entregamos **a engenharia do R1 — com o MIR como parte dela, por decisão de
escopo** — e falta o que só o uso real prova: **o portão**.
