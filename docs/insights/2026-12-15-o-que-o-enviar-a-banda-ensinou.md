# O que o enviar à banda ensinou: afirmar de memória, importar o que roda sozinho, formatar o que não é seu e a sessão que não troca de líder (2026-12-15)

**Data:** 2026-12-15. **Autoria:** engenharia, a pedido do dono ("registre os aprendizados e documente"). **Escopo:** a entrega do [enviar à banda](../adr/0039-enviar-a-cifra-a-banda.md) (F5.1, F5.2, F5.3c) e o fechamento do F5.3 (a) e (b) que veio depois. **Questão:** o que deu errado ou quase deu, o que foi medido e que mecanismo evita a repetição. Cada item separa o **observado** do **inferido**.

## Evidências e hipóteses

### 1. O texto do relatório de segurança, escrito de memória, errou

**Observado.** Antes de gerar o PDF do [relatório do enviar à banda](../audit/2026-12-15-enviar-a-cifra-a-banda.pdf) conferi cada afirmação contra o código e os testes, e o rascunho tinha **quatro erradas** e **três sem prova**:

| Afirmação do rascunho | O que o código diz |
|---|---|
| "a âncora recusa o que passa de 13 KiB" | `cifraMaximaEmBytes = 12 KiB` (texto) e `quadroDeCifraMaximo = 15 KiB`; `validarEnvio` mede o **pior formato** do quadro (aspas e quebras dobram no JSON) |
| "20 KiB nem abre conexão" | o teste ("grande demais: recusado no membro, sem abrir conexão") não fixa 20 KiB |
| "uma mutação escapou até o teste ser reforçado" | nenhuma escapou; **três não compilaram** na primeira rodada e foram refeitas |
| "mesma família do N-13" | o N-13 é a quarentena por prefixo de rede, outro assunto |
| "tipos conferidos campo a campo", "escape do OpenLyrics nos gates existentes", "achado do próprio desenho, antes de publicar" | sem prova nesta entrega; reescritas para dizer só o que se leu, ou "não reauditado aqui" |

**Inferido.** O rascunho copiou o tom e a estrutura do relatório anterior, e uma frase plausível entrou sem o comando que a prova (skill `vies-de-plausibilidade`, §2). **Mecanismo:** a conferência foi feita à mão, uma vez; o gerador agora **recusa** número sem preencher e, no fim, texto com marcação crua (item 4).

### 2. Importar um script que roda ao ser importado executou a bateria inteira

**Observado.** Para contar as mutações por grupo eu **importei** `tools/mutacoes_transporte_da_banda.py` com `importlib`. O arquivo não tem guarda `if __name__ == '__main__'`: o `exec_module` rodou as 11 baterias. Ao parar a tarefa no meio, o `git status` mostrou `if (false && tamanho > quadroMaximo)` em `pareamento_da_banda.dart`: **um fonte mutado no working tree**, a um `git add` de ser commitado. Restaurado do HEAD (nada meu estava nesse arquivo) e conferido o diff de `apps`, `crates`, `tools` e `packages` vazio.

**Inferido.** A tarefa foi parada com um sinal que não deixou o `finally` do script restaurar o arquivo (o `SIGTERM` comum encerra o Python sem rodar o `finally`). **Mecanismo** (feito nesta entrega): o script recusa ser importado (`SystemExit`) e converte o `SIGTERM` em saída normal, restaurando o fonte antes de sair. **Provado no sentido negativo:** com uma bateria rodando, enviei `SIGTERM` 6 s depois de a mutação ser aplicada; o script saiu com 143 e os quatro arquivos ficaram idênticos ao backup (sem o tratamento, foi exatamente o que a tarefa parada deixou mutado). Fica o hábito: **conferir o `git status` sempre que uma bateria for interrompida** (um `SIGKILL` ainda não é coberto).

### 3. `dart format --set-exit-if-changed` escreve no arquivo

**Observado, com prova.** Numa cópia de `test/sessao_mesh_test.dart` (que o projeto nunca formatou): com `--output=none --set-exit-if-changed` o arquivo **não mudou** (rc=1); sem `--output=none` o arquivo **mudou** (rc=1). Na árvore real, o comando sem `--output=none` reformatou **390 linhas** do arquivo; revertido e o grupo de testes reinserido sem formatar.

**Inferido.** É o mesmo erro do §12 da skill de plausibilidade, repetido porque o nome da opção sugere "só verifica". **Mecanismo:** verificar com `dart format --output=none --set-exit-if-changed <arquivo>`, e só nos arquivos criados pela entrega.

### 4. Verificar o PDF neste ambiente

**Observado.** O `Read` de PNG é bloqueado por um hook e o `rtk bulk-read` só lê texto ("stream did not contain valid UTF-8"). Funcionou: o `pymupdf` (já no venv de auditoria) para contar páginas, extrair o texto e achar bloco fora da margem de 2 cm; e o painel do navegador abrindo o `file://` do PDF, com rolagem e captura (estático: não clica). Isso achou dois defeitos que o texto não mostrava: **acentos graves literais** (o `Paragraph` do `reportlab` não interpreta markdown; é `<code>`) e o chip **"INFORMATIVA" quebrando** numa coluna de 2,4 cm.

