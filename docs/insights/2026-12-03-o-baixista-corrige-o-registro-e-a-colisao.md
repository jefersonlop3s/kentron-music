# O baixista corrige o registro e aponta a colisão — E1–G4, não E2–F4

**Data:** 2026-12-03
**Origem:** consulta do dono a um **baixista** (grupo *Future Tech*, WhatsApp,
2026-12-03), sobre o app "mutar" o baixo. O dono: *"aqui foi uma pergunta
original… os áudios em breve"*.
**Pergunta:** o que o baixo faz na gravação e por que os apps de separação o
mutam? Qual é o registro real do instrumento?
**Status:** evidência de domínio; a medição contra os áudios (banda completa ×
só baixo) fica pendente da chegada deles.

---

## 1. O que o baixista disse

1. **A colisão é o problema, não o volume.** *"Quando as frequências se chocam na
   mesma região, o baixo, a guitarra ou outros instrumentos ficam mutadas."* No
   áudio só do solo, *"ficou um bom trecho mutado… mas quando as frequências se
   chocam não tem jeito."*
2. **O baixo trabalha no agudo.** *"Ele está trabalhando lá nos agudos do baixo,
   que seria as médias de outros instrumentos como guitarra e teclas… na região
   da casa 16 da corda Lá (3ª) pra baixo Ré e Sol."* — o baixo **entra na faixa
   da guitarra e das teclas**; não é só grave.
3. **O registro de um baixo de 4 cordas é E1–G4 (41–392 Hz).** O dono tinha
   definido **E2–F4**; o baixista corrigiu: *"pega do E1 ao G4, em hertz 41 à
   392."* O **G4 é o teto** (e pode ser o gargalo do app/mp3, nas palavras do
   dono; o exemplo a testar é *Naves Imperiais*).
4. **5 e 6 cordas estendem os dois lados:** o 5 cordas tem o **Si grave**
   (30,87 Hz); o 6 cordas tem o **Dó agudo** e o **Si grave**.

## 2. O que isso muda no motor

- **`baixo.rs` procura em 40–250 Hz.** O limite superior **corta o agudo do
  baixo** (250–392 Hz) — exatamente a região que o baixista descreve — e o
  inferior **corta o Si do 5 cordas** (30,87). O GAP já pedia ~30 Hz; o teto é a
  parte nova.
- **A banda não define o baixo.** No agudo, o baixo **é** a guitarra/teclas em
  frequência; o que o separa é **timbre, harmônicos e ataque**, não o filtro. É o
  mesmo fracasso que medimos: o B2 da guitarra lido como baixo (mix) e o ataque
  do contrabaixo sendo o bumbo (stem).
- **A referência existe:** o par **banda completa × só baixo** que o baixista vai
  mandar é a **verdade** da linha de baixo — a régua que faltava para medir o
  estimador, em vez de julgar pelo mix.

## 3. O plano quando os áudios chegarem

1. **Medir o baixo por batida** no áudio de banda completa e comparar com o
   **só baixo** (nota, classe, oitava, confiança). O erro de oitava/classe e o
   silêncio são os alvos.
2. **Ajustar o registro** para E1–G4 (4 cordas) e ~30–392 (5/6), e provar que o
   **Si grave** e o **G4** são encontrados — o *Naves Imperiais* como caso do
   agudo.
3. **Separar do bumbo** (o ataque do stem do baixo é o kick) e da **guitarra no
   agudo**; a colisão que o baixista descreve é o teste negativo.
4. Só depois voltar à **inversão** (`G/B`/`Bm7`): sem a linha de baixo
   referenciada, o nome não entra.

## 4. O que não muda

O veredito de 2026-12-03 continua: **o motor não está pronto para a inversão** —
a separação não isola o baixo. O baixista **confirma o diagnóstico por outro
caminho** (o ouvido e a prática do instrumento), e acrescenta o **registro
correto** e a **régua** para validar.
