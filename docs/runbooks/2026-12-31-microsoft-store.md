# Runbook — Microsoft Store (o Windows assinado sem custo)

**Por que este caminho:** a Microsoft assina de graça os pacotes **MSIX** publicados na Store
([opções de assinatura](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options),
lida em 2026-12-31). O cadastro de desenvolvedor individual também é gratuito
([novo cadastro](https://learn.microsoft.com/en-us/windows/apps/publish/whats-new-individual-developer)).
A assinatura vale só para o pacote da Store: o `.exe` das Releases continua sem assinatura, e a Store
não assina instaladores `.exe` ou `.msi`.

Outros caminhos gratuitos, conferidos no mesmo dia, não estão disponíveis: o SignPath Foundation não
aceitou o projeto (ADR-0065, emenda 2) e o [OSSign](https://ossign.org/) está com as inscrições
suspensas e pede seis meses de atividade.

## O que só o dono faz

1. Entrar em <https://storedeveloper.microsoft.com> (só por esse endereço o cadastro é gratuito),
   escolher **Individual developer** e concluir a verificação com documento e selfie.
2. No Partner Center, **Apps and games → New product → MSIX or PWA app**, e reservar o nome
   **Kentron Music Hub**. Não escolha **EXE or MSI app**: nele a Microsoft não assina nada, e o envio
   só aceita instalador já assinado por uma autoridade certificadora
   ([requisitos](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msi/app-package-requirements),
   lidos em 2026-12-31).
3. Em **Product management → Product identity**, anotar os três valores e cadastrar no GitHub
   (Settings → Secrets and variables → Actions → **Variables**):
   - `MSIX_IDENTITY_NAME` (Package/Identity/Name);
   - `MSIX_PUBLISHER` (Package/Identity/Publisher, começa com `CN=`);
   - `MSIX_PUBLISHER_DISPLAY_NAME`.

Nenhum deles é segredo.

## O pacote

Com as três variáveis, o `release.yml` gera `Kentron-v<versão>-windows-x64.msix` junto do
instalador. Sem elas, o passo é pulado. À mão, numa máquina Windows:

```powershell
powershell -ExecutionPolicy Bypass -File windows/installer/build.ps1 -Version 0.1.0-alpha.5 -SoCompilar
powershell -ExecutionPolicy Bypass -File windows/msix/build.ps1 -Version 0.1.0-alpha.5 -Build 5 `
  -IdentityName <nome> -Publisher "CN=..." -PublisherDisplayName "<editor>"
```

A versão do pacote é `1.0.<build>.0`: a Store não aceita começar em zero.

## O envio

**Antes de tudo, a visibilidade.** Em **Pricing and availability → Visibility**, enquanto o app for
alpha, escolha **Private audience** e cadastre os e-mails das contas Microsoft pessoais de quem testa.
Um app enviado como público **não volta a ser privado**; o privado pode virar público depois
([opções de visibilidade](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/visibility-options),
lida em 2026-12-31).

No Partner Center: enviar o `.msix`, preencher preço (grátis), classificação etária, a política de
privacidade (a mesma da Google Play) e a ficha, com os textos de
[`store/microsoft-store/descricao-pt-br.md`](../../store/microsoft-store/descricao-pt-br.md) e as
capturas de `store/microsoft-store/screenshots/`. A capacidade `runFullTrust` pede uma justificativa:
“app de desktop em Flutter; precisa acessar os arquivos de áudio que o usuário escolhe e abrir a
sessão da banda na rede local”.

## Depois de publicado: um `.exe` de instalação para o site e o GitHub

A Store gera um [instalador web](https://learn.microsoft.com/en-us/windows/apps/distribute-through-store/how-to-use-store-web-installer-for-distribution)
para app gratuito: um `.exe` pequeno que instala a versão da Store. Ele sai do selo em
<https://apps.microsoft.com/badge> (modo de abertura **Direct**), com o **Store ID** do produto. Não é
o nosso instalador assinado: é outro arquivo, que baixa o app da Store. A página não diz quem o
assina; confira a assinatura do arquivo antes de divulgar.

## Antes do primeiro envio

- Instalar o pacote num Windows de teste (pede o modo de desenvolvedor ligado) e conferir que abre,
  importa um áudio e forma a banda na rede local.
- Avisar quem vem do instalador `.exe`: o app da Store guarda os dados em outra pasta. Fazer
  **backup** antes e restaurar depois.
- Desinstalar o app da Store apaga os dados dele.