**Mecanismo:** o gerador do relatório confere, ao fim, que o texto do PDF não traz acento grave nem tag crua (quando o `pymupdf` existe).

### 5. A ADR-0037 dizia que o F5.3 (a) e (b) "saíam pela raiz"; o código dizia o contrário

**Observado.** O épico afirmava que o transporte cifrado resolvia o líder novo ignorado e as sessões misturadas. Lendo `SeguidorDeSessao._aoReceber` as duas regras seguiam como antes (`seq <= _ultimoSeq` e nenhum filtro por `sessao`): o que a ADR-0037 mudou foi o **transporte**, não a regra do seguidor. Quatro testes novos **reprovaram** com o seguidor antigo (13 passavam, 4 reprovavam) e passaram com a correção; oito mutações novas cobrem as regras.

**A regra nova.** O seguidor **entra** na sessão da primeira mensagem que ouve; outra sessão só o puxa quando a atual **calou** por `silencioParaTrocar` (a tela passa o seu `tempoSemSync`, 3 s); o silêncio conta da última mensagem **aceita** (a recusada não o renova); e a sessão nova recomeça o `seq`. **Custos medidos no desenho, não em aparelho:** o líder novo espera até `tempoSemSync` para ser seguido (a tela já mostra "sem sync" nesse tempo), e numa rede com duas sessões o seguidor entra na **primeira que ouvir**.

### 6. Construir antes do aceite, e o que "Ok" quer dizer

**Observado.** O enviar à banda foi construído com a ADR-0039 **Proposta**, em commits locais e reversíveis, a pedido do dono. Ao pedir o aceite, a resposta foi "Ok.. prossiga com a próxima etapa".

**Decisão de leitura.** Tratei o "Ok" como **ciência**, não como aceite: ele não diz qual dos cinco pontos aprova nem aceita a mudança de postura em relação à ADR-0034. A ADR ficou Proposta até o dono dizer "aceito" (como fez com a 0037), **e ele o disse na mensagem seguinte: "ADR-0039 aceita"** (2026-12-15). Ler a ciência como ciência custou uma pergunta; ler como aceite teria registrado uma decisão que ainda não existia.

### 7. O pré-push varre a árvore inteira, e achou um spike de dois dias atrás

**Observado.** O primeiro `git push` da `main` foi **barrado pelo `semgrep`** (todos os outros gates passaram): `avoid-bind-to-all-interfaces` em `tools/spikes/s8-rede/rtt_udp.py`, o diagnóstico de UDP do spike S8 (2026-12-14). O hook roda `semgrep scan --config auto --error .` na árvore **inteira**, não só no que mudou, e a máquina que commitou o spike nunca o tinha rodado: 113 commits acumulados. Reproduzi com o comando exato do hook (rc=1), diagnostiquei (o gate está certo em geral; neste arquivo receber difusão exige escutar em todas as interfaces) e suprimi **só aquela regra, só naquela linha**. A primeira tentativa, com o `# nosemgrep` na linha do `bind`, **não suprimiu**: o achado começa na linha do `socket(...)` (várias linhas), e a supressão tem de estar na **primeira** linha do achado.

**Mecanismo:** antes de enviar um acúmulo grande, rodar `semgrep scan --config auto --error --quiet .` (o mesmo comando do hook); com a supressão, escrever a justificativa no arquivo e o id da regra, nunca o `HARNESS_SKIP`.

## Alternativas e crítica

- **Entrar por escolha (descoberta de salas) em vez de "a primeira que ouvir".** Resolve o (b) por inteiro, mas a descoberta está **fora do alpha** (E-006). Seria refutada se o ensaio mostrar duas sessões na mesma rede com frequência; na banda cifrada isso não acontece, porque só o condutor publica.
- **Contador por remetente (aceitar a mensagem mais nova de qualquer sessão).** Corrige o (a) sem esperar o silêncio, mas deixa as duas sessões se alternarem (o (b)). Seria preferível se o ensaio medir que a espera de 3 s atrapalha a troca de líder.
- **Fazer o script de mutação virar módulo (`main()`).** Seria o certo a longo prazo; o recuo mínimo (recusar o import e restaurar no `SIGTERM`) cabe nesta entrega e não mexe nas 200 mutações.

## Encaminhamento

- **Feito:** o F5.3 (a) e (b) fechado com teste, mutação e a regra acima; o script de mutação com a guarda; o gerador do relatório com a conferência final; este registro.
- **Do dono:** a [ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md) foi **aceita** em 2026-12-15; falta o D2.
- **Permanece hipótese:** que 3 s de espera para um líder novo sejam aceitáveis em palco (só o ensaio com a banda diz) e que "a primeira sessão ouvida" baste fora da banda cifrada.
- Insight não aceita ADR nem autoriza implementação sozinho.
