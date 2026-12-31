# Política de Privacidade — Kentron Music Hub

**Versão:** 1.2 · **Vigência:** 31 de dezembro de 2026

Esta Política de Privacidade descreve como o aplicativo **Kentron Music Hub** ("Kentron", "app") trata dados e informações. O Kentron é um aplicativo local-first para músicos, bandas, corais e equipes de louvor: biblioteca de cifras, estudo, agenda, modo palco e conexão da banda na rede local.

## 1. Quem é o responsável e como falar conosco

O responsável pelo projeto e pelo tratamento descrito nesta política é **Jeferson Lopes**, mantenedor do Kentron Music Hub.

- **E-mail de privacidade:** [kentronapp@proton.me](mailto:kentronapp@proton.me)
- **Repositório público e canal de issues:** [github.com/jefersonlop3s/kentron-music](https://github.com/jefersonlop3s/kentron-music/issues)
- **Código-fonte:** [github.com/jefersonlop3s/kentron-music](https://github.com/jefersonlop3s/kentron-music)

Para fins da Lei Geral de Proteção de Dados Pessoais (LGPD — Lei nº 13.709/2018), o contato acima é o canal para dúvidas e solicitações relacionadas a dados pessoais. Se você nos escrever, os dados que você fornecer (por exemplo, e-mail e mensagem) serão usados apenas para responder e atender à sua solicitação.

## 2. Resumo

- O Kentron **não tem conta, cadastro, login, anúncios, SDK de análise, SDK de relatório de falhas nem servidor do desenvolvedor**.
- O app **não envia ao desenvolvedor** a sua biblioteca, seus áudios, suas letras, suas cifras, suas anotações, sua agenda ou os dados da sua banda.
- A biblioteca, a agenda, as preferências e os arquivos que você importa ficam **no seu aparelho**. A análise de áudio, a geração de cifras, a separação de stems e as demais funções rodam localmente.
- A função **Banda** conversa diretamente entre os aparelhos dos integrantes, na mesma rede local, com criptografia. Nada passa por servidor do desenvolvedor.
- As únicas comunicações com a internet são as que você inicia: **baixar modelos opcionais de IA**, **abrir links de escuta** em apps/sites de terceiros, **compartilhar arquivos pelo menu do sistema** e instalar/atualizar o app pela loja.

## 3. Dados que ficam no seu aparelho

O Kentron armazena localmente o conteúdo que você cria, importa ou gera, incluindo:

- obras, cifras, letras, acordes, tablaturas, partituras, metadados, links e histórico de versões;
- arquivos de áudio que você importa, gravações, stems, análises, relatórios de uso, anotações e preferências;
- agenda, eventos, setlists, participantes, funções/escalas e pacotes de agenda;
- cadastro de pessoas e formações: nome, funções e, se você preencher, **telefones e e-mails**;
- backups locais que você gerar e arquivos que você exportar (por exemplo, `.ics`, `.xlsx` ou pacotes de agenda);
- dados da função Banda descritos na seção 4.

Esses dados são processados **no aparelho** e ficam sob o seu controle. Você pode consultá-los, corrigi-los, exportá-los por backup e apagá-los nas telas do app, removendo obras/eventos/arquivos ou desinstalando o app. O backup local opcional permite escolher o que incluir (obras e cifras, agenda, pessoas e formações, stems e áudio original).

Telefones e e-mails do cadastro de pessoas não são enviados à banda. Eles saem do aparelho quando você gera um backup com as pessoas ou exporta o calendário escolhendo incluir os contatos; no calendário exportado, ficam visíveis para quem receber o arquivo. Cadastre dados de outras pessoas somente com o conhecimento delas.

O sistema operacional do aparelho pode incluir dados locais do app em backups ou transferência entre aparelhos conforme as configurações do seu dispositivo e da sua conta (por exemplo, backup do Android/Google ou iCloud). No Android, as regras do app excluem do backup do sistema o cofre de chaves da banda. Backup e compartilhamento são atos seus: ao copiar um arquivo de backup, ele passa a estar sob o seu controle e deve ser guardado em local seguro.

## 4. Função Banda na rede local

Os recursos de banda, coral e conjunto funcionam por pareamento direto entre aparelhos na **mesma rede local (Wi-Fi)**, sem servidor do desenvolvedor. Para isso, podem circular entre os aparelhos da banda:

- nome da banda/grupo e nome do aparelho escolhido por você;
- identificadores do grupo, chaves públicas dos aparelhos, estado do pareamento e da sessão;
- a música/evento em uso, a posição de leitura e o papel de condução;
- cifras, eventos e avisos curtos (como talkback e cues) que os integrantes escolhem enviar à banda;
- pedidos de entrada, aprovação/recusa e lista de membros.

O tráfego da banda é **cifrado de ponta a ponta entre os aparelhos pareados** (handshake Noise XK e AEAD por par; o token do QR de convite apenas permite pedir entrada e não contém a chave da sessão). A entrada de um músico depende da aprovação do líder; o líder pode remover integrantes; o músico pode sair da banda. As chaves privadas ficam no cofre do sistema (Keystore no Android, Keychain no iOS/macOS). No Windows, ficam em um arquivo na pasta de dados do app, cifrado pela proteção de dados do próprio Windows (DPAPI) e ligado à sua conta de usuário. Em nenhum caso entram no backup do app; sem esse armazenamento protegido, a função Banda não abre.

O desenvolvedor **não hospeda, não recebe e não intermedia** esses dados. Eles permanecem nos aparelhos da banda. Quando você sai ou é removido da banda, o app apaga a chave/credencial da banda naquele aparelho e você deixa de receber a sessão; **o que você já recebeu anteriormente** (cifras, eventos) continua na sua biblioteca local até que você apague. Os demais integrantes mantêm a cópia deles.

## 5. Comunicações com a internet e serviços de terceiros

O app não tem conta nem servidor próprio. As comunicações a seguir só ocorrem quando você escolhe usá-las:

- **Downloads opcionais de modelos de IA.** Para separar stems, transcrever letras (recurso experimental) ou transcrever piano polifônico, o app pode baixar arquivos de pesos de modelos hospedados em terceiros — atualmente `huggingface.co` (repositórios `StemSplitio/htdemucs-6s-onnx`, `ggerganov/whisper.cpp`, `jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx` e `jefersonlop3s/kentron-cohere-transcribe-2.0-onnx`, estes dois mantidos pelo desenvolvedor no Hugging Face) e `raw.githubusercontent.com` (projeto `spotify/basic-pitch`). O app verifica o hash SHA-256 do arquivo. Como em qualquer download HTTP/HTTPS, o servidor e a CDN de destino recebem o seu endereço IP, a data/hora e os cabeçalhos técnicos da requisição; o desenvolvedor não recebe nem intermedeia esses dados, inclusive nos repositórios que mantém. Você também pode instalar um modelo a partir de um arquivo local, sem download. Os modelos baixados ficam no seu aparelho até você removê-los.
- **Links de escuta.** Ao abrir YouTube, Deezer ou Spotify, o app apenas abre o link no navegador ou no app instalado. A consulta pode conter título e artista da obra que você escolheu. A partir daí, o tratamento de dados é feito por essas plataformas, conforme as políticas delas; o Kentron não envia sua biblioteca a elas.
- **Compartilhar e exportar.** Ao compartilhar agenda, backup, `.ics` ou outros arquivos, o sistema operacional abre o seletor de compartilhamento e você escolhe o destino. O destinatário ou serviço escolhido passa a tratar o arquivo conforme as próprias regras.
- **Onde você obtém o app.** O Kentron é distribuído pela Google Play, pela Microsoft Store e pela página de releases do GitHub. Cada um trata dados de conta, download, instalação e uso conforme as próprias políticas.

Não há venda, aluguel ou cessão de dados pessoais pelo desenvolvedor, nem treinamento de modelos com o conteúdo que você importa ou cria.

## 6. Permissões e acesso ao aparelho

- **Internet (`INTERNET`):** usada para baixar modelos opcionais e para a comunicação direta da banda na rede local; não há chamadas a servidores do desenvolvedor.
- **Câmera (`CAMERA`):** opcional, usada apenas para ler o QR Code de convite da banda. Nada do que a câmera vê é gravado ou enviado; o app funciona sem câmera, colando o texto do convite.
- **Rede local (iOS):** usada para conversar com os aparelhos da banda na mesma rede Wi-Fi e sincronizar a sessão. Nada sai da rede local por essa função.
- **Arquivos e seletores do sistema:** usados quando você escolhe um arquivo para importar ou um destino para exportar/compartilhar; o acesso é limitado ao que você seleciona.

A versão atual não solicita microfone, localização, contatos nem Bluetooth. Se uma versão futura adicionar uma permissão nova, ela será pedida no contexto da função e esta política será atualizada.

## 7. Segurança e limites

O Kentron adota medidas técnicas compatíveis com o desenho local-first: processamento local, criptografia da sessão da banda, aprovação de entrada pelo líder e chaves no cofre do sistema. Ainda assim:

- a segurança dos dados locais depende da segurança do seu aparelho (bloqueio de tela, atualizações, ausência de malware); quem tem acesso desbloqueado ao aparelho pode acessar os dados do app;
- backups e arquivos exportados que você copia ou compartilha deixam de estar protegidos pelo app e devem ser guardados em local seguro;
- o recurso **Copiar link de projeção** codifica o conteúdo da cifra no próprio link; quem receber esse link consegue ler o conteúdo. Compartilhe apenas com quem você confia e não publique letras/conteúdo de terceiros sem a licença adequada;
- nenhum sistema é totalmente imune a falhas; se você identificar um problema de segurança, comunique pelo canal da seção 1.

## 8. Seus direitos (LGPD) e como exercê-los

Como o desenvolvedor não mantém dados pessoais em servidores próprios, a maior parte dos direitos é exercida diretamente por você no app:

- **Confirmação e acesso:** os dados estão no seu aparelho e podem ser consultados nas telas do app e em backups locais.
- **Correção:** edite obras, cifras, eventos, participantes, anotações e preferências no próprio app.
- **Exclusão:** apague obras, eventos, arquivos, modelos baixados e backups, limpe os dados do app nas configurações do sistema ou desinstale o app. Na banda, sair/remover apaga a credencial local; o que já foi recebido permanece no aparelho até você apagar.
- **Portabilidade:** use backup local e exportações (`.ics`, pacotes de agenda e demais arquivos) para levar seus dados.
- **Informação sobre compartilhamento:** não há compartilhamento pelo desenvolvedor; as comunicações a terceiros são apenas as descritas na seção 5.
- **Oposição/revogação:** desative ou não use as funções opcionais (como downloads de modelos e links externos) e desinstale o app se não concordar com esta política.

Você também pode solicitar esclarecimentos ou exercer seus direitos pelo e-mail [kentronapp@proton.me](mailto:kentronapp@proton.me). Responderemos no prazo legal aplicável. Se você estiver no Brasil, também pode reclamar à Autoridade Nacional de Proteção de Dados (ANPD).

## 9. Crianças e adolescentes

O Kentron é uma ferramenta para músicos e equipes e não é direcionado especificamente a crianças. O app não coleta idade nem dados de crianças de forma intencional; se você é responsável por um menor que use o app, supervisione o uso e os arquivos compartilhados.

## 10. Retenção e exclusão

O desenvolvedor não retém dados em servidores próprios. No seu aparelho, os dados permanecem até que você os apague, limpe os dados do app ou desinstale o aplicativo. Modelos baixados permanecem até você removê-los. Arquivos que você compartilhou ou exportou seguem a retenção do destino escolhido por você.

## 11. Alterações desta política

Podemos atualizar esta política para refletir mudanças no app ou na legislação. A versão vigente fica sempre publicada neste mesmo endereço, com data de vigência atualizada. Mudanças relevantes serão indicadas na ficha do app na loja e/ou nas notas de versão; o uso continuado após a atualização implica ciência da nova versão.

## 12. Legislação aplicável

Esta política é regida pela legislação brasileira, em especial pela LGPD (Lei nº 13.709/2018) e pelo Marco Civil da Internet (Lei nº 12.965/2014). Quando aplicável, direitos equivalentes previstos na legislação local do usuário permanecem respeitados.

---

**Resumo em uma frase:** o Kentron funciona no seu aparelho, não tem conta nem servidor do desenvolvedor e só usa a internet quando você escolhe baixar um modelo, abrir um link externo ou compartilhar um arquivo; a banda conversa cifrada direto entre os aparelhos na rede local.
