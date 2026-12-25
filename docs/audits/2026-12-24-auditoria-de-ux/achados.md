# Achados da auditoria de UX, por tela

São 144 achados em 36 telas, medidos no código de 2026-12-24 (commit `d941f2aa`). As linhas de código citadas valem para esse commit. A síntese e o método estão na [auditoria](../2026-12-24-auditoria-de-ux.md); o andamento de cada entrega, no [épico E-016](../../epics/E-016-experiencia-de-uso.md).

O link de cada ID abre o achado na [página com a tela de hoje e o mock](index.html). Baixe a pasta para abrir a página: o GitHub mostra HTML como texto.

| Gravidade | Quando | Total |
|---|---|---|
| **Crítico** | Estraga uma apresentação ou apaga o trabalho da pessoa | 5 |
| Alto | Impede ou engana numa tarefa comum | 25 |
| Médio | Atrasa ou confunde, com saída | 70 |
| Baixo | Acabamento | 44 |

Porte **P** é uma mudança pequena numa tela; **M** mexe em mais de um ponto ou cria uma peça nova.

## Tocar

### PAL · Palco

`song_reader_page.dart`. A cifra é boa de ler, mas a tela pede a mão do músico: apaga, esconde o nome da música, solta o acorde da sílaba e só rola com o dedo.

