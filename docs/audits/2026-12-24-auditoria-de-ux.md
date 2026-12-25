# Auditoria — Experiência de uso do app (UX e UI)

**Data:** 2026-12-24, com conferência em 2026-12-25. **Versão:** app 0.1.0-alpha.2, commit `d941f2aa`. **Escopo:** 36 telas e 256 funções do app Flutter, em celular, tablet e notebook. Feita a pedido do dono, com o app em execução. Ninguém da banda foi observado.

| O que há | Onde |
|---|---|
| Fotos de hoje, mocks e plano, tela por tela | [página](2026-12-24-auditoria-de-ux/index.html) |
| Os 144 achados, com evidência, correção e entrega | [achados por tela](2026-12-24-auditoria-de-ux/achados.md) |
| Medidas das 168 cenas, das tarefas e dos defeitos provados | [medidas](2026-12-24-auditoria-de-ux/medidas.csv), [tarefas](2026-12-24-auditoria-de-ux/tarefas.csv), [provas](2026-12-24-auditoria-de-ux/provas.csv) |
| O plano em seis fases, com o andamento | [épico E-016](../epics/E-016-experiencia-de-uso.md) |

O GitHub mostra HTML como texto. Para ver a página, abra `docs/audits/2026-12-24-auditoria-de-ux/index.html` do repositório clonado num navegador. Ela fala com o dono: “você” é o dono. As fontes e os ícones vêm da internet, então abra com rede.

## Método e cobertura

- **Execução:** as telas reais, com a ponte real, em 168 cenas. O acervo foi inventado: 313 músicas, 8 eventos e uma banda de 5.
- **Tamanhos:** celular de 393×851, iPhone 8 de 375×667, tablet de 1280×800, notebook de 1440×900 e celular deitado.
- **Medidas:** 1.950 alvos de toque, 3.976 textos com tamanho e contraste, e sete tarefas contadas ação por ação.
- **Critérios:** as dez heurísticas de Nielsen, a WCAG 2.2, as leis de Fitts e de Hick e o contexto de palco: mãos ocupadas, um metro de distância, pouca luz.
- **Repetição:** o instrumento está em `apps/kentron_app/medicoes/ux/`. Refeito em 2026-12-25 sobre o mesmo código, deu os mesmos números em 164 das 168 cenas. Em duas das outras, a primeira medição rodou antes de a biblioteca vazia existir e mediu uma tela de erro; nas outras duas, mudou só o comprimento do caminho da pasta. Nenhum achado se apoiava nelas, e os totais acima já são os corrigidos.
- **Tarefas:** seis das sete rodam sozinhas no instrumento. “Áudio até a cifra salva” foi contada à mão, no fluxo fotografado.

## Achados

| Gravidade | Quando | Total | Na Fase 0 |
|---|---|---|---|
| **Crítico** | Pode estragar uma apresentação ou apagar trabalho | 5 | 5 |
| Alto | Trava, atrasa ou engana numa tarefa frequente | 25 | 10 |
| Médio | Custa esforço ou gera dúvida | 70 | 8 |
| Baixo | Acabamento | 44 | 3 |

Os cinco críticos:

- **PAL-1.** O acorde sai de cima da sílaba quando a linha quebra. Em 7 cifras reais, aconteceu em 7 de 95 linhas no celular e em 11 no iPhone 8.
- **PAL-2.** Nada no app pede para manter a tela ligada. Sem toque, ela apaga no meio da música.
- **EDE-1.** Voltar, no editor de evento, descarta o que foi digitado, sem perguntar.
- **BIB-2.** Remover apaga a pasta da música na hora e só pergunta quando há anotação.
- **BKP-1.** No celular, o backup fica na pasta do próprio app e some junto com ele.

**Achado depois da auditoria (2026-12-25), fora dos 144:** pessoas e formações não entram no backup, embora a [ADR-0067](../adr/0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md) §7 diga que entram. Provado com a ponte real: uma pessoa cadastrada, backup com tudo marcado, restauração numa biblioteca vazia, nenhuma pessoa de volta.

