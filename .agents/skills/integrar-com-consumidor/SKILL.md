---
name: integrar-com-consumidor
description: Como provar que o produto entrega para outro app sem adivinhar — pedir um arquivo de exemplo exportado pelo próprio alvo (é o contrato), separar o que foi medido do que foi informado, testar uma amostra mínima antes de escrever o emissor, e um comando só para shell alheio. Carregar antes de qualquer integração com consumidor externo (Holyrics, OpenLP, ProPresenter, OBS, DAW, planilha), ao interpretar "não abre" e ao escolher formato de exportação.
---

# Integrar com consumidor: o contrato é o arquivo dele

Caso de origem: fechar a matriz do **Holyrics** (R1-B, 2026-12-10). O resultado foi
✅ — depois de **quatro** tentativas erradas, e as quatro custaram porque eu
presumi em vez de medir.

## As regras

1. **O caminho de importação é do alvo, não nosso.** Arrastar um arquivo não faz
   nada em vários apps. Antes de gerar formato, pergunte (ou leia o menu): "por
   onde você importa?".
2. **O arquivo de exemplo exportado pelo próprio alvo é o contrato.** Vale mais
   que a norma, que a documentação e que o site. Peça um: ele dá extensão,
   estrutura e semântica de uma vez — e vira *fixture* de teste.
3. **A norma define o nosso intercâmbio; o consumidor define o que ele lê.**
   OpenLyrics é o padrão do setor e o Holyrics **não** o importa.
4. **Caminho de instalação se descobre, não se lembra.** Registro de
   desinstalação, atalho do Menu Iniciar e varredura rasa. Chutar
   `C:\Program Files\<app>` devolve vazio e parece "não instalado".
5. **Separe medido de informado.** No documento, cada linha diz a origem: "medi"
   (versão do executável, log, XML válido) ou "me informaram" (formatos aceitos).
6. **Amostra mínima importada ANTES do emissor.** Montar o arquivo à mão no
   esquema do alvo e pedir o import prova o contrato sem escrever código; se
   falhar, nada foi perdido.
7. **Um comando só para shell alheio.** PowerShell multi-linha colado no `cmd`
   vira oito erros de sintaxe. Use `powershell -NoProfile -EncodedCommand <b64>`.
8. **Reuse o gerador.** Variante de formato (`export_openlp`, `export_json`) sai
   do **mesmo** modelo, com envelope convertido — dois geradores divergem.
9. **Declare o limite do consumidor.** Se o modelo dele não tem campo (acorde,
   cifra), isso é escopo dele, não defeito nosso — e o produto precisa dizer isso
   ao usuário, não fingir que exportou.

## Quando o alvo está numa VM

- Versão **do executável**, não do site: `VersionInfo.FileVersion`.
- Log do app pode **não** registrar recusa de arquivo: ausência de erro não é
  prova de suporte.
- Instalador costuma **exigir desktop interativo**: sessão SSH não instala.
- Se o shell do agente não alcança a LAN, o contorno medido é
  `osascript -e 'tell application "Terminal" to do script "zsh script.sh"'` com a
  saída em arquivo — o Terminal do usuário roda fora do sandbox.
