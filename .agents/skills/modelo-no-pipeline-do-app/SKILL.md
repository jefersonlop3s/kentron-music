---
name: modelo-no-pipeline-do-app
description: Como integrar um modelo ao app sem que o número do treino minta — treinar nos onsets que o app usa, calibrar a confiança exibida sem mudar a decisão, gatear o fora de escopo (mix, DI limpo, piso C2/E2) e medir OOF por gravação. Carregar ao treinar ou integrar qualquer modelo que o app calcula (descritor de material, identidade de instrumento, separador).
---

# O modelo no pipeline do app

Caso de origem: o descritor de material (2026-12-13). O mesmo modelo dava
**94,6%** na tabela do extrator Python e **81,5%** no app — e o número que
importa é o do app. As regras abaixo custaram uma sessão cada.

## 1. Treine nos onsets que o app usa

- O app detecta notas com `identidade::notas_isoladas`; o extrator de pesquisa
  usa `librosa.onset_detect`. São distribuições **diferentes**: 151 onsets numa
  gravação contra 48 na mesma, e a de 48 é a que o `classificar_material` vê.
- Modelo treinado na tabela do extrator: **94,6%** na tabela, **81,5%** no app
  (4 piano→violão, 6 guitarra→violão). Retreinado nos onsets do app: **97,83%**
  no app. O número da tabela não é promessa de produto.
- **Gere a tabela com o código do app** (o `tabela_app` chama as mesmas funções
  de feature), não com o pipeline Python.

## 2. Calibre a confiança, não a decisão

- O ECE mede se a probabilidade exibida é a frequência real. Meça **por nota e
  por gravação** (a decisão usa a gravação, não a nota).
- Um mesmo modelo pode estar calibrado (ECE 0,082/0,100) enquanto outro do
  mesmo problema não está (o v2 dava 0,429). Não herde o número do antecessor.
- **Platt** (binário) e **multinomial** (3 classes públicas) reduzem o ECE a
  0,008/0,010. Ajuste nos **scores OOF**, não nos de treino.
- A **decisão não muda**: as regras continuam nos scores crus; a calibração
  transforma só a **confiança exibida**. Um transform monotônico preserva a
  ordem; se mexer no limiar, refaça o teste de decisão.

## 3. Gateie o fora de escopo antes de acreditar no modelo

- **O descritor é de material, não de mix.** Densidade de onsets e HPSS **não**
  separam mix de material (a fonte solo pode ser mais densa/percussiva). O
  separador confiável é **por stems**: voz ≥ 8% ou bateria ≥ 5% (bateria 22–36%
  nos mixes × ≤ 1% nas 44 fontes). Sem stems, devolva `sem_stems` — não julgue.
- **O piso de registro é regra de produto, não do modelo**: C2 na guitarra e D2
  no violão (ADR-0019), com o gate espectral em **A1/55 Hz** — C2/D2 ficam
  livres e a guitarra em C não é bloqueada.
- **Regra pós-decisão** (a caixa): quando o modelo erra um perfil conhecido,
  prove uma regra com **≥ 3 features medidas** e aplique-a **depois** do modelo,
  com margem contra a classe vizinha. Ex.: o **DI limpo** (pickup cru, notas
  graves) é escuro, limpo e estável: `ataque < 1e-5` **e** `centroide < 500` **e**
  `AM < 1,0`, fração ≥ 30% → guitarra. O piano (máx. 11,7%) e o violão (máx.
  14,3%) ficam intactos.

## 4. Retreine com o material real; o OOF é o número

- **O pitch bend é stopgap**: descer o material existente em semitons cobre a
  faixa, mas desloca os formantes. O material real (as notas gravadas) substitui.
- **Balance por classe × oitava** (o MIDI entra só no peso de treino) sobe o OOF
  de 96,74% para 97,83% — mais que acrescentar features (o v2 completo com
  invariantes ficou em 96,74%).
- **OOF por gravação** sempre: o in-sample 100% não é generalização. O material
  novo held-out é a régua (9/10 no caso; o DI é a exceção que a caixa fecha).
- **O modelo é pitch-free na inferência** quando possível: o MIDI só pesa o
  treino e o gate; a inferência usa as 50 features + scaler.

## 5. O que medir e registrar

- **OOF por gravação** desdobrado por classe; **ECE**; **OOF do material novo**;
  **in-sample** declarado como tal.
- O **custo** da regra/gate: o invariante de AM/ataque exige o YIN + o
  `invariantes_do_audio` por nota — a classificação é sob demanda, então é
  aceitável; diga o custo.
- O **limite** da regra: a caixa do DI é específica ao DI **escuro**; um DI
  brilhante (centroide > 500) não entra. Uma guitarra validada, não todas.

## Sinais de que o número está mentindo

- In-sample alto e app baixo → treino no onset/pipeline errado.
- ECE alto num modelo que “acerta” → a confiança não é a probabilidade.
- Mix classificado como material → falta o gate por stems.
- Uma classe em 0% ou um perfil sempre na mesma classe errada → **lacuna de
  domínio** (falta material daquele perfil), não bug de feature.
- Feature “óbvia” (ataque) que não separa → meça a **distribuição**, não a
  mediana; a feature pode estar na direção errada (o DI é mais limpo que o
  piano no ataque).

## Referências

- [Insight do port e onsets](../../../docs/insights/2026-12-13-port-invariantes-e-app-onsets.md).
- [Guitarra B1–E2 e o retreino](../../../docs/insights/2026-12-13-guitarra-b1-e2-e-retreino.md).
- [Validação externa](../../../docs/insights/2026-12-13-validacao-externa-ana-e-mixes.md).
- [ADR-0036](../../../docs/adr/0036-notas-abaixo-de-e2-captura.md).
