# Dossiê das lojas para o alpha da banda (E-006 F5.15)

**Status:** rascunho de 2026-12-15. **Não é parecer jurídico nem resposta pronta
de formulário.** Reúne o que o repositório prova sobre o que o app faz e deixa
**em branco, para o dono**, o que a loja decide. As regras das lojas mudam: cada
linha marcada *confirmar* se lê na fonte oficial (links na
[ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), P9 e
referências) **no dia da submissão**.

## 1. O que o app faz, com o comando que prova

| Fato | Prova |
|---|---|
| Não há SDK de análise, de falha ou de publicidade | `grep -i "firebase\|sentry\|analytics\|crashlytics\|mixpanel\|amplitude" apps/kentron_app/pubspec.yaml` não acha nenhum |
| Não há conta nem servidor do desenvolvedor | nenhum cliente de API própria em `apps/kentron_app/lib`; a banda é par a par na rede local |
| Saídas para a internet existem em **dois** pontos: baixar o modelo de transcrição e os pesos do separador (a URL do arquivo está no código), e abrir uma busca de áudio no navegador ou no aplicativo do usuário | `modelo_do_whisper.dart`, `pesos_do_separador.dart` (`HttpClient`), `links_de_audio.dart` (`launchUrl`) |
| O download expõe o IP do usuário ao servidor que hospeda o arquivo | consequência do `HttpClient` acima; **confirmar** como o formulário trata isso |
| Na banda circulam: nome do aparelho, nome da banda, chave pública do aparelho, o estado da sessão (id da música e posição) e, **com o enviar à banda**, as cifras e os eventos que o músico escolhe mandar | [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), [ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md) |
| Tudo isso vai pela rede local, cifrado por par, e **nada chega ao desenvolvedor** | ADR-0037; a caixa de cifras fica no aparelho que ancora a banda (memória e arquivo local; nada sai dele) |
| As chaves ficam no cofre do sistema (Keychain, Keystore); sem ele a banda não abre | `banda_no_app_test.dart` ("sem cofre, a banda não é criada") |
| Permissões hoje | Android: `INTERNET` e `CAMERA` (opcional), `AndroidManifest.xml`; iOS: `NSCameraUsageDescription` e `NSLocalNetworkUsageDescription`, `Info.plist`; **Bluetooth ainda não** (spike S7) |
| A biblioteca é do usuário e fica no aparelho; **sair da banda não apaga o que o músico recebeu** | o código das cifras da banda (`cifras_recebidas.dart`, `cifras_sincronizadas.dart`, `enviar_a_banda.dart`) não tem nenhuma chamada que apague obra ou evento; a banda só guarda o diretório para o aplicador |

## 2. App Store Connect

- **Criptografia (confirmar).** O protocolo da banda roda no núcleo Rust (Noise e
  AEAD próprios do app, não os do sistema). Pela ADR-0037 (P5), isso **pede a
  documentação de exportação**. Hoje o `Info.plist` **não** declara
  `ITSAppUsesNonExemptEncryption` (`grep` em `ios/` e `macos/`: zero). Decidir a
  classificação com o dono antes da primeira submissão; a declaração francesa
  vale só se a distribuição for à França.
- **Privacidade (confirmar).** Os rótulos de privacidade pedem o que o app
  *coleta*. A linha de base: **nada é coletado pelo desenvolvedor**. Rever o
  download dos modelos (o IP vai ao host do arquivo) e o que a Apple conta como
  "coletado" nesse caso.
- **Conteúdo gerado por usuário (confirmar).** Ver a seção 4.
- **Rede local.** O texto de uso já existe (`NSLocalNetworkUsageDescription`); a
  revisão nativa dele segue pendente, como a das outras chaves novas.
- **Pacote.** O iOS não tem caminho de distribuição registrado (F5.8, decisão D2
  do dono): TestFlight exige conta de desenvolvedor da Apple.

## 3. Google Play

- **Data safety (confirmar).** Linha de base: o desenvolvedor não recebe dado.
  O que circula entre aparelhos da banda é por rede local e cifrado; a resposta
  sobre "compartilhado" e "cifrado em trânsito" é do dono e se confere no
  formulário do dia.