**Outro, do mesmo dia:** no Estudo, os acordes que passam vêm da análise da gravação, e não da cifra salva. Provado com a ponte real: cifra salva com Em7 e a faixa “Agora” mostrando G, com o texto certo logo abaixo. Corrigido no mesmo dia ([conclusão](../CONCLUSION.md)).

## O que já está bom e deve ficar

- **Contraste e tamanho de alvo:** 88% dos alvos têm 44 px ou mais nos dois lados. Texto com pouco contraste é quase só o de botão apagado.
- **Estudo que acompanha a gravação:** o acorde da vez aceso e a faixa “Agora, Depois” são o melhor recurso do app.
- **Avisos por tecla no notebook:** de 1 a 7, sem tirar o olho do palco.
- **Mostrar antes de gravar:** planilha, evento recebido e restauração já trazem prévia.
- **Entrada segura na banda:** o número igual nos dois aparelhos, confirmado por quem lidera.
- **Honestidade:** “não realizada”, “sem medição”. O app não promete o que não fez.
- **Tudo no aparelho:** sem conta, sem cadastro e sem rede para tocar.
- **Identidade:** verde e dourado sobre preto, com acorde que se acha de longe.

## Conferência com as decisões do dono (2026-12-25)

A primeira versão da página dizia que os mocks respeitavam tudo o que o dono já tinha decidido. **Não respeitavam.** Antes de o plano virar épico, cada mock foi conferido com as ADRs e com os pedidos registrados. O resultado:

- **Corrigido no plano:** nomes de papéis e textos de botão; Biblioteca em páginas; “Importar agenda”, lixeira de stems e caminho do backup à vista; comandos Pausar, Desligar sync e ReSync; “Enviar à banda” na leitura.
- **Virou pergunta:** dez pontos em que a recomendação contrariava uma decisão. **O dono respondeu a todos em 2026-12-25**; as respostas estão no [épico](../epics/E-016-experiencia-de-uso.md) e nas ADRs que elas emendam, e três mocks novos mostram o que ele pediu: onde se escolhe menu ou barra, as opções de ouvir os stems e a folha de avisos no iPhone 8.
- **Entrou na conta:** duas funções que a auditoria não tinha listado, “Enviar à banda” na leitura e a lixeira de stems no Backup.

## Suspeitas que caíram

- O tom errado pelo Ensaio: chega certo. O que se perde é capotraste, BPM e compasso.
- Título repetido sem aviso: o app avisa, só que depois de gravar.
- “Termina às 21:00” sem ninguém ter digitado: é a regra de 4 horas da [ADR-0066](../adr/0066-agenda-com-hora-duracao-padrao-e-corte-automatico.md).
- Projeção sem teclado e editor sem calendário: os dois existem.
- Quadrado no lugar da clave e faixa listrada na edição de dados: são do ambiente de teste, não do app instalado.

## Acompanhamento

Os 144 achados estão distribuídos em 55 entregas do [E-016](../epics/E-016-experiencia-de-uso.md), e cada fase tem um item no [PENDING](../PENDING.md). Esta síntese e a página são o retrato de 24 de dezembro e não mudam com as entregas.

## Limitações

- **Ninguém foi observado.** A parte “como a pessoa pensa” é hipótese de quem avaliou. Confirme com três a cinco músicos.
- **Nenhum aparelho físico foi usado.** Que a tela apaga vem do código, que não pede o contrário.
- **Leitor de tela:** avaliado pela árvore de acessibilidade, sem TalkBack nem VoiceOver.
- **Fora do escopo:** Windows e navegador.
- **O ganho do plano é projeção,** contada nos mocks. A medida de verdade vem depois de cada fase.
- **A amostra de acordes é pequena.** Mostra que o defeito acontece, não com que frequência.
