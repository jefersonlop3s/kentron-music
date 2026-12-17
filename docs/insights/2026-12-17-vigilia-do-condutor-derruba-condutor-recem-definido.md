# A vigília do condutor derrubava o condutor recém-definido durante a persistência (2026-12-17)

**Origem:** o teste intermitente `banda_ancora_test.dart` — "o salto extra do relé (8
transportes no loopback)" falhava ao esperar que um dos sete ouvintes soubesse quem conduz
depois de `definirCondutor` (PENDING, achado em 2026-12-15; 1 de 2 suítes completas e 1 de 3
execuções do arquivo, 8 de 8 isolado). A pista era o tempo de espera de 5 s e a monotonia do
erro.

## Causa raiz

`TransporteDoLider.definirCondutor` grava o condutor no `HostDaBanda` **antes** de persistir
e avisar:

```dart
_host.definirCondutor(membro: membro);
await _persistir();
_sincronizarCondutor(); // zera o cronômetro do silêncio e envia avisarCondutor
```

A vigília (`_vigiarCondutor`, a cada `verificacaoDoCondutor = 100 ms`) lê `_host.condutor()`,
e `_silencioDoCondutor` vinha contando desde a abertura da âncora. Se o cronômetro já estava
acima da tolerância (`500 ms`) quando o condutor foi definido, um tique da vigília podia cair
**entre a gravação no host e `_sincronizarCondutor`** (no `await _persistir()`): ele via o
condutor novo como silencioso, chamava `_host.falharCondutor(ausentes: [condutor])` e o
estado voltava a `null` (só o condutor tinha a capacidade de conduzir). Então
`_sincronizarCondutor` encontrava `atual == _condutorAvisado` (`null == null`) e **não avisava
ninguém**: os oito ouvintes ficavam com `condutorAtual = null` e o teste esperava 5 s.

Em produção a persistência escreve o cofre (assíncrono); no teste a persistência é rápida, por
isso a corrida só aparecia de vez em quando.

## Reprodução e diagnóstico

- **Estresse** (mesmo cenário do teste, 50 mensagens de aquecimento, rodadas repetidas no
  mesmo processo): **3 falhas em 260 rodadas** (rodadas 20, 27 e 163); na terceira,
  `failImediato=1` e `imediato=null` — o failover já tinha rodado **dentro** do
  `await definirCondutor`.
- **Teste determinístico:** `AncoraDeTeste.abrir(aoPersistir: ...)` aceita atrasar a
  persistência; com o condutor sem `ola` (intervalo de 1 h) e 700 ms de atraso, o tique da
  vigília ocorre antes de qualquer sinal de vida do condutor. **Antes da correção**, o teste
  novo (`uma persistência lenta não faz a vigília derrubar o condutor recém-definido`) reprova
  com `Actual: <null>` em `ancora.host.condutor()`; **depois**, passa.
- **Pós-correção:** 150 rodadas de estresse sem falha; `banda_ancora_test.dart` completo e a
  suíte do app seguem verdes.

## Correção

`TransporteDoLider` ganhou `_condutorEmTransicao`: `definirCondutor` e `removerMembro` (os
dois caminhos que mudam o condutor no host antes de persistir) passam por
`_persistirSemVigiarCondutor()`, que marca a transição, persiste e só então chama
`_sincronizarCondutor()` — que limpa a marca, zera o cronômetro e anuncia. `_vigiarCondutor`
retorna enquanto a transição está em curso; em erro de persistência a marca é limpa e o erro
sobe (fail-loud), preservando o comportamento anterior de não anunciar sem persistir.

**Provas:** teste determinístico novo em `apps/kentron_app/test/banda_ancora_test.dart` e o
suporte `aoPersistir` em `ancora_de_teste.dart`. O teste falha com a correção removida
(`Actual: <null>`) e passa com ela. Limite: a reprodução foi no macOS/loopback; o caminho é o
mesmo da âncora em qualquer plataforma, e o cofre real é assíncrono (o que torna a janela
mais provável em produção, não menos).