- **Permissões.** `CAMERA` (leitura do QR; o app funciona sem câmera, colando o
  convite). Quando o Bluetooth entrar: `BLUETOOTH_SCAN` com `neverForLocation`,
  `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT` (ADR-0037, P9). `targetSdk` 37 pede
  `ACCESS_LOCAL_NETWORK` (gap N-10 do relatório de fechamento).
- **Conteúdo gerado por usuário (confirmar).** Ver a seção 4.

## 4. O enviar à banda e a política de conteúdo de usuário

O que muda com a [ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md), **aceita pelo
dono em 2026-12-15**: um músico pode mandar uma cifra (com letra) ou um evento aos outros
músicos da mesma banda.

**O que atenua** (fatos do desenho, não opinião):

- é um grupo **fechado**: só entra quem o líder aprova, e o líder remove;
- não há feed, busca nem página pública, e o desenvolvedor **não hospeda nem
  recebe** o conteúdo;
- o envio é um **ato do músico**, cifra a cifra ou evento a evento;
- uma cifra de escopo `grupo` continua **bloqueada para publicação pública**
  (`mir_engine::sheet::pode_publicar`), inclusive na cópia de quem a recebeu
  (provado em `cifras_recebidas_test.dart`);
- o app nunca troca em silêncio uma cifra que o músico já tem.

**O que a loja pode perguntar** (confirmar nas fontes): se um grupo fechado de
músicos conta como conteúdo gerado por usuário compartilhado entre usuários, e se
isso exige denúncia, bloqueio e moderação (Apple: diretrizes de conteúdo gerado
por usuário; Google: política de conteúdo gerado por usuário). A resposta
provável depende de o app ter ou não um espaço público; **hoje não tem**. Se a
loja exigir, o ponto de partida é: o líder já pode remover o membro; falta um
**denunciar** e um **ignorar o envio de um músico** (não existem).

**Atualização 2026-12-25:** o responsável dispensou o termo de uso; o projeto mantém só o e-mail de contato em [docs/legal](../legal/termo-de-uso.md). O trecho abaixo fica como registro histórico do dossiê de 2026-12-15.

**O termo de uso precisava dizer** (rascunho de 2026-12-15; substituído em 2026-12-25): que enviar à banda é ato do usuário, que
a letra que ele envia é a que ele possui (ADR-0012), que o envio fica dentro da
banda, e que sair da banda não apaga o que já chegou ao aparelho dele.

## 5. Política de Privacidade (a criar)

Pontos que ela precisa cobrir, todos verificáveis acima: o que fica no aparelho
(biblioteca, agenda, chaves no cofre); o que circula na banda (a lista da seção
1) e que **é cifrado e não passa pelo desenvolvedor**; os dois downloads de
modelos; as permissões e o porquê de cada uma; o que acontece quando o músico sai
ou é removido (o que já recebeu fica); contato do controlador (LGPD) e como
pedir a exclusão do que é local (apagar o app). O texto final e a revisão
jurídica são do dono.

## 6. Antes da primeira submissão

- [x] Dono aceita a ADR-0039 (feito em 2026-12-15: "ADR-0039 aceita").
- [ ] Decisão D2: quais aparelhos entram (define se a Apple entra no alpha).
- [x] Política de Privacidade escrita em `docs/legal/politica-de-privacidade.md` (v1.0, 2026-12-22); endereço estável: `https://github.com/jefersonlop3s/kentron-music/blob/main/docs/legal/politica-de-privacidade.md` — público após o push da `main` (ato do dono).
- [ ] Classificação de criptografia decidida (Apple) e respondida.
- [ ] Data safety e rótulos de privacidade respondidos pelo dono, lendo a fonte
      oficial do dia.
- [ ] Relatório da skill `auditoria-de-seguranca` do pacote que vai à loja
      (o de [2026-12-15 sobre o envio à banda](../audit/2026-12-15-enviar-a-cifra-a-banda.pdf)
      cobre só esta função).
- [ ] Revisão nativa das chaves de tradução novas: **90** desde a revisão do dono de
      2026-12-13 (medido contra o `app_en.arb` do commit `72fdc95`): 73 da banda
      (`9ba2ff9`), 2 da sessão (F5.3c) e 15 do enviar à banda.
