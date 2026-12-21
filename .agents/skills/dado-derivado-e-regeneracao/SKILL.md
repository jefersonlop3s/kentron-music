---
name: dado-derivado-e-regeneracao
description: Como editar ou regerar dado DERIVADO — cifra a partir da análise, tom a partir dos graus, resumo a partir de áudio — sem que o rótulo mude sem o dado, sem apagar os campos que a projeção não conhece e sem endurecer o motor para consertar a saída. Cobre `{key: C}` com acordes em A, ficha apagada ao regerar a cifra, análise antiga sem graus, `Bbb5` numa cifra, cache derivado sem a revisão da fonte (stems/mixdown) e restauração reaplicada que perde o relink do áudio. Carregar ao regerar documento a partir de resumo, ao transpor, ao mesclar metadados, ao mexer em cache derivado e ao aplicar backup.
---

# Dado derivado: rótulo e dado mudam juntos

Um dado derivado é uma afirmação sobre outro. A cifra declara um tom **sobre** os
acordes; o relatório declara um grau **sobre** o áudio. Quando a fonte muda e o
derivado não, o produto não fica desatualizado: ele **mente** — e mente com o
mesmo formato de quando está certo.

Caso de origem (2026-12-03, editor de tom): mudar o tom preferido de uma obra
escreveu `{key: C}` e deixou os acordes em `A`. O teste sintético passou (a
análise de mentira tinha `grau`); a obra **real** da biblioteca não — a análise
era anterior aos graus.

## 1. O rótulo não muda sem o dado

`{key: C}` com acordes em `A` é pior que não ter tom: a tela afirma o que o
músico vai tocar errado. **Não existe atualização parcial de dado derivado** — ou
o tom e os acordes mudam juntos, ou nada muda (edição atômica: falhou a
regeneração, a ficha não é salva).

O invariante que vale para transposição é a **distância acorde ↔ tom**: se o tom
muda de `A` para `C`, todo acorde se desloca +3 semitons e `(raiz − tom) mod 12`
não muda. É esse invariante que o teste tem de afirmar — não o nome de um acorde
isolado. Teste de origem: `distancias_ao_tom` em `bridge.rs`.

## 2. A projeção apaga o que não conhece

Regenerar a cifra a partir de um resumo reconstrói só o que o gerador escreve.
`cifra_de_acordes` escreve título, tom, andamento e compasso — a primeira versão
da regeração teria apagado **artista, álbum, ano e faixa** da obra. O gerador não
é a fonte da ficha.

- Mescle de volta os campos da ficha depois de reparsear; o que o gerador escreve
  vence (`or_insert`, não `insert`).
- Teste os campos que o gerador **não** conhece, não só o que ele escreve.
- Vale para qualquer "gerar X a partir de Y": se Y é uma projeção, X perde o resto.

## 3. A estrutura ausente pede um fallback que preserve o invariante

Nem toda fonte tem o que o caminho novo exige. A análise antiga não tem `grau`;
o caminho por graus não pode rodar. **O fallback não é "não fazer nada" nem
"escrever o rótulo novo":** é a operação equivalente com o dado disponível — no
caso, transpor por **intervalo** a partir do tom que a cifra declara.

- Decida o caminho pela **presença do dado** (`fundida.is_some() && todos os graus`),
  não pela versão do app.
- A classe "dado antigo" é obrigatória no fixture: num produto que já roda, ela é
  a maioria do acervo. Ver `conjunto-de-teste-de-fora`.
- Se não há nem estrutura nem dado de origem, **estoure** — não escreva um rótulo
  que o dado não sustenta.

## 4. O formato de saída tem público

`Gb` +3 semitons é `Bbb` para o motor de harmonia — correto em partitura, ilegível
numa cifra. O primeiro conserto foi **global** (limitar a um acidente) e quebrou o
round-trip legítimo de `F##dim`, que o teste existente pegou.

- O defeito pode ser do **uso**, não do motor. Pergunte qual é o público da saída
  antes de endurecer a regra.
- Conserte na **borda** (o gerador da cifra usa a classe canônica); deixe o motor
  com a regra que a partitura exige.
