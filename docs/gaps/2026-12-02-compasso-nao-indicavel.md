# GAP: o compasso não é indicável pelo usuário

**Data:** 2026-12-02
**Origem:** Uso real do dono: *"a função principal que é o usuário indicar o andamento se 3/4, 4/4 ou 6/8 está totalmente sem essa feature"*
**Severidade:** **Alta** — sem o compasso certo o metrônomo, o loop por barra e a grade mentem
**Status:** **aberto**

---

## O que existe hoje

- O **motor** decide o compasso (`Compasso::leitura`, com `confiavel` e `aviso_de_nivel`) e a tela mostra a decisão — ou a abstenção ("o motor não decidiu").
- O `StudyPage` recebe `compassoS`/`batidas` do chamador (análise salva) e desenha o metrônomo; **não há como o usuário trocar**.
- A tela de importação exibia "3/4 (o motor não decidiu)" (corrigido: sem decisão confiável, mostra só a abstenção).
- O `{time:}` do ChordPro existe no formato; nada o edita.

## O que falta (decisão de produto já tomada pelo dono)

1. **Seletor visível** (Motor · 3/4 · 4/4 · 6/8) no import e/ou no Estudo, com a escolha **mandando** no metrônomo e na grade — o motor propõe, o usuário decide.
2. **Persistência na obra:** gravar em `{time:}` (notação) e ler de volta ao abrir; se o usuário trocar, reescrever o `{time:}` sem tocar na versão/gravação.
3. **Efeito no clique:** `gerar_click` usa `compassoS`/`batidas`; a escolha precisa alimentá-lo (e regenerar o click).
4. **Casos 3/4, 4/4 e 6/8** medidos com gravações reais do dono — inclusive o caso em que o motor erra e o usuário corrige.

## Por que não foi feito antes

F3.3 entregou o metrônomo **no compasso do motor**; a possibilidade de o usuário indicar o compasso não estava no contrato da fase. É requisito novo do dono (2026-12-02) e entra como fase própria.

## O que **não** se afirma

- Que a decisão do motor esteja errada nesta gravação: não foi comparada com uma referência humana. O que se afirma é que **não há como corrigir** quando ela erra.
