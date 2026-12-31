# ADR-0065: Assinatura do instalador Windows pelo SignPath Foundation (R5/E-014 P2)

**Status**: **ACEITA** pelo dono em 2026-12-22 (*"Sobre o Windows, vamos prosseguir"*), na sequência da recusa de envolver a igreja/assembleia no Apple Developer fee waiver e da estratégia de manter Mac/iOS sem assinatura por ora.
**Data**: 2026-12-22
**Repositório afetado**: kentron-music (`.github/workflows/release.yml`, `apps/kentron_app/windows/installer/`, `apps/kentron_app/android/`, `docs/code-signing-policy.md`, runbooks)
**Épico**: [E-014 — Rede Global e Lojas (R5)](../epics/E-014-rede-global-e-lojas.md), fase P2
**Relaciona-se**: [ADR-0064](0064-pipeline-de-release-manual-no-github-actions.md) (pipeline manual de release em runners GitHub-hosted), [ADR-0021](0021-estagios-de-entrega-build-alpha-release.md) (alpha × release/V1).

## Contexto

O P1 do R5 (ADR-0064) já gera o instalador Windows no GitHub Actions (`windows-latest`, Inno Setup 6) e o publica em rascunho com `.sha256`. O instalador sai **sem Authenticode**, então o Windows/SmartScreen mostra “Unknown publisher” e exige confiança manual de quem baixa.

O dono decidiu:
- **não** transferir direitos do projeto para a igreja nem abrir assembleia para obter o fee waiver da Apple; Mac/iOS continuam sem assinatura de loja nesta fase (Mac para uso próprio/confiáveis com bypass consciente; iOS mantém o build para quando houver conta Apple paga);
- que o **Android** usará a upload key existente, copiando os valores dos secrets da org para **secrets do repositório** (assinatura real, nunca em arquivo);
- prosseguir no **Windows** por uma rota gratuita.

Para projetos open source elegíveis, o **SignPath Foundation** emite um certificado de code signing (Authenticode, nível OV) e oferece o serviço gratuitamente. Em troca, o projeto precisa cumprir as condições de OSS (licença OSI aprovada sem dual-licensing comercial, código público, projeto mantido e já publicado na forma a ser assinada, política de code signing pública com papéis e privacidade, MFA da equipe, build automatizado em runner GitHub-hosted, aprovação manual por release). O certificado é emitido para **SignPath Foundation**, então o publicador exibido é a fundação, não “Kentron”.

## Decisão

1. **Windows:** adotar o **SignPath Foundation** como rota de assinatura do instalador Windows, publicando a política em [`docs/code-signing-policy.md`](../code-signing-policy.md), referenciada no `README.md` e nas notas de release. A aplicação é ato do dono (`signpath.org/apply`); o runbook [`docs/runbooks/2026-12-22-signpath-windows.md`](../runbooks/2026-12-22-signpath-windows.md) traz os campos sugeridos.
2. **Workflow:** em `.github/workflows/release.yml`, o job Windows passa a:
   - enviar o instalador sem assinatura como artefato temporário `windows-installer-unsigned` (retenção 1 dia, via `actions/upload-artifact` fixada por SHA);
   - submeter o artefato ao SignPath com `signpath/github-action-submit-signing-request` **fixado por SHA** (`v3`), aguardando aprovação manual (limite de 55 min) e baixando o artefato assinado;
   - verificar `Get-AuthenticodeSignature` (`Status == Valid`) e publicar no rascunho apenas o `KentronSetup.exe` assinado, renomeado para `Kentron-v<versão>-windows-x64-setup.exe`, com `.sha256` em LF;
   - **falhar alto** se `SIGNPATH_ENABLED=true` e faltar `SIGNPATH_API_TOKEN`, `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG` ou `SIGNPATH_SIGNING_POLICY_SLUG`. A variável `SIGNPATH_ENABLED` explícita (`true`/`false`; ausente = `false`) é a chave que liga/desliga a assinatura, e qualquer outro valor reprova no plano. O valor ausente/false mantém o instalador sem assinatura com o aviso declarado nas notas (sem fallback silencioso).
   - O job de build recebe `actions: read` para o connector do SignPath ler o artefato do próprio workflow; o token do GitHub continua sendo o `GITHUB_TOKEN` de curta duração; nenhuma chave de assinatura privada entra no repositório.
