# Nível 2 (subdivisão) medido: generaliza nada com o material de hoje (2026-12-09)

**Pergunta.** O nível 1 (cinco stems) está entregue e validado 5/5 pelo dono. O
nível 2 subdivide: piano × órgão × pads; violão × guitarra limpa × cordas
friccionadas. Ele **generaliza** com o material que o projeto tem hoje?

**Método.** O mesmo medidor dos testes de transferência (`scripts/
medir-transferencia.py`, 600 passos, saída por código de erro): treinar a
discriminação em **recortes de algumas gravações** e medir em uma **gravação de
fora**, que o modelo nunca vê. A coluna "mix" é o controle (manda tudo para um
lado só); "oráculo" é o teto com a verdade.

## 1. Resultado

| subclasse | treino | **validação (gravação de fora)** | mix | oráculo |
|---|---|---|---|---|
| **teclado** (piano × pad/strings) | +11,51 dB | **−9,61 dB** | +0,01 | +13,00 |
| **cordas** (guitarra × violão) | +14,67 dB | **−4,10 dB** | −0,02 | +12,83 |

**Em ambas, a validação fora da gravação fica abaixo do controle** — o modelo
"aprendeu" o timbre daquelas gravações, não a classe. É a mesma parede que o PoC
do modelo próprio já tinha medido, agora na **subdivisão**.

- **Teclado:** treina +11,5 dB e valida **−9,6 dB** (−9,6 é pior que dizer "é
  tudo a mesma coisa"). O oráculo em +13 dB mostra que a informação **existe**;
  falta dado para o modelo encontrar.
- **Cordas:** treina +14,7 dB e valida **−4,1 dB**, com oráculo em +12,8 dB. É a
  confirmação quantitativa da fronteira já medida (+1,53 / −1,52 dB no par
  próximo): violão de aço × guitarra limpa **não se separam** com este material.

## 2. O que isso fecha

- **Não prometer subclasse no produto.** O nível 2 não é um ajuste de parâmetro:
  com 2–3 gravações por classe o modelo decora a gravação. A MoisesDB
  ([insight](2026-12-09-moisesdb-insights.md)) dá a **régua** para quando houver
  dado; ela não substitui o dado.
- **O caminho é o E-002** (coleta): mais gravações por instrumento, com registro
  controlado, antes de qualquer subclasse. O número acima é o **tamanho do
  buraco**, não um fracasso do método.
- **A promessa do nível 1 não muda**: cinco stems, portão por identidade, ganho e
  presença — validados 5/5 pelo dono na escuta.

## 3. O que **não** foi medido (declarado)

- **Cordas friccionadas** (violino, cello) não entraram: não há gravação delas no
  material do projeto. A subclasse "cordas friccionadas em `other`" segue sem
  régua própria.
- **Órgão × piano** real dentro do **stem de teclado do app** não foi medido: os
  arquivos aqui são gravações isoladas. Medir no stem é o próximo passo quando
  houver nível 2 — hoje não há o que comparar.
- Os recortes de treino são **da mesma sessão** de captura; por isso a validação
  usa uma gravação inteira de fora. Com mais sessões, o protocolo é o mesmo:
  **validação por gravação**, nunca por recorte.
