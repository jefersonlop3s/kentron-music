# GAP: a transcrição inventa créditos de legenda e engole a voz que está no áudio

**Data:** 2026-12-22
**Origem:** Dono: *"Não podemos admitir alucinação de treinamento, ainda mais créditos declarados. Voz perdida do que está no áudio é erro gravíssimo, inadmissível… corrigir na raiz"*
**Classe:** GAP de código **e** estrutural (a escolha do modelo e do idioma é decisão; a limpeza é código)
**Severidade:** **Alta** — o texto de partida da letra sai com texto que não foi cantado e sem trechos que foram
**Status:** **aberto** — F1, F2, F3, **F5 (aviso com mm:ss)** e **F6 (gate vocal por trecho + janela variável + autocorreção)** entregues; F4 medida (sem troca de padrão); Depois da Guerra e o tempo no aparelho abertos
**Evidência:** [`docs/insights/2026-12-22-acerto-de-transcricao-em-estudio.md`](../insights/2026-12-22-acerto-de-transcricao-em-estudio.md)

## O que foi medido (amostra de estúdio inédita, n=5, mais 3 em inglês)

| # | Achado | Medida |
|---|---|---|
| C1 | O Whisper **inventa créditos de legenda** ("A CIDADE NO BRASIL" no início; "Legenda por Sônia Ruberti", "Transcrição e Legendas …" no fim) | em **9 de 9** gravações há ao menos um; o modelo do app emitiu 8 em 5 faixas; o `turbo` f16, 6; `small-q5_1` e `medium-q5_0`, **0** |
| C2 | **O crédito engole a voz.** Quando o Whisper emite o crédito numa janela **com canto**, a janela inteira some | *Continuar* (stem): o segmento `94,8–124,8 s` virou 4 palavras; ali há ~31 palavras cantadas, com volume de voz normal. Transcrever só essa janela recupera exatamente os segmentos que o mix tinha |
| C3 | O **idioma é decidido pelo último segmento** (`pMinimoDoJsonDoWhisper`), que costuma ser um fecho inventado ("Obrigado.", "Thank you.", "Gracias.") | no pipeline real do app, 2 de 3 faixas em português saíram **em espanhol** ("¡Suscríbete al canal!", "Sincronización …") — cobertura 0,50 contra 0,79–0,89 em `pt`; ver F3 |
| C4 | O **stem de voz não melhora** o texto | cobertura 0,863 contra 0,901 no mix (n=5); a perda é um bloco inteiro, não ruído |
| C5 | **Inglês não é melhor** (hipótese de viés de treino em inglês) | n=3 (uma ao vivo): cobertura 0,81–0,88 contra 0,83–0,96 em português; hipótese **não sustentada** por esta amostra |
| C6 | **O modelo importa para a alucinação, pouco para o resto** | cobertura/precisão/créditos: `small` 0,851/0,646/0 · `medium` 0,885/0,749/0 · `turbo-q5_0` (app) 0,901/0,772/8 · `turbo f16` 0,896/0,792/6 — a quantização não é a causa; o decodificador enxuto do turbo é o suspeito (não provado) |

Pesquisa (sem fonte primária sobre o modelo do WhatsApp): o WhatsApp declara transcrição **no aparelho** (blog oficial, nov/2024), sem nomear o modelo; fontes secundárias divergem entre modelo da Meta e reconhecedores da Apple/Google. A alucinação de créditos em silêncio é um padrão conhecido do Whisper atribuído a legendas do treino; a mitigação comum é **VAD antes do decodificador** e descartar segmentos de alta probabilidade de não-fala. Não há comparação controlada de WER em português entre `turbo` e `large-v3` nas fontes encontradas.

## Plano de correção

