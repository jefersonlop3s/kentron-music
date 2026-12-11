# O portão passou a ser multi-usuário (decisão do dono, 2026-12-10)

> *"Para isso dar certo, precisa de rede, e compartilhamento de músicas entre
> membros da banda, cifras corretas no repertório, material de estudo ok, sync,
> agenda e membros com o app em uso."*

Isso **não é ajuste de critério**: é o portão deixando de ser "um músico, offline"
e passando a ser **a banda inteira usando junto**. Registro aqui a decisão e o
confronto — o que existe, o que não existe e o que isso custa.

## 1. O que a frase exige, em itens

1. **Rede** entre membros.
2. **Compartilhamento de músicas** (repertório comum).
3. **Cifras corretas** no repertório.
4. **Material de estudo** utilizável.
5. **Sincronização** (o que um muda, o outro vê).
6. **Agenda** compartilhada.
7. **Membros com o app em uso** — adoção real, não instalação.

## 2. Confronto com o código, item por item

| item | estado | evidência |
|---|---|---|
| **rede** | ❌ **não existe** | ADR-0002 dizia "sem rede"; os crates `band_mesh`, `stage_clock` e `trust_safety` (E-006) são **planejados**, não escritos |
| **compartilhar música** | ❌ **não existe** | a biblioteca é **local** (`bundle_store`, ADR-0006); não há transporte nem identidade de obra compartilhada |
| **sync** | ❌ **não existe** | sem transporte, não há o que sincronizar; conflito/merge (ADR-0022) está **desenhado**, não implementado |
| **agenda** | ⚠️ **local** | existe e funciona **no aparelho**; compartilhada depende de 1–3 |
| **cifras corretas** | ⚠️ **medido, com limites** | inversões: baixo **11/12** de ouvido, mas o **acorde erra**; `Bm7 → G/B` **bloqueado pela separação**; critérios 1/3/4/5 da ADR-0030 parados |
| **material de estudo** | ⚠️ **existe, validação parcial** | 5/5 em estúdio/ao vivo; **1 boa / 3 parciais / 1 ruim no celular**; presença +6 dB ainda **não** no player |
| **membros em uso** | ❌ | hoje **uma** pessoa usa; não há convite, conta, nem onboarding de banda |

**Resumo duro:** dos sete itens, **três não existem** (rede, compartilhamento,
sync), **dois são parciais com defeito medido** (cifra, estudo) e **dois existem
em forma local** (agenda, biblioteca). O portão que o dono descreveu é, na
prática, **R1 + R2 + parte do R3**.

## 3. A consequência de escopo (e ela precisa de decisão formal)

A [ADR-0002](../adr/0002-primeira-release-cifra-e-projecao.md) define o R1 como
**"sem rede"**. O que o dono acabou de pedir **contradiz essa frase** — não por
capricho, por produto: sem rede não há banda, e sem banda o app é um leitor de
cifra pessoal.

Há **duas leituras**, e a escolha é do dono:

- **A) a release muda**: a primeira entrega pública passa a ser **R1 + rede
  (R2)**, e o "R1 sem rede" deixa de existir como release — vira a base técnica
  dela. Custo: os três itens inexistentes + sync com conflito.
- **B) a release continua R1** (offline, um músico) e o **portão multi-usuário**
  passa a ser o da **R2**, com critério próprio. Custo: nenhum novo agora; a
  promessa "banda usando" espera a R2.

**O que eu não faço:** escrever "rede" no portão do R1 sem dizer que ela não
existe. Portão com item inexistente não é portão — é intenção.

## 4. Ordem que a decisão impõe (qualquer das duas)

1. **Telas funcionais** (decisão anterior, continua valendo).
2. **Cifra correta** — é o item com **defeito medido** e é o que a banda usa: hoje
   há inversões com baixo certo e acorde errado, e `Bm7 → G/B` bloqueado.
3. **Estudo no celular** — 1 boa de 5; a presença precisa chegar ao player.
4. **Rede, compartilhamento e sync** — o maior bloco, e o único que hoje é
   **zero linha de código**.
5. **Agenda compartilhada** e **adoção dos membros** — consequência de 4.
