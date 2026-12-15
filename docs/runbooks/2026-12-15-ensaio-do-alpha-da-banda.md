# Roteiro do ensaio do alpha com a banda inteira (E-006 F5.9)

**Status:** rascunho de 2026-12-15, **não executado**. O roteiro está escrito
para o dono rodar com a banda; nada abaixo foi medido em aparelho físico. Os
números de aceite são os que o dono já escreveu (checklist R1-D e
[ADR-0035](../adr/0035-sessao-ao-vivo-na-lan.md)); este documento não
cria critério novo, só diz **como** medir cada um.

**Pré-requisito aberto:** a decisão **D2** do [ROADMAP](../ROADMAP.md) (que
aparelhos a banda tem). Sem ela o pacote do iOS não existe (F5.8) e o roteiro
vale só para os aparelhos que já têm pacote: Android por
`scripts/build-android-apk.sh` e macOS.

## O que se prova no ensaio

| # | O que | Critério (de quem) | Como se mede |
|---|---|---|---|
| 1 | Entrar na banda por QR, com a aprovação do líder | o músico entra com o código de 4 dígitos igual nos dois aparelhos; sem aprovação não entra ([ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md)) | a tela Banda dos dois lados; anotar o tempo do QR ao "na banda" |
| 2 | O líder publica e o músico segue | **o seguidor aplica a mudança em menos de 200 ms** (ADR-0035) | `integration_test/mesh_duas_pontas_test.dart` com o app nos dois nós, ou cronômetro de tela com gravação de vídeo a 60 quadros por segundo |
| 3 | O ACK volta | **ACK em menos de 2 ms** (checklist R1-D do dono) | o mesmo teste da linha 2; anotar a mediana e o p95 de cada rodada |
| 4 | Quem não tem a música avisa | o seguidor mostra "falta esta música" e o líder vê "N sem a música" (F5.3c) | tirar a obra de um aparelho antes; ver os dois lados |
| 5 | Enviar à banda | a cifra enviada por um músico aparece na biblioteca dos outros, igual, e **o que o aparelho já tinha de diferente não é trocado** ([ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md)) | enviar uma obra nova, uma igual e uma diferente da de um aparelho; conferir o cartão "Cifras da banda"; **importar uma cifra de arquivo** e ver o botão "Enviar à banda" na barra (sem tocar, nada chega aos outros); com a obra diferente no cartão, tocar **Decidir**, conferir as duas versões e escolher **Usar a da banda** (a sua aparece na biblioteca como "… (a minha)") e, em outra, **Manter a minha** |
| 6 | Enviar o evento | o evento chega com o tom e a escala de cada música, depois das cifras dele | enviar um evento de duas músicas a um aparelho sem nenhuma delas |
| 7 | O músico removido sai | volta à tela sem banda em cerca de 10 s (medido em loopback em 2026-12-15) | remover um músico e cronometrar até a tela dele mudar |
| 8 | O sucessor assume e o líder novo é seguido | o músico designado assume quando a âncora some; o líder novo é seguido **em até 3 s** (o tempo em que o seguidor espera a sessão antiga calar) | desligar o Wi-Fi da âncora, ou passar a condução; cronometrar até o seguidor mudar |

**Fora do alpha** (decisão do dono, E-006): descoberta de banda e a sessão
escolher a sala entre sessões distintas (o seguidor entra na primeira que ouve; o F5.3 a e b fechou
em 2026-12-15, e o ensaio mede a **troca de líder**: a linha 8 da tabela).

## Antes de começar

1. Uma rede Wi-Fi comum, **sem isolamento de clientes** (muitos pontos de acesso
   de hotel e de igreja isolam; o ensaio falha por isso, e não pelo app). Anotar
   o modelo do ponto de acesso.
2. Cada aparelho com o pacote da mesma versão (`0.1.0-alpha.N`); anotar o número.
3. Cada aparelho com as permissões concedidas: câmera (para ler o QR) e rede
   local (iOS pede na primeira vez).
4. Um aparelho é a **âncora** (o do líder). Ele guarda a chave da banda no
   cofre do sistema; **sem cofre a banda não abre** e o app diz isso.
5. Cada músico com **uma obra a mais** que os outros, para a linha 5.

## Roteiro

1. **Criar e entrar.** O líder cria a banda e gera o convite. Cada músico lê o
   QR (ou cola o texto, se não tem câmera), confere o código de 4 dígitos e
   espera. O líder aprova um por um. *Esperado:* todos na lista; a lista tem o
   mesmo número de nomes em todos os aparelhos.
2. **Sessão.** O líder abre uma obra, liga **Rede** e publica. Os músicos tocam
   em **Seguir a banda**. O líder muda de música três vezes. *Esperado:* os
   seguidores acompanham; o líder vê quantos estão em sync.
3. **Quem não tem a música.** Um músico sem a terceira obra: deve ver o aviso e
   o líder deve ver "1 sem a música".
4. **Enviar à banda.** O músico que tem a obra a mais abre a leitura e toca em
   **Enviar à banda**. Em cada outro aparelho abrir a tela Banda e tocar em
   **Buscar agora** (a busca também roda sozinha a cada 30 s). *Esperado:* a obra
   aparece na biblioteca e o cartão diz "1 cifra ou evento recebido".
5. **Retida.** Num aparelho, editar a obra recebida (mudar o tom). O músico
   envia de novo a versão original. *Esperado:* o aparelho editado **não troca**
   a obra; o cartão diz "1 recebido difere do que você tem e não foi aplicado".
6. **Evento.** O líder monta um evento com duas músicas, com tom em uma delas, e
   toca em **enviar o evento e as cifras** no editor da agenda. *Esperado:* os
   outros recebem as obras e o evento, com o tom.
7. **Remover e suceder.** Os passos 7 e 8 da tabela.

## O que registrar

Em uma linha por rodada: data, versão do pacote, aparelhos (modelo e sistema),
ponto de acesso, e para cada linha da tabela **o número medido** (não "ok"). O
que reprovar entra no [PENDING](../PENDING.md) com o número, o aparelho e o
passo; **não se arredonda para passar**.

## O que este ensaio não prova

Bluetooth (spike S7, depende de aparelho), Wi-Fi com isolamento de clientes, mais
de oito aparelhos, o iOS físico sem o entitlement de rede local e o uso por
horas seguidas.