3. **Metadados do PE:** `kentron.iss` declara `VersionInfoCompany`, `VersionInfoDescription`, `VersionInfoProductName=Kentron Music Hub` e `VersionInfoProductVersion/VersionInfoVersion={#AppNumericVersion}` (numérico derivado de `X.Y.Z[-pre.N]` por `build.ps1`; `0.1.0-alpha.1` → `0.1.0.1`) (mesmo nome/versão do produto em cada build), atendendo às restrições de metadata do SignPath. O nome do arquivo enviado ao SignPath é fixo (`KentronSetup.exe` dentro do ZIP do `upload-artifact`), com artifact configuration `<zip-file><pe-file path="KentronSetup.exe"><authenticode-sign/></pe-file></zip-file>`.
4. **Android (independente do SignPath):** `apps/kentron_app/android/app/build.gradle.kts` lê a assinatura de release de variáveis de ambiente (`KENTRON_ANDROID_KEYSTORE_FILE`, `KENTRON_ANDROID_KEYSTORE_PASSWORD`, `KENTRON_ANDROID_KEY_ALIAS`, `KENTRON_ANDROID_KEY_PASSWORD`; `KENTRON_ANDROID_KEYSTORE_TYPE` opcional). O workflow mapeia os secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` para um keystore temporário `chmod 600` em `$RUNNER_TEMP`, apaga-o em `trap EXIT`, desliga os secrets originais do ambiente e gera **APK + AAB** assinados, verificados por `apksigner verify` e `jarsigner -verify`. Configuração parcial ou release sem assinatura falha alto; `KENTRON_ANDROID_ALLOW_DEBUG_SIGNING=1` é só para teste local explícito e não é usado pelo workflow de release.
5. **Fora do escopo:** Apple (Mac/iOS), publicação nas lojas, upload automático na Google Play (o AAB é gerado e publicado no rascunho; a conta de serviço da Play fica para P3), e qualquer assinatura em macOS/iOS.

## Alternativas consideradas

- **Apple fee waiver / Developer Program agora:** rejeitada pelo dono nesta fase (envolveria a igreja/assembleia ou pagar conta anual); Mac/IOS seguem sem assinatura de loja e o pagamento fica para quando valer a pena.
- **Certum Open Source (€49/ano na nuvem) ou certificado OV/EV pago:** descartado por ora porque o objetivo é custo zero; fica como alternativa se o SignPath recusar ou se o projeto virar comercial.
- **Azure Artifact Signing (ex-Trusted Signing, ~US$ 9,99/mês):** pago e com requisitos de entidade/região; descartado para esta fase.
- **Self-signed/Sigstore:** gratuito, mas não remove o “Unknown publisher”/SmartScreen; não resolve o problema.
- **Microsoft Store/MSIX:** um pacote MSIX publicado na Store é reassinado pela Microsoft (conta individual gratuita desde 2025, sujeita a verificação), mas não assina o `.exe` baixado do GitHub; pode ser um canal alternativo futuro, não substitui o SignPath no instalador direto.
- **Upload-artifact como armazenamento de release:** rejeitado (retenção/consumo de armazenamento do plano Free); o artefato temporário do SignPath fica 1 dia e o instalador assinado vai para o Release.

## Consequências

**Ganhos.** Custo zero para o instalador Windows; o build continua 100% em runners GitHub-hosted e reprodutível pela tag; o certificado e a chave ficam no HSM do SignPath; cada release tem aprovação humana e verificação de assinatura antes de entrar no rascunho; Android ganha assinatura real e AAB para a Play sem chave no repositório.

**Custos e riscos.** A aplicação e a aprovação do SignPath são discricionárias e o projeto precisa ter uma release pública na forma assinada (o rascunho atual não conta); o publicador exibido será “SignPath Foundation”; a reputação SmartScreen pode levar tempo a amadurecer; o job Windows aguarda aprovação humana (até 55 min) e depende do token/CI user; o SignPath GitHub App precisa ser instalado e as policies de branch/metadata podem ser exigidas. O Android depende de os quatro secrets do repositório existirem com os nomes mapeados; se a org usar outros nomes, é só ajustar o mapeamento no workflow sem expor valores. Não há qualquer efeito sobre macOS/iOS.

## Emenda 1 (2026-12-30): nenhum componente proprietário

**Decisão do dono** (*"Relicencio os dois modelos, atualizo o README e faço o push; sem volta"*).

O SignPath Foundation exige licença OSI em todos os componentes e não aceita componente proprietário
([condições](https://signpath.org/terms.html), lidas em 2026-12-30). Esta ADR não tinha visto que os
pesos `identidade_piano` e `identidade_material`, empacotados no app, eram de direitos reservados.

Os dois passam a **Apache-2.0**, como o código ([`models/LICENSE`](../../models/LICENSE)). A mudança
não se desfaz. Os dados de treino continuam fora do repositório e fora da licença. Daqui em diante,
um peso próprio só entra no app sob licença aberta.

## Emenda 2 (2026-12-31): o SignPath Foundation não aceitou o projeto

A inscrição foi recusada nesta fase: o programa pede sinais públicos de adoção (estrelas, forks,
contribuidores, artigos, atividade sustentada) que o projeto ainda não tem. A resposta convida a
inscrever de novo depois e oferece a assinatura paga do SignPath.

Até o dono decidir outro caminho, **o instalador de Windows sai sem assinatura**. O workflow segue
com a assinatura pronta e desligada (`SIGNPATH_ENABLED`). Esta emenda só registra o fato: não escolhe
substituto.
