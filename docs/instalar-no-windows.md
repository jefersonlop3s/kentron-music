# Instalar o Kentron no Windows

O instalador baixado das [Releases](https://github.com/jefersonlop3s/kentron-music/releases) **não é
assinado**. O Windows não conhece o editor e avisa antes de abrir. Siga estes passos só com um
arquivo baixado daquela página.

## 1. Confira o arquivo

Baixe o instalador e o `.sha256` ao lado dele. No PowerShell, na pasta do download:

```powershell
Get-FileHash -Algorithm SHA256 .\Kentron-v<versão>-windows-x64-setup.exe
```

O valor tem de ser igual ao que está no `.sha256`. Se for diferente, apague o arquivo e não instale.

## 2. Se o navegador segurar o download

O Edge pode dizer que o arquivo “não costuma ser baixado”. Abra a lista de downloads, no arquivo
escolha **⋯ → Manter** e confirme em **Manter assim mesmo**.

## 3. Se aparecer “O Windows protegeu o computador”

É o SmartScreen. Clique em **Mais informações** e depois em **Executar assim mesmo**. O instalador
grava só na sua conta e não pede senha de administrador.

## 4. Se não houver “Executar assim mesmo”

- **Computador da empresa ou da escola:** uma regra do administrador bloqueia programas sem
  assinatura. Peça a quem cuida da máquina.
- **Smart App Control ligado** (Windows 11): ele bloqueia programas sem assinatura e não tem exceção
  por programa. Para usar este instalador seria preciso desligá-lo em **Segurança do Windows →
  Controle de aplicativos e do navegador**, o que reduz a proteção do computador inteiro. Não
  recomendamos: espere a versão da Microsoft Store, que sai assinada.

## Se o app não abrir e falar em `VCRUNTIME140.dll` ou `MSVCP140.dll`

Na `v0.1.0-alpha.5` e anteriores falta o runtime do Visual C++. Instale o
[pacote da Microsoft (x64)](https://aka.ms/vs/17/release/vc_redist.x64.exe) e abra o app de novo.

## Por que não há assinatura

O certificado que o Windows aceita é pago, e o programa gratuito para projetos abertos não aceitou o
Kentron por enquanto. Um certificado feito por nós mesmos não tiraria o aviso, a menos que cada
pessoa o instalasse como autoridade confiável no próprio computador. Não pedimos isso a ninguém.
Mais detalhes em [assinatura do instalador](code-signing-policy.md).
