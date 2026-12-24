# E-015 · Servidor próprio da banda: separação de stems e transcrição (pós-V1)

**Aberto em 2026-12-24** por ideia do dono (*"Sim, registre como épico e ADR proposta, sem escrever código. Isso é após V1"*). Repositório: `kentron-music`.

**Situação:** registrado, **não iniciado**. Só começa depois da V1 produtiva e do aceite da [ADR-0071](../adr/0071-servidor-proprio-da-banda-opcional-para-stems-e-transcricao.md).

## Resultado e escopo

**Problema:** a separação de stems exige 4 GiB livres no aparelho ([ADR-0028](../adr/0028-separacao-local-requisito-de-memoria.md)) e a transcrição de voz experimental só roda no desktop. Parte da banda não consegue usar essas funções.

**Resultado observável:** a banda que quiser sobe um serviço em Docker, em máquina própria ou alugada, aponta o app para ele em Ajustes e envia o áudio para separar ou transcrever. Sem servidor, o app continua como hoje.

**Inclusões:** serviço em contêiner sobre o núcleo Rust; fila de trabalhos (enviar, acompanhar, baixar, apagar); pareamento e autenticação pela credencial da banda; opção "Servidor da banda" em Ajustes; guia de instalação e texto de privacidade para quem opera o servidor.

**Decidido pelo dono em 2026-12-24:** complementa o Matrix; serviço sob AGPL-3.0 ou mais restritiva (app e núcleo seguem Apache-2.0); qualquer membro envia áudio.

**Exclusões:** servidor ou nuvem do desenvolvedor; servidor obrigatório; cobrança; sincronização de repertório (F5, só depois de decisão própria).

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **F1 · Spike de viabilidade** | Contêiner só com a separação, medindo tempo e pico de memória em ARM e x86 | V1 produtiva; aceite da ADR-0071 | não iniciada |
| **F2 · Serviço e pareamento** | API de trabalhos, conexão cifrada, entrada e remoção de membro | F1 | não iniciada |
| **F3 · Opção no app** | "Servidor da banda" em Ajustes, consentimento antes do primeiro envio e "apagar meus dados do servidor" | F2 | não iniciada |
| **F4 · Conformidade** | Termo, política de privacidade, avisos de licença, declarações das lojas e servidor de demonstração para a revisão | F3 | não iniciada |
| **F5 · Sincronização (candidata)** | Repertório e agenda pelo servidor, com o conteúdo cifrado | decisão do dono sobre a [ADR-0022](../adr/0022-identidade-sincronizacao-e-backup.md) | fora do escopo aceito |

## Aceites

- **(a)** Sem servidor configurado, o app faz tudo o que fazia e não abre conexão nova.
- **(b)** Aparelho que não é membro, ou que foi removido e cuja remoção já chegou ao servidor, é recusado; a recusa tem teste.
- **(c)** O áudio enviado e o resultado são apagados do servidor no prazo declarado, com prova no disco.
- **(d)** Tempo e memória são medidos na máquina alvo antes de qualquer promessa ao usuário.
- **(e)** O app publicado nas lojas passa a revisão com a opção presente.

## Riscos abertos

- A velocidade em processador ARM de nuvem gratuita **não foi medida**, e o contêiner nunca foi montado.
- A remoção de membro só vale no servidor depois que a nova lista chega a ele.
- A regra da Google Play para envio a servidor do próprio usuário **não foi confirmada**.
- A licença AGPL no serviço exige liberá-la no `deny.toml` para esse programa; uma licença mais restritiva pede conferir os termos do SignPath antes.
- LGPD e direito autoral pedem revisão jurídica antes da F4.

## Encerramento

Ao concluir cada fase: `docs/CONCLUSION.md`, `docs/PENDING.md` e `CHANGELOG.md`.