| Fase | O que | Aceite (proposto; o dono aprova os limiares) | Estado |
|---|---|---|---|
| **F1** | Descartar créditos inventados (lista medida, só em segmento curto) | **0 créditos** na amostra e nos testes; letra com a palavra "legenda" não é tocada | **entregue** (código + 7 testes + 3 mutações) |
| **F2** | **Refazer só a janela suspeita** (crédito ou segmento ≥ 20 s com ≤ 6 palavras) e trocar só se vier **mais texto** | nenhuma janela de ≥ 20 s com canto fica sem palavras; reparo nunca devolve crédito nem perde texto | **entregue** (mesmo commit); prova real em 3 stems |
| **F3** | **Idioma:** escolher pela **média de `p` do texto inteiro** (já sem créditos), não pelo `p_min` do último segmento | replay em 8 gravações (5 pt + 3 en): critério antigo acertou **3 de 8**, a média **7 de 8** (erra só *Depois da Guerra*, em que o inglês empata de fato: 0,894 contra 0,881); teste com fecho "Gracias."/"Thank you." e mutação | **entregue** (resta decidir se o idioma da obra vira escolha do usuário) |
| **F4** | **Modelo** (medido em 2026-12-22, 5 mixes de estúdio, cru, sem filtro): `large-v3-q5_0` (1,08 GB, sha256 conferido) cobertura **0,911** / precisão 0,779 / créditos **2**; `turbo-q5_0` 0,901 / 0,772 / 8; `medium-q5_0` 0,885 / 0,749 / **0**; `small` 0,851 / 0,646 / 0. O `large-v3` ganha ~1 ponto de cobertura e **não zera** os créditos, custando ~3,5× o turbo — **não resolve a causa**; com o filtro F1/F2 o turbo já zera os créditos. Decisão: **manter o turbo** + F1/F2/F3; reavaliar só com separador melhor. | decisão do dono | **medido; sem troca de padrão** |
| **F5** | **Voz sem palavras na tela:** avisar o músico, **com minuto e segundo**, quando houver trecho com voz (razão vocal/mix) sem texto | todo trecho vocal ≥ 6 s sem palavras vira aviso visível com `m:ss–m:ss` | **entregue** (`voz_sem_texto.dart`, aviso `aviso-voz-sem-texto`, 3 idiomas, 6 testes + 1 de tela, 5 mutações; VAD antes do decodificador não feito) |

## F6 — gate vocal por trecho, janela variável e autocorreção (2026-12-22)

O gate de presença por **faixa inteira** já existia (`gate_vocal.dart`, 2026-12-08: rejeita a faixa instrumental). Faltava o que o transcritor precisa: **"este trecho tem voz?"**. Sem isso, ele não distingue a janela que o Whisper esvaziou (voz presente, texto sumido) da introdução instrumental. Entregue:

- **Perfil vocal no tempo** (`perfil_vocal.dart`; `vocalPresente` agora devolve `perfil`): fração de quadros com voz a cada 500 ms, pela mesma razão vocal/mix e o mesmo limiar (0,1). Fora do perfil = "não sei" (nunca descarta texto por falta de informação). A tela passa o perfil ao `transcreverComWhisper`.
- **Janela variável:** com perfil, segmento de 6 s ou mais com menos de 0,8 palavra/s é suspeito (canto real: 1,5–3 p/s; janelas engolidas: 0,1–0,7); um **buraco sem segmento onde há voz** (≥ 6 s) também. Sem perfil, ficam a regra de 20 s/6 palavras e a de 12 s/0,5 p/s. Antes o piso era 20 s e a janela de 12–17 s passava.
- **Detector de alucinação:** crédito sempre sai; com perfil, texto de até 4 palavras sobre trecho **sem voz** (< 3%) sai ("Thank you.", "Música", "Obrigado."). Trecho sem voz **nunca** é refeito (o crédito dali só sai).
- **Autocorreção em escada:** a janela suspeita é refeita inteira; se continuar rala (< 0,8 p/s), em pedaços de 15 s e depois de 8 s (a grade de 30 s do Whisper cai em outro lugar), ficando com a leitura de mais palavras; pedaço sem voz é pulado; até 2 rodadas e **teto de 30 execuções** por transcrição e idioma. Janela que já tinha canto só é trocada por ganho claro (+50% e +4 palavras); janela engolida por crédito ou buraco aceita qualquer ganho — a primeira versão aceitava +2/+3 palavras e só somou ruído.
- **Provas:** 33 testes do arquivo e 6 do gate, `dart analyze` limpo; mutações que reprovam (sem buraco, sem densidade, sem perfil no detector, escada só com a janela inteira, sem checar voz no pedaço, sem teto, sem detector de alucinação, sem dedupe dos pedaços).
- **Medição real** (pipeline do app com perfil, whisper `turbo-q5_0`, 5 estúdio; "antes" = F1+F2+F3):

| | cobertura | precisão | créditos |
|---|---|---|---|
| mix, antes | 0,899 | 0,781 | 0 |
| mix, F6 | **0,910** | 0,759 | 0 |
| stem `htdemucs_6s`, cru (sem F1–F3) | 0,863 | 0,783 | 5 |
| stem, F6 | **0,898** | 0,721 | 0 |

