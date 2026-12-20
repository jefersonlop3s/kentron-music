# ADR-0002 · Primeira release pública: cifra, palco local e projeção (R1)

- **Status:** aceita (2026-11-18); a emenda de formatos proposta na [ADR-0005](0005-escopo-da-r1.md) foi **rejeitada** (2026-11-20) — o escopo desta ADR permanece integral. O **portão de release** é emendado pela [ADR-0010](0010-piloto-automatizado-antes-do-uso-ao-vivo.md): piloto automatizado, com o uso ao vivo como passo seguinte. **Emenda de 2026-12-10 (decisão do dono): o MIR deixa de ser experimento** — ver abaixo
- **Decisão do plano:** D2

## Contexto

O motor de análise de áudio (MIR) é o diferencial do produto, mas é a parte de maior risco técnico (tempo e memória no celular, licenças de pesos, qualidade dos stems) e jurídico. Já a leitura de cifras com transposição, setlist e exportação limpa de letras para o telão resolve uma dor imediata das equipes de mídia e não depende de rede nem de IA.

## Decisão

A primeira release pública é o **R1**: leitor `.cho` / `.musicxml` / `.atex`, transposição, notação em 4 sistemas, setlist local, estilos, exportação OpenLyrics/Holyrics e Browser Source do OBS (controle manual), idiomas da faixa 1 (pt-BR, en-US, es-419). Sem rede.

O MIR entra como **experimento no desktop** assim que o spike S1 (MIR no aparelho) passar, sem bloquear o R1.

**Emenda de 2026-12-10 — o MIR deixou de ser experimento (decisão do dono).** A
frase acima descrevia o MIR como experimento que não bloqueia o R1. A decisão do
dono muda o status: *"MIR não é mais experimento, passamos do experimento faz
tempo. Ele foi necessidade para o modo cifra × estudo."* — ou seja, o MIR **é o que
sustenta** a leitura da cifra em dois modos (simples e estudo, com player e
stems), e por isso é **escopo de produto**, não spike.

Consequências da emenda:

- O MIR entra na **promessa do R1** como funcionalidade, não como experimento
  lateral — e os limites medidos dele (estrutura F 0,33, 1b refutado, nível 2
  dependente de material) são **dívida de produto conhecida**, registrada no
  `PENDING`, não "assunto do R4".
- **O portão não muda**: continua sendo a igreja no culto, offline. O MIR ser
  produto não adia o portão; ele apenas deixa de ser desvio de foco.

## Consequências

- Portão do R1: uma igreja piloto usa no culto, offline, em pt-BR ou es-419.
- O teste fechado da Google Play (12 testadores por 14 dias) deve começar durante o R1.
- Rede (Matrix), palco ao vivo (`stage_clock`) e MIR ficam para R2, R3 e R4.

## Referências e evolução

- [ADR-0061](0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md) — decisão do dono de 2026-12-19: o que restou de OpenLyrics/OBS vai para a [E-013](../epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md), pending, depois da V1; R3 e dependentes replanejados. O histórico desta ADR permanece.
