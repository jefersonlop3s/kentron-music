# Aprendizados do descritor de material (2026-12-13)

**Status:** sessão fechada. O descritor saiu de **81,5%** no pipeline real para
**97,83% OOF**, com confiança calibrada e gate para o fora de escopo. As lições
viraram a skill [modelo no pipeline do app](../../.agents/skills/modelo-no-pipeline-do-app/SKILL.md).

## O que ficou provado

1. **O número da tabela não é o número do app.** O modelo dava **94,6%** na
   tabela do extrator Python e **81,5%** no app, porque o app usa
   `notas_isoladas` (48 onsets onde o extrator via 151). Retreinado nos onsets
   do app: **97,83%** (90/92; 0 confusões, 1 abstenção, 1 violão→piano).
2. **Mais feature não é mais acurácia.** A receita v2 completa (invariantes +
   F0 + rel_f0) deu **96,74%** — **abaixo** do pitch-free com **balance por
   classe × oitava** (97,83%). O ganho é a normalização/balance, não o sinal.
3. **Calibração é confiança, não decisão.** O modelo já estava calibrado (ECE
   0,082/nota, 0,100/gravação — o 0,429 era do v2); Platt/multinomial levam a
   **0,008/0,010** e a **decisão de 97,83% não muda**.
4. **A validação externa separa material de mix.** Ana (nylon ao vivo) **14/15
   violão**; mixes de banda 2/3 violão — o descritor é de material e o gate por
   **stems** (bateria ≥ 5%) abstém. Densidade/HPSS **não** separam.
5. **O DI limpo é lacuna de domínio, não de regra.** O ataque é a feature
   errada (o DI é **mais limpo** que o piano); o **AM** e o **centroide** o
   separam. A caixa `ataque < 1e−5` **e** `centroide < 500` **e** `AM < 1,0`,
   fração ≥ 30% → **guitarra**, sem tocar no piano (máx. 11,7%) nem no violão
   (máx. 14,3%).
6. **O piso de registro é de produto.** C2 na guitarra e D2 no violão
   (ADR-0019); o gate espectral em A1/55 Hz não bloqueia a guitarra em C. O
   **B1** (7 cordas) é material violão, mesmo sendo manual na taxonomia.
7. **O pitch por nota é YIN, não autocorrelação.** A autocorrelação erra a
   oitava (53/87); o YIN acerta **45/45** em E2–C6 e A0–B6 (75/75). Em
   **polifonia** o pitch é ambíguo — o gate por altura não serve, e o material
   real (notas gravadas) substitui o pitch bend.

## O que continua aberto

- **DI brilhante** (centroide > 500): a caixa não pega; precisa de mais DI
  (outras guitarras/captadores) ou de um especialista.
- **Validação ao vivo** (o material real já cobre B1–E2; falta o ao vivo).
- **Push da `main`**: ato do dono.

## Onde está

- Medições: [port e onsets](2026-12-13-port-invariantes-e-app-onsets.md),
  [YIN](2026-12-13-estimador-de-altura-yin.md),
  [guitarra B1–E2](2026-12-13-guitarra-b1-e2-e-retreino.md),
  [violão B1–E2](2026-12-13-violao-baixo-b1-e2-medido.md),
  [validação externa](2026-12-13-validacao-externa-ana-e-mixes.md).
- Julgamento: skill `modelo-no-pipeline-do-app` (nova); `captura-e-extracao-de-instrumentos`
  e `medicao-sem-autoengano` atualizadas.
