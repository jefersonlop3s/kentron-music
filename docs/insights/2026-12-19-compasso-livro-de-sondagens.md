# Livro de sondagens e validações da leitura de compasso

Registro vivo exigido pela [ADR-0059](../adr/0059-sondagem-e-validacao-de-mudancas-de-compasso.md) (**aceita pelo dono em 2026-12-19**). **Uma linha por medição.** Sondagem que calcula acerto contra o gabarito e não está aqui não conta como evidência.

Legenda: **S** sondagem · **V** validação (pré-registrada) · **acerto?** se calculou acerto contra o gabarito do dono · **consumo** quais dados serviram para *escolher* algo.

| # | data | pergunta | tipo | dados | acerto? | consumo | veredito | onde |
|---|---|---|---|---|---|---|---|---|
| 1 | 2026-12-19 | Cartão e grade concordam no repertório inteiro? Onde discordam? | S | 263 relatórios; 63 faixas com gabarito do dono | sim (cartão 45/63, grade 32/63 nas faixas com gabarito) | nenhum (só descreve) | mapeou onde cartão e grade discordam; sem regra proposta | [repertório inteiro](2026-12-19-compasso-no-repertorio-inteiro.md) |
| 2 | 2026-12-19 | O que o dono declarou, o motor lê? | S | músicas declaradas pelo dono × motor atual | sim | nenhum | pareceres por faixa; um parecer corrigido depois (nº 3) | [declarado contra o motor](2026-12-19-compasso-declarado-contra-o-motor-atual.md) |
| 3 | 2026-12-19 | A fila de escuta do dono decide cartão × grade? | S (o dono gera gabarito) | 36 faixas ouvidas pelo dono; 35 decididas em desacordo | sim (cartão 26, grade 9) | **entram no gabarito (63)** | trocar o cartão pela grade **perde**: 15 ganhos, 28 perdas, saldo −13; documentos que favoreciam a grade foram corrigidos | `tools/cruzar_gabarito_compasso.py`; [repertório inteiro](2026-12-19-compasso-no-repertorio-inteiro.md) |
| 4 | 2026-12-19 | A razão entre grade e batida do rastreador indica o nível do pulso? | S | relatórios das faixas em desacordo | não | nenhum | o rastreador marca ~colcheia (0,30–0,36 s em todos os metros); o nível é hipótese, não dado | [desenho por compasso](2026-12-19-compasso-por-compasso-desenho.md), seção 1 |
| 5 | 2026-12-19 | A subdivisão no pulso ("e" × tercina) decide sozinha? | **V** (protocolo `3f0a848` antes do resultado) | 63 faixas (limiar aprendido, validação cruzada por artista); holdout Harmonix com só 3 faixas em desacordo | sim | **as 43 em desacordo** (limiar nas 63) | **nenhuma característica aceita** (F1 CV 25/43, cartão 28, "sempre binário" 30). Variante exploratória 32/43 com 2 perdas, **rotulada exploratória**, também não aceita | [subdivisão](2026-12-19-compasso-subdivisao-protocolo-e-resultado.md) |
| 6 | 2026-12-19 | **Etapa 0** por compasso: o detector e os modelos de posição se sustentam nos compassos reais do Harmonix? | **V** (limite fixado em `ab7eb92` antes de rodar) | 21 faixas 4\|4 do Harmonix | não (etapa 0 não toca o gabarito do dono) | **o Harmonix inteiro como instrumento de validação** | **REPROVOU**: z mediano bumbo 4,48 (passa), caixa 0,53 (limite 3). **Etapas 1 e 2 não rodaram** (parada obrigatória) | [desenho por compasso](2026-12-19-compasso-por-compasso-desenho.md), seção 10 |
| 7 | 2026-12-19 | Por que a etapa 0 reprovou na caixa? | S | 26 faixas do Harmonix (áudio, relatórios, stems de 16) | não | nenhum | golden desalinhado em 6 de 26 (não explica a caixa); o motor só vê a caixa onde o bumbo não está (0,07 contra 0,39); "tirar o filtro" é vazamento (razão backbeat 0,95); stem de bateria z 1,55 → 3,28 em 10 faixas. **Hipóteses refutadas:** "áudio +55 ms atrás" (era meu STFT) e "tirar o filtro resolve" | [diagnóstico da caixa](2026-12-19-compasso-caixa-diagnostico.md), `31651bb` |
| 8 | 2026-12-19 | A caixa é visível no repertório do dono? | S | 280 relatórios; 44 em desacordo | **não** (proibido pela parada da etapa 0) | nenhum | 11% das faixas com bumbo em todo tempo (56% no Harmonix); cobertura 64%; \|Δ\| real ~4× o de ataques aleatórios; sem viés de lado. **Estrutura, não prova de acerto** | [diagnóstico da caixa](2026-12-19-compasso-caixa-diagnostico.md), seção 7, `b0bd8e8` |

## Estado do orçamento de dados

- **Gabarito do dono (63; 43 em desacordo):** consumido por #3 (entrou) e #5 (limiar e comparação). **Já não é cego** para qualquer regra nova sobre subdivisão ou posição de bumbo e caixa.
- **Harmonix (26; 21 em 4|4):** consumido como instrumento de validação por #6 e #7. O holdout de 3 faixas em desacordo (#5) também foi **olhado** em #7 (sem olhar o acerto, mas com as mesmas faixas).
- **Faixas novas ouvidas pelo dono:** **zero disponíveis**. Sem elas não há aceite possível pelo ponto 4 da ADR-0059.

## Desvios autorizados pelo dono

Formato: `data · o que foi autorizado, em palavras do dono · razão · o que compromete`.

**D1 · 2026-12-19 · "Aceito a ADR-0059. Autorizo o desvio"**, em resposta à pergunta de rodar a etapa 1 contra o gabarito apesar da etapa 0 reprovada (#6).
- **Escopo autorizado:** rodar as **etapas 1 e 2** do experimento por compasso, **exatamente como pré-registradas** na seção 6 do [desenho](2026-12-19-compasso-por-compasso-desenho.md) (commit `ab7eb92`, anterior a qualquer número), com os modelos de posição, a tolerância, as janelas, a abstenção e o critério de aceite sem alteração. **Não autoriza** mudar nada disso depois de ver o número, nem mexer no motor.
- **Razão:** a etapa 0 reprovou por três fatores medidos (golden desalinhado, pop de bumbo em todo tempo, filtro de coincidência; #7), que explicam mas não resolvem a reprovação, e o dono quer saber se a estrutura medida em #8 aponta a família certa.
- **O que compromete:** (a) o resultado é **PÓS-DESVIO** e **não pode ser aceito como validação**: o critério (i) do desenho (etapa 0 passa) **não é cumprido**, então o veredito é "não aceito" **por construção**, e os números servem só de informação; (b) as 43 faixas em desacordo já serviram a #3 e #5, então o resultado **não é cego**; (c) se a regra parecer promissora, a única forma de aceitá-la é uma **nova validação** com faixas ouvidas pelo dono (ponto 4 da ADR).
- **Ordem de execução (verificável pelo `git log`):** este registro e o aceite da ADR vêm **antes** do commit da flag `--pos-desvio` e do commit do resultado.