A cobertura sobe (+1 ponto no mix, +3,5 no stem; Tua Mão 0,877 → 0,947 no mix); a **precisão cai** (−2 no mix, −6 no stem). Parte da queda é voz recuperada que a letra do site não tem (refrão repetido, ad-lib) e parte pode ser ruído — a medição por letra oficial **não separa as duas**. Fica registrado como custo conhecido; a decisão de manter é da cobertura (voz perdida é o erro gravíssimo). **Segunda rodada (2026-12-22): stem do MIMO small2 com perfil, e custo em tempo.** A medição achou três defeitos meus, corrigidos antes de fechar:

1. **Custo:** o reparo rodava nas 3 línguas (120–170 s por faixa contra 30–45 s de 3 passadas cruas). Agora o idioma se escolhe **antes**, sobre o JSON já sem créditos, e só o vencedor é reparado: **60–100 s por faixa**, cerca de 2× as 3 passadas (uma passada crua leva 8–15 s). O teste de escada passou de 9 para 3 execuções.
2. **Laço conta como canto:** o reparo trocava a janela perdida por um laço ("o que é que é que é…") por ter "mais palavras". Segmento de 6+ palavras com menos de 40% distintas vale zero e a janela com laço vira suspeita.
3. **Segmento largo engole o vizinho:** o `-d` do whisper-cli **não limita o segmento** — um pedaço de 15 s devolveu um segmento de 30 s que, na junção, vencia o texto bom. Cada pedaço agora é recortado ao seu intervalo (`recortarJsonAoPedaco`) e a junção compara palavras úteis. O teste correspondente reprova sem o recorte (a mutação sobreviveu na primeira versão do teste, que foi refeito).

| stem MIMO small2, turbo-q5_0 | cobertura | precisão | créditos |
|---|---|---|---|
| cru | 0,853 | 0,772 | 8 |
| com F6 | **0,879** | 0,751 | 0 |

Por faixa (cobertura cru → F6): A Ele 0,957 → 0,957; Continuar 0,783 → 0,904; Depois da Guerra 0,749 → 0,749; Eu Sou 0,902 → 0,902; Tua Mão 0,901 → 0,901. **Depois da Guerra segue com o bloco perdido** (o reparo não o recupera nem no MIMO), e a cobertura do MIMO com F6 (0,879) fica **abaixo** do mix com F6 (0,910): o separador melhor não vence o mix. A variação entre rodadas de uma mesma faixa (Continuar 0,78–0,94 conforme o reparo) mostra que a janela perdida é o ponto frágil. **Não medido:** o tempo no aparelho (as medições são do Mac) e a união mix ∪ MIMO com F6.

## F5 e o que Depois da Guerra mostrou (2026-12-22)

- **Aviso com minuto e segundo:** depois da transcrição, os trechos em que o perfil vocal tem voz (≥ 30% de quadros) e nenhuma palavra toca o intervalo (folga de 1,5 s por palavra, para nota sustentada) viram o texto "Há voz sem texto em 1:35–2:05 …", em vermelho, em pt/en/es. Só avisa trecho de 6 s ou mais; buracos a até 1,5 s formam um só. Na faixa real, o aviso apontou **0:00–0:17** de Depois da Guerra (voz no perfil e a janela inicial tomada pelo crédito, sem recuperação).
- **O "bloco perdido" de Depois da Guerra não é voz perdida.** O fim da faixa (253–277 s) saiu como **a mesma linha duplicada** e o reparo devolve outro laço ("Eu já sou mais de paz…"): faltam ~30 palavras da letra, concentradas nas 17 últimas, e as palavras da letra existem no restante do texto. Tentei tratar a **repetição consecutiva** como janela suspeita: detecta o laço, mas a releitura não o conserta (cobertura igual, **precisão 0,709 → 0,638**). **Refutado e retirado do código.** Aprendizado: reler a janela só recupera o que o decodificador consegue ouvir; laço de decodificador em trecho cantado sem letra clara pede outro caminho (modelo/forçado à letra), não repetição de `-ot/-d`.
- **"Música" na introdução:** o enchimento de 23 s sobre intro com vazamento do separador (voz 5–10%) não saía porque o limiar era 3%; passou a usar o limiar do gate (10%) e saiu.

## Resultado do código novo (pipeline real do app, 5 mixes)

Créditos **9 → 0**; precisão **0,772 → 0,795**; cobertura **0,901 → 0,901**; as 5 faixas em português. A cobertura não mudou porque no mix a voz engolida era pouca; o stem é onde F2 recupera blocos inteiros. Uma 1ª rodada do app em 3 stems rodou ainda com o critério de idioma antigo e saiu em espanhol (cobertura 0,50) — foi o que expôs C3.

## Aprendizados anteriores que mudam a leitura

