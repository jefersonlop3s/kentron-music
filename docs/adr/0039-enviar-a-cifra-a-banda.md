# ADR-0039: Enviar a cifra à banda: cada músico manda uma obra, ou o evento com as suas obras, aos aparelhos da própria banda

**Status**: **ACEITA pelo dono em 2026-12-15** ("ADR-0039 aceita", em resposta aos cinco pontos desta ADR), **como redigida**: os cinco pontos ficam como propostos (proposta em 2026-12-15; aceita no mesmo dia). A **regra** é do dono, dita em conversa e transcrita abaixo; a **redação**, as mitigações e os pontos da seção "O que esta ADR deixa para o dono" são da engenharia e **o dono os aceitou**: esta ADR **muda a postura** da [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) para um caso delimitado (a banda fechada) e isso não é decisão que a engenharia tome sozinha.
**Data**: 2026-12-15
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-006 · Palco conectado](../epics/E-006-palco-conectado.md) (F5.1, o conteúdo do evento)
**Relaciona-se com:** [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) (Backup e Restaurar: **mantidos como estão**; esta ADR não os toca); [ADR-0035](0035-sessao-ao-vivo-na-lan.md) (a sessão ao vivo; seu pacote **continua sem cifra nem letra**); [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (quem é da banda e o canal cifrado); [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) (origem e escopo da letra).

## Contexto

Com a banda pareada (ADR-0037) e a sessão ao vivo de pé, cada aparelho ainda precisa **ter a obra** para abrir o que o líder abre. A leitura só recebe uma sessão quando é aberta pela agenda ou pelo ensaio, e a sessão carrega **só ids e posição** (ADR-0035 §3): se o músico não tem a obra, hoje ele só descobre na hora. A F5.3c fez a tela **dizer** quem está sem a obra; falta o jeito de **entregá-la**.

**Regra do dono (2026-12-15), em palavras dele:**

> "penso em uma função de **enviar cifra para a banda**, assim, **todos vão ter as mesmas cifras** e isso pode ser, ideal, **na agenda do evento junto com a playlist, durante ensaios, durante eventos, a qualquer momento** e **conforme um músico adicione uma nova cifra, a opção de compartilhar com a banda deva existir**."

E, logo em seguida: **"Backup e Restaurar precisa ser mantida."**

**O que a [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) diz e esta ADR precisa encarar de frente:**

- Decisão 1: o Backup "**não usa** 'compartilhar', 'enviar para a banda', 'exportar acervo' ou 'sincronizar músicas'" e "o app **não hospeda nem distribui** conteúdo".
- Alternativa **rejeitada**: "*Compartilhar acervo* — transformaria o app em canal de redistribuição de cifra/letra de origem declarada; colide com a ADR-0012".
- Fora de escopo declarado: "sincronização entre membros (sessão ao vivo) é outra decisão"; ela "**não** a cobre".

O pedido do dono é, na prática, o que a ADR-0034 rejeitou **para o Backup**, agora **dentro da banda**. Não é contradição escondida: é uma **decisão nova do dono** sobre um escopo que a ADR-0034 deixou expressamente fora ("outra decisão"). Ela precisa ser escrita como tal, com o risco dito.

## Decisão

### 1. É uma função nova e separada; o Backup fica como está

- **"Backup" e "Restaurar" mantêm nome, texto, ícone e postura** da ADR-0034, integralmente. Esta ADR **não emenda** a ADR-0034: ela delimita um **escopo que a outra deixou fora**. O Backup continua sendo "cópia dos dados do próprio usuário, para ele mesmo".
- **A função nova chama-se "Enviar à banda"** (proposta; ver ponto 1 da última seção). O nome diz o **destino** (a banda fechada, não "o mundo") e a **ação** (o músico manda), e não usa "sincronizar músicas" nem "exportar acervo".
- As duas funções **não compartilham tela nem texto**: quem lê "Backup" não deve entender que ele envia algo a alguém, e quem lê "Enviar à banda" não deve entender que ele faz cópia de segurança.

### 2. O que viaja: texto, com a origem junto, e só o que o músico escolheu

| Viaja | Não viaja nunca |
|---|---|
| a cifra (ChordPro, o `song.cho`) **com** os metadados de origem (`lyrics_source`, `lyrics_scope`, créditos e os links de áudio, que já são metadado da cifra, ADR-0034 §4) | **áudio**, stems, o ID3 gravado no arquivo, modelos, caches |
| o **evento** (a agenda, `setlists/<evento>.json`) com a sua lista de obras e os tons | a biblioteca inteira; nada de "mandar tudo" |

- **Sempre por escolha explícita do músico, obra a obra ou evento a evento.** O app **nunca envia sozinho**: no máximo **oferece** (ao salvar ou importar uma cifra nova, "enviar à banda?").
- **Tamanho:** a obra cabe **num quadro cifrado** do transporte (16 KiB). Obra que passe do limite é **recusada na hora, com o motivo**; várias partes ficam para uma evolução, se a medição pedir.

### 3. Onde aparece e quando (as palavras do dono)

1. **Na leitura da obra:** "Enviar à banda".
2. **No evento (agenda e ensaio):** "Enviar o evento e as cifras", a **playlist junto**.
3. **Ao adicionar uma cifra nova:** o app oferece enviar, e o músico decide.
4. **Durante o ensaio ou o evento**, a qualquer momento: quem viu na tela "N sem a música" (F5.3c) manda a obra e o músico recebe sem sair da leitura.

### 4. Como chega: pelo canal cifrado da banda, sem servidor

- Pelo **mesmo ouvinte da âncora** que já serve o pareamento e a cópia do sucessor, com um **modo novo** de conversa. O pedido vem **selado com a chave do par**: **o autor é a chave que selou**, nunca o que o músico escreveu (a lição do A-14 vale aqui desde o primeiro dia).
- A âncora guarda o que recebeu numa **caixa em memória**, com **limite de entradas e de bytes**, **sem repetir** o que já tem (pelo hash do conteúdo). Os membros **buscam**: ao abrir um evento, ao ver "falta a música" e de tempos em tempos.
- **Sem servidor, sem catálogo, sem conta, sem nuvem.** A caixa nasceu **em memória** e some quando o app da âncora fecha: o remetente pode reenviar. **Sem âncora alcançável não há envio** (o mesmo que vale para a sessão). *Nota de implementação (2026-12-18): ver F5.1 ao fim —— a caixa da âncora passou a persistir em arquivo local do próprio aparelho, sem servidor/catálogo/nuvem.*

### 5. O que o receptor faz: nunca sobrescreve em silêncio

- **Obra que o aparelho não tem:** entra na biblioteca, **marcada** com quem enviou e quando, **com a origem e o escopo da letra intactos** (a cifra de escopo `grupo` continua `grupo` no aparelho que a recebeu).
- **Obra que o aparelho já tem, igual:** nada acontece.
- **Obra que o aparelho já tem, diferente:** **fica na caixa de entrada**, e o músico escolhe **usar a da banda** (a dele é guardada antes) ou **manter a dele**. Nada é trocado sem ele ver.
- **O evento** segue a mesma regra, e as obras dele vêm junto, **sob o mesmo id** (o evento referencia obras por id; mudar o id quebraria a lista).

### 6. O portão de licença: esta função **não é publicação**

- `mir_engine::sheet::pode_publicar` continua sendo o portão da **publicação pública**, e **bloqueia** a cifra de escopo `grupo`. Enviar à banda **não é publicar**: o escopo `grupo` é justamente "privado do **grupo**" e a banda **é** o grupo. Por isso o envio **não** passa por esse portão e **leva o escopo junto**, e o aparelho que recebe **continua impedido de publicar** o que veio como `grupo`.
- A ADR-0012 segue valendo: **"a letra que o usuário já possui é fornecida por ele"**. Quem envia **declara** (pela origem que a cifra já carrega) o que está mandando; o app não vira fonte de letra de terceiro, e **não há catálogo** que o faça parecer.

## Consequências

- **Ganho:** o músico que acrescenta uma cifra a entrega à banda inteira sem sair do palco; a lista do evento deixa de depender de cada um ter importado a mesma obra; o "N sem a música" da F5.3c ganha o seu remédio.
- **Custo:** um modo novo no ouvinte da âncora, um cliente, uma caixa com limites e uma caixa de entrada para o conflito; a tela ganha três pontos de entrada e três textos em três idiomas.
- **Risco assumido (dito sem rodeio):** é **distribuição de cifra/letra entre aparelhos de pessoas diferentes**. A ADR-0034 evitou isso de propósito para o Backup. As mitigações são estas, **e nenhuma delas é parecer jurídico**:
  1. **banda fechada** (quem não foi aprovado pelo líder não recebe nada; o canal é cifrado e autenticado, ADR-0037);
  2. **ação do músico, por obra**, nunca automática;
  3. **só texto**, sem áudio, e **com tamanho limitado**;
  4. **origem e escopo viajam** com a cifra, e o escopo `grupo` **não pode ser publicado** por quem recebeu;
  5. **sem servidor, sem catálogo, sem busca**: o app não hospeda e não indexa nada;
  6. **o que ele recebe nunca troca o que ele tem** sem ele ver.
- **Reflexo nas lojas (F5.15):** a política de **conteúdo gerado por usuário** de cada loja e a declaração de **dados compartilhados** precisam ser lidas **com esta função em mente**; isso é tarefa do dossiê, e **não está resolvido aqui**.
- **Fora de escopo:** sincronização contínua da biblioteca ("espelho"), envio de áudio, envio fora da banda, e a regra de **quem pode enviar** por função (ADR-0038, aceita em 2026-12-15, com a tabela de quem pode o quê ainda em aberto).

## O que esta ADR deixa para o dono

**Resolvido em 2026-12-15: o dono aceitou a ADR ("ADR-0039 aceita"); os cinco pontos valem como propostos** — o nome "Enviar à banda", a postura (a ADR-0034 muda só dentro da banda fechada), a obra nova que entra sozinha, qualquer membro poder enviar e o limite de 12 KiB de texto. O texto abaixo fica como a história da decisão.

1. **O nome na tela.** Proposta: **"Enviar à banda"**. Você disse "compartilhar com a banda"; a engenharia sugere **não** usar "compartilhar" no botão porque a ADR-0034 reservou esse nome como o que o produto **evita** (ele sugere publicar para qualquer um). **Você decide a palavra.**
2. **A postura.** Aceitar esta ADR é aceitar que, **dentro da banda fechada**, o app **passa cifras entre aparelhos**, o que a ADR-0034 rejeitou para o Backup. É a mudança de postura mais importante desta ADR, e ela é **sua**.
3. **Obra nova entra sozinha ou pede "aceitar"?** Proposta: **entra** (a banda é fechada e o líder aprovou cada membro), com a marca de quem enviou. Alternativa: pedir confirmação a cada recebimento.
4. **Quem pode enviar.** Proposta: **qualquer membro**, como você descreveu ("um músico adicione uma cifra"). A ADR-0038 foi aceita em 2026-12-15, mas a tabela de quem pode o quê (ponto 6 dela) segue em aberto; até lá vale "qualquer membro", e o líder poderá restringir quando ela for decidida.
5. **O limite de uma obra** (um quadro cifrado, 16 KiB): confere com as cifras reais que a banda usa? Se não, a evolução em várias partes sobe de prioridade.

## Validação exigida (ao implementar)

- **Autor pela chave:** um membro que escreve outro nome no pedido aparece, na caixa, **com a chave que selou**.
- **Limites:** obra grande demais é recusada **no remetente e na âncora**; a caixa **não passa** do limite de entradas e de bytes; repetido não duplica.
- **Nunca sobrescreve:** teste com obra existente igual, existente diferente e inexistente, sobre a **biblioteca de verdade** (não um fake).
- **Origem e escopo intactos** depois do envio (byte a byte no `song.cho` recebido), e **`pode_publicar` continua reprovando** a cifra `grupo` no aparelho que recebeu.
- **Backup e Restaurar não mudam:** os testes e os textos deles passam **sem alteração**.
- **Todo verificador provado no sentido negativo** (mutação), e a **auditoria de segurança** da entrega (a fronteira de publicação foi tocada).

## Estado da implementação (2026-12-15) — ADR **aceita**

A engenharia construiu a função **antes do aceite**, por pedido do dono de que ela exista ("enviar cifra para a banda"), em três commits reversíveis; **o dono aceitou a ADR no mesmo dia** (a função já estava na `main`): a caixa da âncora e a conversa cifrada com ela (`af0416d`), o aplicador que nunca sobrescreve (`c4542c3`) e o sincronizador com as telas (`1d30afe`). Com o aceite, a obra nova entrar sozinha (ponto 3) deixa de ser pergunta e vira decisão, e o **N-18** do [relatório de segurança](../audit/2026-12-15-enviar-a-cifra-a-banda.pdf) fica como **risco aceito**: o conteúdo indesejado de um membro aprovado se resolve removendo o membro (e a cota por autor, N-17). O Backup e o Restaurar seguem sem depender desta função.

- **Ponto 5, o limite:** ficou em **12 KiB de texto** (aceito), e o pior formato dele no quadro da conversa (aspas e quebras dobram no JSON) tem de caber em **15 KiB**; o 16 KiB da proposta era o do quadro, não o do texto. Conferir com as cifras reais da banda segue aberto, e, se não servir, a evolução em várias partes sobe de prioridade.
- **Backup e Restaurar:** nenhum arquivo de código ou de teste deles mudou (`git diff main..HEAD --name-only` só acha a nota na ADR-0034).
- **A oferta ao salvar (regra 3) está feita** (2026-12-15): ao **colar** ou **importar de arquivo** uma cifra nova, a barra que diz "importada" ganha, numa banda, o botão **Enviar à banda**; **nunca envia sozinha** (sem toque a barra some e nada sai) e fora de uma banda a frase sai como sempre. Só a cifra de id inédito se oferece: colar de novo um título que já existe troca a obra (ver o PENDING) e isso não vai à banda. Provada em `test/oferta_ao_salvar_test.dart` (13 testes) e por 12 mutações. **Fora da oferta, por ora:** a cifra que o app **gera** da análise de um áudio (a leitura a manda pelo botão dela).
- **A decisão sobre a cifra retida (ponto 5) está feita** (2026-12-15): no cartão "Cifras da banda" cada item retido (obra ou evento) tem o botão **Decidir**; o diálogo mostra a versão do músico e a da banda **lado a lado**, antes de qualquer troca, e oferece **Usar a da banda** (a dele é guardada antes numa cópia `<id>-minha`, com o título "<título> (a minha)", e a troca mantém a gravação vinculada), **Manter a minha** (nada é gravado) e **Decidir depois** (fechar o diálogo; nada muda). Evento: a cópia leva as execuções dele, e a troca só acontece com **todas** as cifras do evento da banda na biblioteca (senão a tela diz quais faltam e nada muda). Provada em `test/decisao_da_cifra_retida_test.dart` (27 testes, na ponte e na biblioteca de verdade) e `test/decidir_na_tela_test.dart` (16), e por 35 mutações. **Limites:** "manter a minha" é lembrado só enquanto o app está aberto; a cópia leva só o texto da cifra, sem a partitura MusicXML nem as tablaturas (ambos no PENDING). **A [ADR-0040](0040-versionamento-de-cifras-por-revisao.md) (fatia 4, 2026-12-15) mudou isto para a OBRA:** o diálogo passa a dizer se a da banda parte da cifra do músico, **não cria mais a cópia `<id>-minha`** (a cifra do músico fica no histórico da própria obra, que leva a partitura e as tablaturas) e o "manter a minha" é **gravado** e sobrevive a fechar o app. **Para o EVENTO vale o que está acima** (cópia, comparação por texto e "manter" só em memória), por ser o ponto 7 da ADR-0040, fora dela.
- **Fechado em 2026-12-17 (N-17 e N-19):** a `CaixaDeCifras` ganhou **cota por autor** (16 entradas e 128 KiB por padrão, um quarto do teto total; em caixa pequena a cota é limitada pelo teto), tirando só as entradas do próprio autor quando ele excede — um membro aprovado não expulsa mais as cifras dos outros. Remover o músico (fim do pareamento, decisão do líder, tela) ou ele sair tira da caixa o que ele mandou, preservando numeração e entradas dos outros; a poda ocorre também em toda gravação durável do host, cobrindo comandos de remover, e o autor local da âncora fica na lista ativa. Testes em `cifras_da_banda_test.dart` e `cifras_pela_ancora_test.dart`; Flutter **873 verdes (5 pulados)**.
- **F5.1 — caixa persistida em disco (2026-12-18):** por direção do dono ao prosseguir com o item 3, a âncora grava o retrato da caixa em `<biblioteca>/.banda_caixa.json` a cada mudança (inclusive poda por remoção de membro) e reabre desse arquivo ao restaurar a âncora ou quando o sucessor assume; arquivo ausente/corrompido devolve caixa vazia sem derrubar a banda; o arquivo é apagado ao encerrar/esquecer/ser superada e fica só na memória no web sem FS. O texto da decisão acima permanece histórico; a persistência local **não** cria servidor, catálogo ou nuvem. **Não feito:** nenhuma prova em aparelho físico.

## Referências

- [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) · [ADR-0035](0035-sessao-ao-vivo-na-lan.md) · [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) · [ADR-0038](0038-funcao-do-musico-perfil-evento-e-lider.md) · [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md)
- [E-006 · Palco conectado](../epics/E-006-palco-conectado.md): F5.1 (o conteúdo do evento) e F5.3c (o ACK honesto, que mostra quem está sem a obra)
- [E-012 — Banda: membros, funções, liderança e compartilhamento](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) — vínculo criado na triagem do PENDING de 2026-12-19.
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — “Enviar à banda” continua na leitura (F0.3). Vínculo de 2026-12-25; não muda esta decisão.
