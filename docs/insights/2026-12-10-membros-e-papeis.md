# Membro, instrumento e função — o modelo que falta antes da rede (2026-12-10)

> *"Prepare também, mesmo que ainda não tenhamos rede: usuário × músico e atividade
> na banda, podendo atuar em mais de um instrumento ou função."*

Hoje o Kentron conhece **obra** e **evento**. Não conhece **gente** — e sem gente a
banda não existe, mesmo sincronizando música perfeitamente.

## 1. O modelo (local, sem rede)

**`Membro`**

| campo | exemplo | por quê |
|---|---|---|
| `id` | estável, local | a atribuição aponta para ele; a rede futura usa o mesmo id |
| `nome` | "Jeferson" | exibição |
| `papeis` | `["teclado", "violão", "voz"]` | **mais de um** — a decisão de hoje |
| `principal` | `"teclado"` | quem aparece primeiro na escala |
| `usuario` | opcional | liga o membro ao **perfil local** do aparelho ("eu sou este") |

**`Atribuição`** (escala)

| campo | exemplo | por quê |
|---|---|---|
| `evento` | `culto-domingo` | a escala é **por evento** |
| `musica` | opcional (`null` = o evento todo) | permite "no solo desta música, é o X" |
| `membro` | `m-jeferson` | quem |
| `papel` | `"teclado"` | **o papel naquele evento**, não necessariamente o principal |

**Regra:** um membro pode ter **vários papéis**, e o mesmo papel pode ter **mais de
um membro** (dois violões, dois vocais) — o modelo não proíbe nada disso, porque a
banda real não proíbe.

## 2. Onde isso mora

- **Agenda**: o arquivo do evento ganha `membros` e `atribuicoes` — e o
  **esquema sobe de versão** (a agenda hoje está na v2; isto é a v3). A migração
  lê v1/v2 sem perder nada (campo ausente = sem escala).
- **O pacote de agenda** (compartilhar) leva membros e atribuições: o membro recebe
  o evento **e o seu papel nele**.
- **Sem rede**: o líder monta a escala no aparelho dele; cada um vê o que foi
  compartilhado. Nada de conta, nada de servidor.

## 3. O que isso destrava na tela (mesmo offline)

1. **A tabela do evento** ganha a coluna **"quem"**: `# | música | tom | cifra |
   áudio | quem`.
2. **A visão do músico**: "neste culto você toca **teclado** e **violão**", com a
   cifra/tom de cada uma — o dado que hoje ele descobre no grupo do WhatsApp.
3. **A escala do evento**: quem está em cada papel, com substituto quando houver.
4. **O filtro**: "me mostra só as músicas em que eu toco" — a agenda do músico, não
   a agenda do líder.

## 4. O que **não** entra agora

- **Permissão e conta**: sem rede, o perfil é local; "quem pode editar" é do
  aparelho, não do sistema.
- **Presença/tempo real**: é a sessão ao vivo (outro desenho).
- **Histórico de escalas**: útil, mas depois da v3 existir.

## 5. Perguntas que ficam para a implementação

1. **Escala por evento ou por música?** A resposta é **as duas**, com a de evento
   como padrão e a de música como exceção (solo, participação).
2. **Substituto**: campo `substitui` na atribuição, ou um segundo membro no mesmo
   papel? — a segunda opção é mais simples e cobre "dois violões"; a primeira
   registra a troca. **Decidir na implementação, com o caso real na mão.**
3. **Membro sem usuário**: existe (o tecladista não usa o app) — a atribuição não
   pode depender de ele ter o app.

**Conclusão:** sem isso, a rede sincroniza música para ninguém em particular. Com
isso, o pacote de agenda já entrega **"o que tocar, como tocar, em que tom, onde
ouvir e quem toca"** — antes de existir um único byte de rede.

## 6. O que entrou no produto (2026-12-11)

- **`Participante`** no núcleo: `nome` + **vários papéis** (sem duplicata, sem
  vazio), guardado no **evento** (`setlists/*.json`) como campo **aditivo** —
  agenda antiga lê como "sem escala", sem migração destrutiva.
- **Ponte**: `ParticipanteAgenda` no `EventoAgenda` e no `salvar_evento_agenda`;
  **repetir evento** leva a escala junto.
- **Tela**: o editor tem a seção de participantes (nome + papéis separados por
  vírgula); o cartão do evento e a tela de ensaio mostram quem toca.
- **Falta (declarado)**: o **assignment por música** (exceção do solo) e o
  substituto. O evento é a unidade; a música é o próximo incremento.