- O *"A CIDADE NO BRASIL"* já era conhecido desde 2026-12-07/08 ([gate vocal](../insights/2026-12-08-gate-vocal-instrumental-e-adlib.md), [ensemble](../insights/2026-12-08-ensemble-janelas-deslocadas.md)): atribuído a intro instrumental; silêncio colado também o provoca (o `-sns` não impede). Esta medição mostra o efeito pior: **engole canto**.
- O **stem que testei é do `htdemucs_6s`**, que a [ADR-0031](../adr/0031-separador-de-vocal-bs-roformer.md) e o [insight de 2026-12-07](../insights/2026-12-07-transcricao-musical-pesquisa-e-plano.md) já dão como o que estraga o vocal (−25 dB; "A CIDADE NO BRASIL" no stem). Logo, "stem não melhora o texto" vale **para este separador**; com BS-RoFormer/MIMO o [WER medido](../insights/2026-12-07-wer-com-verdade-11-letras.md) melhorava (0,113–0,116 contra 0,134 do mix). **Testado em 2026-12-22 com o MIMO small2 (MIT, ONNX local, hash conferido), 5 estúdios, turbo cru:** cobertura **0,858** contra 0,863 do `htdemucs_6s` e **0,901 do mix**; precisão 0,780 / 0,783 / 0,772; créditos 6 / 5 / 8. Os blocos perdidos são os **mesmos** (*Continuar* 0,78, *Depois da Guerra* 0,75): a perda não é do separador, é do decodificador na janela de 30 s. União mix ∪ MIMO: cobertura **0,921** (+2 pontos sobre o mix). Custo do MIMO: 222–336 s por faixa em CPU. Conclusão: o stem não melhora o texto nem com o separador melhor; o ganho está no reparo de janela (F2) e, no máximo, em usar o stem como segunda leitura.
- Em [2026-11-30](../insights/2026-11-30-aprendizados-do-asr-dos-modelos-e-da-separacao.md) o `small` batia o `turbo` em erro de conteúdo e o turbo ficava como reserva para voz ao vivo — coerente com C6.

## Limites do que foi medido

n=5 em estúdio (4 de Oficina G3), 3 em inglês (1 ao vivo); letra de site/PDF não está na ordem cantada (a cobertura é o número confiável, o WER não); os créditos aparecem em todas as 9 gravações, o que torna a lista medida representativa **desta amostra**, não completa; a causa do decodificador é hipótese.

## Fecho

Fica aberto até Depois da Guerra e a medição de tempo no aparelho; o teste do stem com separador melhor. Cada fase fecha com a medição repetida na mesma amostra e registro no CONCLUSION.

## Sonda do fim de Depois da Guerra (2026-12-26)

Rodada só de diagnóstico, com a gravação local `~/Downloads/Oficina G3 ｜ Depois da Guerra (Animação)-(132k).mp3` e `whisper-cli` + `ggml-large-v3-turbo-q5_0`, língua `pt`, `-np -sns -mc 0` (o mesmo do app). Nada de código novo foi adotado:

- **`-tp 0.4` no arquivo inteiro piora:** os últimos ~100 s colapsam em `"O amor é só isso."` + `"E aí"` (24 segmentos contra 28 do cru). Não resolve o bloco perdido; reforça que `-tp 0.4` não deve virar padrão sem esta troca na conta.
- **A janela exata do fim (253,16–277,74 s, com a margem de 0,5 s do reparo: `-ot 252660 -d 25580`) devolve laço:** `"Eu não sei, eu não sei, eu não sei, eu não sei, eu não sei."`. Com `-tp 0.2`, `0.3` e `0.4` vira outro laço (`"Eu não me engano…"`). Em pedaços de 15 s e de 8 s (a escada do reparo) saem laços e frases inventadas (`"Eu já sou o meu Deus…"`), nenhuma leitura recupera a letra.
- **O fim isolado não ajuda:** só o trecho final, `-ot 245000 -d 35000`, devolve duas frases esparsas (`"Eu vou mais para mim."`, `"E aí"`). A hipótese de marcar repetição consecutiva como suspeita já tinha sido refutada e continua fora do código.

**Conclusão:** não há correção segura de código aqui. O que fecharia a frente exige decisão/insumo: (a) trocar/medir outro modelo ou VAD antes do decodificador (licença, peso e hash no `MANIFEST`), (b) medir o tempo no aparelho e (c) medir a união mix ∪ MIMO com F6, que segue não medida. Enquanto isso, a cobertura da faixa fica registrada em ~0,749 no mix (e 0,879 no MIMO com F6), com o aviso de voz sem texto e a conferência humana.