**Já funciona:** Contraste alto, tom e capotraste à vista, seções em dourado e fundo preto total quando se pede.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [PAL-1](index.html#PAL-1) | **Crítico** | **O acorde sai da sílaba quando a linha quebra.** Acordes e letra são dois textos separados (`song_reader_page.dart:1638`). Na foto, o E de “conversa” cai sobre “Quem”. Em 7 cifras reais, 7 de 95 linhas (7%) trocam acorde de lugar em 393 px; no iPhone 8 são 11 (12%). | O acorde vira parte da sílaba: se a linha quebra, os dois descem juntos. | F0.1 | M |
| [PAL-2](index.html#PAL-2) | **Crítico** | **Nada mantém a tela ligada.** Nenhuma chamada no app nem nos projetos Android, iOS, macOS e Windows (busca: zero). O protótipo prometia “WakeLock ativo” (`preview/screens/stage_screen.dart:559`). Sem toque, vale o tempo de tela do aparelho. | Manter a tela ligada em Palco, Ensaio e Projeção; ao sair, tudo volta ao normal. | F0.2 | P |
| [PAL-3](index.html#PAL-3) | Alto | **O nome da música some no celular.** A barra leva voltar, próxima, contador e quatro ícones; em 393 e 375 px não sobra espaço para o título (`song_reader_page.dart:1069`). | Título na barra e, embaixo, “1 de 6 · Seguindo Ana”. Ouvir, Projetar, Monitor e Enviar à banda vão para o menu ⋮. | F0.3 | P |
| [PAL-4](index.html#PAL-4) | Alto | **Diz “Sincronizado” sem rede nenhuma.** É o estado inicial, mesmo sem sessão (`song_reader_page.dart:1560`). Num ensaio, vira resultado falso. | Dizer o que acontece: “Só neste aparelho”, “Seguindo Ana”, “Conduzindo, 3 músicos” ou “Sem sinal há 12 s”. | F0.3 | P |
| [PAL-5](index.html#PAL-5) | Alto | **A letra tem um tamanho só.** 16 px fixos (`song_reader_page.dart:35`), sem ajuste em lugar nenhum do app. | Botão Aa com cinco tamanhos, lembrado por aparelho. | F1.1 | M |
| [PAL-6](index.html#PAL-6) | Alto | **Ler até o fim exige soltar o instrumento.** A música da foto passa 905 px da tela; no iPhone 8, 1.187 px. Não há rolagem automática, toque na borda nem pedal; as setas do teclado só funcionam na Projeção. A rolagem por compasso está no roadmap, na R3 (`ROADMAP.md:195`). | Começar pelo barato: tocar na metade de baixo avança meia página; pedal e setas fazem o mesmo. A rolagem por compasso continua na R3. | F1.2 | M |
| [PAL-7](index.html#PAL-7) | Médio | **Próxima, anterior e contador aparecem duas vezes.** Na barra e no rodapé. A cifra fica com 67% da altura no celular, 50% no iPhone 8 e 35% com o aparelho deitado. | Um rodapé de uma linha, com o nome da próxima música. No mock, a cifra fica com 71% no celular (75% sem a nota) e 69% no iPhone 8. | F1.3 | P |
| [PAL-8](index.html#PAL-8) | Alto | **Entrar na sessão é um diálogo a cada vez.** Rede, ler o texto, Entrar (`song_reader_page.dart:929`). Do Início até seguir a banda são 6 toques. | Quem já está na banda vê “Ana está no palco · Seguir” e entra com um toque. | F1.4 | M |
| [PAL-9](index.html#PAL-9) | Médio | **Trocar o tom não deixa marca.** Depois da troca, nada mostra o tom original nem como voltar (`song_reader_page.dart:1235`). | “Tom A · orig. G” e “Voltar ao original” no topo da lista. | F1.3 | P |
| [PAL-10](index.html#PAL-10) | Médio | **“Abrir no Modo Palco” não abre no modo palco.** Abre a leitura comum; o fundo preto é outro toque, na lua (`song_reader_page.dart:254`). | Entrar já com fundo preto. | F0.3 | P |
| [PAL-11](index.html#PAL-11) | Médio | **O erro mostra código.** Quando Ouvir ou os links falham, a frase começa com “Closure: (String) => String” (`song_reader_page.dart:343`). | Frase curta com o que fazer. | F0.12 | P |
| [PAL-12](index.html#PAL-12) | Médio | **O botão de voltar não tem nome.** O leitor de tela encontra um botão sem rótulo nas 16 capturas do Palco. | Rótulo “Voltar”. | F0.3 | P |
| [PAL-13](index.html#PAL-13) | Baixo | **A sua anotação não aparece no palco.** Ela vive só no Estudo, como a ADR-0060 decidiu. | Uma linha acima da cifra, desligada até a pessoa querer. É de quem toca: o modo de direção não a mostra. *Decidido pelo dono em 2026-12-25.* | F1.8 | P |

### LID · Palco de quem lidera

`song_reader_page.dart`. Avisar a banda funciona, mas toma a tela na hora em que a cifra mais importa.

**Já funciona:** Os sete avisos são curtos e falam de música, não de sistema.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [LID-1](index.html#LID-1) | Médio | **Duas fileiras de botões comem a cifra.** A janela da cifra cai para 495 de 851 px no celular e 311 de 667 no iPhone 8. Com um aviso no ar, 285 px (43%). | Um botão “Avisar” abre uma folha baixa; a cifra continua visível em cima. *Decidido pelo dono em 2026-12-25.* | F1.5 | M |
| [LID-2](index.html#LID-2) | Médio | **O diálogo de avisos cobre a cifra.** Sete linhas de 280×36 px no meio da tela. | Folha na metade de baixo, botões de 56 px em duas colunas. Na tela dividida os avisos continuam fixos, como o dono já decidiu. *Decidido pelo dono em 2026-12-25.* | F1.5 | M |
| [LID-3](index.html#LID-3) | Médio | **“0 em sync” não ajuda quem lidera.** O aviso enviado responde “0 ACK”. | “3 de 4 acompanham”; um toque mostra quem falta. | F1.5 | P |

### GRD · Palco no tablet e no notebook

`song_reader_page.dart`. A tela grande ganha margem vazia em vez de música.

**Já funciona:** O painel de avisos com teclas de 1 a 7 é o ponto mais forte do app em tela grande.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [GRD-1](index.html#GRD-1) | Alto | **Uma coluna estreita numa tela larga.** No notebook a cifra usa menos da metade da largura e ainda rola 440 px; no tablet, 540 px. | Duas colunas quando há largura: a música da foto cabe inteira, com letra maior. | F1.6 | M |
| [GRD-2](index.html#GRD-2) | Médio | **Quem conduz vê quantos, não quem.** “0 em sync”, sem nomes. A visão por aparelho já é pendência registrada (`PENDING.md:59`). | Lista com nome e estado: na página, sem a música, sem sinal. | F1.7 | M |
| [GRD-3](index.html#GRD-3) | Baixo | **As próximas músicas não aparecem ao lado de quem conduz.** Já é pendência registrada (`PENDING.md:60`). | As três próximas no rodapé, com toque para pular. | F1.7 | M |

### PRO · Projeção

`projection_page.dart`. Limpa e legível. Falta ajustar a letra ao espaço e tirar os controles da frente do público.

**Já funciona:** Fundo preto, uma seção por vez, setas do teclado e toque em qualquer lugar para avançar.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [PRO-1](index.html#PRO-1) | Médio | **A letra não se ajusta ao espaço.** 44 px fixos: no celular a quarta linha sai da tela; no telão sobra mais da metade da altura. | O maior tamanho em que a estrofe inteira cabe. | F4.6 | P |
| [PRO-2](index.html#PRO-2) | Alto | **O público vê os controles.** Fechar, setas e contador ficam na tela o tempo todo (`projection_page.dart:264`). | Somem depois de 3 segundos e voltam ao mover o cursor ou tocar. | F2.10 | P |

### MON · Monitor de projeção

`monitor_de_projecao_page.dart`. Parece uma mesa de controle, mas dois botões não controlam nada.

**Já funciona:** Mostra a mesma letra do telão, com a seção e a contagem.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [MON-1](index.html#MON-1) | Alto | **“Slide preto” e “Limpar letra” não mudam o telão.** Os dois só alteram o desenho desta tela (`monitor_de_projecao_page.dart:156`). Quem confiar neles descobre na hora errada. | Tirar agora. Voltam como “Apagar tela” e “Tirar letra” quando a projeção receber o comando. | F0.10 | P |
| [MON-2](index.html#MON-2) | Médio | **Não mostra a próxima seção.** Só “Verso 1 · 1/5”. | “Agora na tela” e “Depois”, um embaixo do outro. | F4.6 | M |
| [MON-3](index.html#MON-3) | Médio | **Nomes de emissora de TV.** “Live lower-third”, “broadcast”, “blackout”, “clear”. | “Agora na tela”, “Faixa para transmissão”, “Retorno do palco”. | F4.6 | P |
| [MON-4](index.html#MON-4) | Médio | **Um cartão que nunca mede.** A telemetria diz sempre “sem medição”. | Esconder até existir medida. | F0.10 | P |

### OUV · Ouvir

`links_de_audio.dart`. Honesta: diz quando vai abrir uma busca e quando existe um link salvo.

**Já funciona:** Linhas de 72 px, um serviço por linha, nada é prometido além do que acontece.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [OUV-1](index.html#OUV-1) | Baixo | **Não oferece a gravação que já está no aparelho.** A folha lista só YouTube, Deezer e Spotify, mesmo quando a música tem áudio importado. | “Neste aparelho” em primeiro, com a marca “sem internet”. | F1.8 | P |

## Preparar

### AGE · Agenda

`agenda_page.dart`. Tem tudo, na ordem errada.

**Já funciona:** Cada cartão já traz data, horário, número de músicas e quem toca.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [AGE-1](index.html#AGE-1) | Alto | **Os eventos saem fora da ordem da data.** Vale a ordem do nome do arquivo (`agenda_page.dart:125`). Na foto: 20/02 de 2027, 29/11, 06/12, 13/12, 20/12, 27/12 e só então 26/12. | Ordenar pela data. O próximo em cima, maior, com “Abrir no palco”. | F0.4 | P |
| [AGE-2](index.html#AGE-2) | Médio | **Passado e futuro têm a mesma cara.** Nenhuma marca de “hoje”, “próximo” ou “já foi”. | “Próximos” e “Passados”, com dia da semana e “depois de amanhã”. | F2.5 | P |
| [AGE-3](index.html#AGE-3) | Médio | **Cinco ícones sem nome no topo.** Importar, Ensaio, Exportar, Repetir e Relatório (`agenda_page.dart:508`). “Importar agenda” aparece de novo logo abaixo (`agenda_page.dart:601`). | Um menu ⋮ com os nomes por extenso. “Importar agenda” fica à vista, como o dono pediu, e “Ensaiar” vai para o cartão do evento. | F2.5 | P |
| [AGE-4](index.html#AGE-4) | Alto | **“Repetir” copia o evento errado e cria na hora.** Usa o último pelo nome do arquivo (`agenda_page.dart:400`) e cria sem data e sem perguntar (`crates/kentron_ffi/src/bridge.rs:4545`). | Perguntar qual repetir e para quando, já sugerindo o próximo domingo. | F0.4 | M |
| [AGE-5](index.html#AGE-5) | Médio | **“Novo evento” cobre o lápis do cartão.** Em 393 px o botão fica sobre o último cartão visível. | Espaço no fim da lista; o lápis passa para dentro do evento. | F0.13 | P |
| [AGE-6](index.html#AGE-6) | Baixo | **Texto miúdo.** 36 dos 51 textos têm menos de 12 px; o ano tem 9. | Mínimo de 13 px. | F2.5 | P |
| [AGE-7](index.html#AGE-7) | Baixo | **Horário repetido.** “17:00–21:00” e, embaixo, “Termina às 21:00 (4 h após o início)”. | Um horário só. A regra das 4 horas continua, e o motivo aparece quando outro evento corta o horário (ADR-0066). | F2.5 | P |

### EVE · Evento

`evento_da_agenda_page.dart`. No celular, esconde justo o que o músico foi buscar: tom e cifra.

**Já funciona:** Filtra a lista pelo que você toca e abre o palco com um botão.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [EVE-1](index.html#EVE-1) | Alto | **Tom, cifra e áudio ficam fora da tela.** A tabela tem 620 px de largura mínima (`evento_da_agenda_page.dart:430`). No celular só aparecem o número e o nome; o resto exige rolar de lado. | Cada música em duas linhas: o nome; depois tom, capo e BPM. ▶ à direita. | F2.6 | P |
| [EVE-2](index.html#EVE-2) | Médio | **Capotraste, BPM, compasso e emenda não aparecem.** Estão gravados no evento, mas não na lista. | Entram na segunda linha de cada música. | F2.6 | P |
| [EVE-3](index.html#EVE-3) | Médio | **“Abrir no Modo Palco” some ao rolar.** O botão fica a 227 px do topo. | Fixo embaixo, ao lado de “Ensaiar”. | F2.6 | P |
| [EVE-4](index.html#EVE-4) | Médio | **Pergunta “Quem é você?” toda vez.** A escolha vive só enquanto a tela está aberta (`evento_da_agenda_page.dart:109`). | Lembrar por banda, com “Trocar” ao lado. | F2.6 | P |
| [EVE-5](index.html#EVE-5) | Baixo | **Data de máquina.** “2026-12-27” e “culto”, em etiquetas. | “Domingo, 27 de dezembro · 10:00”. | F2.7 | P |
| [EVE-6](index.html#EVE-6) | Baixo | **Quatro ícones cortam o título.** “Culto da …”. Um dos quatro é Excluir. | Enviar fica na barra; o resto vai para o ⋮, com Excluir por último. | F2.6 | P |

### EDE · Editor de evento

`agenda_editor_page.dart`. É a tela mais comprida do app, e um toque na seta de voltar apaga tudo o que foi digitado.

**Já funciona:** Guarda tom, capotraste, BPM e escala de cada música, não só uma lista de nomes.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [EDE-1](index.html#EDE-1) | **Crítico** | **Voltar joga tudo fora, sem perguntar.** Testado: evento preenchido, seta de voltar, nada gravado e nenhuma pergunta. O editor de cifra já protege (`editor_de_cifra.dart:498`); este não. | Rascunho guardado sozinho e, ao sair com mudança, “Salvar”, “Descartar” ou “Continuar”. | F0.6 | P |
| [EDE-2](index.html#EDE-2) | Alto | **O seletor fecha a cada música.** Montar seis músicas custou 24 toques, 5 rolagens e 7 digitações (`agenda_editor_page.dart:261`). | Escolher várias de uma vez, com busca. | F2.4 | M |
| [EDE-3](index.html#EDE-3) | Alto | **Dez controles abertos por música.** Com seis músicas a página passa 5.257 px da tela, quase sete telas, e Salvar é o último item. | Uma música aberta por vez; Salvar na barra. | F2.4 | M |
| [EDE-4](index.html#EDE-4) | Médio | **A escala vem antes dos músicos.** “Escala desta música” pede participantes que só aparecem no fim da página. | “Quem toca” no rodapé, sempre à mão. | F2.4 | P |
| [EDE-5](index.html#EDE-5) | Médio | **Carregar formação troca os participantes sem avisar.** A lista atual é apagada e substituída (`agenda_editor_page.dart:701`). | Somar à lista e oferecer “Desfazer”. | F0.6 | P |
| [EDE-6](index.html#EDE-6) | Baixo | **Data digitada como 2026-12-27.** Campo de texto livre, com um calendário ao lado. | Atalhos: próximo domingo, o seguinte, outra data. | F2.7 | P |
| [EDE-7](index.html#EDE-7) | Baixo | **Código interno na lista de músicas.** “obra-000 · G”, com o artista antes do título. | Título em cima; artista e tom embaixo. | F2.4 | P |
| [EDE-8](index.html#EDE-8) | Baixo | **“Âncora do evento”, “Substituto 1”.** Nomes de rede, não de banda. | “Aparelho principal” e “Reserva”. *Decidido pelo dono em 2026-12-25.* | F2.4 | P |

### ENS · Ensaio

`ensaio_page.dart`. Bom atalho, escondido atrás de um ícone, e que perde dados do evento no caminho.

**Já funciona:** Ensaia um evento inteiro com um toque, já no tom combinado.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [ENS-1](index.html#ENS-1) | Alto | **O ensaio perde capotraste, BPM e compasso.** Só os tons seguem para o palco (`ensaio_page.dart:79`). Provei com um evento de capo 2 e 92 BPM: os dois chegam vazios. O tom chega certo. | Passar os mesmos dados que “Abrir no palco” passa. | F0.5 | P |
| [ENS-2](index.html#ENS-2) | Alto | **No ensaio avulso, “Iniciar” vem depois das 313 músicas.** 38 rolagens até o botão. | Busca no topo e botão fixo embaixo, com a contagem. | F2.8 | P |
| [ENS-3](index.html#ENS-3) | Baixo | **Só se chega aqui por um ícone da Agenda.** Sem nome visível. | “Ensaiar” no cartão do evento e no Início. | F2.8 | P |

### REC · Evento recebido

`importar_agenda_page.dart`. Faz o certo: mostra antes de gravar. Falta dizer o que está chegando.

**Já funciona:** Prévia antes de gravar, com novas, iguais e conflitos contados.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [REC-1](index.html#REC-1) | Baixo | **Data e tipo como no arquivo.** “2026-12-27 · culto · Evento novo”. | “Domingo, 27 de dezembro, 10:00”. | F2.7 | P |
| [REC-2](index.html#REC-2) | Baixo | **A prévia não diz quais músicas chegam.** “6 obra(s) nova(s) · 0 igual(is) · 0 conflito(s)”. | Lista com nome, tom e “nova”, “igual” ou “diferente da sua”. | F2.9 | P |

## Repertório

### BIB · Biblioteca

`library_page.dart`. 313 músicas e nenhum campo de busca.

**Já funciona:** Linhas de 72 px, artista e BPM à vista, menu completo por música.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [BIB-1](index.html#BIB-1) | Alto | **Não há busca por texto.** Achar a música 157 de 313 custou 7 toques e 35 rolagens; a última, 13 e 69. O glossário e o editor de evento têm campo de busca; a Biblioteca, não. | Campo fixo no topo: nome e artista primeiro. Trecho da letra vem depois, porque pede índice no núcleo. | F2.1 | M |
| [BIB-2](index.html#BIB-2) | **Crítico** | **Remover apaga a pasta da música na hora.** Só pergunta quando há anotação (`library_page.dart:797`). Fica colado em “Editar dados”, sem volta. | A música some da lista com “Desfazer”; a pasta só é apagada depois. | F0.7 | M |
| [BIB-3](index.html#BIB-3) | Médio | **Virar a página deixa a lista no fim.** A página 2 abre rolada 1.177 px, na última música. Para o leitor de tela, as setas se chamam “Música anterior” e “Próxima música”. | A página nova abre no topo, e as setas se chamam “Página anterior” e “Próxima página”. | F0.13 | P |
| [BIB-4](index.html#BIB-4) | Médio | **Cinco ícones sem nome.** Agenda já está no menu; Recarregar é trabalho do app; a ordem em uso não aparece em lugar nenhum. | Etiquetas que mostram o estado: “Com áudio · 79”, “Por artista”. | F2.2 | P |
| [BIB-5](index.html#BIB-5) | Baixo | **O mesmo toque abre telas diferentes.** Música só com gravação abre o Estudo; com cifra, o Palco (`library_page.dart:1206`). Nada na linha avisa qual das duas vem. | “sem cifra” escrito na linha; o toque abre a cifra e ▶ abre o Estudo. | F2.2 | P |
| [BIB-6](index.html#BIB-6) | Médio | **Sinais sem explicação.** Borda dourada na letra, a palavra “áudio” cortada em 8 de 12 linhas e um botão Anexar em toda linha. | ▶ aceso quando há gravação, apagado quando não há. Anexar vai para o ⋮. | F2.2 | P |
| [BIB-7](index.html#BIB-7) | Médio | **Importar áudio não está no “+”.** Está no Início e no fim de Ajustes, não aqui, onde a pessoa procura. | Primeiro item de “Adicionar”. *Decidido pelo dono em 2026-12-25.* | F2.2 | P |
| [BIB-8](index.html#BIB-8) | Baixo | **Na tela grande, quatro colunas vazias.** Álbum, Ano, Faixa e Tom preferido mostram “—”. Os títulos das colunas não ordenam. | Lista e música lado a lado. | F5.5 | M |
| [BIB-9](index.html#BIB-9) | Baixo | **Vazia, só ensina ChordPro.** “Adicione cifras colando texto ChordPro.” | As mesmas seis origens de “Adicionar”. | F2.1 | P |

### COL · Adicionar e colar cifra

`library_page.dart`. Quem cola a cifra como ela aparece nos sites, com o acorde em cima da letra, perde todos os acordes.

**Já funciona:** Em ChordPro, reconhece título, tom, seções e acordes de primeira.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [COL-1](index.html#COL-1) | Alto | **O formato dos sites entra com zero acordes.** Teste com a mesma música nas duas formas. Em ChordPro: 2 acordes e o título. Com o acorde em cima da letra: 0 acordes, título vazio e 5 linhas que viraram letra. Não está nas pendências. | Reconhecer o formato, dizer “Reconheci 9 acordes” e mostrar como vai ficar. | F2.3 | M |
| [COL-2](index.html#COL-2) | Médio | **Pede “ChordPro”, um nome que o músico não conhece.** É a única instrução do campo. | Aceitar do jeito que vier. | F2.3 | P |
| [COL-3](index.html#COL-3) | Baixo | **Título repetido entra por cima.** Vira nova versão da música que já existe; o aviso, com volta, só vem depois de gravar (`library_page.dart:239`). | Perguntar antes: nova versão ou outra música. | F2.3 | P |
| [COL-4](index.html#COL-4) | Baixo | **O menu “+” é organizado por formato.** Adicionar cifra, Importar cifra, pasta, planilha (.xlsx), Casar áudios. | “O que você tem em mãos?”, com seis respostas. | F2.3 | P |

### DAD · Dados da música

`library_page.dart`. Nove campos num diálogo que não rola.

**Já funciona:** Aproveita os dados que já vêm dentro do arquivo de áudio.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [DAD-1](index.html#DAD-1) | Alto | **Os campos não cabem na tela.** Estoura 1 px em 393×851 e 185 px no iPhone 8. Com o teclado aberto são 285 px, e os botões cobrem os campos (`library_page.dart:656`). A faixa listrada é o aviso de teste do Flutter; no app instalado, o campo só aparece cortado. | Tela própria que rola, com o essencial em cima. | F0.13 | P |
| [DAD-2](index.html#DAD-2) | Médio | **“Sugerir do arquivo” troca o que você digitou.** Os campos são sobrescritos (`library_page.dart:711`). | Preencher só o que está vazio e dizer o que mudou. | F2.12 | P |
| [DAD-3](index.html#DAD-3) | Baixo | **O raro vem antes do comum.** Álbum, ano e faixa aparecem antes do tom. | “Mais dados”, recolhido. | F2.12 | P |

### EDC · Editor de cifra

`editor_de_cifra.dart`. Tocar na palavra e escolher o acorde é a ideia certa. Falta margem para errar.

**Já funciona:** Edita direto na letra e pergunta antes de sair com mudança.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [EDC-1](index.html#EDC-1) | Médio | **Não dá para desfazer.** Um toque errado troca o acorde; a saída é fechar sem salvar. | ↶ e ↷ na barra. | F4.3 | M |
| [EDC-2](index.html#EDC-2) | Médio | **Letra e seções só em código.** Para corrigir uma palavra ou criar um refrão é preciso escrever ChordPro ou JSON. | “Editar letra e seções” no próprio modo por toque. | F4.3 | M |
| [EDC-3](index.html#EDC-3) | Médio | **Palavras curtas são alvos pequenos.** 31 dos 57 alvos têm menos de 48 px; “a” e “o” têm 23 de largura. | 52 px de altura e folga de toque em volta da palavra. | F4.3 | P |
| [EDC-4](index.html#EDC-4) | Médio | **Cinquenta acordes antes dos sete que a música usa.** 12 notas, 12 maiores, 12 menores e 15 variações (`editor_de_cifra.dart:847`). | “Nesta música” primeiro; o resto em “Outro acorde”. | F4.3 | P |
| [EDC-5](index.html#EDC-5) | Baixo | **“JSON” à vista do músico.** É uma das três abas. | No ⋮, como “Texto (avançado)”. | F4.3 | P |

### HIS · Versões da cifra

`revisoes_da_cifra_page.dart`. Guarda as 20 últimas versões. Falta dizer, em palavras, o que mudou.

**Já funciona:** Nada se perde ao editar, e o app explica por que a versão em uso não se apaga.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [HIS-1](index.html#HIS-1) | Médio | **A comparação mostra ChordPro cru.** As duas versões são comparadas linha a linha, no texto com colchetes (`revisoes_da_cifra_page.dart:429`). | “3 acordes trocados no Refrão”, “Tom de G para A”. | F4.4 | M |
| [HIS-2](index.html#HIS-2) | Baixo | **Tudo fica atrás do ⋮.** Usar, comparar, fixar e apagar. | “Comparar” e “Voltar para esta” à vista. | F4.4 | P |

### IMP · Importar áudio

`audio_import_page.dart`. O caminho em cinco etapas está certo (ADR-0054). O texto fala com quem programou, não com quem toca.

**Já funciona:** Etapas visíveis, tudo no aparelho e um resumo honesto do que foi feito.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [IMP-1](index.html#IMP-1) | Alto | **Dá para concluir sem cifra e ganhar “Parabéns”.** “Confirmo a cifra e o tom” aceita cifra vazia; o resumo diz “Cifra: Não realizada”. | Mostrar a cifra antes de salvar, só confirmar cifra que existe e dizer no fim o que ainda falta. *Decidido pelo dono em 2026-12-25.* | F4.2 | M |
| [IMP-2](index.html#IMP-2) | Alto | **O botão de avançar é só “›”.** Em quatro das cinco etapas (`lib/src/design/kentron_widgets.dart:403`). | Verbo no botão: Analisar, Continuar, Salvar cifra. | F0.13 | P |
| [IMP-3](index.html#IMP-3) | Médio | **Na letra, o maior botão é o mais técnico.** “Medir aderência” é dourado e ocupa a linha; “Sem letra”, que destrava a etapa, é o menor. | Três escolhas: colar, deixar para depois, transcrever. | F4.2 | P |
| [IMP-4](index.html#IMP-4) | Médio | **Três botões dourados iguais na cifra.** Salvar, Medir afinação e Ver dicionário têm o mesmo peso. Embaixo, duas caixas que se excluem. | “Salvar cifra” e “Em revisão”; o resto vira texto. | F4.2 | P |
| [IMP-5](index.html#IMP-5) | Médio | **Linguagem de laboratório.** “Transcrição (do ASR ou colada)”, “núcleo: mir_engine 0.1.0”, “aderência”. | Palavras de ensaio; o técnico fica em “Mais ferramentas”. | F4.2 | P |
| [IMP-6](index.html#IMP-6) | Médio | **A etapa 1 não diz que arquivo entrou.** Só “Concluído”. | Nome, duração e “Trocar”. | F4.2 | P |

### PAS · Importar pasta

`importar_pasta_page.dart`. Segura: não duplica nem move sem pedir. Falta mostrar o andamento.

**Já funciona:** A opção recomendada já vem marcada e explica por quê.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [PAS-1](index.html#PAS-1) | Médio | **Caminho interno e “hash” na tela.** “Pasta padrão do app: /…/acervo” e “a deduplicação é pelo hash do arquivo”. | Nome da pasta e número de áudios. | F4.5 | P |
| [PAS-2](index.html#PAS-2) | Médio | **Sem contagem nem como parar.** Só um círculo girando dentro do botão (`importar_pasta_page.dart:263`). | “18 de 42 · Rio de Quinta” e “Parar”. | F4.5 | M |
| [PAS-3](index.html#PAS-3) | Baixo | **O resumo não diz o que fazer.** “Novas: 42 · Repetidas: 6 · Copiadas: 0 · Movidas: 0 · Falhas: 1”. | Uma linha por resultado, com “Ver” na que falhou. | F4.5 | P |

### PLA · Importar planilha

`importar_export_page.dart`. Já mostra tudo antes de gravar.

**Já funciona:** Prévia com novas, repetidas e inválidas; nada é gravado antes de confirmar.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [PLA-1](index.html#PLA-1) | Baixo | **Não diz que colunas espera.** “Escolha o export .xlsx do app atual.” | Mostrar o que entendeu de cada coluna e oferecer um modelo. | F4.5 | M |

### CAS · Juntar áudios

`casar_lote_page.dart`. Acerta no essencial: nada é anexado sem confirmação.

**Já funciona:** Explica o motivo de cada par: nome, duração ou os dois.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [CAS-1](index.html#CAS-1) | Médio | **O duvidoso já vem marcado.** “Título confere (sem duração para comparar)” entra com a caixa ligada. | Separar em Prontos, Confira e Sem par. Só os prontos vêm marcados. | F4.5 | P |
| [CAS-2](index.html#CAS-2) | Médio | **Sem par, o nome do arquivo some.** No lugar aparece “nenhuma obra sem gravação com este título”, duas vezes. | O nome do arquivo em cima; o motivo embaixo. | F4.5 | P |
| [CAS-3](index.html#CAS-3) | Baixo | **Não dá para escolher à mão.** O arquivo sem par fica de fora. | “Escolher” abre a busca da Biblioteca. | F4.5 | M |

## Estudar

### EST · Estudo

`study_page.dart`. O acorde que anda com a gravação é o melhor recurso do app. Hoje ele tem 28% da tela.

**Já funciona:** Destaca o acorde da vez e mostra agora e depois, com a contagem em segundos.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [EST-1](index.html#EST-1) | Alto | **A cifra fica com 28% da tela.** 240 de 851 px. No iPhone 8 sobram 56 px (8%), menos de duas linhas. | Player compacto, para uma mão; as ferramentas vão para o ícone de ajustes. O que está tocando fica escrito, com as opções de ouvir a um toque. *Decidido pelo dono em 2026-12-25.* | F4.1 | M |
| [EST-2](index.html#EST-2) | Médio | **Sem tempo e sem “voltar 5 segundos”.** A barra não mostra minuto nem duração. | 0:14 de 4:12, com botões de −5 e +5. | F4.1 | P |
| [EST-3](index.html#EST-3) | Médio | **O maior botão da tela é “Excluir stems e separar novamente”.** 294×48 px, logo acima da cifra. Ele confirma antes, mas está no lugar errado. | Vai para “O que ouvir”, no fim. | F0.13 | P |
| [EST-4](index.html#EST-4) | Médio | **Linha comprida some à direita.** “…já conhece essa con”: o acorde que vem depois não aparece. | Quebrar com o acorde preso, como no Palco. | F4.1 | P |
| [EST-5](index.html#EST-5) | Baixo | **“A”, “B”, “÷2” e “×2” sem explicação.** Quatro botões de letra solta. | “Trecho”: um toque no começo, outro no fim. Metade e dobro vão para os ajustes. | F4.1 | P |
| [EST-6](index.html#EST-6) | Baixo | **Palhetada com alvo de 24 px.** 102×24 px. | 48 px, dentro dos ajustes. | F4.1 | P |

### PAR · Partitura

`score_page.dart`. Toca e acompanha o compasso. Os controles é que encolheram.

**Já funciona:** Partitura e tablatura da mesma gravação, com o compasso da vez aceso.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [PAR-1](index.html#PAR-1) | Médio | **Controles de 26 px de altura.** Tudo é encolhido para caber numa linha (`score_page.dart:604`). | Três botões de 48 px: Partitura, Tablatura, Piano. | F5.1 | P |
| [PAR-2](index.html#PAR-2) | Baixo | **Avisos de diagnóstico.** “0 fora da afinação · 2 fora da grade · 1 cortada(s) no compasso · 3 nota(s) de baixa confiança”. | “3 notas para você conferir”; o toque leva até elas. | F5.1 | P |
| [PAR-3](index.html#PAR-3) | Baixo | **Um compasso por linha.** 16 compassos viram 1.637 px de rolagem. | Dois por linha em pé, quatro deitado. | F5.1 | M |

### BAI · Linha do baixo

`linha_do_baixo_page.dart`. Uma lista de notas sem ritmo.

**Já funciona:** As notas são grandes e fáceis de ler.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [BAI-1](index.html#BAI-1) | Médio | **Notas sem compasso nem tempo.** “4 notas por linha”, numa grade corrida. A outra forma que o dono pediu, por batida, não foi feita. | Caixas por compasso, com o acorde em cima e o silêncio marcado. | F5.2 | M |
| [BAI-2](index.html#BAI-2) | Baixo | **Não toca.** O único botão da tela é Voltar. | O player do Estudo, com a nota da vez acesa. | F5.2 | M |

### DIC · Dicionário de acordes

`chord_dictionary_page.dart`. Desenhos bons, com casas e número de dedos. Erra o nome de uma nota.

**Já funciona:** Várias posições por acorde, em violão e teclado, respeitando a afinação.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [DIC-1](index.html#DIC-1) | Médio | **D/F# mostra “Gb”.** A terça de Ré aparece como Sol bemol: a tabela de nomes é fixa em bemóis (`crates/mir_engine/src/shapes.rs:196`), e a cifra segue outra regra. | A mesma grafia da cifra: D, F#, A. | F5.3 | P |
| [DIC-2](index.html#DIC-2) | Baixo | **Listas de 24 px de altura.** Violão e afinação, 105×24 e 244×24 px. | Dois botões de 48 px; a afinação desce para uma linha própria. | F5.3 | P |

### GLO · Glossário

`glossario_page.dart`. 267 termos e uma busca que funciona.

**Já funciona:** Definições de uma frase, em português claro.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [GLO-1](index.html#GLO-1) | Baixo | **Asteriscos crus.** “Rubato (\*Tempo Rubato\*)”. | Itálico. | F5.3 | P |
| [GLO-2](index.html#GLO-2) | Baixo | **A mesma categoria repetida em todo cartão.** “Dinâmica, Tempo, Expressão e Notação (Regência e Partitura)”, em cada termo. | Categorias como filtro, no topo. | F5.3 | P |

## Banda

### ENT · Entrar numa banda

`banda_page.dart`. A entrada por QR com número de quatro dígitos é segura e simples. O caminho até ela, não.

**Já funciona:** QR, texto para quem não tem câmera e aprovação de quem lidera.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [ENT-1](index.html#ENT-1) | Médio | **Não explica para que serve.** “Escolha o grupo ativo”, para quem ainda não tem grupo. | Uma frase e dois caminhos: “Recebi um convite” e “Vou conduzir a banda”. | F3.2 | P |
| [ENT-2](index.html#ENT-2) | Médio | **Pede tipo e nome do aparelho antes do convite.** “Ler o QR” é o terceiro item do diálogo, só com contorno. O nome vem preenchido com o modelo do aparelho, e é assim que a pessoa aparece para os outros. | Câmera primeiro. O convite já diz a banda; depois, só o seu nome. | F3.2 | M |

### BAL · Banda, para quem lidera

`banda_page.dart`. O pedido de entrada, a única coisa urgente aqui, está 417 px abaixo do fim da tela.

**Já funciona:** O número igual nos dois aparelhos impede que um estranho entre.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [BAL-1](index.html#BAL-1) | Alto | **“Aprovar” fica fora da tela.** O botão está a 1.268 px do topo; a tela tem 851. O QR aberto empurra o resto para baixo. | Pedido no topo, com o número grande. Depois, aviso também no menu e no Início. | F0.8 | P |
| [BAL-2](index.html#BAL-2) | Médio | **O convite só copia texto.** O app já tem a função de compartilhar do sistema (`pubspec.yaml:36`). | “Enviar por mensagem”, além do QR. | F3.3 | P |
| [BAL-3](index.html#BAL-3) | Médio | **Âncora, condutor e sucessor.** Três papéis com nome de rede, em 24 textos do app. | “Aparelho principal”, “quem conduz” e “reserva”, com uma linha que explica cada um. “Líder” fica para a pessoa. Código e ADRs não mudam. *Decidido pelo dono em 2026-12-25.* | F3.5 | P |
| [BAL-4](index.html#BAL-4) | Médio | **“Cifras da banda” mostra o código da música.** A frase usa o identificador interno, não o título (`enviar_a_banda.dart:334`). | Nome da música e de quem enviou. | F3.3 | P |
| [BAL-5](index.html#BAL-5) | Baixo | **Títulos em maiúsculas espaçadas.** “MINHAS BANDAS E CORAIS”, “CONVIDAR UM MÚSICO”. | Títulos comuns, maiores. | F3.3 | P |

### BAM · Banda, para quem participa

`banda_page.dart`. É uma lista de aparelhos. Falta o botão que importa: seguir.

**Já funciona:** Mostra que está conectado e quem está na banda.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [BAM-1](index.html#BAM-1) | Médio | **Não há o que fazer nesta tela.** Para acompanhar, a pessoa sai daqui, abre uma música e procura “Rede”. | “Ana está no palco agora · Seguir Ana”. | F3.4 | M |

### PES · Pessoas e formações

`comunidade_page.dart`. Cadastro completo para uma tarefa rápida.

**Já funciona:** Já sabe trazer do contato do aparelho e guardar formações prontas.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [PES-1](index.html#PES-1) | Médio | **Formulário longo, contatos por último.** Nome, telefones, e-mails, funções e duas chaves antes de “Escolher contato do aparelho”. | “Trazer dos contatos” primeiro; só o nome é obrigatório. | F3.6 | P |
| [PES-2](index.html#PES-2) | Médio | **O campo “Banda/grupo” mostra um código.** Vem preenchido com “local”, valor interno. | Tirar do formulário. | F3.6 | P |
| [PES-3](index.html#PES-3) | Baixo | **Difícil de achar.** Só no fim de Ajustes. O botão de atualizar se chama “Tentar novamente”. | Entrar também pela Banda e pelo “Quem toca” do evento. | F3.6 | P |

## Casa

### PRI · Primeiro uso

`onboarding_page.dart`. Bonito e curto, mas pergunta notação musical antes de perguntar o que a pessoa veio fazer.

**Já funciona:** Três passos, sem conta, sem cadastro, e diz que tudo fica no aparelho.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [PRI-1](index.html#PRI-1) | Alto | **Quem recebeu um convite não acha a porta.** Nenhum dos três passos fala em banda. No ensaio, todos menos quem lidera chegam assim. | “Entrar na minha banda” é a primeira resposta. *Decidido pelo dono em 2026-12-25.* | F3.1 | M |
| [PRI-2](index.html#PRI-2) | Médio | **Quem trocou de aparelho também não.** Restaurar backup não aparece. | “Trazer um backup”. | F3.1 | P |
| [PRI-3](index.html#PRI-3) | Médio | **A primeira pergunta é técnica.** “Anglo-americano, Latino, Alemão, Nashville”. | Segundo passo, com exemplo: C D E, Dó Ré Mi, 1 2 3. | F3.1 | P |
| [PRI-4](index.html#PRI-4) | Baixo | **No iPhone 8, o quarto cartão fica escondido.** O passo 2 rola, sem sinal de que há mais. | Quatro respostas que cabem em 667 px. | F3.1 | P |
| [PRI-5](index.html#PRI-5) | Baixo | **“Pular” só existe no passo 1.** Nos outros, só Voltar. | No topo, nos dois passos. | F3.1 | P |
| [PRI-6](index.html#PRI-6) | Baixo | **“Declaro a licença” parece uma caixa e é um cartão.** E tudo presume culto: “Prepare o próximo culto”, “Agenda do culto”. | Uma caixa de verdade, na primeira importação; “evento” no lugar de “culto”. | F3.1 | P |

### INI · Início

`home_page.dart`. Deveria responder “o que eu faço agora?”. Hoje mostra três músicas e dois eventos quaisquer.

**Já funciona:** Agenda e Biblioteca na mesma tela, com a contagem de cada uma.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [INI-1](index.html#INI-1) | Alto | **Mostra os eventos errados.** Pega os dois primeiros da lista (`home_page.dart:409`): em 24 de dezembro, um casamento de fevereiro e um culto de novembro. | O próximo evento pela data, com “Abrir no palco”. | F0.4 | P |
| [INI-2](index.html#INI-2) | Médio | **O toque não abre o que foi tocado.** No evento, abre a Agenda (`home_page.dart:472`); na música, a Biblioteca (`home_page.dart:332`). | Abrir o evento; abrir a cifra. *Decidido pelo dono em 2026-12-25.* | F3.7 | P |
| [INI-3](index.html#INI-3) | Médio | **Três músicas sem critério.** São as três primeiras da biblioteca (`home_page.dart:263`). | As últimas que você abriu, com onde parou. *Decidido pelo dono em 2026-12-25.* | F3.7 | M |
| [INI-4](index.html#INI-4) | Médio | **Quem tem repertório não vê o Início.** Com uma música ou mais, o app abre na Biblioteca (`tela_inicial.dart:16`). | Abrir no Início quando há evento nos próximos sete dias. *Decidido pelo dono em 2026-12-25.* | F3.7 | P |

### NAV · Menu e navegação

`menu_principal.dart`. Cinco destinos claros. O problema é saber onde se está e como voltar.

**Já funciona:** Cinco áreas, sempre as mesmas, com alvos de 304×52 px.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [NAV-1](index.html#NAV-1) | Médio | **Treze telas escondem o próprio nome no celular.** Abaixo de 430 px a barra mostra só o logotipo (`lib/src/design/kentron_widgets.dart:121`). Outras quinze telas mostram o título. | Nome da tela na barra, sempre. O logotipo fica no menu. | F0.11 | P |
| [NAV-2](index.html#NAV-2) | Médio | **O Voltar do Android fecha o app.** Testado: depois de trocar de área pelo menu não há para onde voltar (`menu_principal.dart:57`). | Voltar leva ao Início; no Início, sai. | F0.11 | P |
| [NAV-3](index.html#NAV-3) | Médio | **Dois toques para mudar de área.** No notebook já existe barra inferior; no celular, menu. | Menu ou barra inferior: a pessoa escolhe em Ajustes. *Decidido pelo dono em 2026-12-25.* | F3.9 | M |

### AJU · Ajustes

`ajustes_page.dart`. As funções mais importantes estão no fim de uma página de mais de 2.500 px.

**Já funciona:** Cada opção vem com exemplo: “bemóis (Eb, Ab, Bb)”.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [AJU-1](index.html#AJU-1) | Médio | **Importar, Backup e Pessoas ficam no fim.** A mais de 2.100 px do topo, depois de idioma, notação, compasso, versão, diagnóstico e privacidade. | “Músicas e dados” primeiro. | F2.11 | P |
| [AJU-2](index.html#AJU-2) | Médio | **Nada sobre o palco.** Tamanho da letra e tela ligada não têm lugar. | Seção “No palco”. | F1.1 | P |
| [AJU-3](index.html#AJU-3) | Baixo | **Apaga as escolhas de compasso sem perguntar.** O toque apaga na hora (`ajustes_page.dart:262`). | “Desfazer”. | F2.11 | P |
| [AJU-4](index.html#AJU-4) | Baixo | **Dez opções sempre abertas.** Idioma, acidentes e notação mostram todas as alternativas e ocupam a primeira tela inteira. | Uma linha por ajuste, com o valor em uso. | F2.11 | P |

### BKP · Backup

`backup_page.dart`. O passo mais importante, guardar fora do aparelho, é o que o app não faz sozinho.

**Já funciona:** Prévia antes de restaurar, com novas, iguais e conflitos. Nada é trocado sem mostrar.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [BKP-1](index.html#BKP-1) | **Crítico** | **No celular, o backup fica dentro do próprio app.** A pasta é a do aplicativo (`backup_page.dart:106`): perdeu o aparelho ou desinstalou, o backup vai junto. “Salvar cópia” existe, mas é um ícone na lista, depois. | Ao terminar, abrir “Salvar em…” do sistema. Se a pessoa cancelar, dizer que o backup está só neste aparelho. | F0.9 | P |
| [BKP-2](index.html#BKP-2) | Alto | **O botão vem depois de 313 caixas.** 47 rolagens. A página tem a altura de mais de 30 telas. | Botão no topo. Escolher música por música é opcional. | F3.8 | P |
| [BKP-3](index.html#BKP-3) | Médio | **Não diz quando foi o último.** Nem aqui, nem no Início, nem em Ajustes. | “Último backup há 23 dias”, nos três lugares. | F3.8 | P |
| [BKP-4](index.html#BKP-4) | Baixo | **Detalhe de arquivo.** “918 B” por música. | Número de músicas e tamanho total. | F3.8 | P |

### STE · Stems guardados

`stems_page.dart`. Cumpre o que promete: total, tamanho por item e confirmação.

**Já funciona:** Explica que o stem pode ser refeito e que a gravação e a cifra continuam.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [STE-1](index.html#STE-1) | Baixo | **Só apaga um por vez.** Cada item tem o seu botão de excluir, sem ordem por uso. | “Liberar 1,6 GB parados há 60 dias” e seleção de vários. | F5.4 | M |

### USO · O que a banda tocou

`uso_page.dart`. O dado é ótimo para escolher repertório; a forma é de auditoria.

**Já funciona:** Conta sozinho, a partir da agenda, sem ninguém anotar nada.

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [USO-1](index.html#USO-1) | Médio | **Nove cartões dizem a mesma coisa.** “8× (versão não declarada)” e “sem ficha”, em cada um. | Uma barra por música e uma linha só para as fichas que faltam. | F5.4 | P |
| [USO-2](index.html#USO-2) | Baixo | **Sem período nem última vez.** Não dá para saber se foi este mês. | 30 dias, 3 meses ou tudo; data da última vez; “paradas há mais tempo”. | F5.4 | M |

## Em todas as telas

### TRA · Pontos que atravessam o app

| ID | Gravidade | Achado e evidência | Correção | Entrega | Porte |
|---|---|---|---|---|---|
| [TRA-1](index.html#TRA-1) | Médio | **O erro do sistema aparece na cara do músico.** 39 avisos de rodapé colam o texto técnico na frase (93 pontos no código; parte já vai para um detalhe recolhido). | Um componente só: o que houve, o que fazer e “Ver detalhe”. | F0.12 | M |
| [TRA-2](index.html#TRA-2) | Médio | **Dourado com três sentidos.** Valor musical (tom, BPM), item escolhido (editor) e botão de ação (importação). | Dourado para acorde, valor musical e aviso; verde para ação e escolha. | F5.6 | P |
| [TRA-3](index.html#TRA-3) | Médio | **Obra, música e cifra.** 45, 23 e 68 vezes nos 1.088 textos em português. Também “Palco” e “Modo Palco”, “grupo” e “banda”. | “Música” para a peça, “cifra” para o texto com acordes; “obra” só em direito autoral. | F2.13 | P |
| [TRA-4](index.html#TRA-4) | Médio | **Nenhuma resposta ao toque.** Nenhuma chamada de vibração no app; o DESIGN.md pede resposta imediata (`DESIGN.md:21`). | Vibração leve em três momentos: avisar a banda, virar de música e aprovar alguém. | F1.8 | P |
| [TRA-5](index.html#TRA-5) | Baixo | **Texto abaixo de 12 px.** 669 dos 3.976 textos medidos (17%). | Mínimo de 12 px em etiqueta e 14 em leitura. | F5.6 | P |
| [TRA-6](index.html#TRA-6) | Baixo | **Datas em formato de arquivo.** “2026-12-27” em Evento, Ensaio e Evento recebido. | Uma função de data por idioma, usada em todas as telas. | F2.7 | P |