- O caso legítimo vizinho pode ser o **próprio motor**: um fix que o quebra está
  no lugar errado, por mais que conserte o sintoma.

## 5. A regra mora onde ela se testa

A condição "mudou o tom, regera a cifra" começou na tela da biblioteca, que não
tem costura de teste (chama a ponte direto). Foi para o núcleo (`editar_obra`), e
o teste de ponte cobre o caminho inteiro.

- Se a única forma de testar a regra é abrir a tela, a regra está na camada errada.
- Regra no núcleo também vale para todo ponto de entrada (biblioteca, agenda,
  importação) — a tela não pode ser a única que sabe.

## 6. Cache de derivado carrega a revisão da fonte, e o refazer limpa o que era derivado

Caso de origem (2026-12-21): o hash do modelo `htdemucs_6s` não muda quando o
pipeline de separação é corrigido, então um cache antigo continuava sendo
servido (stems de 2026-12-01/03 e, depois, stems de 48 kHz fora da reamostragem).
Da mesma família: `mixarStems` cacheava o mixdown só por hash do áudio + ganhos;
com stems novos o WAV antigo voltava.

- **Revisão no cache:** `manifest.json` grava `revisao` e o leitor exige a atual
  (`REVISAO_PIPELINE`); o pacote importado também. A chave de qualquer derivado
  (mixdown, stem agrupado) inclui a revisão da fonte — senão a fonte "mudou" sem
  o derivado saber.
- **Refazer limpa derivados:** antes de separar de novo, apagar o diretório do
  cache daquela gravação (ou remover `teclado.wav`/`cordas.wav`/`*_presenca.wav`
  antigos); só sobrescrever os seis WAV deixa o agrupamento reutilizar derivados
  velhos.
- **Excluir é operação de primeira classe:** `excluir_stems` apaga
  `<base_dir>/stems/<hash>` derivado do sha256 da entrada (nunca caminho do
  chamador); o Estudo oferece excluir/re-separar com confirmação, voltando à
  mix antes de apagar. Prova: cache antigo → `null`/refaz, nunca "hit".

## 7. Operação reaplicada: o relink também é derivado

Caso de origem (2026-12-21, `backup.rs::aplicar`): o `meta.json` da obra guarda o
caminho do áudio. Restaurar num aparelho novo copia o áudio para
`audio/<obra>/` e reescreve o caminho (relink pelo sha256). Mas o relink só
rodava para áudio **escrito naquela chamada**: reaplicar o mesmo backup com o
áudio igual (não reescrito) e o `meta.json` em conflito substituído gravava de
volta o caminho da máquina de origem e a obra ficava "sem áudio" no aparelho.
Correção: religar **todo** `audio/<obra>/` do manifesto depois de aplicar, mesmo
quando `escritos` é vazio/parcial; `religar_audio` só aceita arquivo cujo hash é
o da gravação e escreve dentro de `base_dir`. Teste de reaplicação idempotente,
com mutação que volta ao filtro antigo reprovando.

- **Regra:** operação idempotente que gera um derivado (aqui, o caminho no
  `meta.json`) precisa derivar de todo o manifesto que pode tê-lo alterado, não
  só do que foi tocado no último passo. Vale para "restaurar de novo", "reaplicar
  patch" e "regenerar só o que mudou".

## Checklist

1. O rótulo que eu escrevo é sustentado pelo dado que eu transformei? Testei a
   distância/relação, não só o nome?
2. A regeneração apagou campo que a projeção não conhece? Testei a ficha?
3. A fonte tem a estrutura que o caminho novo exige? Qual é o fallback e ele
   preserva o invariante?
4. O fixture cobre a **forma antiga** do dado? (0 de 7 no acervo real, 2026-12-03)
5. O conserto é do motor ou da borda? O caso legítimo vizinho continua passando?
6. A regra está onde pode ser testada sem a tela?
7. O cache derivado tem a **revisão do pipeline** na chave/manifesto, e o
   refazer remove os derivados antigos além de sobrescrever os arquivos-base?
8. Reaplicar uma operação idempotente (restauração/regeneração) mantém o
   derivado religado/apontando para o dado atual, mesmo quando nada foi escrito?
   Há teste de reaplicação e mutação que reprova a versão antiga?
