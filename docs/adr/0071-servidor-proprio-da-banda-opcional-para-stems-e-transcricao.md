# ADR-0071: Servidor próprio da banda, opcional, para separação de stems e transcrição

**Status**: **PROPOSTA** em 2026-12-24, aguardando aceite do dono. Registro pedido pelo dono para depois da V1 produtiva; nenhum código.
**Data**: 2026-12-24
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-015 — Servidor próprio da banda](../epics/E-015-servidor-proprio-da-banda.md)
**Relaciona-se com**: [ADR-0022](0022-identidade-sincronizacao-e-backup.md) (sincronização por Matrix), [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md) (pesos), [ADR-0028](0028-separacao-local-requisito-de-memoria.md) (memória), [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (pareamento)

## Contexto

O dono quer que cada banda **possa** ter o próprio servidor, hospedado onde quiser, sem depender de nuvem de terceiros, para separar stems e transcrever voz. Não pode ser obrigatório. Hoje a separação exige 4 GiB livres no aparelho (pico medido entre 2,7 e 4,1 GiB) e a transcrição experimental depende de um binário de desktop. O motor de separação já está em `crates/mir_engine`, sem Flutter.

Alternativas consideradas: manter tudo no aparelho (não atende quem tem pouca memória); nuvem do desenvolvedor (cria custo, guarda de dados de terceiros e vai contra o pedido); usar só o Matrix da ADR-0022 (guarda e sincroniza, mas não processa áudio).

## Decisão proposta

1. **Serviço opcional em contêiner**, programa separado do app, no mesmo repositório, reaproveitando o núcleo Rust. Primeiro escopo: **só processamento**.
2. **Fila de trabalhos:** enviar o áudio, acompanhar, baixar o resultado; o servidor apaga os dois depois do prazo declarado.
3. **Sem usuário e senha.** O líder pareia o servidor uma vez por QR; o servidor passa a confiar na chave da banda. O músico entra na banda como hoje e apresenta ao servidor a credencial assinada. A remoção é uma nova lista de membros, que não pode ser substituída por uma antiga.
4. **Conexão sempre cifrada**, com a identidade do servidor gravada no QR. Limite de tamanho e de frequência por membro.
5. **Pesos baixados na primeira execução**, com sha256 conferido, como na ADR-0027. Os modelos proprietários de identificação de instrumento não entram em imagem pública.
6. **O desenvolvedor não recebe dado nem telemetria.** Quem opera o servidor responde por ele; o projeto entrega guia e texto de privacidade.
7. **Sincronização de repertório fica fora** desta decisão.

### Respondido pelo dono em 2026-12-24 (a ADR segue proposta)

1. **Matrix:** o serviço **complementa** a ADR-0022.
2. **Licença do serviço:** *"AGPL ou mais restritiva, de propósito"*. O piso é **AGPL-3.0**, só no serviço; o app e o núcleo seguem Apache-2.0.
3. **Quem envia áudio:** **qualquer membro da banda**. Os limites de tamanho e frequência por membro continuam valendo.

**Em aberto, antes da F2:** se a licença fica em AGPL-3.0 ou em algo mais restritivo. A AGPL obriga quem modifica e oferece o serviço pela rede a publicar o código, mas permite uso comercial. Proibir o uso comercial exige licença que não é de código aberto, e isso precisa ser conferido contra os termos do SignPath Foundation (ADR-0065) antes de ser escolhido.

## Consequências

**Ganhos:** separação e transcrição em qualquer aparelho; nenhum custo ou guarda de dados para o desenvolvedor; a conexão direta com o servidor não depende da autorização de multicast da Apple.

**Custos e riscos:** um programa a mais para manter e atualizar; instalar servidor é difícil para leigo; quem foi removido continua entrando até a nova lista chegar ao servidor, e mantém o que já baixou; o envio de música protegida para um servidor é responsabilidade de quem envia e precisa constar do termo; a política de privacidade e o termo, que hoje dizem que tudo roda no aparelho, precisam mudar; a revisão das lojas exige um servidor de demonstração ligado; tempo de processamento em nuvem gratuita ainda não medido.

## Referências

- [E-015](../epics/E-015-servidor-proprio-da-banda.md) · [PENDING](../PENDING.md) · `models/MANIFEST.toml` · `THIRD_PARTY_NOTICES.md` · [política de privacidade](../legal/politica-de-privacidade.md)
