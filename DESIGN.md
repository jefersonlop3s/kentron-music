# Design System · Kentron Music Hub

## 1. Vision
Precisão matemática unida à vibração acústica. A interface deve ser invisível durante a performance, mas potente durante a preparação. Foco em alto contraste, alvos de toque generosos para músicos em palco e tipografia rigorosa.

## 2. Color Palette
- **Primary (Sovereign Emerald):** `oklch(45% 0.12 160)` - Cor de destaque, botões de ação principal.
- **Surface (Slate Ink):** `oklch(15% 0.02 250)` - Fundo principal, modo escuro profundo para evitar reflexos em palco.
- **Text (Paper White):** `oklch(95% 0.01 250)` - Texto primário, legibilidade máxima.
- **Accent (Vibrant Gold):** `oklch(80% 0.15 85)` - Alertas de regência, marcações de tempo, destaques de acordes.
- **Mute (Stone Grey):** `oklch(60% 0.02 250)` - Texto secundário e bordas sutis.

## 3. Typography
- **Headings:** `IBM Plex Serif` (Bold) - Para títulos de músicas e seções.
- **Body:** `IBM Plex Sans` (Regular/Medium) - Para menus, configurações e a letra das músicas.
- **Notation/Code:** `JetBrains Mono` - Para acordes, tablaturas e logs. *(Decisão do dono, 2026-12-25: [ADR-0023](docs/adr/0023-inventario-de-telas-e-navegacao.md), emenda 1.)*
- **Origem:** as três famílias vão dentro do app. Tela nenhuma pede a fonte do sistema (`fontes_do_app_test.dart` reprova).

## 4. Core Components
- **Chord Card:** Bordas arredondadas (4px), fundo contrastante, tipografia Mono centralizada.
- **Regency Cue:** Banner de largura total, cor de destaque vibrante, texto em caixa alta.
- **Navigation:** Bottom bar com ícones lineares, feedback tátil imediato.

## 5. Interaction Principles
- **No Slop:** Sem sombras excessivas ou gradientes genéricos. Bordas nítidas, transições rápidas.
- **High-Contrast Mode:** Alternância rápida entre "Estúdio" (cinza suave) e "Palco" (preto absoluto/alto contraste).
- **Touch Targets:** Mínimo de 48x48px para qualquer interação.
- **Comportamento das telas:** o que cada tela precisa cumprir, e como medir, está na skill [`padrao-de-ux`](.agents/skills/padrao-de-ux/SKILL.md).
