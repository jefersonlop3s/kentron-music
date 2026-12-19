# Ler 12/8 no motor: o que falta para fazer sem regredir (2026-12-19)

**Pergunta:** dá para o motor passar a **nomear** 12/8 hoje? **Resposta: não com segurança, e o motivo é de dado, não de código.** Nada foi alterado em `crates/mir_engine`; esta nota registra a avaliação e o que precisa existir para repetir com prova.

## O que foi verificado

- **O motor não conhece 12/8:** nenhuma ocorrência de `12/8` em `crates/mir_engine/src/*.rs`; o compasso automático só nomeia 3/4, 4/4 e 6/8 (2/4 e 5/4 existem como nome declarado). 12/8 existe só como **escolha do músico** (`forcar_compasso`), que foi o que o dono pediu com extremo cuidado.
- **Não há gabarito de 12/8 para o A/B.** O golden do Harmonix (`tools/fixtures/harmonix/grade_golden.json`) tem 23 faixas em 4|4, 2 em 6|8, 2 em 6|4, 2 em 3|4 e 1 em 2|4: **zero em 12/8**. No conjunto declarado do dono (27 músicas) também não: as candidatas (`Say Something`, `We Are The Champions`, `Since I've Been Loving You`) estão rotuladas **6/8**, e as fontes na web dividem 6/8 e 12/8 para as três. Sem uma só música confirmada em 12/8, qualquer regra nova de 12/8 não pode ser testada, nem na direção de acertar nem na de não roubar acerto do 6/8.

## Por que é uma ambiguidade a mais, não um caso isolado

12/8 e 6/8 têm a **mesma barra em tempo real**: a 12/8 de uma barra são duas barras de 6/8 (4 pulsos pontuados contra 2). A fronteira 6/8 × 12/8 é da mesma família da 2 × 4 (nível do pulso) e da hemíola 3/4 × 6/8 (agrupamento): o sinal que separa uma não separa as outras (ver o parecer do `Em Fervente Oração` no [insight do compasso declarado](2026-12-19-compasso-declarado-contra-o-motor-atual.md)). Nomear 12/8 mexeria justamente na região em que 6/8 e 3/4 já são frágeis, e é a região que o dono pediu para proteger.

## O que precisa existir para fazer com prova

1. **Gabarito:** pelo menos **10 gravações em 12/8** de que o dono tenha certeza (blues lentos e baladas em 12/8, por exemplo), mais as de 6/8 que ele já declarou, como contraste. Sem nome por web: de escuta ou partitura.
2. **Regra de aceitação, antes do código:** nenhuma das músicas que hoje acertam (as 9 de nome exato nas 27 do conjunto declarado, e as do Harmonix em 6/8 e 3/4) pode passar a errar; o 12/8 só entra como **alternativa oferecida** ("3/4 · 6/8 · 12/8"), nunca como nome automático, até haver amostra para mais.
3. **Onde mexer:** como alternativa, no `compasso.rs`/`Leitura.alternativas` e no DTO (que já carrega a lista); a tela já escolhe e refaz a cifra, e o seletor já tem 12/8.
4. **Prova:** a mesma bateria de mutações das alternativas (`tools/mutacoes_compasso_alternativas.py`) estendida, mais `tools/medir_repertorio_compasso.py` antes e depois sobre o repertório inteiro, com o desacordo de família **não aumentando**.

## Decisão

Fica **bloqueado por gabarito**. O dono pode destravar listando as músicas que ele sabe em 12/8; com 10, o A/B acima é viável em uma sessão.
