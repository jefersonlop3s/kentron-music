//! Compasso e downbeat: onde fica o tempo 1.
//!
//! O motor tinha **batida, não barra**. `structure::estimate_tempo` devolve BPM e
//! uma lista de **ataques**, e ataque não é tempo: a lista segue a música, não a
//! grade. Sem barra não existe "tempo 1", e sem tempo 1 não existe antecipação —
//! "o baixo chegou antes" só é afirmação se houver um antes. Foi por isso que os
//! 50% de baixo fora do acorde (metade deles movimento) ficaram sem nome.
//!
//! Duas evidências decidem, e as duas são medidas aqui:
//!
//! 1. **Acento** — o tempo 1 costuma ser o mais forte. O acento de cada batida é
//!    a novidade espectral somada numa janela em volta dela.
//! 2. **Troca de acorde** — acorde troca preferencialmente no tempo 1. É a
//!    evidência mais forte disponível e já existe: os limites dos trechos.
//!
//! **Fail-loud:** quando a margem entre o melhor compasso e o segundo é pequena,
//! o motor devolve **indeterminado com a razão** — não escolhe 4/4 por ser comum.
//! É a mesma regra do centro tonal (`crate::tonality`).

use serde::Serialize;

use crate::spectrum::Spectrogram;
use crate::structure::Tempo;

/// Compassos testados. Binário, ternário e quaternário cobrem o repertório
/// congregacional — e **o cinco** entrou pela porta do jazz: o gospel toca
/// *Take Five* (5/4) e o motor não tinha como ler (medido em 2026-11-29: num 5/4
/// sintético lia 4, com margem frágil de 0,058).
///
/// **O sete ficou de fora, e agora com medida:** tentado em 2026-11-29, ele
/// **piorou o cinco** — com `7` na lista, o mesmo 5/4 caiu de margem **0,070
/// contra 4** para **0,024 contra 7 (frágil)**. Candidato a mais é candidato a
/// falso positivo: o 7 só entra quando houver uma leitura que **não** estrague as
/// que já funcionam.
const COMPASSOS: [u8; 4] = [2, 3, 4, 5];
/// Compassos candidatos da [`GradeRitmica`] expressiva: o **6** entra porque o
/// 6/8 (e o 6/4) tem seis pulsos por barra, e ler 6 como 3 deixa o downbeat no
/// meio do compasso (medido no golden: `0362_crazygirl` 6|8 e `0091`/`0276`
/// 6|4 lidos com `batidas_por_compasso = 3`). O 7 continua fora: é candidato a
/// falso positivo e não tem caso medido no repertório.
const COMPASSOS_GRADE: [u8; 5] = [2, 3, 4, 5, 6];
/// Janela em volta da batida onde o acento é somado.
const JANELA_ACENTO_S: f32 = 0.05;
/// Margem abaixo da qual a leitura é **frágil** — não é limiar de abstenção.
///
/// O histograma de margem decai monotonicamente, **sem vale** onde cortar
/// (medido em 263 músicas, 2026-11-22). Então este número não separa "sei" de
/// "não sei": só marca quando as alternativas empatam, e quem decide o que fazer
/// com isso é quem consome.
const MARGEM_MINIMA: f32 = 0.06;

/// O compasso medido.
#[derive(Debug, Clone, Serialize)]
pub struct Compasso {
    /// Batidas por compasso. **0 = indeterminado** — o motor não escolhe.
    pub batidas_por_compasso: u8,
    /// Tempo 1 do primeiro compasso **com música** (depois do primeiro ataque).
    pub inicio_s: f32,
    /// Período da batida, em segundos.
    pub periodo_s: f32,
    /// Duração do compasso, em segundos: `periodo_s * batidas_por_compasso`.
    /// Zero quando indeterminado.
    ///
    /// **É o invariante.** `(BPM, batidas)` é moldura; a duração da barra em
    /// segundos é o que o áudio fixa. `Me Derramar` lê 4 batidas de 0,812 s
    /// (barra 3,25 s) no acorde completo e 3 batidas de 0,526 s (barra 1,58 s,
    /// **um grupo de acento**, metade da barra) na banda do violão: leituras
    /// diferentes, mesma barra de ~3,2 s — e a barra que o dono marcou é 3,0 s.
    /// O nome (`4/4`, `6/8`) é da banda; a barra em segundos é do áudio.
    pub compasso_s: f32,
    /// Acento médio no tempo 1 menos o acento médio nos outros tempos.
    pub confianca: f32,
    /// Distância para o segundo colocado. Baixa = decisão frágil.
    pub margem: f32,
    /// **Métrica instável ao longo da música** (compassos alternados/mudança de
    /// metro): o compasso e a fase vencedores não se sustentam em pelo menos
    /// metade dos blocos de 8 compassos. Quando `true`, `grade_confiavel()` é
    /// falso: uma grade única não representa um metro que muda.
    pub metrica_instavel: bool,
    /// Fração dos compassos com a mesma contagem, quando quem leu foi o
    /// rastreador treinado (ADR-0075). `None` é a leitura do DSP.
    pub concordancia: Option<f32>,
    /// O instante de cada batida a partir do tempo 1, ouvido pelo rastreador.
    /// Vazio na leitura do DSP, que só tem a grade regular.
    pub tempos_s: Vec<f32>,
    /// Tempo em que a música **entra**, de 1 a `batidas_por_compasso`; 0 quando
    /// indeterminado.
    ///
    /// Não é sempre 1: o primeiro som pode cair no **tempo 3 ou 4 de um compasso
    /// fantasma** — a banda entra no tempo 1 do compasso seguinte e o tempo 1 do
    /// primeiro nunca foi tocado. Contar a barra a partir da primeira nota erra
    /// a contagem por dois ou três tempos, e o músico percebe na hora.
    pub entrada_no_tempo: u8,
    /// Acento médio de cada posição do compasso, relativo à média do compasso.
    ///
    /// **É a evidência da decisão** e o que separa compasso simples de composto:
    /// em `6/8` o tempo **4 também é forte** — dois acentos por compasso — e em
    /// `3/4` só o tempo 1 é. Sem isso o motor não tem como preferir 6 a 3.
    pub perfil: Vec<f32>,
    /// O mesmo perfil, medido na **mudança de harmonia** em vez do acento
    /// espectral. É onde a informação de metro costuma estar: acorde troca no
    /// tempo forte, e o bumbo/címbalo espalha o acento espectral.
    pub perfil_harmonico: Vec<f32>,
    /// Autocorrelação do envelope no **meio** do compasso (`A(T/2)`).
    pub correlacao_meio: f32,
    /// Autocorrelação do envelope no **terço** do compasso (`A(T/3)`).
    pub correlacao_terco: f32,
    /// `|A(T/2) - A(T/3)|`. **Margem fina é abstenção disfarçada** — medido em
    /// seis faixas reais: de 0,003 a 0,104, com as três decisões certas todas
    /// acima de 0,05.
    pub margem_dobra: f32,
    /// Em quantas partes o ciclo se dobra — ver [`Dobra`].
    pub dobra: Dobra,
    /// A leitura do compasso — **a moldura, com o nome quando a evidência o dá**.
    ///
    /// O motor não força um nome. `(batidas, período)` é moldura; e a falta de
    /// informação **vira escolha do músico**, não palpite do motor: `3/4` e `6/8`
    /// têm a mesma barra de seis subdivisões e a mesma duração em segundos — o
    /// que muda é onde o pé bate. Quando a dobra não decide, o motor devolve as
    /// duas leituras em [`Leitura::alternativas`] e o app pergunta.
    pub leitura: Leitura,
    /// O acento **por instrumento** — e é o que separa `3/4` de `6/8`.
    pub bandas: PerfilBandas,
    /// Por que este compasso — ou por que não houve decisão.
    pub regra: String,
    /// O compasso foi **indicado pelo usuário** (GAP de 2026-12-02). A grade
    /// passa a valer como decisão dele, mesmo que o motor não tenha decidido —
    /// é a escolha do músico, não um palpite do motor.
    pub forcado: bool,
    /// A discordância entre o `tempo.bpm` e o `60/período` da grade, quando existe.
    ///
    /// **Não é erro de nenhum dos dois:** é o **nível** — em 27 faixas medidas
    /// (2026-11-29) **21 (78%)** discordam, e as razões são exatamente **1,5
    /// (3/2, o composto)** e **2 (a oitava)**. O texto é o mesmo que entra na
    /// `regra`; aqui ele vem **estruturado** para quem precisa decidir o que
    /// fazer (a cifra usa isto para saber se pode desenhar a grade).
    ///
    /// **Depois do A.2 (2026-12-15)** o período da barra é o semínima refinado
    /// em torno de `60/tempo.bpm`, então a discordância deixa de aparecer no
    /// caminho normal (o campo fica `None`); conservado para leituras legadas e
    /// para o contrato da ponte.
    pub aviso_de_nivel: Option<String>,
    /// **Ambiguidade do nível da barra**: o dobro (ou o triplo) de batidas
    /// explica os acentos quase tão bem quanto a barra escolhida.
    ///
    /// É o buraco que o aviso de nível não cobre: nele `tempo.bpm` e a grade
    /// divergem; aqui eles **concordam** e o que está em jogo é só o tamanho da
    /// barra (2 × 4 numa música de 4/4 com acento a cada dois tempos). Medido no
    /// Harmonix Set em 2026-12-09: **6 dos 10** erros de compasso eram razão
    /// exata 2,00, e em 5 deles o dobro já estava entre as alternativas com
    /// escore dentro da margem — o motor sabia, mas o relatório não dizia.
    pub nivel_ambiguo: Option<String>,
    /// A **outra** barra que empata, em batidas (o dobro ou o triplo de
    /// `batidas_por_compasso`). Estruturado para a tela dizer "2 ou 4" sem
    /// parsear o texto de [`Compasso::nivel_ambiguo`].
    pub nivel_ambiguo_batidas: Option<u8>,
}

/// Em quantas partes o ciclo se dobra — **a decisão que separa `6/8` de `3/4`**.
///
/// Medida por autocorrelação do envelope de novidade no meio e no terço do
/// compasso, que é estrutural e não depende de limiar de acento: em `3/4` os
/// três tempos repetem o mesmo conteúdo, então o envelope casa deslocado de
/// `T/3`; em `6/8` as duas metades são espelho, então casa deslocado de `T/2`.
///
/// Validado no sintético com separação limpa (`A(T/2) = 0,53` contra
/// `A(T/3) = -0,02` no composto; `-0,05` contra `0,76` no simples). No motor,
/// medido em dez faixas: **`Me Derramar` decide `emdois` com margem 0,332** (e é
/// `6/8`); das nove faixas de banda, **cinco abstêm**, três decidem certo e uma
/// decide errado (`back-in-black`, margem 0,149). A margem do motor é **menor
/// que a do experimento em Python** porque o espectrograma do motor usa janela
/// de 4096 com salto de 1024 — envelope mais suave, contraste menor. O caminho
/// para ganhar margem é um envelope dedicado, mais fino, não baixar o limiar.
///
/// **Não é o mesmo que dizer o nome do compasso:** `4/4` também se dobra em
/// dois. O par `(dobra, batidas_por_compasso)` é que nomeia — dobra em dois
/// **com grupo de três** é `6/8`; dobra em dois com grupo de dois é `4/4`.
///
/// **E depende do ciclo ser a barra.** Em compasso composto o ciclo que o motor
/// mede é o **grupo de acento** (3 subdivisões), não a barra: medir a dobra ali
/// conta subdivisões, não metro. Enquanto o ciclo não for a barra, a leitura
/// vale como evidência, não como nome.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Default)]
#[serde(rename_all = "lowercase")]
pub enum Dobra {
    /// As metades são espelho: o envelope casa em `T/2`.
    EmDois,
    /// Os terços repetem: o envelope casa em `T/3`.
    EmTres,
    /// As duas correlações empatam dentro da margem — o motor não escolhe.
    #[default]
    Indeterminada,
}

/// A leitura do compasso: a moldura medida e o nome **quando ele é decidível**.
#[derive(Debug, Clone, Serialize, Default)]
pub struct Leitura {
    /// Batidas por compasso da moldura. 0 = indeterminado.
    pub batidas: u8,
    /// Duração da barra, em segundos. É o invariante.
    pub compasso_s: f32,
    /// Em quantas partes o ciclo se dobra.
    pub dobra: Dobra,
    /// `|A(T/2) - A(T/3)|` — quanto a dobra é decisiva.
    pub margem_dobra: f32,
    /// O nome sugerido — `3/4`, `6/8`, `4/4`, `2/4`. **É sugestão, não
    /// decisão:** no gabarito independente de `David Bennett` ele acerta 1 de 8.
    /// `None` é resposta, não falha — ver `alternativas`, que vem sempre.
    pub nome: Option<String>,
    /// As leituras **consistentes com a barra medida** — **sempre**, não só
    /// quando o nome falta. `3/4` e `6/8` têm a mesma barra de seis subdivisões:
    /// a diferença é onde o pé bate, e isso o músico sabe. **A falta de
    /// informação vira feature** — o app oferece as duas e guarda a escolha.
    pub alternativas: Vec<String>,
    /// De onde veio esta leitura: `envelope` (a `dobra` do `compasso`) ou
    /// `percussão` (a relação bumbo×caixa). Ver [`crate::compasso::Compasso::reconciliar`].
    pub fonte: String,
    /// Razão entre o período harmônico (autocorrelação da novidade do croma)
    /// e o período da percussão (tactus). Klapuri 2006.
    pub lag_ratio: f32,
    /// Posição (1-based) do pico máximo de mudança harmônica no compasso.
    /// Ex: 1 = tempo 1 (downbeat), 3 = tempo 3 (meio do compasso em 4/4).
    pub pos_harm_primaria: u8,
    /// Posição (1-based) do segundo pico de mudança harmônica; 0 quando
    /// não há segundo pico significativo (≥50% do primário).
    pub pos_harm_secundaria: u8,
    /// Força relativa da mudança no 2º pico vs 1º pico. Se < 0.5, não
    /// há evidência de segundo acento harmônico forte.
    pub razao_harm_secundaria: f32,
    /// **P3 — Janela de 6 subdivisões**: energia percussiva normalizada em
    /// cada uma das 6 posições da barra. O padrão revela o metro:
    /// - `[alta, baixa, alta, baixa, alta, baixa]` → 3/4 (3 pares)
    /// - `[alta, baixa, baixa, alta, baixa, baixa]` → 6/8 (2 trios)
    /// - Distribuição espalhada → 4/4 (8 subdivisões, não 6)
    pub subdivisao_6: [f32; 6],
    /// Por que esta leitura — a evidência, em uma linha.
    pub regra: String,
}

/// O contraste mínimo para uma hipótese ser **afirmada**, não apenas preferida.
///
/// Comparar dois contrastes e ficar com o maior **não é decidir**: medido no
/// corpus de 40 (2026-11-24), as 15 leituras `3/4` decididas vinham de contrastes
/// **abaixo de 1** (`0,65` contra `0,60`; `0,57` contra `0,45`) — nenhuma
/// evidência, só um número maior que o outro. **A hipótese tem de se confirmar**
/// (os terços carregarem mais que o resto) para virar afirmação.
///
/// O piso separa, medido: o gabarito fica em `1,24 · 1,76 · 2,08` (**3 de 3**
/// mantidos) e o corpus cai de 15 para **2** decididas. E o que sobra é
/// **oferecido**, com `3/4` entre as alternativas — a estrutura ternária é
/// medida, o nome do compasso é que não.
pub const CONTRASTE_CONFIRMA: f32 = 1.0;

impl Leitura {
    /// Reconcilia a leitura com a relação **bumbo×caixa**, quando ela decide.
    ///
    /// **A.2/A.3 (2026-12-15):** quando a leitura já vem do envelope
    /// (`fonte == "envelope"`, com barra refinada e arbitragem de oitava do
    /// ternário), a percussão **não a substitui** — entra só como evidência no
    /// texto. Medido nas 26 faixas do Harmonix: o reconciliador sobrescrevia 19
    /// leituras com barra fora da anotada e nomes como `4/4` em 3/4. Os ramos de
    /// decisão abaixo ficam para leitura sem envelope (indeterminado/direto).
    ///
    /// Medido no gabarito independente (2026-11-24): a relação bumbo×caixa acerta
    /// **6 de 6** e a dobra do envelope acerta **1 de 8**.
    ///
    /// **Mas ela separa ternário de binário, não `6/8` de `4/4`.** As duas metades
    /// é o que um `6/8` (dois grupos de três) **e** um `4/4` (dois grupos de dois)
    /// fazem — e o corpus mostrou: **28 de 40 músicas de gospel lidas como `6/8`**,
    /// quando o repertório é quase todo `4/4`. O gabarito não pegou isso porque
    /// **não tem nenhum `4/4`**.
    ///
    /// Então: **três terços → `3/4`**, decidido; **duas metades → oferecer
    /// `6/8` ou `4/4`**, sem decidir. A subdivisão por batida (três ou dois) é
    /// quem fecharia — e ela ainda não foi medida de forma confiável.
    ///
    /// **E a afirmação exige que o contraste confirme a hipótese:** um `3/4` só é
    /// decidido com `escore_34` acima de [`CONTRASTE_CONFIRMA`]. Abaixo disso a
    /// estrutura ternária é **medida** e **oferecida** — o corpus mostrou 13
    /// músicas nesse estado, com `3/4` entre as alternativas e o nome em aberto.
    pub fn reconciliar(&mut self, bumbo_caixa: &crate::percussao::BumboCaixa) {
        let evidencia = format!(
            "relação bumbo×caixa: contraste 6/8 {:.2} contra 3/4 {:.2} · caixa no ciclo {}",
            bumbo_caixa.escore_68,
            bumbo_caixa.escore_34,
            bumbo_caixa
                .caixa_no_ciclo
                .iter()
                .map(|v| format!("{:.0}%", v * 100.0))
                .collect::<Vec<_>>()
                .join(" ")
        );
        if self.batidas > 0 && self.fonte == "envelope" {
            // A leitura do envelope (barra refinada no A.2, arbitragem de oitava
            // do ternário no A.3) é a fonte; a percussão entra como evidência no
            // texto, não como substituta silenciosa de barra/nome — medido em
            // 2026-12-15: o reconciliador sobrescrevia 19 das 26 leituras com
            // barra fora da anotada e nomes como `4/4` em 3/4.
            let resumo = format!(
                "{} · {evidencia} → leitura do envelope mantida (barra {:.2} s)",
                self.regra, self.compasso_s
            );
            self.fonte = "envelope+percussão".to_owned();
            self.regra = resumo;
            return;
        }
        match bumbo_caixa.dobra {
            3 => {
                // **A barra tem de ser plausível para o `3/4` ser afirmado.** Medido
                // com veredito do dono (2026-11-24), em dez músicas ouvidas: as
                // **duas** que o motor decidia `3/4` e **são `4/4`** têm barra de
                // 0,64 s e 0,43 s (283 e 421 BPM por batida de `3/4`) — o bumbo toca
                // em todo tempo e o ciclo cai na **batida**. As três do gabarito
                // ficam em 0,90 · 1,39 · 1,93 s. O contraste **não** separa: a pior
                // das falsas tem contraste 2,04, maior que o `binky` do gabarito.
                let barra_plausivel = (crate::percussao::BARRA_MIN_S
                    ..=crate::percussao::BARRA_MAX_S)
                    .contains(&bumbo_caixa.periodo_bumbo_s);
                self.batidas = 3;
                self.fonte = "percussão".to_owned();
                // **P1+P2+P4 sobre dobra=3**: mesmo com dobra ternária, se o
                // lag ratio ~2 e a posição harmônica secundária cai no último
                // tempo, o padrão é de 4/4 com acorde de passagem, não 3/4.
                // Medido em "Eu Sou Livre" (2026-11-24).
                let lag = self.lag_ratio;
                let _pos_sec = self.pos_harm_secundaria;
                let _m = self.batidas;
                // Lag ratio ~2 indica harmonia rápida (muda a cada 2 batidas),
                // incompatível com 3/4 onde harmonia muda a cada 3 batidas.
                if lag > 1.5 && lag < 2.5 {
                    // Harmonia rápida → provável 4/4 com passagens
                    self.batidas = 4;
                    self.compasso_s = bumbo_caixa.periodo_bumbo_s * 4.0 / 3.0;
                    self.nome = Some("4/4".to_owned());
                    self.alternativas = vec!["3/4".to_owned(), "6/8".to_owned()];
                    self.fonte = "percussão+harmonia".to_owned();
                    self.regra = format!(
                        "{evidencia} → três terços aparentes, mas lag ratio {lag:.1} \
                         (~2) sugere 4/4 com acordes de passagem"
                    );
                } else if barra_plausivel && bumbo_caixa.escore_34 > CONTRASTE_CONFIRMA {
                    self.compasso_s = bumbo_caixa.periodo_bumbo_s;
                    self.nome = Some("3/4".to_owned());
                    self.alternativas = Vec::new();
                    self.regra = format!("{evidencia} → três terços, contraste confirmado: `3/4`");
                } else {
                    // A estrutura ternária é **medida**; o nome do compasso não. Um
                    // `3/4` com o bumbo em dois de três tempos e um `4/4` com
                    // subdivisão ternária (ou um `6/8`) produzem o **mesmo**
                    // histograma — e a barra fora da faixa é a prova de que a escala
                    // está errada. **A oferta inclui os três.**
                    self.nome = None;
                    self.alternativas = vec!["3/4".to_owned(), "6/8".to_owned(), "4/4".to_owned()];
                    let motivo = if barra_plausivel {
                        "o contraste não confirma o compasso ternário"
                    } else {
                        "a barra cai fora da faixa fisiológica"
                    };
                    self.regra = format!(
                        "{evidencia} → três terços, mas {motivo}: a estrutura é ternária, \
                         o nome não"
                    );
                }
            }
            2 => {
                if bumbo_caixa.periodo_bumbo_s > 0.0 {
                    self.compasso_s = bumbo_caixa.periodo_bumbo_s;
                }
                // **P1+P2+P3+P4: lag ratio + posições harmônicas + subdivisão 6 + filtro de passagens.**
                // A decisão combina três critérios (Klapuri 2006, Peeters 2010,
                // De Clercq 2023, medido 2026-11-24):
                //
                // 1. Lag ratio (P1): período harmônico / período percussivo
                // 2. Posição secundária (P2): onde o 2º pico harmônico cai
                // 3. Filtro de passagens (P4): se a mudança na posição
                //    secundária é estrutural ou de passagem (baixa razao
                //    ou mesma função harmônica que o acorde anterior).
                //
                // Regra: quando a harmonia muda rápido (lag ~2) E o 2º pico
                // cai na última posição (tempo 4 em 4/4), é provavelmente
                // um acorde de passagem, não uma estrutura de 6/8.
                let lag = self.lag_ratio;
                let pos_sec = self.pos_harm_secundaria;
                let m = self.batidas;
                // **P3 — Janela de 6 subdivisões**: a distribuição de energia
                // nas 6 posições da barra separa 4/4 de 6/8. Em 6/8, a energia
                // se concentra nas bordas dos grupos (pos 0 e 3) com vales
                // nos meios (pos 2 e 5). Em 4/4, a energia é distribuída entre
                // as 8 subdivisões, aparecendo espalhada nas 6 posições.
                let sub6 = self.subdivisao_6;
                let bordas = sub6[0] + sub6[3];
                let meios = sub6[2] + sub6[5];
                let eh_68 = bordas > 0.0 && meios < 0.3 * bordas;
                if eh_68 {
                    // P3 confirmou 6/8: energia concentrada nas bordas
                    // (pos 0 e 3) com vales nos meios (pos 2 e 5).
                    self.nome = Some("6/8".to_owned());
                    self.alternativas = vec!["3/4".to_owned(), "4/4".to_owned()];
                    self.fonte = "percussão+harmonia".to_owned();
                    self.regra = format!(
                        "{evidencia} → P3: bordas ({bordas:.1}) >> meios ({meios:.1}): `6/8`"
                    );
                } else if lag > 3.0 && lag < 5.0 {
                    self.nome = Some("4/4".to_owned());
                    self.alternativas = vec!["3/4".to_owned(), "6/8".to_owned()];
                    self.fonte = "percussão+harmonia".to_owned();
                    self.regra =
                        format!("{evidencia} → duas metades e lag ratio {lag:.1} (~4): `4/4`");
                } else if lag > 1.5 && lag < 2.5 {
                    // Verifica P4: se o 2º pico cai no ÚLTIMO tempo do
                    // compasso (tempo 3 em 3/4, tempo 4 em 4/4), pode ser
                    // acorde de passagem, não 6/8 (filtrar passagens).
                    if m >= 4 && pos_sec == m {
                        // Posição secundária no último tempo → provável
                        // passagem em 4/4, não 6/8 (medido: Eu Sou Livre)
                        self.nome = Some("4/4".to_owned());
                        self.alternativas = vec!["3/4".to_owned(), "6/8".to_owned()];
                        self.fonte = "percussão+harmonia".to_owned();
                        self.regra = format!(
                            "{evidencia} → duas metades, lag ratio {lag:.1} (~2) \
                             mas 2º pico no tempo {pos_sec} (passagem): `4/4`"
                        );
                    } else {
                        // 2º pico em posição estrutural → 6/8
                        self.nome = Some("6/8".to_owned());
                        self.alternativas = vec!["3/4".to_owned(), "4/4".to_owned()];
                        self.fonte = "percussão+harmonia".to_owned();
                        self.regra = format!(
                            "{evidencia} → duas metades, lag ratio {lag:.1} (~2) \
                             e 2º pico na posição {pos_sec}: `6/8`"
                        );
                    }
                } else {
                    self.nome = None;
                    self.alternativas = vec!["3/4".to_owned(), "6/8".to_owned(), "4/4".to_owned()];
                    self.fonte = "percussão".to_owned();
                    self.regra = format!(
                        "{evidencia} → duas metades e lag ratio {lag:.1} (inconclusivo): `3/4`, `6/8` ou `4/4`"
                    );
                }
            }
            _ => {}
        }
    }
}

impl Leitura {
    /// A leitura em uma linha, para o resumo e para o comentário da cifra.
    ///
    /// **A sugestão vem marcada como sugestão.** O nome erra 7 de 8 no gabarito
    /// independente; apresentá-lo sem a marca seria vender palpite como medida.
    #[must_use]
    pub fn sugestao(&self) -> String {
        if self.batidas == 0 {
            return String::new();
        }
        let alternativas = self.alternativas.join(" ou ");
        let palpite = match (&self.nome, alternativas.is_empty()) {
            // Leitura **da percussão** não é sugestão: é a relação bumbo×caixa,
            // que mede 6 de 6 no gabarito independente. Vem com a evidência e o
            // convite a registrar.
            (Some(nome), _) if self.fonte == "percussão" => {
                return format!(
                    "compasso: {nome} (relação bumbo×caixa) · barra {:.2} s — \
                     registre com {{time: {nome}}}",
                    self.compasso_s
                );
            }
            (Some(nome), false) => {
                // O nome já está entre as alternativas; repeti-lo soa como erro.
                let outras: Vec<&str> = self
                    .alternativas
                    .iter()
                    .map(String::as_str)
                    .filter(|a| *a != nome.as_str())
                    .collect();
                if outras.is_empty() {
                    format!("{nome} (sugestão)")
                } else {
                    format!("{nome} (sugestão) ou {}", outras.join(" ou "))
                }
            }
            (Some(nome), true) => format!("{nome} (sugestão)"),
            // Duas metades: a percussão **não separa** `6/8` de `4/4`, e o corpus
            // mostrou que insistir no `6/8` erra 70% das vezes. Oferece os dois e
            // diz de onde veio — a escolha é do músico.
            (None, false) if self.fonte == "percussão" => {
                format!("{alternativas}? (relação bumbo×caixa)")
            }
            (None, false) => format!("{alternativas}?"),
            // Sem nome e sem alternativa não há o que dizer: comentário que não
            // informa é ruído na cifra.
            (None, true) => return String::new(),
        };
        format!(
            "compasso: {palpite} · barra {:.2} s — confirme com {{time: …}}",
            self.compasso_s
        )
    }
}

/// Nome do compasso a partir de **quantas batidas** e **como o ciclo se dobra**.
///
/// A regra é musical, não convenção de código: `3` batidas que se dobram em
/// **três** repetem o mesmo conteúdo três vezes — `3/4`, três grupos de duas
/// subdivisões. `3` batidas que se dobram em **dois** têm duas metades espelho —
/// `6/8`, dois grupos de três. **Mesma barra de seis subdivisões, nomes
/// diferentes** — e é por isso que o nome não sai de contar subdivisões.
///
/// **O nome é sugestão, não decisão.** Medido contra o gabarito independente de
/// `David Bennett` (oito músicas com a resposta na tela): **1 acerto, 3 erros e
/// 4 sem nome**. O `5 de 6` que a medida tinha antes foi **viés de seleção** do
/// conjunto de teste. Por isso [`Leitura::alternativas`] vem **sempre**, e não
/// só quando o nome falta: a escolha é do músico em qualquer caso.
fn nome_do_compasso(batidas: u8, dobra: Dobra) -> Option<&'static str> {
    match (batidas, dobra) {
        (3, Dobra::EmTres) => Some("3/4"),
        (3, Dobra::EmDois) => Some("6/8"),
        (4, Dobra::EmDois) => Some("4/4"),
        (2, Dobra::EmDois) => Some("2/4"),
        (6, Dobra::EmDois) => Some("6/8"),
        (6, Dobra::EmTres) => Some("3/4"),
        // O 5/4 não se dobra em metades nem em terços — a leitura é ele mesmo.
        (5, _) => Some("5/4"),
        _ => None,
    }
}

/// As leituras que a mesma barra comporta — **sempre**, não só quando a dobra
/// não decide.
///
/// `3/4` e `6/8` têm a mesma barra de seis subdivisões e a mesma duração em
/// segundos; o que muda é onde o pé bate. Como o nome erra 7 de 8 no gabarito
/// independente, a alternativa não pode ser um consolo: ela é a **resposta
/// principal**, e o nome é o palpite que vem junto.
fn alternativas_de(batidas: u8) -> Vec<String> {
    match batidas {
        3 => vec!["3/4".into(), "6/8".into()],
        6 => vec!["6/8".into(), "3/4".into()],
        _ => Vec::new(),
    }
}

/// Acento por posição do compasso, medido **por instrumento**.
///
/// [`Compasso::perfil`] mistura bumbo, caixa e chimbau numa novidade espectral
/// só, e é essa média que apaga a diferença entre `3/4` e `6/8`: em `3/4` a
/// caixa cai nos tempos 2 e 3; em `6/8`, **uma vez só, no tempo 4**. Somados, os
/// dois viram "um acento a cada três tempos" e empatam — medido no gabarito de
/// domínio: contraste 0,42 nos dois. Separados, não empatam.
///
/// Cada perfil cobre **dois** compassos de `batidas_por_compasso`, porque é
/// comparando as metades que o compasso composto se revela: em `6/8` a caixa
/// está na virada da metade; em `3/4` as duas metades são iguais.
#[derive(Debug, Clone, Serialize, Default)]
pub struct PerfilBandas {
    /// Bumbo, 30–110 Hz.
    pub bumbo: Vec<f32>,
    /// Caixa, 1,5–5 kHz — **o backbeat**.
    pub caixa: Vec<f32>,
    /// Chimbau, 6,5–13 kHz — a subdivisão.
    pub chimbal: Vec<f32>,
}

impl PerfilBandas {
    /// Posição (a partir de 1) do maior acento da caixa nos dois compassos;
    /// 0 quando não há acento.
    ///
    /// **É onde cai a caixa** — o "TÁ" do tempo 4 que o músico ouve como a
    /// virada do compasso composto. Medido em `Me Derramar`: a caixa tem
    /// período de 3,095 s = **o compasso inteiro**, contra 1,55 s do pé — uma
    /// caixa por dois pés, que é a assinatura do `6/8` de banda.
    #[must_use]
    pub fn backbeat(&self) -> u8 {
        maior_posicao(&self.caixa)
    }

    fn medir(spectro: &Spectrogram, taxa: u32, batidas: &[f32], m: usize, p: usize) -> Self {
        let fps = spectro.quadros_por_segundo(taxa).max(1.0);
        let novidade = |de_hz: f32, ate_hz: f32| {
            let energia = spectro.energia_banda(taxa, de_hz, ate_hz);
            let mut saida = Vec::with_capacity(energia.len());
            let mut anterior = energia.first().copied().unwrap_or(0.0);
            for &e in &energia {
                saida.push((e - anterior).max(0.0));
                anterior = e;
            }
            // Normaliza pela média **da própria banda**. Sem isso a banda grave —
            // que tem magnitude muito maior — domina o perfil e ele sai chapado:
            // medido em nove músicas de banda (3/4, 6/8 e 4/4), 74–99% dos
            // ataques eram classificados como "graves", o que é absurdo (prato e
            // caixa existem). Normalizado, a distribuição fica 32–57% grave,
            // 21–38% médio, 13–45% agudo, estável nas nove.
            let media = saida.iter().sum::<f32>() / (saida.len().max(1) as f32);
            if media > f32::EPSILON {
                for x in &mut saida {
                    *x /= media;
                }
            }
            saida
        };
        let bumbo = novidade(30.0, 110.0);
        // A barra começa **onde o bumbo bate**, não na fase que o motor escolheu
        // para o acento: com acento em quase toda batida a fase desliza uma
        // batida (medido: o tempo 1 caía no índice 2), e aí o perfil da caixa
        // sai deslocado. O bumbo é a âncora estável — e é o que o músico conta.
        let acentos_bumbo: Vec<f32> = batidas.iter().map(|&b| acento(&bumbo, fps, b)).collect();
        let referencia = argmax(&acentos_bumbo)
            .filter(|_| acentos_bumbo.iter().copied().fold(0.0f32, f32::max) > f32::EPSILON);
        let referencia = referencia.unwrap_or(p);
        Self {
            bumbo: dobrar_em_dois_compassos(&bumbo, fps, batidas, m, referencia),
            caixa: dobrar_em_dois_compassos(
                &novidade(1_500.0, 5_000.0),
                fps,
                batidas,
                m,
                referencia,
            ),
            chimbal: dobrar_em_dois_compassos(
                &novidade(6_500.0, 13_000.0),
                fps,
                batidas,
                m,
                referencia,
            ),
        }
    }
}

/// Índice do maior valor; `None` para vetor vazio.
fn argmax(v: &[f32]) -> Option<usize> {
    let mut melhor: Option<(usize, f32)> = None;
    for (i, &x) in v.iter().enumerate() {
        if melhor.is_none_or(|(_, m)| x > m) {
            melhor = Some((i, x));
        }
    }
    melhor.map(|(i, _)| i)
}

/// Índice (a partir de 1) do maior valor; 0 para vetor vazio ou todo zerado.
fn maior_posicao(v: &[f32]) -> u8 {
    let mut melhor = (0usize, f32::MIN);
    for (i, &x) in v.iter().enumerate() {
        if x > melhor.1 {
            melhor = (i, x);
        }
    }
    if v.is_empty() || melhor.1 <= f32::EPSILON {
        0
    } else {
        (melhor.0 + 1) as u8
    }
}

/// Dobra a novidade em **dois** compassos de `m` batidas, com a fase `p` no
/// índice 0, e normaliza pela média.
///
/// Dois compassos, não um: com um só, a caixa do tempo 4 de `6/8` cai na mesma
/// posição do bumbo do tempo 1 — que é exatamente o empate que se quer desfazer.
fn dobrar_em_dois_compassos(
    novidade: &[f32],
    fps: f32,
    batidas: &[f32],
    m: usize,
    p: usize,
) -> Vec<f32> {
    if m == 0 {
        return Vec::new();
    }
    let n = 2 * m;
    let mut acc = vec![0.0f32; n];
    let mut cnt = vec![0usize; n];
    for (i, &b) in batidas.iter().enumerate() {
        // `i = p` é o tempo 1 do primeiro compasso: vai para o índice 0.
        let d = i as isize - p as isize;
        let grupo = d.div_euclid(m as isize).rem_euclid(2);
        let posicao = d.rem_euclid(m as isize);
        let idx = grupo as usize * m + posicao as usize;
        acc[idx] += acento(novidade, fps, b);
        cnt[idx] += 1;
    }
    for i in 0..n {
        if cnt[i] > 0 {
            acc[i] /= cnt[i] as f32;
        }
    }
    let media: f32 = acc.iter().sum::<f32>() / n as f32;
    if media > f32::EPSILON {
        for x in &mut acc {
            *x /= media;
        }
    }
    acc
}

/// Abaixo desta distância entre `A(T/2)` e `A(T/3)` o motor **não escolhe** a
/// dobra do ciclo.
///
/// Calibrado no material, não escolhido: no experimento em Python (envelope de
/// 11 ms) as margens foram 0,003 · 0,003 · 0,023 · 0,054 · 0,057 · 0,104, e o
/// único erro ficava abaixo de 0,05. **No motor a margem é menor** — janela de
/// 4096 com salto de 1024 suaviza o envelope — e com 0,05 ele abstém em metade
/// das dez faixas: cinco decisões, quatro certas, uma errada. O limiar não foi
/// baixado para "acertar mais": **margem fina não é evidência**, e erro com
/// margem fina seria pior que abstenção.
const MARGEM_DOBRA: f32 = 0.05;

/// Período dominante por autocorrelação, com interpolação parabólica.
/// Mesmo método usado em `percussao::periodo_dominante`, aqui aplicado à
/// novidade harmônica (croma) para calcular o lag ratio (Klapuri 2006).
fn periodo_dominante_harm(novidade: &[f32], fps: f32, min_s: f32, max_s: f32) -> f32 {
    if novidade.len() < 8 {
        return 0.0;
    }
    let min_lag = (fps * min_s).round() as usize;
    let max_lag = ((fps * max_s).round() as usize)
        .min(novidade.len() / 2)
        .max(min_lag + 2);
    if max_lag <= min_lag + 1 {
        return 0.0;
    }
    let media = novidade.iter().sum::<f32>() / novidade.len() as f32;
    let curva: Vec<f32> = novidade.iter().map(|v| v - media).collect();
    let correlacao = |lag: usize| -> f32 {
        (0..curva.len() - lag)
            .map(|i| curva[i] * curva[i + lag])
            .sum()
    };
    let mut melhor = (min_lag, f32::MIN);
    for lag in min_lag..max_lag {
        let soma = correlacao(lag);
        if soma > melhor.1 {
            melhor = (lag, soma);
        }
    }
    if melhor.1 <= f32::EPSILON {
        return 0.0;
    }
    let lag = if melhor.0 > min_lag && melhor.0 + 1 < max_lag {
        let (a, b, c) = (correlacao(melhor.0 - 1), melhor.1, correlacao(melhor.0 + 1));
        let denominador = a - 2.0 * b + c;
        if denominador.abs() > f32::EPSILON {
            (melhor.0 as f32 + 0.5 * (a - c) / denominador)
                .clamp(melhor.0 as f32 - 0.5, melhor.0 as f32 + 0.5)
        } else {
            melhor.0 as f32
        }
    } else {
        melhor.0 as f32
    };
    lag / fps
}

/// Autocorrelação do envelope de novidade no deslocamento `lag_s`, corrigida
/// pelo tamanho da janela.
///
/// A correção `n / (n - k)` não é cosmética: sem ela o valor cai sempre com o
/// lag (menos pares contribuem) e a comparação entre `T/2` e `T/3` sai viciada a
/// favor do terço. Medido no sintético: sem a correção o `6/8` era lido como
/// simples.
fn correlacao(novidade: &[f32], fps: f32, lag_s: f32) -> f32 {
    let n = novidade.len();
    let k = (lag_s * fps).round() as usize;
    if k == 0 || k >= n {
        return 0.0;
    }
    let media: f32 = novidade.iter().sum::<f32>() / n as f32;
    let var: f32 = novidade.iter().map(|&x| (x - media) * (x - media)).sum();
    if var <= f32::EPSILON {
        return 0.0;
    }
    let soma: f32 = (0..(n - k))
        .map(|i| (novidade[i] - media) * (novidade[i + k] - media))
        .sum();
    (soma / var) * (n as f32 / (n - k) as f32)
}

/// Soma a novidade numa janela em volta de um instante.
fn acento(novidade: &[f32], fps: f32, t: f32) -> f32 {
    let meia = (JANELA_ACENTO_S * fps).ceil() as usize;
    let centro = (t * fps).round() as isize;
    let inicio = (centro - meia as isize).max(0) as usize;
    let fim = ((centro + meia as isize) as usize).min(novidade.len());
    if inicio >= fim {
        return 0.0;
    }
    novidade[inicio..fim].iter().sum()
}

/// Refina **período e fase** da grade de um semínima pela própria novidade.
///
/// O lag da autocorrelação de `estimate_tempo` é um **quadro inteiro**: a
/// interpolação parabólica melhora, mas ainda erra ~0,1–0,3% do período. Numa
/// faixa de 3 min isso é 0,1–0,6 s de deriva — e a grade fixa perde a batida antes
/// do fim. Buscar o período em volta de `p0` maximizando a novidade sob a grade
/// (busca 2D período×fase, grosseira e fina) recupera ~0,01% (medido em 26
/// faixas do Harmonix, 2026-12-15).
fn refinar_grade(novidade: &[f32], fps: f32, p0: f32) -> (f32, f32) {
    if p0 <= 0.0 || novidade.is_empty() {
        return (p0, 0.0);
    }
    let duracao = novidade.len() as f32 / fps;
    let soma_grade = |per: f32, fase: f32| -> f32 {
        let mut soma = 0.0f32;
        let mut t = fase;
        while t < duracao {
            soma += acento(novidade, fps, t);
            t += per;
        }
        soma
    };
    let melhor_fase = |per: f32, passo: f32| -> (f32, f32) {
        let mut melhor = (0.0f32, f32::MIN);
        let mut fase = 0.0f32;
        while fase < per {
            let v = soma_grade(per, fase);
            if v > melhor.1 {
                melhor = (fase, v);
            }
            fase += passo;
        }
        melhor
    };
    let (fase_p0, v_p0) = melhor_fase(p0, 0.005);
    // Grosseira: ±1% em passos de 0,05%; fase a 10 ms. O ponto de partida já
    // entra com a fase fina de `p0` para a comparação de ganho ser justa.
    let mut melhor = (p0, fase_p0, v_p0);
    for i in -20..=20 {
        let per = p0 * (1.0 + i as f32 * 0.0005);
        let (fase, v) = melhor_fase(per, 0.01);
        if v > melhor.2 {
            melhor = (per, fase, v);
        }
    }
    // Fina: ±0,05% em passos de 0,005%; fase a 5 ms.
    let base = melhor.0;
    for i in -10..=10 {
        let per = base * (1.0 + i as f32 * 0.00005);
        let (fase, v) = melhor_fase(per, 0.005);
        if v > melhor.2 {
            melhor = (per, fase, v);
        }
    }
    // **Só aceita se a grade explica mais a novidade**: num áudio sem pulso (só
    // trocas de acorde, como o sintético da fixture dourada) a soma é plana e o
    // máximo cai na borda da busca (+0,9%) — aí o período do tempo fica.
    // O ganho medido no material rítmico é grande (56% no `0001_12step`),
    // enquanto num áudio sem pulso (só trocas de acorde, o sintético da
    // fixture dourada) é 1,6%: exigir 5% impede que o refinamento invente um
    // período no ruído.
    if melhor.2 <= v_p0 * 1.05 {
        (p0, fase_p0)
    } else {
        (melhor.0, melhor.1)
    }
}

/// Constrói a avaliação de um fator de oitava do tempo: refina período e fase
/// em torno de `p0 / fator` e mede acentos, croma e compassos candidatos.
fn avaliar_fator(
    novidade: &[f32],
    novidade_croma: &[f32],
    fps: f32,
    p0: f32,
    fator: f32,
) -> Option<Avaliacao> {
    let (periodo, fase) = refinar_grade(novidade, fps, p0 / fator);
    let duracao = novidade.len() as f32 / fps;
    let mut batidas = Vec::new();
    let mut t = fase;
    while t < duracao {
        batidas.push(t);
        t += periodo;
    }
    avaliar_grade(periodo, fase, batidas, novidade, novidade_croma, fps)
}

/// Um compasso candidato: (batidas por compasso, fase do tempo 1, escore,
/// acento relativo).
type Candidato = (u8, u8, f32, f32);

/// Resultado da avaliação de **uma** oitava de tempo.
#[derive(Clone)]
struct Avaliacao {
    periodo: f32,
    fase: f32,
    batidas: Vec<f32>,
    /// Acento de cada batida da grade (novidade em volta da batida).
    acentos: Vec<f32>,
    /// Novidade de croma de cada batida: quanto a harmonia mudou ali.
    harmonicos: Vec<f32>,
    combos: Vec<Candidato>,
}

/// Novidade de **croma** por quadro: quanto o conteúdo harmônico mudou.
///
/// Substitui a fronteira do trecho de acorde como âncora, e o motivo é medido:
/// o detector de acorde suaviza 0,5 s, então cada limite carrega ±0,25 s de
/// jitter — a 0,5 s de batida isso é ±50% de um tempo, e o intervalo entre trocas
/// sai em 3,52 · 4,26 · 2,43 batidas, que não são valores musicais. Agregar a
/// mudança **dobrada pela fase** tolera o jitter; encaixar cada limite, não.
fn novidade_do_croma(chroma: &crate::spectrum::Chroma) -> Vec<f32> {
    let mut saida = Vec::with_capacity(chroma.quadros.len());
    let mut anterior: Option<&[f32; 12]> = None;
    for quadro in &chroma.quadros {
        let valor = match anterior {
            None => 0.0,
            Some(anterior) => quadro
                .iter()
                .zip(anterior)
                .map(|(novo, velho)| (novo - velho).max(0.0))
                .sum(),
        };
        saida.push(valor);
        anterior = Some(quadro);
    }
    saida
}

/// Todos os candidatos `(m, p, escore, acento_relativo)` de um compasso `m`
/// na grade medida.
fn combos_do_compasso(acentos: &[f32], harmonicos: &[f32], m: u8) -> Vec<Candidato> {
    let mut combos = Vec::new();
    for p in 0..m {
        let (mut no_um, mut fora) = (0.0f32, 0.0f32);
        let (mut n_um, mut n_fora) = (0usize, 0usize);
        let (mut h_um, mut h_fora) = (0.0f32, 0.0f32);
        for (i, (&a, &h)) in acentos.iter().zip(harmonicos).enumerate() {
            if (i as u8) % m == p {
                no_um += a;
                h_um += h;
                n_um += 1;
            } else {
                fora += a;
                h_fora += h;
                n_fora += 1;
            }
        }
        if n_um == 0 || n_fora == 0 {
            continue;
        }
        let (a_p, a_o) = (no_um / n_um as f32, fora / n_fora as f32);
        let acento_rel = (a_p - a_o) / (a_p + a_o + f32::EPSILON);
        let (h_p, h_o) = (h_um / n_um as f32, h_fora / n_fora as f32);
        let croma_rel = (h_p - h_o) / (h_p + h_o + f32::EPSILON);
        combos.push((m, p, acento_rel + croma_rel, acento_rel));
    }
    combos
}

/// Avalia uma oitava de tempo: grade, âncoras harmônicas e todos os compassos.
///
/// Devolve `None` quando a oitava não sustenta grade — e aí ela simplesmente não
/// concorre, em vez de concorrer mal.
fn avaliar_grade(
    periodo: f32,
    fase: f32,
    batidas: Vec<f32>,
    novidade: &[f32],
    novidade_croma: &[f32],
    fps: f32,
) -> Option<Avaliacao> {
    if batidas.len() < 8 {
        return None;
    }
    let acentos: Vec<f32> = batidas.iter().map(|&t| acento(novidade, fps, t)).collect();
    let media: f32 = acentos.iter().sum::<f32>() / acentos.len() as f32;
    if media <= f32::EPSILON {
        return None;
    }
    // A mudança de harmonia também é medida **na batida**, e agregada: o que se
    // procura é em que posição do compasso a harmonia muda, não onde cada limite
    // caiu.
    let harmonicos: Vec<f32> = batidas
        .iter()
        .map(|&t| acento(novidade_croma, fps, t))
        .collect();
    let media_h: f32 = harmonicos.iter().sum::<f32>() / harmonicos.len() as f32;
    if media_h <= f32::EPSILON {
        return None;
    }
    let mut combos = Vec::new();
    for m in COMPASSOS {
        combos.extend(combos_do_compasso(&acentos, &harmonicos, m));
    }
    if combos.is_empty() {
        return None;
    }
    Some(Avaliacao {
        periodo,
        fase,
        batidas,
        acentos,
        harmonicos,
        combos,
    })
}

/// Aviso de **auto-consistência**: o `bpm` do tempo contra o `60/período` da grade.
///
/// São duas medidas do mesmo pulso, e elas **podem discordar** — medido em 27
/// faixas (2026-11-29): **21 (78%) discordam**, e as razões são exatamente
/// **1,5 (3/2, o composto)** e **2 (a oitava)**. Não é erro de nenhum dos dois:
/// é o **nível** — o rastreador de batida escolheu um, a grade escolheu outro.
///
/// O motor **não arbitra o nível aqui**: a evidência para isso é o bumbo e a
/// caixa (`crate::percussao`, `escore_68` contra `escore_34` — que em `Better`
/// diz 6/8 enquanto a grade diz 4/4). Enquanto a arbitragem não existir, a
/// discordância **vai escrita na `regra`**, em vez de dois tempos publicados
/// como se concordassem.
///
/// `None` quando os dois concordam (razão 1) — o caso de 6 das 27.
#[must_use]
pub fn aviso_de_consistencia(bpm: f32, periodo_s: f32) -> Option<String> {
    if bpm <= 0.0 || periodo_s <= 0.0 {
        return None;
    }
    let grade = 60.0 / periodo_s;
    let razao = bpm / grade;
    if (razao - 1.0).abs() < 0.03 {
        return None;
    }
    // Níveis que explicam a diferença: o mesmo pulso em outra subdivisão. `1,5`
    // e `2/3` são a leitura composta (três no tempo de dois); `4/3` é o três
    // contra quatro.
    const NIVEIS: [(&str, f32); 8] = [
        ("a oitava", 2.0),
        ("a oitava", 0.5),
        ("o ternário", 3.0),
        ("o ternário", 1.0 / 3.0),
        ("quatro subdivisões", 4.0),
        ("o composto (3/2)", 1.5),
        ("o composto (2/3)", 2.0 / 3.0),
        ("três contra quatro (4/3)", 4.0 / 3.0),
    ];
    let nivel = NIVEIS
        .iter()
        .find(|(_, v)| (razao - v).abs() / v < 0.06)
        .map(|(nome, _)| *nome);
    Some(match nivel {
        Some(nome) => format!(
            " · AVISO: `tempo.bpm` {bpm:.1} e a grade {grade:.1} dão razão {razao:.2} — \
             o mesmo pulso em {nome}; a grade é que manda na barra"
        ),
        None => format!(
            " · AVISO: `tempo.bpm` {bpm:.1} e a grade {grade:.1} dão razão {razao:.2} — \
             não é nível conhecido: leia os dois com desconfiança"
        ),
    })
}

impl Compasso {
    /// A grade desta leitura é **confiável o bastante para desenhar barras**?
    ///
    /// Barra no nível errado é **pior que barra nenhuma**: o músico conta e canta
    /// errado. A regra é a mesma disciplina do `time` ([`crate::sheet`]) — o motor
    /// só afirma o que tem evidência:
    ///
    /// 1. **decidiu** (`batidas_por_compasso > 0` — indeterminado não é grade);
    /// 2. **não é frágil** (`margem >= MARGEM_MINIMA`);
    /// 3. **o tempo e a grade concordam** (`aviso_de_nivel` ausente);
    /// 4. **a métrica é estável** (`metrica_instavel` falso) — compassos
    ///    alternados não ganham uma grade única (A.3).
    ///
    /// A partir do A.2 (2026-12-15), a barra é medida no **semínima refinado**
    /// (`60/tempo.bpm`, ajustado pela novidade), então o aviso de nível deixou de
    /// disparar no caminho normal e o sintético 4/4 a 120 BPM **passa** aqui. A
    /// terceira condição fica para leituras legadas/forçadas que ainda carreguem
    /// `aviso_de_nivel`.
    #[must_use]
    pub fn grade_confiavel(&self) -> bool {
        if self.forcado {
            // O usuário indicou: a grade é dele (só precisa existir).
            return self.batidas_por_compasso > 0 && self.compasso_s > 0.0;
        }
        if let Some(concordancia) = self.concordancia {
            // Dois tempos serve a 2/4 e a 6/8 sentido em dois: o músico escolhe.
            return matches!(self.batidas_por_compasso, 3 | 4 | 6)
                && concordancia >= crate::batidas::CONCORDANCIA_MINIMA;
        }
        self.batidas_por_compasso > 0
            && self.margem >= MARGEM_MINIMA
            && self.aviso_de_nivel.is_none()
            && !self.metrica_instavel
    }
}

impl Compasso {
    /// O tempo 1 veio do rastreador treinado, com os compassos de acordo.
    #[must_use]
    pub fn tempo_um_ouvido(&self) -> bool {
        self.concordancia
            .is_some_and(|c| c >= crate::batidas::CONCORDANCIA_MINIMA)
    }

    /// Troca a decisão pela do rastreador treinado (ADR-0075). O perfil e as
    /// bandas medidos pelo DSP ficam como evidência.
    pub fn adotar_rastreio(&mut self, medida: &crate::batidas::Medida) {
        let m = medida.batidas_por_compasso;
        self.batidas_por_compasso = m;
        self.periodo_s = medida.periodo_s;
        self.compasso_s = medida.periodo_s * f32::from(m);
        self.inicio_s = medida.inicio_s();
        self.tempos_s.clone_from(&medida.tempos_s);
        self.entrada_no_tempo = medida.entrada_no_tempo;
        self.confianca = medida.concordancia;
        self.margem = medida.margem;
        self.metrica_instavel = false;
        self.concordancia = Some(medida.concordancia);
        self.aviso_de_nivel = None;
        self.nivel_ambiguo = None;
        self.nivel_ambiguo_batidas = None;
        self.regra = format!(
            "rastreador treinado: {:.0}% dos compassos com {m} tempos",
            100.0 * medida.concordancia
        );
        let nome = match m {
            3 => Some("3/4"),
            4 => Some("4/4"),
            6 => Some("6/8"),
            _ => None,
        };
        self.leitura.batidas = m;
        self.leitura.compasso_s = self.compasso_s;
        self.leitura.nome = nome.filter(|_| self.grade_confiavel()).map(str::to_owned);
        self.leitura.alternativas = alternativas_de(m);
        self.leitura.fonte = "rastreador".to_owned();
        self.leitura.regra.clone_from(&self.regra);
    }
}

/// Maior escore de um compasso de `m` batidas na grade medida — usado para
/// avaliar o **6** como rival de nível (6|4 lido como 3) sem torná-lo candidato
/// a vencer: incluí-lo na seleção crua trocava 4/4 por 6/4 em três faixas do
/// Harmonix (medido em 2026-12-15).
fn melhor_escore_do_m(acentos: &[f32], harmonicos: &[f32], m: u8) -> Option<f32> {
    combos_do_compasso(acentos, harmonicos, m)
        .iter()
        .map(|(_, _, e, _)| *e)
        .reduce(f32::max)
}

/// Fração das batidas da grade com ataque (`acento > 0,2 × máximo`). Grade que
/// deixa a maioria das batidas vazia é subdivisão, não pulso.
fn com_ataque_grid(a: &Avaliacao) -> f32 {
    cobertura_ataque(&a.acentos)
}

/// Fração dos acentos da grade acima de 20% do máximo. Ver [`com_ataque_grid`].
fn cobertura_ataque(acentos: &[f32]) -> f32 {
    let max = acentos.iter().copied().fold(0.0f32, f32::max);
    if max <= f32::EPSILON || acentos.is_empty() {
        return 0.0;
    }
    acentos.iter().filter(|&&x| x > 0.2 * max).count() as f32 / acentos.len() as f32
}

/// Mede se o compasso/fase vencedores se sustentam ao longo da música.
///
/// Divide a grade de batidas em blocos de **8 compassos**; em cada bloco
/// recalcula o melhor compasso e compara com o global. Um bloco só é
/// **discordante** quando outro compasso vence com evidência forte
/// (`>= 0,15` e mais de `0,15` acima do escore global do bloco) — flutuação
/// fraca de leitura frágil não vira "métrica instável". Se pelo menos **um
/// terço** dos blocos (e ao menos 2) discorda, a música não tem um metro único:
/// é o caso dos **alternados** (mudança de fórmula dentro da música; uma grade
/// única mentiria). Medido em 2026-12-15: *Our Film* (alternado) dá 19/40
/// blocos; os 3/4/4/4 regulares do Harmonix ficam em ≤ 5/64.
fn estabilidade_metrica(
    acentos: &[f32],
    harmonicos: &[f32],
    melhor_m: u8,
    melhor_p: u8,
) -> (bool, usize, usize) {
    let m = usize::from(melhor_m);
    if m == 0 || acentos.len() < 4 * m {
        return (false, 0, 0);
    }
    let bloco = 8 * m;
    let n_blocos = acentos.len() / bloco;
    if n_blocos < 2 {
        return (false, 0, 0);
    }
    let mut discordantes = 0usize;
    for i in 0..n_blocos {
        let inicio = i * bloco;
        let a = &acentos[inicio..inicio + bloco];
        let h = &harmonicos[inicio..inicio + bloco];
        let global = combos_do_compasso(a, h, melhor_m)
            .into_iter()
            .find(|(_, p, _, _)| *p == melhor_p)
            .map_or(f32::NEG_INFINITY, |(_, _, e, _)| e);
        let mut local = (0u8, 0u8, f32::NEG_INFINITY);
        for mm in COMPASSOS {
            // Um trecho lido em dois não discorda do quatro: é a metade dele.
            if melhor_m == 4 && mm == 2 {
                continue;
            }
            for (_, p, e, _) in combos_do_compasso(a, h, mm) {
                if e > local.2 {
                    local = (mm, p, e);
                }
            }
        }
        if local.0 != melhor_m && local.2 >= 0.15 && local.2 > global + 0.15 {
            discordantes += 1;
        }
    }
    (
        discordantes >= 2 && discordantes * 3 >= n_blocos,
        discordantes,
        n_blocos,
    )
}

/// Mede o compasso e o tempo 1.
///
/// Devolve indeterminado (sem inventar) quando não há batida, quando a margem é
/// pequena ou quando não há troca de acorde para ancorar.
#[must_use]
pub fn analisar(spectro: &Spectrogram, taxa: u32, tempo: &Tempo) -> Compasso {
    let indeterminado = |regra: String, periodo: f32| Compasso {
        batidas_por_compasso: 0,
        inicio_s: 0.0,
        periodo_s: periodo,
        compasso_s: 0.0,
        confianca: 0.0,
        margem: 0.0,
        metrica_instavel: false,
        concordancia: None,
        tempos_s: Vec::new(),
        entrada_no_tempo: 0,
        perfil: Vec::new(),
        perfil_harmonico: Vec::new(),
        correlacao_meio: 0.0,
        correlacao_terco: 0.0,
        margem_dobra: 0.0,
        dobra: Dobra::Indeterminada,
        leitura: Leitura::default(),
        bandas: PerfilBandas::default(),
        regra,
        aviso_de_nivel: None,
        nivel_ambiguo: None,
        nivel_ambiguo_batidas: None,
        forcado: false,
    };
    if tempo.bpm <= 0.0 || tempo.batidas_s.is_empty() {
        return indeterminado("indeterminado: sem batida estimada".into(), 0.0);
    }
    let novidade = spectro.novidade();
    // A âncora harmônica é medida **no croma**, não na fronteira do trecho de
    // acorde: o detector de acorde suaviza 0,5 s e o limite carrega jitter maior
    // que a tolerância. Isso também torna o compasso independente do detector de
    // acorde — sem circularidade entre os dois.
    let novidade_croma = novidade_do_croma(&spectro.chroma(taxa));
    let fps = spectro.quadros_por_segundo(taxa).max(1.0);
    if novidade.len() < 8 {
        return indeterminado("indeterminado: áudio curto demais para grade".into(), 0.0);
    }
    // O compasso é medido no **semínima**, não no fator de tactus: o fator
    // 2 / 0,5 / 2/3 é onde o pé bate, não a unidade da barra. O período do
    // semínima é refinado pela própria novidade (a autocorrelação erra ~0,2% e a
    // grade fixa deriva mais de 70 ms ao longo de uma faixa), e a barra é
    // decidida na grade refinada.
    let p0 = 60.0 / tempo.bpm;
    let mut vencedor = match avaliar_fator(&novidade, &novidade_croma, fps, p0, 1.0) {
        Some(a) => a,
        None => {
            return indeterminado(
                "indeterminado: o semínima não sustenta grade e âncora".into(),
                p0,
            );
        }
    };
    let mut oitava_arbitrada = false;
    // Se a grade do tempo é uma **subdivisão** (a maioria das batidas cai em
    // intervalo vazio: cobertura de ataque < 65% da grade uma oitava mais
    // grossa), a unidade é a grade mais grossa — ex.: 5/4 com o tempo declarado
    // no dobro (240) tem p0 = 0,25 s contra o pulso real de 0,5 s.
    if let Some(coarser) = avaliar_fator(&novidade, &novidade_croma, fps, p0, 0.5) {
        let ca_base = com_ataque_grid(&vencedor);
        let ca_coarser = com_ataque_grid(&coarser);
        if ca_coarser > f32::EPSILON && ca_base < 0.65 * ca_coarser {
            vencedor = coarser;
            oitava_arbitrada = true;
        }
    }
    let mut melhor = match vencedor
        .combos
        .iter()
        .max_by(|x, y| x.2.partial_cmp(&y.2).unwrap_or(std::cmp::Ordering::Equal))
    {
        Some(c) => *c,
        None => {
            return indeterminado(
                "indeterminado: o semínima não sustenta grade e âncora".into(),
                p0,
            );
        }
    };
    // O **5/4** é candidato a falso positivo em qualquer padrão largo (o 7 já
    // foi excluído por isso): ele só vence se superar o melhor **outro**
    // compasso por `MARGEM_MINIMA`; abaixo disso sai da disputa em vez de
    // deslocar um 4/4 frágil. Medido em 2026-12-15: o sintético de harmonia da
    // fixture dourada lia 5 (margem 0,050) e o `0711` do Harmonix lia 5 (margem
    // 0,002); o 5/4 de harmonia do teste lê 5 com margem 0,152 e fica.
    if melhor.0 == 5 {
        let melhor_sem5 = vencedor
            .combos
            .iter()
            .filter(|(m, _, _, _)| *m != 5)
            .max_by(|x, y| x.2.partial_cmp(&y.2).unwrap_or(std::cmp::Ordering::Equal))
            .copied();
        if let Some(alt) = melhor_sem5 {
            if melhor.2 - alt.2 < MARGEM_MINIMA {
                vencedor.combos.retain(|(m, _, _, _)| *m != 5);
                melhor = alt;
            }
        }
    }
    // **Arbitragem de oitava do ternário (3/4 × 6/8) e do cinco (5/4).** Quando
    // a leitura é de 3 ou 5 tempos, a unidade pode estar na oitava (o
    // `tempo.bpm` do `0067` é a metade do semínima; o do `0362` 6/8 é a
    // colcheia, e o semínima é o dobro; o 5/4 de piano solo também pode cair
    // numa oitava do tempo). Testa as três oitavas (metade, igual, dobro) com o
    // mesmo compasso e a barra na faixa plausível (e cuja grade não deixe as
    // batidas vazias: ≥75% da cobertura de ataque do melhor): fica a que explica
    // mais (contraste), **mas se uma barra menor empata dentro de
    // `MARGEM_MINIMA`, fica a menor** — ler 3/4 como um compasso de 6/4 (dois de
    // 3/4) é hypercompasso, não compasso.
    if matches!(melhor.0, 3 | 5) {
        let alvo = melhor.0;
        let mut candidatos: Vec<(f32, Avaliacao, Candidato)> = Vec::new();
        for fator in [1.0f32, 2.0, 0.5] {
            if let Some(a) = avaliar_fator(&novidade, &novidade_croma, fps, p0, fator) {
                let barra = f32::from(alvo) * a.periodo;
                if !(crate::percussao::BARRA_MIN_S..=crate::percussao::BARRA_MAX_S).contains(&barra)
                {
                    continue;
                }
                if let Some(c) = a
                    .combos
                    .iter()
                    .filter(|(m, _, _, _)| *m == alvo)
                    .max_by(|x, y| x.2.partial_cmp(&y.2).unwrap_or(std::cmp::Ordering::Equal))
                    .copied()
                {
                    candidatos.push((barra, a, c));
                }
            }
        }
        if !candidatos.is_empty() {
            // Uma subdivisão que deixa batidas vazias (ex.: o grid de 0,25 s no
            // 5/4 sintético de 0,5 s tem 49,5% de ataque contra 100% do pulso)
            // não pode ganhar por "barra menor": só concorre quem mantém pelo
            // menos 75% da cobertura de ataque do melhor candidato.
            let melhor_ca = candidatos
                .iter()
                .map(|(_, a, _)| com_ataque_grid(a))
                .fold(0.0f32, f32::max);
            if melhor_ca > f32::EPSILON {
                candidatos.retain(|(_, a, _)| com_ataque_grid(a) >= 0.75 * melhor_ca);
            }
        }
        if !candidatos.is_empty() {
            candidatos.sort_by(|a, b| {
                b.2.2
                    .partial_cmp(&a.2.2)
                    .unwrap_or(std::cmp::Ordering::Equal)
            });
            let melhor_escore = candidatos[0].2.2;
            let mut escolhido = 0usize;
            for (i, (barra, _, c)) in candidatos.iter().enumerate().skip(1) {
                if c.2 >= melhor_escore - MARGEM_MINIMA && *barra < candidatos[escolhido].0 {
                    escolhido = i;
                }
            }
            let (_, avaliacao, combo) = candidatos.swap_remove(escolhido);
            if (avaliacao.periodo - vencedor.periodo).abs() > 0.05 * vencedor.periodo {
                oitava_arbitrada = true;
            }
            vencedor = avaliacao;
            melhor = combo;
        }
    }
    // **2 tempos vira 4.** `2/4` e `4/4` marcam os mesmos tempos 1, e no
    // repertório do app a canção é escrita em quatro (dono, 2026-12-28: seis
    // de seis; o motor lia `2/4` em três). Fica a fase de quatro que mantém os
    // tempos 1 lidos em dois; quem toca em `2/4` escolhe no seletor. O dois
    // sai da disputa: não é rival do quatro, é a metade dele.
    if melhor.0 == 2 {
        let em_quatro = vencedor
            .combos
            .iter()
            .filter(|(m, p, _, _)| *m == 4 && p % 2 == melhor.1 % 2)
            .max_by(|x, y| x.2.partial_cmp(&y.2).unwrap_or(std::cmp::Ordering::Equal))
            .copied();
        if let Some(c) = em_quatro {
            vencedor.combos.retain(|(m, _, _, _)| *m != 2);
            melhor = c;
        }
    }
    let (melhor_m, melhor_p, escore, acento_rel) = melhor;
    // A margem é contra o melhor de **outro** compasso na mesma grade medida:
    // escolher entre fases do mesmo compasso não decide a barra, decide onde ela
    // começa. (A barra é medida no semínima refinado; as oitavas/divisões do
    // tempo eram da etapa antiga de tactus e não competem mais aqui.)
    let mut rival = f32::NEG_INFINITY;
    let mut rival_m = 0u8;
    for &(m, _, e, _) in &vencedor.combos {
        if m != melhor_m && e > rival {
            rival = e;
            rival_m = m;
        }
    }
    let margem = if rival.is_finite() {
        escore - rival
    } else {
        // Sem rival não há margem a medir: só uma leitura caberia na grade.
        1.0
    };
    // O limiar de margem **não existe nos dados**: a distribuição decai
    // monotonicamente, sem vale onde cortar (medido em 263 músicas). Por isso o
    // motor **não abstém por margem** — devolve a melhor leitura com a margem e
    // diz quando ela é frágil, como faz o centro tonal. Abster fica reservado ao
    // que é estrutural: sem batida, sem âncora de acorde, sem grade.
    let fragil = margem < MARGEM_MINIMA;
    // Alternativas por compasso, para a leitura frágil dizer **com o que** ela
    // empata. Um número de compasso sozinho não conta a ambiguidade.
    let mut por_compasso: Vec<(u8, f32)> = Vec::new();
    for m in COMPASSOS {
        let melhor_m_escore = vencedor
            .combos
            .iter()
            .filter(|(mm, _, _, _)| *mm == m)
            .map(|(_, _, e, _)| *e)
            .fold(f32::NEG_INFINITY, f32::max);
        if melhor_m_escore.is_finite() {
            por_compasso.push((m, melhor_m_escore));
        }
    }
    // O 6 entra como **rival de nível** (6|4 lido como 3 deve declarar
    // `nivel_ambiguo`), mas não como candidato a vencer — ver `melhor_escore_do_m`.
    if let Some(e6) = melhor_escore_do_m(&vencedor.acentos, &vencedor.harmonicos, 6) {
        por_compasso.push((6, e6));
    }
    por_compasso.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap_or(std::cmp::Ordering::Equal));
    let alternativas: Vec<String> = por_compasso
        .iter()
        .take(3)
        .map(|(m, e)| format!("{m} ({e:.3})"))
        .collect();
    // Perfil de acento por posição do compasso, relativo à média. É a evidência
    // da decisão: em compasso composto há **dois** acentos por compasso.
    let m_usize = usize::from(melhor_m);
    let p_usize = usize::from(melhor_p);
    let mut perfil = vec![0.0f32; m_usize];
    let mut perfil_h = vec![0.0f32; m_usize];
    let mut contagem = vec![0usize; m_usize];
    for i in 0..vencedor.acentos.len() {
        let posicao = (i + m_usize - p_usize) % m_usize;
        perfil[posicao] += vencedor.acentos[i];
        perfil_h[posicao] += vencedor.harmonicos[i];
        contagem[posicao] += 1;
    }
    for i in 0..m_usize {
        if contagem[i] > 0 {
            perfil[i] /= contagem[i] as f32;
            perfil_h[i] /= contagem[i] as f32;
        }
    }
    for v in [&mut perfil, &mut perfil_h] {
        let media: f32 = v.iter().sum::<f32>() / v.len() as f32;
        if media > f32::EPSILON {
            for x in v.iter_mut() {
                *x /= media;
            }
        }
    }
    // O tempo 1 do primeiro compasso **com música**. E onde a música entra: o
    // primeiro som pode cair no tempo 3 ou 4 de um compasso **fantasma**, cujo
    // tempo 1 ninguém tocou — a banda entra no tempo 1 do compasso seguinte.
    let (fase, periodo) = (vencedor.fase, vencedor.periodo);
    // A **dobra do ciclo**: em quantas partes o envelope de novidade se repete
    // dentro do compasso medido. Em `3/4` os três tempos repetem o mesmo
    // conteúdo e o envelope casa deslocado de `T/3`; em `6/8` as metades são
    // espelho e ele casa deslocado de `T/2`. É a medida que separa os dois sem
    // depender de limiar de acento — e ela é publicada com a margem, porque
    // margem fina não é evidência.
    let compasso_s = periodo * f32::from(melhor_m);
    let correlacao_meio = correlacao(&novidade, fps, compasso_s * 0.5);
    let correlacao_terco = correlacao(&novidade, fps, compasso_s / 3.0);
    // **Lag ratio** — razão entre o período harmônico (mudanças de acorde) e
    // o período da percussão (tactus). Klapuri 2006: a autocorrelação da
    // novidade do croma revela a escala do compasso; dividida pelo período
    // do tactus (60/BPM), a razão indica: ~2 → 6/8, ~3 → 3/4, ~4 → 4/4.
    // Usamos a mesma `periodo_dominante` que o `percussao::medir` usa para
    // o bumbo, mas sobre a novidade harmônica em vez da percussiva.
    let periodo_percussao_s = if tempo.bpm > 0.0 {
        60.0 / tempo.bpm
    } else {
        0.0
    };
    let lag_ratio = if periodo_percussao_s > 0.0 {
        let harm_periodo = periodo_dominante_harm(&novidade_croma, fps, 0.5, 10.0);
        if harm_periodo > 0.0 {
            harm_periodo / periodo_percussao_s
        } else {
            0.0
        }
    } else {
        0.0
    };
    // **P2 — Posições harmônicas**: onde os picos de mudança de acorde caem
    // no compasso. O 1º pico indica o downbeat; o 2º pico, quando forte
    // (razao ≥ 0.5), indica o meio do compasso em 4/4 (posição 3) ou a
    // segunda batida grande em 6/8 (posição 4 de 6).
    let (pos_harm_primaria, pos_harm_secundaria, razao_harm_secundaria) = {
        let ph = &perfil_h;
        let m = melhor_m as usize;
        if m >= 2 && ph.len() >= m {
            let (mut p1, mut v1) = (0usize, f32::MIN);
            let (mut p2, mut v2) = (0usize, f32::MIN);
            for (i, &v) in ph[..m].iter().enumerate() {
                if v > v1 {
                    p2 = p1;
                    v2 = v1;
                    p1 = i;
                    v1 = v;
                } else if v > v2 {
                    p2 = i;
                    v2 = v;
                }
            }
            let razao = if v1 > f32::EPSILON { v2 / v1 } else { 0.0 };
            (
                p1 as u8 + 1,
                if razao >= 0.5 { p2 as u8 + 1 } else { 0 },
                razao,
            )
        } else {
            (0, 0, 0.0)
        }
    };
    let margem_dobra = (correlacao_meio - correlacao_terco).abs();
    let dobra = if margem_dobra < MARGEM_DOBRA {
        Dobra::Indeterminada
    } else if correlacao_meio > correlacao_terco {
        Dobra::EmDois
    } else {
        Dobra::EmTres
    };
    let primeiro_ataque = tempo.batidas_s.first().copied().unwrap_or(fase);
    let k = ((primeiro_ataque - fase) / periodo).floor();
    let pos = (k as isize - isize::from(melhor_p)).rem_euclid(isize::from(melhor_m));
    let entrada = (pos + 1) as u8;
    let tempo1 = fase + (k - pos as f32) * periodo;
    let inicio = if tempo1 >= 0.0 {
        tempo1
    } else {
        // O compasso fantasma começa **antes do áudio**: a introdução foi
        // cortada. O tempo 1 que existe é o do compasso seguinte.
        vencedor
            .batidas
            .iter()
            .enumerate()
            .filter(|(i, _)| (i % usize::from(melhor_m)) == usize::from(melhor_p))
            .map(|(_, &b)| b)
            .find(|&b| b >= primeiro_ataque)
            .unwrap_or(fase)
    };
    let (metrica_instavel, blocos_discordantes, blocos_total) =
        estabilidade_metrica(&vencedor.acentos, &vencedor.harmonicos, melhor_m, melhor_p);
    let aviso = if oitava_arbitrada {
        None
    } else {
        aviso_de_consistencia(tempo.bpm, periodo)
    };
    let ambiguidade = ambiguidade_de_nivel(melhor_m, escore, &por_compasso);
    let nivel_ambiguo_batidas = ambiguidade.map(|(m, _)| m);
    let nivel_ambiguo = ambiguidade.map(|(m, diferenca)| {
        format!(
            "barra {melhor_m}, mas {m} batidas ficam a {diferenca:.3} de escore \
             — nível métrico ambíguo (a mudança de harmonia não separa os dois)"
        )
    });
    let aviso_na_regra = aviso.clone().unwrap_or_default();
    Compasso {
        batidas_por_compasso: melhor_m,
        inicio_s: inicio,
        periodo_s: periodo,
        compasso_s: periodo * f32::from(melhor_m),
        confianca: acento_rel,
        margem,
        metrica_instavel,
        concordancia: None,
        tempos_s: Vec::new(),
        entrada_no_tempo: entrada,
        perfil,
        perfil_harmonico: perfil_h,
        correlacao_meio,
        correlacao_terco,
        margem_dobra,
        dobra,
        forcado: false,
        leitura: {
            let nome = nome_do_compasso(melhor_m, dobra);
            // **P3 — Janela de 6 subdivisões**: energia percussiva em cada
            // uma das 6 posições da barra, alinhada pela **fase do tempo 1**
            // (inicio_s). Revela se a subdivisão é em pares (4/4: oitos
            // pares), trios (6/8: grupos de 3) ou pares ternários (3/4).
            // A fase é essencial: sem ela, a posição 0 pode cair sobre
            // o contratempo em vez do downbeat (medido em Ousado Amor).
            let subdivisao_6 = {
                let passo = compasso_s / 6.0;
                let mut acc = [0.0f32; 6];
                let mut cnt = [0usize; 6];
                if passo > 0.0 {
                    // Alinha pela fase do compasso (tempo 1).
                    let fase = inicio;
                    for &b in &vencedor.batidas {
                        let offset = b - fase;
                        if offset >= 0.0 {
                            let idx = ((offset % compasso_s) / passo) as usize;
                            if idx < 6 {
                                acc[idx] += acento(&novidade, fps, b);
                                cnt[idx] += 1;
                            }
                        }
                    }
                }
                for i in 0..6 {
                    if cnt[i] > 0 {
                        acc[i] /= cnt[i] as f32;
                    }
                }
                let media = acc.iter().sum::<f32>() / 6.0;
                if media > f32::EPSILON {
                    for a in &mut acc {
                        *a /= media;
                    }
                }
                acc
            };
            Leitura {
                batidas: melhor_m,
                compasso_s,
                dobra,
                margem_dobra,
                lag_ratio,
                pos_harm_primaria,
                pos_harm_secundaria,
                razao_harm_secundaria,
                subdivisao_6,
                nome: nome.map(str::to_owned),
                alternativas: alternativas_de(melhor_m),
                fonte: "envelope".to_owned(),
                regra: format!(
                    "dobra do envelope: contraste A(T/2) {correlacao_meio:.3} contra A(T/3) {correlacao_terco:.3}"
                ),
            }
        },
        bandas: PerfilBandas::medir(spectro, taxa, &vencedor.batidas, m_usize, p_usize),
        regra: format!(
            "{melhor_m} batidas por compasso: acento do tempo 1 {acento_rel:+.3} acima da média, \
             mudança de harmonia concentrada no tempo 1, margem {margem:.3} contra {rival_m} \
             batidas{}{}; a música entra no tempo {entrada}{}{aviso_na_regra}{}{}",
            if fragil { " — leitura frágil" } else { "" },
            if fragil {
                format!("; alternativas: {}", alternativas.join(", "))
            } else {
                String::new()
            },
            if entrada == 1 {
                ""
            } else {
                " — compasso fantasma, o tempo 1 do primeiro não foi tocado"
            },
            if oitava_arbitrada {
                format!(
                    "; unidade do compasso arbitrada entre oitavas: período {:.3} s",
                    periodo
                )
            } else {
                String::new()
            },
            if metrica_instavel {
                format!(
                    "; MÉTRICA INSTÁVEL: {blocos_discordantes}/{blocos_total} blocos de 8 \
                     compassos com evidência forte de outro compasso (alternância ou leitura \
                     errada) — sem grade única"
                )
            } else {
                String::new()
            }
        ),
        aviso_de_nivel: aviso,
        nivel_ambiguo,
        nivel_ambiguo_batidas,
    }
}

/// Diz quando o **dobro** (ou o triplo) da barra explica os acentos quase tão
/// bem quanto a barra escolhida.
///
/// Não muda a decisão — o áudio não separa 2 de 4 (a mudança de harmonia a cada
/// dois tempos descreve as duas). O que ele faz é **tornar a ambiguidade
/// visível**, para a camada de cima dizer "2 ou 4" em vez de fingir certeza.
fn ambiguidade_de_nivel(
    melhor_m: u8,
    escore: f32,
    por_compasso: &[(u8, f32)],
) -> Option<(u8, f32)> {
    if melhor_m == 0 {
        return None;
    }
    for fator in [2u8, 3u8] {
        let alvo = melhor_m.saturating_mul(fator);
        if let Some((_, rival)) = por_compasso.iter().find(|(m, _)| *m == alvo) {
            let diferenca = escore - rival;
            if diferenca <= MARGEM_MINIMA {
                return Some((alvo, diferenca));
            }
        }
    }
    None
}

/// Uma janela medida pelo [`medir_por_janela`]: o compasso **local** e o
/// período local, com a margem contra o melhor outro compasso naquela janela.
///
/// Existe porque uma gravação ao vivo de solo pode ter **tempo variável**
/// (rubato/empurrão de seção): a grade global fixa de `analisar` deriva e o
/// resultado global sai frágil, enquanto janelas curtas ainda mostram o metro
/// local. É um **medidor de diagnóstico** — não substitui `analisar` (a grade
/// publicada continua sendo uma só, e o caso real do *Take Five* medido em
/// 2026-12-16 mostrou 5/4 predominante em janelas com tempo de 157–182 BPM).
#[derive(Debug, Clone, Serialize)]
pub struct LeituraJanela {
    /// Início da janela, em segundos.
    pub inicio_s: f32,
    /// Fim da janela, em segundos.
    pub fim_s: f32,
    /// Andamento local (semínimas por minuto) do período vencedor.
    pub bpm: f32,
    /// Período local da batida, em segundos.
    pub periodo_s: f32,
    /// Compasso local vencedor (batidas por compasso).
    pub batidas_por_compasso: u8,
    /// Margem local contra o melhor outro compasso na mesma grade.
    pub margem: f32,
    /// Escore local vencedor (acento relativo + croma relativo).
    pub escore: f32,
    /// Batidas por compasso pela **razão de periodicidade da banda grave**
    /// (30–200 Hz): pulso × barra. É uma evidência independente do combo de
    /// acentos/harmonia; `None` quando os picos não passam do piso.
    pub batidas_por_razao: Option<u8>,
    /// Razão barra ÷ pulso da banda grave (ex.: ~5,0 para 5/4).
    pub razao_banda: Option<f32>,
    /// Período do pulso na banda grave, em segundos.
    pub pulso_banda_s: Option<f32>,
    /// Período da barra na banda grave, em segundos.
    pub barra_banda_s: Option<f32>,
}

/// Fluxo espectral positivo na banda `de_hz..=ate_hz`, em log-magnitude.
///
/// A banda **grave (30–200 Hz)** é onde o acompanhamento/baixo de um solo
/// marca pulso e barra sem a figuração aguda da mão direita dominar. Medido
/// no *Take Five* real (2026-12-16): o fluxo de banda larga oscila entre
/// 0,28–0,38 s de pulso e perde a barra; o fluxo grave dá pulso ~0,36 s e barra
/// ~1,8 s em quase todas as janelas (razão ~5).
fn fluxo_espectral_banda_log(
    spectro: &Spectrogram,
    taxa: u32,
    de_hz: f32,
    ate_hz: f32,
) -> Vec<f32> {
    let bins = spectro.quadros.first().map_or(0, Vec::len);
    if bins == 0 || spectro.quadros.is_empty() || taxa == 0 {
        return Vec::new();
    }
    let hz_por_bin = taxa as f32 / spectro.janela as f32;
    if hz_por_bin <= 0.0 {
        return Vec::new();
    }
    let inicio = ((de_hz / hz_por_bin).ceil() as usize).min(bins - 1);
    let fim = ((ate_hz / hz_por_bin).floor() as usize).min(bins - 1);
    if inicio > fim {
        return Vec::new();
    }
    let mut anterior = vec![0.0f32; fim - inicio + 1];
    let mut saida = Vec::with_capacity(spectro.quadros.len());
    for mags in &spectro.quadros {
        let mut soma = 0.0f32;
        for (j, i) in (inicio..=fim).enumerate() {
            let valor = (1.0 + 10.0 * mags.get(i).copied().unwrap_or(0.0)).ln();
            soma += (valor - anterior[j]).max(0.0);
            anterior[j] = valor;
        }
        saida.push(soma);
    }
    saida
}

/// Suaviza um envelope com `[0,25 · 0,5 · 0,25]` (borda preservada).
fn suavizar_envelope(env: &[f32]) -> Vec<f32> {
    if env.len() < 3 {
        return env.to_vec();
    }
    let mut saida = env.to_vec();
    for i in 1..env.len() - 1 {
        saida[i] = 0.25 * env[i - 1] + 0.5 * env[i] + 0.25 * env[i + 1];
    }
    saida
}

/// Pico da autocorrelação normalizada de um envelope na faixa `lo..=hi`
/// segundos, com interpolação parabólica do lag. Devolve `(período_s, valor)`.
fn pico_autocorrelacao(env: &[f32], fps: f32, lo: f32, hi: f32) -> Option<(f32, f32)> {
    if env.len() < 16 || fps <= 0.0 || lo <= 0.0 || hi < lo {
        return None;
    }
    let media: f32 = env.iter().sum::<f32>() / env.len() as f32;
    let var: f32 = env.iter().map(|v| (v - media) * (v - media)).sum();
    if var <= f32::EPSILON {
        return None;
    }
    let min_lag = ((lo * fps).floor() as usize).max(1);
    let max_lag = ((hi * fps).ceil() as usize).min(env.len() / 2);
    if max_lag <= min_lag {
        return None;
    }
    let valor = |lag: usize| -> f32 {
        let n = env.len() - lag;
        let soma: f32 = (0..n)
            .map(|i| (env[i] - media) * (env[i + lag] - media))
            .sum();
        (soma / n as f32) / (var / env.len() as f32)
    };
    let mut melhor = (min_lag, f32::MIN);
    for lag in min_lag..=max_lag {
        let v = valor(lag);
        if v > melhor.1 {
            melhor = (lag, v);
        }
    }
    if melhor.1 <= f32::EPSILON {
        return None;
    }
    let lag = if melhor.0 > min_lag && melhor.0 < max_lag {
        let (a, b, c) = (valor(melhor.0 - 1), melhor.1, valor(melhor.0 + 1));
        let den = a - 2.0 * b + c;
        if den.abs() > f32::EPSILON {
            (melhor.0 as f32 + 0.5 * (a - c) / den)
                .clamp(melhor.0 as f32 - 0.5, melhor.0 as f32 + 0.5)
        } else {
            melhor.0 as f32
        }
    } else {
        melhor.0 as f32
    };
    Some((lag / fps, melhor.1))
}

/// Autocorrelação normalizada do envelope no período `per` (lag mais próximo),
/// com a média subtraída. Diferente de [`pico_autocorrelacao`], mede a
/// repetição daquele período específico sem escolher um pico: serve para
/// distinguir o nível do tempo (a hipótese da metade do período só vence se o
/// período rápido tiver repetição pelo menos tão forte quanto o lento, e
/// explicar quase o mesmo acento por combinação).
fn autocorrelacao_normalizada(env: &[f32], fps: f32, per: f32) -> f32 {
    let n = env.len();
    if n < 16 || fps <= 0.0 || per <= 0.0 {
        return 0.0;
    }
    let media: f32 = env.iter().sum::<f32>() / n as f32;
    let var: f32 = env.iter().map(|v| (v - media) * (v - media)).sum();
    if var <= f32::EPSILON {
        return 0.0;
    }
    let k = (per * fps).round() as usize;
    if k == 0 || k >= n {
        return 0.0;
    }
    let soma: f32 = (0..n - k)
        .map(|i| (env[i] - media) * (env[i + k] - media))
        .sum();
    (soma / (n - k) as f32) / (var / n as f32)
}

/// Evidência de compasso pela **razão pulso→barra da banda grave**:
/// `(batidas, razão, pulso_s, barra_s)`.
///
/// O pico de pulso é procurado em ±25–35% do `p0 = 60/BPM` global; o de barra,
/// entre 1,8 e 6,5 pulsos. Só devolve se os dois picos têm contraste mínimo
/// (0,08 e 0,05) e a razão está a ≤ 0,30 de um inteiro de 2 a 5.
fn evidencia_razao_grave(env: &[f32], fps: f32, p0: f32) -> Option<(u8, f32, f32, f32)> {
    if p0 <= 0.0 || env.len() < 16 {
        return None;
    }
    let (pulso, v_pulso) = pico_autocorrelacao(env, fps, p0 * 0.75, p0 * 1.35)?;
    if v_pulso < 0.08 {
        return None;
    }
    let lo_barra = (pulso * 1.8).max(1.0);
    let hi_barra = (pulso * 6.5).min(5.0);
    let (barra, v_barra) = pico_autocorrelacao(env, fps, lo_barra, hi_barra)?;
    if v_barra < 0.05 {
        return None;
    }
    let razao = barra / pulso;
    let m = razao.round();
    if !(2.0..=5.0).contains(&m) || (razao - m).abs() > 0.30 {
        return None;
    }
    Some((m as u8, razao, pulso, barra))
}

/// Mede o compasso **por janelas** (para solo com tempo variável / diagnóstico).
///
/// O período e a fase de cada janela são os que maximizam a **média** dos
/// acentos da grade (como `refinar_grade`, mas em busca larga de **−15% a +18%**
/// em torno do tempo global de `structure::estimate_tempo` — a variação medida
/// em janelas do *Take Five* real, 157–182 BPM em torno de 171,6), exigindo
/// cobertura de ataque ≥ 0,5; o compasso sai dos [`combos_do_compasso`] nessa
/// grade, com a mesma guarda do 5/4 (`MARGEM_MINIMA` sobre o melhor outro). Uma
/// janela curta isola o metro local que a grade fixa global perde quando o tempo
/// muda; janelas longas mostram o limite: no *Take Five* real o 5/4 é pluralidade
/// em janelas de 16–24 s (19/45 e 11/26), mas em 32 s o 4/4 passa (10/20).
///
/// **Não altera `analisar`** (A.1–A.4): é instrumento de diagnóstico para
/// material ao vivo/drifting e base para uma futura grade piecewise. Devolve
/// vazio quando `janela_s < 4`, `passo_s <= 0` ou não há tempo global.
#[must_use]
pub fn medir_por_janela(
    spectro: &Spectrogram,
    taxa: u32,
    janela_s: f32,
    passo_s: f32,
) -> Vec<LeituraJanela> {
    if !janela_s.is_finite()
        || janela_s < 4.0
        || !passo_s.is_finite()
        || passo_s <= 0.0
        || spectro.quadros.is_empty()
    {
        return Vec::new();
    }
    let novidade = spectro.novidade();
    let croma = spectro.chroma(taxa);
    let novidade_croma = novidade_do_croma(&croma);
    let fluxo_grave = suavizar_envelope(&fluxo_espectral_banda_log(spectro, taxa, 30.0, 200.0));
    let fps = spectro.quadros_por_segundo(taxa).max(1.0);
    if novidade.len() < 8 || novidade_croma.len() < 8 {
        return Vec::new();
    }
    let tempo = crate::structure::estimate_tempo(spectro, taxa);
    if tempo.bpm <= 0.0 {
        return Vec::new();
    }
    let p0 = 60.0 / tempo.bpm;
    let p_lo = (p0 * 0.85).max(0.12);
    let p_hi = (p0 * 1.18).min(2.0);
    if p_hi <= p_lo {
        return Vec::new();
    }
    let duracao = (novidade.len() as f32 / fps).min(novidade_croma.len() as f32 / fps);
    let mut saida = Vec::new();
    let mut t0 = 0.0f32;
    while t0 + janela_s <= duracao + 1.0e-3 {
        let i0 = (t0 * fps).floor() as usize;
        let i1 = ((t0 + janela_s) * fps).floor() as usize;
        let fim = i1.min(novidade.len()).min(novidade_croma.len());
        if fim <= i0 + 8 {
            break;
        }
        let nov_w = &novidade[i0..fim];
        let croma_w = &novidade_croma[i0..fim];
        let dur_w = nov_w.len() as f32 / fps;
        // 1) O **tempo** da janela é o que mais explica a novidade (soma dos
        // acentos), como no `refinar_grade` global, mas em busca larga (−15% a
        // +18%). Só grade com cobertura de ataque ≥ 0,5 concorre: um período
        // estranho que acerta poucos pontos não é pulso.
        let mut melhor_grade: Option<(f32, f32, f32)> = None;
        const PERIODOS: usize = 50;
        for ip in 0..=PERIODOS {
            let per = p_lo + (p_hi - p_lo) * ip as f32 / PERIODOS as f32;
            if dur_w / per < 8.0 {
                continue;
            }
            let mut fase = 0.0f32;
            while fase < per {
                let mut batidas = Vec::with_capacity((dur_w / per) as usize + 1);
                let mut t = fase;
                while t < dur_w {
                    batidas.push(t);
                    t += per;
                }
                let acentos: Vec<f32> = batidas.iter().map(|&t| acento(nov_w, fps, t)).collect();
                if cobertura_ataque(&acentos) < 0.5 {
                    fase += 0.015;
                    continue;
                }
                // Média por batida, não soma: somar favores períodos curtos
                // (mais batidas → mais acentos coletados) e puxava o vencedor
                // para a borda inferior da faixa (medido no Take Five real).
                let soma: f32 = acentos.iter().sum::<f32>() / acentos.len() as f32;
                if melhor_grade.is_none_or(|(s, _, _)| soma > s) {
                    melhor_grade = Some((soma, per, fase));
                }
                fase += 0.015;
            }
        }
        // 2) Na grade vencedora, o compasso sai dos combos, com a mesma guarda
        // do 5/4 do `analisar` (5 só vence se superar o melhor outro por
        // `MARGEM_MINIMA`; senão sai da disputa).
        let Some((_, per, fase)) = melhor_grade else {
            t0 += passo_s;
            continue;
        };
        let mut batidas = Vec::with_capacity((dur_w / per) as usize + 1);
        let mut t = fase;
        while t < dur_w {
            batidas.push(t);
            t += per;
        }
        let acentos: Vec<f32> = batidas.iter().map(|&t| acento(nov_w, fps, t)).collect();
        let harmonicos: Vec<f32> = batidas.iter().map(|&t| acento(croma_w, fps, t)).collect();
        let mut combos: Vec<Candidato> = COMPASSOS
            .iter()
            .flat_map(|&m| combos_do_compasso(&acentos, &harmonicos, m))
            .collect();
        combos.sort_by(|a, b| b.2.partial_cmp(&a.2).unwrap_or(std::cmp::Ordering::Equal));
        if combos.is_empty() {
            t0 += passo_s;
            continue;
        }
        if combos[0].0 == 5 {
            let melhor_sem5 = combos.iter().find(|(m, _, _, _)| *m != 5).copied();
            if let Some(alt) = melhor_sem5 {
                if combos[0].2 - alt.2 < MARGEM_MINIMA {
                    combos.retain(|(m, _, _, _)| *m != 5);
                }
            }
        }
        let top = combos[0];
        let rival = combos
            .iter()
            .filter(|(m, _, _, _)| *m != top.0)
            .map(|(_, _, e, _)| *e)
            .fold(f32::NEG_INFINITY, f32::max);
        let (batidas_por_razao, razao_banda, pulso_banda_s, barra_banda_s) = {
            let g0 = (t0 * fps).floor() as usize;
            let g1 = (((t0 + janela_s) * fps).floor() as usize).min(fluxo_grave.len());
            if g1 > g0 && g1 - g0 >= 16 {
                match evidencia_razao_grave(&fluxo_grave[g0..g1], fps, p0) {
                    Some((m, razao, pulso, barra)) => {
                        (Some(m), Some(razao), Some(pulso), Some(barra))
                    }
                    None => (None, None, None, None),
                }
            } else {
                (None, None, None, None)
            }
        };
        saida.push(LeituraJanela {
            inicio_s: t0,
            fim_s: t0 + janela_s,
            bpm: 60.0 / per,
            periodo_s: per,
            batidas_por_compasso: top.0,
            margem: if rival.is_finite() {
                top.2 - rival
            } else {
                top.2
            },
            escore: top.2,
            batidas_por_razao,
            razao_banda,
            pulso_banda_s,
            barra_banda_s,
        });
        t0 += passo_s;
    }
    saida
}

/// Média móvel simples de 5 pontos (borda preservada) — o envelope de fluxo
/// que o rastreador de pulsos usa, mais liso que o `suavizar_envelope` de 3.
fn media_movel_5(env: &[f32]) -> Vec<f32> {
    if env.len() < 5 {
        return env.to_vec();
    }
    let mut saida = vec![0.0f32; env.len()];
    for (i, valor) in saida.iter_mut().enumerate() {
        let lo = i.saturating_sub(2);
        let hi = (i + 3).min(env.len());
        *valor = env[lo..hi].iter().sum::<f32>() / (hi - lo) as f32;
    }
    saida
}

fn mediana(valores: &[f32]) -> Option<f32> {
    if valores.is_empty() {
        return None;
    }
    let mut ordenados = valores.to_vec();
    ordenados.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let meio = ordenados.len() / 2;
    Some(if ordenados.len() % 2 == 0 {
        0.5 * (ordenados[meio - 1] + ordenados[meio])
    } else {
        ordenados[meio]
    })
}

/// Rastreador de pulsos por programação dinâmica no estilo de Ellis (2007).
///
/// `env` é o envelope de fluxo já normalizado (média 0, desvio 1, corte em 0);
/// o DP escolhe a sequência de quadros que maximiza o fluxo menos a
/// penalidade de desvio do período de referência (`100 · ln(d/p)²`), o que
/// permite o tempo **variar** localmente em vez de uma grade fixa morrer.
/// Devolve os índices dos quadros das batidas, em ordem.
fn rastrear_pulsos_dp(env: &[f32], fps: f32, periodo_s: f32, rigidez: f32) -> Vec<usize> {
    let n = env.len();
    if n < 8 || fps <= 0.0 || periodo_s <= 0.0 {
        return Vec::new();
    }
    let pf = periodo_s * fps;
    if !pf.is_finite() || pf < 2.0 {
        return Vec::new();
    }
    let lo = (pf * 0.5).round().max(1.0) as usize;
    let hi = (pf * 2.0).round().max(lo as f32 + 1.0) as usize;
    let penalidade: Vec<f32> = (lo..=hi)
        .map(|d| {
            let r = d as f32 / pf;
            rigidez * r.ln().powi(2)
        })
        .collect();
    let mut score = vec![f32::NEG_INFINITY; n];
    let mut volta = vec![-1i32; n];
    for i in 0..n {
        let mut melhor = f32::NEG_INFINITY;
        let mut melhor_tau: i32 = -1;
        let d_max = hi.min(i);
        for d in lo..=d_max {
            let tau = i - d;
            let s = score[tau] - penalidade[d - lo];
            if s > melhor {
                melhor = s;
                melhor_tau = tau as i32;
            }
        }
        score[i] = env[i] + if melhor_tau >= 0 { melhor } else { 0.0 };
        volta[i] = melhor_tau;
    }
    let janela = ((pf * 2.0).round() as usize).max(1).min(n);
    let mut indice = n - janela;
    let mut melhor = score[indice];
    for (i, &s) in score.iter().enumerate().skip(n - janela + 1) {
        if s > melhor {
            melhor = s;
            indice = i;
        }
    }
    let mut batidas = vec![indice];
    let mut atual = volta[indice];
    while atual >= 0 {
        let i = atual as usize;
        batidas.push(i);
        atual = volta[i];
    }
    batidas.reverse();
    batidas
}

/// Grade **contínua** de pulsos e compasso (diagnóstico para tempo variável).
///
/// Diferente de [`medir_por_janela`] (que mede cada janela isolada numa grade
/// fixa), aqui o pulso é **rastreado quadro a quadro** por programação
/// dinâmica sobre o fluxo espectral da banda grave (30–200 Hz), com o período
/// de referência vindo do pico de autocorrelação dessa mesma banda perto do
/// tempo global. A batida acompanha o solo que acelera/retarda; o compasso sai
/// do acento médio por posição da batida (2..=7 batidas), com a mesma guarda
/// do 5/4 (`MARGEM_MINIMA` contra o melhor outro em [`COMPASSOS`]).
///
/// **Não altera `analisar`**: é o instrumento do caso *Take Five* real (piano
/// solo, tempo variável) e a base para uma futura grade piecewise. Devolve
/// `None` quando não há periodicidade grave ou batidas suficientes.
#[must_use]
pub fn rastrear_grade(audio: &crate::wav::Audio) -> Option<GradeContinua> {
    if audio.amostras.is_empty() || audio.taxa == 0 {
        return None;
    }
    // Espectro próprio do rastreador: janela 2048 / salto 512 (≈86 quadros/s)
    // resolve o pulso com ~11,6 ms em vez dos ~23 ms do espectro da análise,
    // sem multiplicar a memória (mesmo número de bins × quadros).
    let spectro = Spectrogram::new(audio, 2048, 512);
    let taxa = audio.taxa;
    if spectro.quadros.is_empty() {
        return None;
    }
    let fps = spectro.quadros_por_segundo(taxa);
    if !fps.is_finite() || fps <= 0.0 {
        return None;
    }
    let fluxo = media_movel_5(&fluxo_espectral_banda_log(&spectro, taxa, 30.0, 200.0));
    if fluxo.len() < 32 {
        return None;
    }
    let tempo = crate::structure::estimate_tempo(&spectro, taxa);
    if !tempo.bpm.is_finite() || tempo.bpm <= 0.0 {
        return None;
    }
    let p0 = 60.0 / tempo.bpm;
    let (pulso, v_pulso) = pico_autocorrelacao(&fluxo, fps, p0 * 0.75, p0 * 1.35)?;
    if v_pulso < 0.05 {
        return None;
    }
    let n = fluxo.len();
    let media = fluxo.iter().sum::<f32>() / n as f32;
    let mut env: Vec<f32> = fluxo.iter().map(|v| (v - media).max(0.0)).collect();
    let desvio = (env.iter().map(|v| v * v).sum::<f32>() / n as f32).sqrt();
    if desvio <= f32::EPSILON {
        return None;
    }
    for v in &mut env {
        *v /= desvio;
    }
    let indices = rastrear_pulsos_dp(&env, fps, pulso, 100.0);
    if indices.len() < 8 {
        return None;
    }
    let batidas_s: Vec<f32> = indices.iter().map(|&i| i as f32 / fps).collect();
    let intervalos: Vec<f32> = batidas_s.windows(2).map(|w| w[1] - w[0]).collect();
    let periodo_mediano_s = mediana(&intervalos)?;
    if periodo_mediano_s <= 0.0 {
        return None;
    }
    let periodo_min_s = intervalos.iter().copied().fold(f32::INFINITY, f32::min);
    let periodo_max_s = intervalos.iter().copied().fold(f32::NEG_INFINITY, f32::max);
    // Acento de cada batida: fluxo grave médio em volta do quadro da batida.
    let acentos: Vec<f32> = indices
        .iter()
        .map(|&i| {
            let lo = i.saturating_sub(2);
            let hi = (i + 4).min(fluxo.len());
            if hi > lo {
                fluxo[lo..hi].iter().sum::<f32>() / (hi - lo) as f32
            } else {
                0.0
            }
        })
        .collect();
    let acentos = normalizar(&acentos)?;
    let mut escores_por_compasso = Vec::with_capacity(6);
    let mut melhor_por_k: Vec<(u8, u8, f32)> = Vec::with_capacity(6);
    for k in 2u8..=7 {
        let (fase, escore) = melhor_fase(&acentos, k);
        escores_por_compasso.push(escore);
        melhor_por_k.push((k, fase, escore));
    }
    // Vencedor entre os compassos do motor (COMPASSOS), com a guarda do 5/4.
    let mut candidatos: Vec<(u8, u8, f32)> = melhor_por_k
        .iter()
        .filter(|(k, _, _)| COMPASSOS.contains(k))
        .copied()
        .collect();
    let rival = |cands: &[(u8, u8, f32)], excluir: u8| -> f32 {
        cands
            .iter()
            .filter(|(k, _, _)| *k != excluir)
            .map(|(_, _, e)| *e)
            .fold(f32::NEG_INFINITY, f32::max)
    };
    let mut topo = *candidatos
        .iter()
        .max_by(|a, b| a.2.partial_cmp(&b.2).unwrap_or(std::cmp::Ordering::Equal))?;
    let mut margem_compasso = topo.2 - rival(&candidatos, topo.0);
    if topo.0 == 5 && margem_compasso < MARGEM_MINIMA {
        // O 5 não vence por pouco: sai da disputa e a margem passa a ser
        // medida contra os rivais que restam (não contra o próprio 5).
        candidatos.retain(|(k, _, _)| *k != 5);
        topo = *candidatos
            .iter()
            .max_by(|a, b| a.2.partial_cmp(&b.2).unwrap_or(std::cmp::Ordering::Equal))?;
        margem_compasso = topo.2 - rival(&candidatos, topo.0);
    }
    let (batidas_por_compasso, fase_compasso, escore_topo) = (topo.0, topo.1, topo.2);
    // Voto por blocos de 50 pulsos: o melhor compasso de 2..=7 em cada bloco.
    let mut votos_dos_blocos = Vec::new();
    for bloco in acentos.chunks(50) {
        if bloco.len() < 12 {
            continue;
        }
        let Some(local) = normalizar(bloco) else {
            continue;
        };
        let mut melhor_k = 0u8;
        let mut melhor_e = f32::NEG_INFINITY;
        for k in 2u8..=7 {
            let (_, e) = melhor_fase(&local, k);
            if e > melhor_e {
                melhor_e = e;
                melhor_k = k;
            }
        }
        votos_dos_blocos.push(melhor_k);
    }
    let compassos_estimados = batidas_s.len() / usize::from(batidas_por_compasso.max(1));
    Some(GradeContinua {
        batidas_s,
        bpm_mediano: 60.0 / periodo_mediano_s,
        periodo_mediano_s,
        periodo_min_s,
        periodo_max_s,
        batidas_por_compasso,
        fase_compasso,
        margem_compasso,
        escore_compasso: escore_topo,
        escores_por_compasso,
        votos_dos_blocos,
        compassos_estimados,
    })
}

fn normalizar(valores: &[f32]) -> Option<Vec<f32>> {
    if valores.is_empty() {
        return None;
    }
    let media = valores.iter().sum::<f32>() / valores.len() as f32;
    let var = valores
        .iter()
        .map(|v| (v - media) * (v - media))
        .sum::<f32>()
        / valores.len() as f32;
    if var <= f32::EPSILON {
        return None;
    }
    let dp = var.sqrt();
    Some(valores.iter().map(|v| (v - media) / dp).collect())
}

/// Melhor fase e escore médio do acento (já normalizado) para `k` batidas.
fn melhor_fase(acentos: &[f32], k: u8) -> (u8, f32) {
    let k_usize = usize::from(k.max(1));
    let mut melhor_fase = 0u8;
    let mut melhor = f32::NEG_INFINITY;
    for fase in 0..k_usize {
        let mut soma = 0.0f32;
        let mut n = 0usize;
        for (i, &a) in acentos.iter().enumerate() {
            if i % k_usize == fase {
                soma += a;
                n += 1;
            }
        }
        if n > 0 {
            let e = soma / n as f32;
            if e > melhor {
                melhor = e;
                melhor_fase = fase as u8;
            }
        }
    }
    (melhor_fase, melhor)
}

/// Como [`melhor_fase`], devolvendo também a margem até a segunda melhor fase.
fn melhor_fase_e_margem(acentos: &[f32], k: u8) -> (u8, f32, f32) {
    let k_usize = usize::from(k.max(1));
    let mut escores = Vec::with_capacity(k_usize);
    for fase in 0..k_usize {
        let mut soma = 0.0f32;
        let mut n = 0usize;
        for (i, &a) in acentos.iter().enumerate() {
            if i % k_usize == fase {
                soma += a;
                n += 1;
            }
        }
        escores.push(if n > 0 {
            soma / n as f32
        } else {
            f32::NEG_INFINITY
        });
    }
    let mut melhor_fase = 0u8;
    let mut melhor = f32::NEG_INFINITY;
    for (fase, &e) in escores.iter().enumerate() {
        if e > melhor {
            melhor = e;
            melhor_fase = fase as u8;
        }
    }
    escores.sort_by(|a, b| b.partial_cmp(a).unwrap_or(std::cmp::Ordering::Equal));
    let margem = if escores.len() >= 2 && escores[0].is_finite() && escores[1].is_finite() {
        (escores[0] - escores[1]).max(0.0)
    } else {
        0.0
    };
    (melhor_fase, melhor, margem)
}

/// Resultado de [`rastrear_grade`]: pulsos contínuos e o compasso inferido
/// pelo padrão de acento grave entre eles (diagnóstico; não é o `Compasso`).
#[derive(Debug, Clone, Serialize)]
pub struct GradeContinua {
    /// Instantes das batidas rastreadas, em segundos.
    pub batidas_s: Vec<f32>,
    /// BPM do período mediano entre batidas.
    pub bpm_mediano: f32,
    /// Período mediano entre batidas, em segundos.
    pub periodo_mediano_s: f32,
    /// Menor intervalo entre batidas, em segundos (aceleração local).
    pub periodo_min_s: f32,
    /// Maior intervalo entre batidas, em segundos (retardo local).
    pub periodo_max_s: f32,
    /// Compasso vencedor entre 2..=5 batidas (guarda do 5/4).
    pub batidas_por_compasso: u8,
    /// Fase (posição 0-based) do acento mais forte nesse compasso.
    pub fase_compasso: u8,
    /// Margem do vencedor sobre o melhor outro compasso de [`COMPASSOS`].
    pub margem_compasso: f32,
    /// Escore de acento do vencedor (média normalizada na posição forte).
    pub escore_compasso: f32,
    /// Escores médios do acento para 2,3,4,5,6,7 batidas, nesta ordem.
    pub escores_por_compasso: Vec<f32>,
    /// Melhor compasso (2..=7) em cada bloco de 50 pulsos.
    pub votos_dos_blocos: Vec<u8>,
    /// Número de compassos completos que cabem nas batidas rastreadas.
    pub compassos_estimados: usize,
}

impl GradeContinua {
    /// Portão de confiança da grade contínua (para notação diagnóstico).
    ///
    /// Exige compasso decidido (`2..=6`), margem sobre o rival dentro de
    /// [`MARGEM_MINIMA`] e maioria dos blocos de 50 pulsos votando no mesmo
    /// compasso. No *Take Five* real: margem 0,157 e 17/23 blocos em 5/4 →
    /// confiável; em `0868_puton` (margem 0,008) ou votação dividida → não.
    #[must_use]
    pub fn confiavel(&self) -> bool {
        let total = self.votos_dos_blocos.len();
        let votos = self
            .votos_dos_blocos
            .iter()
            .filter(|&&k| k == self.batidas_por_compasso)
            .count();
        (2..=6).contains(&self.batidas_por_compasso)
            && self.margem_compasso >= MARGEM_MINIMA
            && total > 0
            && votos * 2 > total
    }
}

/// Posição de um instante na grade rítmica expressiva (batida + tatum).
#[derive(Debug, Clone, Copy)]
pub struct PosicaoRitmica {
    /// Índice da batida anterior (ou a mais próxima no começo/fim).
    pub indice_batida: usize,
    /// Posição dentro do compasso, em batidas (0 = tempo 1; 2,5 = "e" do 3).
    pub batida_no_compasso: f32,
    /// Fração dentro da batida (`0..1`).
    pub fracao_da_batida: f32,
    /// Duração local de um tatum, em segundos.
    pub tatum_s: f32,
    /// Diferença assinada do instante para o tatum mais próximo, em segundos
    /// (negativo = push/antecipado; positivo = atrasado).
    pub distancia_tatum_s: f32,
}

/// Grade rítmica expressiva do repertório popular (ADR-0042).
///
/// A cozinha (percussão/banda grave) ancora batida, tatum, fase de compasso e
/// curva local de tempo. Não é o `Compasso` de notação: é o relógio elástico do
/// caminho popular, que **aceita** aceleração/retardamento, síncope no `3&` e
/// trecho sem harmonia — mantendo a contagem. O `fonte` diz de onde veio:
/// `percussao` (baixa+caixa do mix/stem), `harmonia_fallback` (sem percussão).
#[derive(Debug, Clone, Serialize)]
pub struct GradeRitmica {
    pub fonte: String,
    pub batidas_s: Vec<f32>,
    /// Período local entre `batidas_s[i]` e `batidas_s[i+1]`; comprimento
    /// `batidas_s.len().saturating_sub(1)`.
    pub periodos_locais_s: Vec<f32>,
    /// Subdivisões por batida (2 = colcheia; o tatum é o relógio da harmonia).
    pub tatum_divisor: u8,
    pub batidas_por_compasso: u8,
    /// Índice (0-based) da primeira batida que é tempo 1 dentro do ciclo.
    pub fase_compasso: u8,
    pub escore_compasso: f32,
    pub margem_compasso: f32,
    pub bpm_mediano: f32,
    pub periodo_mediano_s: f32,
    pub periodo_min_s: f32,
    pub periodo_max_s: f32,
    pub compassos_estimados: usize,
    /// Força do pulso (0–1): o pico de autocorrelação do fluxo rítmico (ou do
    /// harmônico no fallback), **escore bruto — não é probabilidade calibrada**.
    ///
    /// Medido no golden alinhado (26 faixas): AUC **0,668**, Brier **0,234**
    /// contra base 0,243 (skill **+0,038**) e ECE 0,196; em LOO por faixa o
    /// Platt 1D dá AUC 0,639 e skill **+0,063**. O produto antigo
    /// `forca × margem_compasso` foi retratado (AUC 0,416, Brier 0,528): a
    /// margem do compasso tem relação inversa com acerto de batida e destruía
    /// o sinal. A probabilidade calibrada continua bloqueada até o golden
    /// gospel/worship (ECE alto, só pop ocidental aqui).
    pub confianca: f32,
    /// Força do pico de autocorrelação do fluxo rítmico (ou do harmônico no
    /// fallback), antes de virar margem de compasso.
    pub forca_pulso: f32,
    /// Desvio absoluto mediano relativo dos períodos locais (`MAD / mediana`) —
    /// o pulso regular tem perto de zero; grade que pula harmônicos sobe.
    pub desvio_periodo_relativo: f32,
    /// `1 / (1 + 10 · desvio_periodo_relativo)`: escore de **estabilidade
    /// local do período** (0–1, não é probabilidade calibrada). No golden
    /// Harmonix tem AUC univariada **0,665**, mas o Platt 1D em LOO por faixa
    /// não melhorou o Brier (skill −0,02): discrimina, ainda não calibra; ver
    /// `tools/bench/avaliar_confianca_grade.py` e o insight de 2026-12-17.
    pub estabilidade_periodo: f32,
    /// Margem relativa do nível de tempo escolhido contra o melhor rival
    /// (escolhido menos rival ÷ escolhido). Pode ser negativa quando a exceção
    /// da oitava rápida troca para um período de menor média de acento.
    pub margem_nivel: f32,
    /// Correlação de Pearson entre os fluxos de bumbo (30–120 Hz) e caixa
    /// (150–450 Hz) na mesma linha do tempo; `None` no fallback sem percussão
    /// ou quando uma banda é constante.
    pub coerencia_bumbo_caixa: Option<f32>,
    /// O tempo 1 escolhido pelo bumbo coincide com a fase do fluxo combinado
    /// (bumbo + caixa)? `false` quando a discordância é resolvida pelo bumbo.
    pub fase_bumbo_coincide: bool,
    /// Margem do acento do bumbo entre a melhor e a segunda melhor fase do
    /// compasso escolhido (0 quando há empate ou não há percussão).
    pub margem_fase_bumbo: f32,
    /// Escores de acento do melhor compasso para `k = 2, 3, 4, 5, 6` (nessa
    /// ordem), antes da guarda de candidato a falso positivo.
    pub escores_por_compasso: Vec<f32>,
}

impl GradeRitmica {
    /// A grade com as batidas do rastreador treinado, em vez das do DSP.
    #[must_use]
    pub fn do_rastreio(
        rastreio: &crate::batidas::Rastreio,
        medida: &crate::batidas::Medida,
    ) -> Option<Self> {
        let batidas_s = rastreio.batidas_s.clone();
        let periodos_locais_s: Vec<f32> = batidas_s
            .windows(2)
            .map(|w| (w[1] - w[0]).max(1.0e-3))
            .collect();
        let periodo_mediano_s = mediana(&periodos_locais_s)?;
        let desvios: Vec<f32> = periodos_locais_s
            .iter()
            .map(|p| (p - periodo_mediano_s).abs())
            .collect();
        let desvio = mediana(&desvios)? / periodo_mediano_s;
        let concordam = medida.concordancia >= crate::batidas::CONCORDANCIA_MINIMA;
        Some(Self {
            fonte: "rastreador".to_owned(),
            periodo_min_s: periodos_locais_s
                .iter()
                .copied()
                .fold(f32::INFINITY, f32::min),
            periodo_max_s: periodos_locais_s.iter().copied().fold(0.0, f32::max),
            batidas_s,
            periodos_locais_s,
            tatum_divisor: 2,
            batidas_por_compasso: medida.batidas_por_compasso,
            fase_compasso: medida.fase,
            escore_compasso: medida.concordancia,
            margem_compasso: if concordam { medida.margem } else { 0.0 },
            bpm_mediano: 60.0 / periodo_mediano_s,
            periodo_mediano_s,
            compassos_estimados: rastreio.primeiros_s.len(),
            confianca: medida.concordancia,
            forca_pulso: medida.concordancia,
            desvio_periodo_relativo: desvio,
            estabilidade_periodo: 1.0 / (1.0 + 10.0 * desvio),
            margem_nivel: 0.0,
            coerencia_bumbo_caixa: None,
            fase_bumbo_coincide: true,
            margem_fase_bumbo: 0.0,
            escores_por_compasso: Vec::new(),
        })
    }

    /// Localiza um instante na grade (batida, compasso, tatum mais próximo).
    #[must_use]
    pub fn posicao(&self, t: f32) -> Option<PosicaoRitmica> {
        if self.batidas_s.is_empty() {
            return None;
        }
        let n = self.batidas_s.len();
        let divisores = f32::from(self.tatum_divisor.max(1));
        // Batida anterior (ou a primeira/última como âncora nas bordas).
        let indice = if t <= self.batidas_s[0] {
            0
        } else if t >= self.batidas_s[n - 1] {
            n - 1
        } else {
            self.batidas_s
                .partition_point(|&b| b <= t)
                .saturating_sub(1)
                .min(n - 2)
        };
        let inicio = self.batidas_s[indice];
        let periodo = if indice + 1 < n {
            (self.batidas_s[indice + 1] - inicio).max(1.0e-4)
        } else if let Some(&p) = self.periodos_locais_s.last() {
            p.max(1.0e-4)
        } else {
            0.5
        };
        let tatum_s = periodo / divisores;
        let fracao = (t - inicio) / periodo;
        let tatum_indice = (fracao * divisores).round();
        let tatum_tempo = inicio + tatum_indice * tatum_s;
        let batidas = usize::from(self.batidas_por_compasso.max(1));
        let pos_ciclo =
            (indice + 12 * batidas - usize::from(self.fase_compasso) % batidas) % batidas;
        Some(PosicaoRitmica {
            indice_batida: indice,
            batida_no_compasso: pos_ciclo as f32 + fracao,
            fracao_da_batida: fracao,
            tatum_s,
            distancia_tatum_s: t - tatum_tempo,
        })
    }

    /// Quantos compassos de `batidas_por_compasso` cabem em `duracao_s`? ``0``
    /// quando a grade não sustenta a contagem.
    #[must_use]
    pub fn compassos_em(&self) -> usize {
        self.compassos_estimados
    }

    /// A grade expressiva é confiável o bastante para a tela anunciá-la sem o
    /// aviso de **grade fraca**?
    ///
    /// Usa o mesmo critério do `Compasso` de notação ([`Compasso::grade_confiavel`]):
    /// o compasso decidido precisa vencer o rival por `MARGEM_MINIMA`. O
    /// `confianca` continua sendo um escore cru (produto de pulso e margem, não
    /// probabilidade calibrada); a decisão de exibir "fraca" não depende de
    /// comparar esse produto com um limiar arbitrário.
    #[must_use]
    pub fn confiavel(&self) -> bool {
        self.batidas_por_compasso >= 2 && self.margem_compasso >= MARGEM_MINIMA
    }
}

/// Estima a duração local do pulso em cada quadro do envelope (curva de tempo).
///
/// Janela de ~6 s, passo de ~1 s: autocorrelação local perto de `p0`; onde não
/// há evidência, herda `p0`. Interpolação linear entre centros das janelas e
/// mediana de 3 para não ser escravo de um pico isolado.
fn curva_periodo_local(
    env: &[f32],
    fps: f32,
    p0: f32,
    faixa: (f32, f32),
    proteger_referencia: bool,
) -> Vec<f32> {
    if env.is_empty() || fps <= 0.0 || p0 <= 0.0 {
        return Vec::new();
    }
    let janela = ((6.0 * fps).round() as usize).max(16).min(env.len());
    let passo = ((1.0 * fps).round() as usize).max(1);
    let mut centros: Vec<(f32, f32)> = Vec::new();
    let mut i = 0usize;
    while i + janela <= env.len() {
        let trecho = &env[i..i + janela];
        let (lo, hi) = faixa;
        // Em padrões alternados (um acento forte a cada dois tempos) a
        // autocorrelação no período do pulso pode ser negativa; quando o nível
        // global já foi corrigido por acento (ex.: `0113` 96 BPM), a janela
        // curta não deve trocar o período por um harmônico — herda `p0`.
        let p = if proteger_referencia && autocorrelacao_normalizada(trecho, fps, p0) < 0.05 {
            p0
        } else {
            pico_autocorrelacao(trecho, fps, p0 * lo, p0 * hi)
                .filter(|&(_, v)| v > 0.08)
                .map_or(p0, |(p, _)| p.clamp(p0 * lo, p0 * hi))
        };
        centros.push(((i + janela / 2) as f32 / fps, p));
        i += passo;
    }
    if centros.is_empty() {
        return vec![p0; env.len()];
    }
    let mut curva: Vec<f32> = (0..env.len())
        .map(|q| {
            let t = q as f32 / fps;
            if t <= centros[0].0 {
                return centros[0].1;
            }
            let ultimo = centros.len() - 1;
            if t >= centros[ultimo].0 {
                return centros[ultimo].1;
            }
            for par in centros.windows(2) {
                let (t0, p_0) = par[0];
                let (t1, p_1) = par[1];
                if t >= t0 && t <= t1 && (t1 - t0).abs() > f32::EPSILON {
                    let u = (t - t0) / (t1 - t0);
                    return p_0 + u * (p_1 - p_0);
                }
            }
            p0
        })
        .collect();
    if curva.len() >= 3 {
        let orig = curva.clone();
        for i in 1..curva.len() - 1 {
            let mut janela = [orig[i - 1], orig[i], orig[i + 1]];
            janela.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
            curva[i] = janela[1];
        }
    }
    curva
}

/// DP de pulsos com período de referência **variável** no tempo (Ellis/PLP
/// simplificado). A penalidade é `rigidez · ln(d / p_local(t))²`; deixa o
/// tempo acelerar/retardar localmente sem perder a batida.
fn rastrear_pulsos_dp_local(
    env: &[f32],
    fps: f32,
    periodo_local: &[f32],
    rigidez: f32,
) -> Vec<usize> {
    let n = env.len();
    if n < 8 || fps <= 0.0 || periodo_local.len() != n {
        return Vec::new();
    }
    let periodos: Vec<f32> = periodo_local
        .iter()
        .map(|p| if p.is_finite() && *p > 0.0 { *p } else { 0.5 })
        .collect();
    let p_min = periodos.iter().copied().fold(f32::INFINITY, f32::min);
    let p_max = periodos.iter().copied().fold(f32::NEG_INFINITY, f32::max);
    let lo = ((p_min * fps * 0.45).floor() as usize).max(1);
    let hi = ((p_max * fps * 2.1).ceil() as usize).max(lo + 1);
    let mut score = vec![f32::NEG_INFINITY; n];
    let mut volta = vec![-1i32; n];
    for i in 0..n {
        let referencia = periodos[i] * fps;
        let mut melhor = f32::NEG_INFINITY;
        let mut melhor_tau: i32 = -1;
        let d_max = hi.min(i);
        for d in lo..=d_max {
            let tau = i - d;
            let r = d as f32 / referencia.max(1.0);
            let penalidade = rigidez * r.ln().powi(2);
            let s = score[tau] - penalidade;
            if s > melhor {
                melhor = s;
                melhor_tau = tau as i32;
            }
        }
        score[i] = env[i] + if melhor_tau >= 0 { melhor } else { 0.0 };
        volta[i] = melhor_tau;
    }
    let janela = ((p_max * fps * 2.0).ceil() as usize).max(1).min(n);
    let mut indice = n - janela;
    let mut melhor = score[indice];
    for (i, &s) in score.iter().enumerate().skip(n - janela + 1) {
        if s > melhor {
            melhor = s;
            indice = i;
        }
    }
    let mut batidas = vec![indice];
    let mut atual = volta[indice];
    while atual >= 0 {
        let i = atual as usize;
        batidas.push(i);
        atual = volta[i];
    }
    batidas.reverse();
    batidas
}

/// Desvio absoluto mediano relativo à mediana (0 = períodos todos iguais).
fn desvio_mediano_relativo(periodos: &[f32], mediana: f32) -> f32 {
    if periodos.is_empty() || !mediana.is_finite() || mediana <= 0.0 {
        return 0.0;
    }
    let mut desvios: Vec<f32> = periodos
        .iter()
        .map(|p| (p - mediana).abs() / mediana)
        .collect();
    desvios.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let meio = desvios.len() / 2;
    if desvios.len() % 2 == 0 {
        0.5 * (desvios[meio - 1] + desvios[meio])
    } else {
        desvios[meio]
    }
}

/// Correlação de Pearson entre dois envelopes (média subtraída); `None` se
/// alguma banda não varia.
fn correlacao_pearson(a: &[f32], b: &[f32]) -> Option<f32> {
    if a.len() != b.len() || a.len() < 2 {
        return None;
    }
    let n = a.len() as f32;
    let media_a = a.iter().sum::<f32>() / n;
    let media_b = b.iter().sum::<f32>() / n;
    let mut num = 0.0f32;
    let mut va = 0.0f32;
    let mut vb = 0.0f32;
    for (&x, &y) in a.iter().zip(b) {
        let dx = x - media_a;
        let dy = y - media_b;
        num += dx * dy;
        va += dx * dx;
        vb += dy * dy;
    }
    if va <= f32::EPSILON || vb <= f32::EPSILON {
        return None;
    }
    Some((num / (va * vb).sqrt()).clamp(-1.0, 1.0))
}

/// Grade rítmica expressiva (ADR-0042): batida, tatum, curva local de tempo e
/// compasso ancorados na cozinha (percussão/banda grave); fallback para o fluxo
/// harmônico quando não há pulso percussivo.
///
/// Diferente de `rastrear_grade` (diagnóstico do *Take Five*, 30–200 Hz, 5/4),
/// esta grade combina bumbo (30–120 Hz) e caixa (150–450 Hz), corrige o período
/// local em janelas deslizantes e devolve `periodos_locais_s` para a harmonia
/// saber o tatum de cada região. Devolve `None` quando nem percussão nem
/// harmonia sustentam um pulso (o chamador cai no detector antigo).
#[must_use]
pub fn grade_ritmica(
    audio: &crate::wav::Audio,
    bpm_hint: f32,
    drums_path: Option<&std::path::Path>,
) -> Option<GradeRitmica> {
    if audio.amostras.is_empty() || audio.taxa == 0 {
        return None;
    }
    // Fonte primária: stem de bateria quando há `drums.wav`; senão o mix.
    let (fonte_audio, taxa_fonte, amostras_fonte) = if let Some(dir) = drums_path {
        let caminho = dir.join("drums.wav");
        if caminho.exists() {
            match crate::wav::ler_arquivo(&caminho) {
                Ok(stem) if !stem.amostras.is_empty() => {
                    ("percussao_stem", stem.taxa, stem.amostras)
                }
                Ok(_) => {
                    eprintln!(
                        "⚠ aviso: stem de bateria vazio em {} — grade usa o mix",
                        caminho.display()
                    );
                    ("mix", audio.taxa, audio.amostras.clone())
                }
                Err(erro) => {
                    eprintln!(
                        "⚠ aviso: não li {} para a grade ({erro}) — usando o mix",
                        caminho.display()
                    );
                    ("mix", audio.taxa, audio.amostras.clone())
                }
            }
        } else {
            ("mix", audio.taxa, audio.amostras.clone())
        }
    } else {
        ("mix", audio.taxa, audio.amostras.clone())
    };
    let audio_fonte = crate::wav::Audio {
        metadados: std::collections::HashMap::new(),
        amostras: amostras_fonte,
        taxa: taxa_fonte,
        canais: 1,
    };
    let spectro = Spectrogram::new(&audio_fonte, 2048, 512);
    // ~1 s mínimo para ter pulso/compasso (janela de análise curta não tem o
    // que rastrear; quem chamou cai no detector anterior).
    if spectro.quadros.len() < 64 {
        return None;
    }
    let fps = spectro.quadros_por_segundo(taxa_fonte);
    if !fps.is_finite() || fps <= 0.0 {
        return None;
    }
    let p0 = if bpm_hint.is_finite() && bpm_hint > 0.0 {
        60.0 / bpm_hint
    } else {
        let t = crate::structure::estimate_tempo(&spectro, taxa_fonte);
        if t.bpm.is_finite() && t.bpm > 0.0 {
            60.0 / t.bpm
        } else {
            return None;
        }
    };
    // 1) Cozinha: bumbo (30–120 Hz) + caixa (150–450 Hz). Cada banda é
    //    normalizada por seu próprio desvio antes da soma para o grave não
    //    engolir a caixa (e vice-versa).
    let normalizar_fluxo = |bruto: Vec<f32>| -> Vec<f32> {
        let suave = media_movel_5(&bruto);
        if suave.is_empty() {
            return suave;
        }
        let media = suave.iter().sum::<f32>() / suave.len() as f32;
        let mut env: Vec<f32> = suave.iter().map(|v| (v - media).max(0.0)).collect();
        let desvio = (env.iter().map(|v| v * v).sum::<f32>() / env.len() as f32).sqrt();
        if desvio > f32::EPSILON {
            for v in &mut env {
                *v /= desvio;
            }
        }
        env
    };
    let grave = normalizar_fluxo(fluxo_espectral_banda_log(&spectro, taxa_fonte, 30.0, 120.0));
    let caixa = normalizar_fluxo(fluxo_espectral_banda_log(
        &spectro, taxa_fonte, 150.0, 450.0,
    ));
    if grave.len() < 64 || caixa.len() != grave.len() {
        return None;
    }
    let fluxo_ritmico: Vec<f32> = grave
        .iter()
        .zip(&caixa)
        .map(|(g, c)| 0.62 * g + 0.38 * c)
        .collect();
    // 2) Pulso e curva local.
    let (pulso_ref, v_pulso) =
        pico_autocorrelacao(&fluxo_ritmico, fps, p0 * 0.72, p0 * 1.38).unwrap_or((p0, 0.0));
    let (env, fonte, p_autocorr, forca) = if v_pulso >= 0.05 {
        (
            fluxo_ritmico,
            format!("{fonte_audio}+percussao"),
            pulso_ref,
            v_pulso,
        )
    } else {
        // Sem percussão: fallback para o fluxo espectral harmônico (piano solo,
        // free worship) — mais fraco, e o relatório diz que é fallback.
        let novidade = normalizar_fluxo(spectro.novidade());
        let (p_h, v_h) =
            pico_autocorrelacao(&novidade, fps, p0 * 0.72, p0 * 1.38).unwrap_or((p0, 0.0));
        if v_h < 0.05 {
            return None;
        }
        (novidade, "harmonia_fallback".to_owned(), p_h, v_h)
    };
    let pontuacao_comb = |per: f32, fase: f32| -> f32 {
        let dur = env.len() as f32 / fps;
        let mut t = fase;
        let mut soma = 0.0f32;
        let mut n = 0usize;
        while t < dur {
            soma += acento(&env, fps, t);
            n += 1;
            t += per;
        }
        if n > 0 { soma / n as f32 } else { 0.0 }
    };
    let (per_ref, fase_ref) = refinar_grade(&env, fps, p_autocorr);
    let (per_hint, fase_hint) = refinar_grade(&env, fps, p0);
    let score_ref = pontuacao_comb(per_ref, fase_ref);
    let score_hint = pontuacao_comb(per_hint, fase_hint);
    // Base: a regra que já valia no golden (o BPM de entrada quando explica
    // ≥5% mais que o pico de autocorrelação; senão o pico, com janela local
    // mais larga). As correções de nível abaixo só trocam essa base quando o
    // candidato mostra evidência própria.
    let base_hint = score_hint > score_ref * 1.05;
    let base = if base_hint {
        (per_hint, fase_hint, score_hint)
    } else {
        (per_ref, fase_ref, score_ref)
    };
    // **Nível do tempo (ADR-0042, rodada 3).** O BPM de entrada e as razões
    // racionais usuais do pulso (metade, 2/3, 3/4, 4/3, 3/2, dobro) disputam
    // pelo acento explicado na grade (média do envelope nos ataques). O golden
    // Harmonix mostrou três erros de nível no `tempo.bpm` de entrada — metade
    // (`0067`), 4:3 (`0113`) e 2:3 (`0868`) — que o pico de autocorrelação
    // dentro de ±38% não alcançava. O candidato mais rápido precisa explicar
    // 7,5% mais que o BPM de entrada; um mais lento precisa de 10% (perder
    // ataques por diluir a grade é mais fácil que ganhar acento, e sem essa
    // assimetria um 3/4 a 140 BPM lia 70 BPM). A exceção é a **oitava rápida**
    // (período pela metade): quando a grade rápida mantém ≥95% do acento médio
    // **e** a autocorrelação no período rápido é ≥5% maior que no lento, o
    // pulso real é o dobro do BPM de entrada (`0067_deep` 83 → 167 BPM).
    const BPM_NIVEL_MIN: f32 = 70.0;
    const BPM_NIVEL_MAX: f32 = 190.0;
    const RACOES_NIVEL: [f32; 7] = [0.5, 2.0 / 3.0, 0.75, 1.0, 4.0 / 3.0, 1.5, 2.0];
    let mut alternativas: Vec<(f32, f32, f32, f32)> = Vec::new();
    for razao in RACOES_NIVEL {
        if (razao - 1.0).abs() < 1.0e-6 {
            continue;
        }
        let alvo = p0 * razao;
        let bpm = 60.0 / alvo;
        if !(BPM_NIVEL_MIN..=BPM_NIVEL_MAX).contains(&bpm) {
            continue;
        }
        let (per, fase) = refinar_grade(&env, fps, alvo);
        alternativas.push((per, fase, pontuacao_comb(per, fase), razao));
    }
    let bpm_base = 60.0 / base.0;
    let mut escolhido = base;
    let mut troca_nivel = false;
    if let Some(melhor_alt) = alternativas
        .iter()
        .copied()
        .filter(|c| {
            let bpm_c = 60.0 / c.0;
            if bpm_c > bpm_base {
                c.2 > score_hint * 1.075
            } else {
                // Um período mais lento só vence se, além de explicar mais
                // acento por ponto, capturar mais acento no total: senão ele
                // está só amostrando os tempos fortes e pulando batidas com
                // som (o 6/8 sintético caía para a metade por isso).
                let total_c = c.2 / c.0;
                let total_base = base.2 / base.0;
                c.2 > score_hint * 1.10 && total_c > total_base * 1.02
            }
        })
        .filter(|c| c.2 > base.2)
        .max_by(|x, y| x.2.partial_cmp(&y.2).unwrap_or(std::cmp::Ordering::Equal))
    {
        escolhido = (melhor_alt.0, melhor_alt.1, melhor_alt.2);
        troca_nivel = true;
    }
    // Aplica a exceção da oitava rápida mesmo quando o período rápido não é o
    // máximo por média (o lento pode ganhar por acentuar só os tempos fortes).
    if !troca_nivel {
        if let Some(&(per_oct, fase_oct, score_oct, _)) =
            alternativas.iter().find(|c| (c.3 - 0.5).abs() < 0.02)
        {
            if base.0 > per_oct * 1.8
                && score_oct >= score_hint * 0.95
                && autocorrelacao_normalizada(&env, fps, per_oct)
                    > autocorrelacao_normalizada(&env, fps, per_hint) * 1.05
            {
                escolhido = (per_oct, fase_oct, score_oct);
                troca_nivel = true;
            }
        }
    }
    let (p_referencia, faixa_curva) = if troca_nivel {
        (escolhido.0, (0.80, 1.20))
    } else if base_hint {
        (base.0, (0.80, 1.20))
    } else {
        (base.0, (0.72, 1.38))
    };
    let curva = curva_periodo_local(&env, fps, p_referencia, faixa_curva, troca_nivel);
    let indices = rastrear_pulsos_dp_local(&env, fps, &curva, 100.0);
    if indices.len() < 8 {
        return None;
    }
    let batidas_s: Vec<f32> = indices.iter().map(|&i| i as f32 / fps).collect();
    let mut periodos_locais_s: Vec<f32> = batidas_s
        .windows(2)
        .map(|w| (w[1] - w[0]).max(1.0e-3))
        .collect();
    if periodos_locais_s.is_empty() {
        return None;
    }
    // Suaviza o período local (mediana de 3) sem apagar accelerando/ritard.
    if periodos_locais_s.len() >= 3 {
        let orig = periodos_locais_s.clone();
        for i in 1..periodos_locais_s.len() - 1 {
            let mut j = [orig[i - 1], orig[i], orig[i + 1]];
            j.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
            periodos_locais_s[i] = j[1];
        }
    }
    let periodo_mediano_s = mediana(&periodos_locais_s)?;
    if periodo_mediano_s <= 0.0 {
        return None;
    }
    let periodo_min_s = periodos_locais_s
        .iter()
        .copied()
        .fold(f32::INFINITY, f32::min);
    let periodo_max_s = periodos_locais_s
        .iter()
        .copied()
        .fold(f32::NEG_INFINITY, f32::max);
    // 3) Acento por batida (na banda grave/ritmo) e compasso 2..=5.
    let acentos_brutos: Vec<f32> = indices
        .iter()
        .map(|&i| {
            let lo = i.saturating_sub(2);
            let hi = (i + 4).min(env.len());
            if hi > lo {
                env[lo..hi].iter().sum::<f32>() / (hi - lo) as f32
            } else {
                0.0
            }
        })
        .collect();
    let acentos = normalizar(&acentos_brutos)?;
    let mut candidatos: Vec<(u8, u8, f32)> = COMPASSOS_GRADE
        .iter()
        .map(|&k| {
            let (fase, escore) = melhor_fase(&acentos, k);
            (k, fase, escore)
        })
        .collect();
    let rival = |cands: &[(u8, u8, f32)], excluir: u8| -> f32 {
        cands
            .iter()
            .filter(|(k, _, _)| *k != excluir)
            .map(|(_, _, e)| *e)
            .fold(f32::NEG_INFINITY, f32::max)
    };
    let mut topo = *candidatos
        .iter()
        .max_by(|a, b| a.2.partial_cmp(&b.2).unwrap_or(std::cmp::Ordering::Equal))?;
    let mut margem_compasso = topo.2 - rival(&candidatos, topo.0);
    let escores_por_compasso: Vec<f32> = (2u8..=6)
        .map(|k| {
            candidatos
                .iter()
                .find(|(kk, _, _)| *kk == k)
                .map_or(0.0, |c| c.2)
        })
        .collect();
    // O 5 é candidato a falso positivo e o 6 só entra com evidência própria:
    // exigir a mesma margem mínima evita que um 3/4 seja lido como 6 (dois
    // compassos) só porque o tempo 1 alterna de acento entre barras.
    while matches!(topo.0, 5 | 6) && margem_compasso < MARGEM_MINIMA {
        let removido = topo.0;
        if candidatos.len() <= 1 {
            break;
        }
        candidatos.retain(|(k, _, _)| *k != removido);
        topo = *candidatos
            .iter()
            .max_by(|a, b| a.2.partial_cmp(&b.2).unwrap_or(std::cmp::Ordering::Equal))?;
        margem_compasso = topo.2 - rival(&candidatos, topo.0);
    }
    let (batidas_por_compasso, fase_combinada, escore_compasso) = (topo.0, topo.1, topo.2);
    // A fase do tempo 1 dentro do compasso decidido usa o acento do bumbo
    // (banda grave) quando há percussão: a caixa marca o contratempo e soma
    // ao bumbo pode roubar a fase.
    let acentos_bumbo = if fonte.ends_with("+percussao") {
        let brutos: Vec<f32> = indices
            .iter()
            .map(|&i| {
                let lo = i.saturating_sub(2);
                let hi = (i + 4).min(grave.len());
                if hi > lo {
                    grave[lo..hi].iter().sum::<f32>() / (hi - lo) as f32
                } else {
                    0.0
                }
            })
            .collect();
        normalizar(&brutos)
    } else {
        None
    };
    let (fase_compasso, margem_fase_bumbo) = match acentos_bumbo.as_ref() {
        Some(a) => {
            let (fase, _, margem) = melhor_fase_e_margem(a, batidas_por_compasso);
            (fase, margem)
        }
        None => (fase_combinada, 0.0),
    };
    let fase_bumbo_coincide = fase_compasso == fase_combinada;
    let coerencia_bumbo_caixa = if fonte.ends_with("+percussao") {
        correlacao_pearson(&grave, &caixa)
    } else {
        None
    };
    let desvio_periodo_relativo = desvio_mediano_relativo(&periodos_locais_s, periodo_mediano_s);
    let estabilidade_periodo = 1.0 / (1.0 + 10.0 * desvio_periodo_relativo);
    let rival_nivel = alternativas
        .iter()
        .filter(|c| (c.0 - escolhido.0).abs() > 0.01 * escolhido.0)
        .map(|c| c.2)
        .fold(base.2, f32::max);
    let margem_nivel = (escolhido.2 - rival_nivel) / escolhido.2.abs().max(1.0e-6);
    let compassos_estimados = batidas_s.len() / usize::from(batidas_por_compasso.max(1));
    // O escore bruto publicado é a força do pulso: o produto antigo com a
    // margem do compasso tinha AUC < 0,5 no golden (a margem não prediz
    // acerto de batida; ver `avaliar_confianca_grade.py`).
    let confianca = forca.clamp(0.0, 1.0);
    Some(GradeRitmica {
        fonte,
        batidas_s,
        periodos_locais_s,
        tatum_divisor: 2,
        batidas_por_compasso,
        fase_compasso,
        escore_compasso,
        margem_compasso,
        bpm_mediano: 60.0 / periodo_mediano_s,
        periodo_mediano_s,
        periodo_min_s,
        periodo_max_s,
        compassos_estimados,
        confianca,
        forca_pulso: forca,
        desvio_periodo_relativo,
        estabilidade_periodo,
        margem_nivel,
        coerencia_bumbo_caixa,
        fase_bumbo_coincide,
        margem_fase_bumbo,
        escores_por_compasso,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::wav::Audio;
    use std::collections::HashMap;
    use std::f32::consts::PI;

    const TAXA: u32 = 44_100;

    /// Cliques: forte no tempo 1, fraco nos outros. Ruído determinístico curto,
    /// que é o que a novidade espectral enxerga como ataque.
    fn cliques(bpm: f32, compasso: u8, duracao_s: f32) -> Vec<f32> {
        let n = (duracao_s * TAXA as f32) as usize;
        let mut v = vec![0.0f32; n];
        let periodo = 60.0 / bpm;
        let mut k = 0usize;
        while (k as f32) * periodo < duracao_s {
            let amp = if k % usize::from(compasso) == 0 {
                1.0
            } else {
                0.25
            };
            let i0 = (k as f32 * periodo * TAXA as f32) as usize;
            for j in 0..(TAXA as usize / 250) {
                if i0 + j < n {
                    let x = ((i0 + j) as f32 * 12.9898).sin() * 43_758.547;
                    v[i0 + j] += amp * (x - x.floor() - 0.5);
                }
            }
            k += 1;
        }
        v
    }

    /// Progressão com **conteúdo harmônico**: baixo em cada batida (o tactus é
    /// onde se bate o pé) e o acorde trocando a cada compasso (o metro é a
    /// harmonia). Trem de cliques não serve: impulso puro tem energia em várias
    /// periodicidades e 2-contra-3 empata de verdade — foi o que fez o teste
    /// antigo passar com a âncora errada e falhar com a certa.
    fn progressao(bpm: f32, compasso: u8, duracao_s: f32, acordes: &[[f32; 3]]) -> Vec<f32> {
        progressao_barras(bpm, &[compasso], duracao_s, acordes, false)
    }

    /// Como `progressao`, com a fórmula variando por compasso: cada barra dura
    /// `barras[i % len]` batidas e o acorde muda na barra (alternados/aditivos).
    fn progressao_barras(
        bpm: f32,
        barras: &[u8],
        duracao_s: f32,
        acordes: &[[f32; 3]],
        acento_de_barra: bool,
    ) -> Vec<f32> {
        let n = (duracao_s * TAXA as f32) as usize;
        let mut v = vec![0.0f32; n];
        let periodo = 60.0 / bpm;
        let mut t = 0.0f32;
        let mut i = 0usize;
        while t < duracao_s {
            let acorde = acordes[i % acordes.len()];
            let compasso_s = periodo * f32::from(barras[i % barras.len()].max(1));
            let fim = (t + compasso_s).min(duracao_s);
            let mut b = 0usize;
            // batidas dentro do compasso: baixo em todas, acorde por cima
            while t + b as f32 * periodo < fim {
                let tb = t + b as f32 * periodo;
                let j0 = (tb * TAXA as f32) as usize;
                let j1 = ((tb + periodo) * TAXA as f32) as usize;
                for (k, amostra) in v.iter_mut().enumerate().take(j1.min(n)).skip(j0) {
                    let tt = k as f32 / TAXA as f32 - tb;
                    let env = (-4.0 * tt).exp();
                    let mut s = 0.0;
                    for h in 1..=6 {
                        s += env * (1.0 / h as f32) * (2.0 * PI * acorde[0] * h as f32 * tt).sin();
                    }
                    for &f in &acorde[1..] {
                        for h in 1..=4 {
                            s += 0.35
                                * env
                                * (1.0 / h as f32)
                                * (2.0 * PI * f * h as f32 * tt).sin();
                        }
                    }
                    let peso = if acento_de_barra {
                        if b == 0 { 1.0 } else { 0.25 }
                    } else {
                        1.0
                    };
                    *amostra += s * peso;
                }
                b += 1;
            }
            t += compasso_s;
            i += 1;
        }
        let pico = v.iter().copied().fold(0.0f32, f32::max);
        if pico > 0.0 {
            for x in &mut v {
                *x /= pico;
            }
        }
        v
    }

    /// Bateria sintética: bumbo nas posições `bumbo_em`, caixa em `caixa_em` e
    /// **chimbau em todas** (1-based, dentro do compasso de `compasso` batidas).
    /// O bumbo é um seno grave curto (30–110 Hz); a caixa e o chimbau, ruído
    /// branco curto em amplitudes diferentes. O chimbau em toda subdivisão não é
    /// enfeite: sem ele o padrão fica esparso, o motor escolhe a grade errada e a
    /// medida da dobra recebe uma barra que não é a barra.
    fn bateria(
        bpm: f32,
        compasso: u8,
        duracao_s: f32,
        bumbo_em: &[u8],
        caixa_em: &[u8],
    ) -> Vec<f32> {
        let n = (duracao_s * TAXA as f32) as usize;
        let mut v = vec![0.0f32; n];
        let periodo = 60.0 / bpm;
        let mut k = 0usize;
        while (k as f32) * periodo < duracao_s {
            let pos = (k % usize::from(compasso)) as u8 + 1;
            let i0 = (k as f32 * periodo * TAXA as f32) as usize;
            if bumbo_em.contains(&pos) {
                for j in 0..(TAXA as usize / 40) {
                    if i0 + j < n {
                        let t = j as f32 / TAXA as f32;
                        v[i0 + j] += (-25.0 * t).exp() * (2.0 * PI * 60.0 * t).sin();
                    }
                }
            }
            let caixa = caixa_em.contains(&pos);
            let (amp, decai) = if caixa { (0.8, 40.0) } else { (0.25, 120.0) };
            for j in 0..(TAXA as usize / 60) {
                if i0 + j < n {
                    let t = j as f32 / TAXA as f32;
                    let x = (((i0 + j) as f32 * 12.9898).sin()) * 43_758.547;
                    v[i0 + j] += amp * (-decai * t).exp() * (x - x.floor() - 0.5);
                }
            }
            k += 1;
        }
        v
    }

    fn grade_de(bpm: f32, duracao_s: f32) -> Tempo {
        let periodo = 60.0 / bpm;
        let mut batidas = Vec::new();
        let mut t = 0.0;
        while t < duracao_s {
            batidas.push(t);
            t += periodo;
        }
        Tempo {
            bpm,
            batidas_s: batidas,
        }
    }

    /// Ataques que só começam em `de_s` — o que `estimate_tempo` devolveria numa
    /// gravação cuja introdução começa depois.
    fn ataques_de(bpm: f32, de_s: f32, duracao_s: f32) -> Tempo {
        let periodo = 60.0 / bpm;
        let mut batidas = Vec::new();
        let mut t = de_s;
        while t < duracao_s {
            batidas.push(t);
            t += periodo;
        }
        Tempo {
            bpm,
            batidas_s: batidas,
        }
    }

    fn medir(amostras: Vec<f32>, tempo: &Tempo) -> Compasso {
        let audio = Audio {
            metadados: HashMap::new(),
            amostras,
            taxa: TAXA,
            canais: 1,
        };
        let spectro = Spectrogram::new(&audio, 4096, 1024);
        analisar(&spectro, TAXA, tempo)
    }

    #[test]
    fn a_ambiguidade_de_nivel_aparece_quando_o_dobro_empata() {
        // Medido no Harmonix (2026-12-09): `0340_backintime` — barra 2 com 4
        // batidas a 0,005 de escore. O motor não deve trocar a barra (o áudio não
        // separa 2 de 4), mas **tem** de dizer que o dobro empata.
        let por_compasso = [(2u8, 0.052f32), (4, 0.047), (5, 0.026)];
        let (alternativa, diferenca) =
            ambiguidade_de_nivel(2, 0.052, &por_compasso).expect("devia avisar");
        assert_eq!(alternativa, 4);
        assert!((diferenca - 0.005).abs() < 1e-6);
        // Fora da margem, não há ambiguidade a declarar.
        let separado = [(2u8, 0.500f32), (4, 0.100)];
        assert!(ambiguidade_de_nivel(2, 0.500, &separado).is_none());
        // Sem o dobro entre as alternativas, nada a dizer.
        let sem_dobro = [(3u8, 0.300f32), (5, 0.290)];
        assert!(ambiguidade_de_nivel(3, 0.300, &sem_dobro).is_none());
        // `6|4` lido como 3 (o rival 6 é avaliado só como nível): o 6 entra
        // como alternativa e declara a ambiguidade mesmo não sendo selecionável.
        let seis = [(3u8, 0.052f32), (6, 0.048)];
        let (alternativa6, diferenca6) =
            ambiguidade_de_nivel(3, 0.052, &seis).expect("rival 6 devia avisar");
        assert_eq!(alternativa6, 6);
        assert!((diferenca6 - 0.004).abs() < 1e-6);
        // Barra indeterminada não tem nível a discutir.
        assert!(ambiguidade_de_nivel(0, 0.0, &por_compasso).is_none());
    }

    #[test]
    fn o_aviso_pega_a_mesma_musica_em_dois_niveis() {
        // O caso medido no `Better`: `tempo.bpm` 101,1 e grade 67,4 — razão 1,50.
        // Não é erro de nenhum dos dois: é o mesmo pulso em composto, e o aviso
        // tem de **nomear** isso (senão é ruído).
        let aviso = aviso_de_consistencia(101.11, 0.890).expect("razão 1,5 não é conivente");
        assert!(aviso.contains("1.50"), "veio {aviso:?}");
        assert!(
            aviso.contains("composto"),
            "tem de nomear o nível, veio {aviso:?}"
        );

        // A oitava: o rastreador escolheu o dobro da grade (10 das 27 medidas).
        let oitava = aviso_de_consistencia(268.0, 0.448).expect("razão 2,0 não é conivente");
        assert!(oitava.contains("oitava"), "veio {oitava:?}");
    }

    #[test]
    fn quando_o_tempo_e_a_grade_concordam_nao_ha_aviso() {
        // Razão 1 é o caso certo — e é o de 6 das 27 medidas. Sem aviso, senão a
        // `regra` vira ruído e ninguém lê a parte que importa.
        assert_eq!(aviso_de_consistencia(120.0, 0.5), None);
        assert_eq!(
            aviso_de_consistencia(0.0, 0.5),
            None,
            "sem tempo não há o que comparar"
        );
        assert_eq!(
            aviso_de_consistencia(120.0, 0.0),
            None,
            "sem grade não há o que comparar"
        );
    }

    #[test]
    fn uma_razao_que_nao_e_nivel_e_marcada_como_suspeita() {
        // 1,13 não é oitava, ternário nem composto: ninguém sabe o que é, e o
        // motor **diz isso** em vez de escolher um nome para ela.
        let aviso = aviso_de_consistencia(135.6, 0.5).expect("razão estranha não pode passar");
        assert!(aviso.contains("não é nível conhecido"), "veio {aviso:?}");
        assert!(aviso.contains("desconfiança"), "veio {aviso:?}");
    }

    #[test]
    fn o_compasso_sai_na_unidade_do_seminima_sem_aviso_de_nivel() {
        // A.2 (2026-12-15): o caso que o gate antigo pegava — 4/4 sintético
        // limpo a 120 BPM lido na oitava (grade 60,0) — agora sai na unidade
        // certa: o semínima refinado em ~0,5 s, 4 batidas e barra ~2,0 s.
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
            [98.00, 123.47, 196.00],
        ];
        let compasso = medir(progressao(120.0, 4, 24.0, &acordes), &grade_de(120.0, 24.0));
        assert_eq!(
            compasso.batidas_por_compasso, 4,
            "regra: {}",
            compasso.regra
        );
        assert!(
            (compasso.periodo_s - 0.5).abs() < 0.02,
            "semínima devia ficar ~0,5 s, veio {}",
            compasso.periodo_s
        );
        assert!(
            (compasso.compasso_s - compasso.periodo_s * 4.0).abs() < 1e-4,
            "barra não é batida × período"
        );
        assert!(
            !compasso.regra.contains("AVISO"),
            "com a barra no semínima não há aviso de nível: {}",
            compasso.regra
        );
        assert!(compasso.aviso_de_nivel.is_none());

        // O aviso continua sendo a leitura honesta quando a grade e o BPM
        // divergem (a função pura segue testada nos casos acima); com o mesmo
        // áudio e o BPM declarado pela metade, o período refinado não é o
        // semínima do áudio e a barra dobra — o nível segue o campo declarado.
        let mut meiado = grade_de(120.0, 24.0);
        meiado.bpm = 60.0;
        let inverso = medir(progressao(120.0, 4, 24.0, &acordes), &meiado);
        assert!(
            (inverso.periodo_s - 1.0).abs() < 0.05,
            "com BPM 60 o semínima declarado é ~1,0 s, veio {}",
            inverso.periodo_s
        );
    }

    #[test]
    fn o_motor_le_cinco_por_quatro_pela_harmonia() {
        // O dono: *“com Kenny Banks Jr… descubra as mudanças de compasso sem você
        // ter referência com uma bateria.. é piano puro”*. Este é o caso mínimo
        // dele: **harmonia só** — o acorde trocando a cada cinco batidas, sem
        // percussão nenhuma.
        //
        // Até 2026-11-29 o motor lia 4 aqui (margem frágil 0,058), porque
        // `COMPASSOS` era `[2, 3, 4]`: **o 5 não estava entre os candidatos**.
        // Com o 5 na lista, a evidência que decide é a **mudança de harmonia
        // concentrada no tempo 1** — o `perfil_harmonico`, que não depende de
        // bumbo nenhum.
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
        ];
        let compasso = medir(progressao(120.0, 5, 24.0, &acordes), &grade_de(120.0, 24.0));
        assert_eq!(
            compasso.batidas_por_compasso, 5,
            "o 5/4 tem de sair da harmonia sozinha — regra: {}",
            compasso.regra
        );
        assert!(
            compasso.margem >= MARGEM_MINIMA,
            "e não pode ser leitura frágil: margem {} (regra: {})",
            compasso.margem,
            compasso.regra
        );
        assert!(
            compasso.leitura.sugestao().contains("5/4"),
            "a sugestão para o músico tem de dizer 5/4: {:?}",
            compasso.leitura.sugestao()
        );

        // O nível acompanha o semínima refinado: barra ~2,5 s e sem aviso.
        assert!(
            (compasso.periodo_s - 0.5).abs() < 0.03,
            "semínima devia ficar ~0,5 s, veio {}",
            compasso.periodo_s
        );
        assert!(
            (compasso.compasso_s - 2.5).abs() < 0.15,
            "barra 5/4 devia ficar ~2,5 s, veio {}",
            compasso.compasso_s
        );
        assert!(
            !compasso.regra.contains("AVISO"),
            "nível resolvido não deve emitir aviso: {}",
            compasso.regra
        );
    }

    #[test]
    fn a_grade_so_e_confiavel_com_as_tres_condicoes() {
        // Barra no nível errado é pior que barra nenhuma: o músico conta errado.
        // A confiança da grade exige as três coisas juntas.
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
            [98.00, 123.47, 196.00],
        ];
        let mut compasso = medir(progressao(120.0, 4, 24.0, &acordes), &grade_de(120.0, 24.0));

        // (a) O sintético limpo passou a passar depois do A.2 (2026-12-15): a
        // barra é medida no semínima refinado, então o nível não discute mais.
        assert!(compasso.grade_confiavel(), "regra: {}", compasso.regra);
        assert!(
            compasso.aviso_de_nivel.is_none(),
            "semínima refinado não deve carregar aviso de nível"
        );

        // (b) Com as três condições satisfeitas, a grade passa a ser confiável.
        compasso.margem = 0.2;
        compasso.aviso_de_nivel = None;
        compasso.batidas_por_compasso = 4;
        assert!(compasso.grade_confiavel());

        // (c) E cada condição, sozinha, derruba.
        compasso.margem = 0.01;
        assert!(!compasso.grade_confiavel(), "margem frágil não é grade");
        compasso.margem = 0.2;
        compasso.aviso_de_nivel = Some("razão 2.00 — a oitava".to_owned());
        assert!(!compasso.grade_confiavel(), "nível discordante não é grade");
        compasso.aviso_de_nivel = None;
        compasso.batidas_por_compasso = 0;
        assert!(!compasso.grade_confiavel(), "indeterminado não é grade");
    }

    #[test]
    fn trecho_lido_em_dois_nao_deixa_o_quatro_instavel() {
        // Acento a cada duas batidas: cada bloco prefere o dois.
        let acentos: Vec<f32> = (0..128)
            .map(|i| if i % 2 == 0 { 1.0 } else { 0.1 })
            .collect();
        let (instavel, discordantes, blocos) = estabilidade_metrica(&acentos, &acentos, 4, 0);
        assert!(!instavel, "{discordantes} de {blocos} blocos");
    }

    #[test]
    fn acha_o_compasso_quaternario() {
        // 120 BPM, 4/4: baixo em cada batida e acorde trocando a cada compasso.
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
            [98.00, 123.47, 196.00],
        ];
        let audio = progressao(120.0, 4, 40.0, &acordes);
        let compasso = medir(audio, &grade_de(120.0, 40.0));
        assert_eq!(
            compasso.batidas_por_compasso, 4,
            "regra: {}",
            compasso.regra
        );
    }

    #[test]
    fn acha_a_valsa_ternaria() {
        // 150 BPM, 3/4 — o compasso que o gabarito de domínio cobrou.
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
            [98.00, 123.47, 196.00],
        ];
        let audio = progressao(150.0, 3, 30.0, &acordes);
        let compasso = medir(audio, &grade_de(150.0, 30.0));
        assert_eq!(
            compasso.batidas_por_compasso, 3,
            "regra: {}",
            compasso.regra
        );
    }

    #[test]
    fn ve_o_compasso_fantasma_e_conta_a_entrada() {
        // 4/4 a 120 BPM: compasso de 2 s, batida de 0,5 s. O primeiro som só
        // aparece em 1,0 s — o **tempo 3** do primeiro compasso. O tempo 1 e o
        // tempo 2 desse compasso ninguém tocou: é o compasso fantasma. Contar a
        // barra a partir da primeira nota erraria por dois tempos.
        let mut audio = cliques(120.0, 4, 40.0);
        let corte = (1.0 * TAXA as f32) as usize;
        for a in audio.iter_mut().take(corte) {
            *a = 0.0;
        }
        let compasso = medir(audio, &ataques_de(120.0, 1.0, 40.0));
        assert_eq!(
            compasso.batidas_por_compasso, 4,
            "regra: {}",
            compasso.regra
        );
        assert_eq!(
            compasso.entrada_no_tempo, 3,
            "esperava entrada no tempo 3, regra: {}",
            compasso.regra
        );
        assert!(
            compasso.regra.contains("fantasma"),
            "a regra tem de nomear o compasso fantasma: {}",
            compasso.regra
        );
    }

    #[test]
    fn compasso_composto_nao_vira_quatro() {
        // Pulso de 6/8: acento a cada 3 pulsos. A leitura certa é 2 (tactus de
        // semínima pontuada) ou 3/6 (colcheia); **4 é o erro** que o gabarito de
        // domínio pegou em músicas reais de 6/8 e 3/4 — e era o que o motor
        // devolvia antes de trocar a âncora de fronteira de acorde por novidade
        // de croma.
        let audio = cliques(240.0, 3, 30.0);
        let compasso = medir(audio, &grade_de(240.0, 30.0));
        assert_ne!(
            compasso.batidas_por_compasso, 4,
            "6/8 lido como 4/4: {}",
            compasso.regra
        );
    }

    #[test]
    fn a_caixa_do_tempo_quatro_e_o_composto() {
        // 6/8 de banda: bumbo no 1, caixa no 4 de seis. É o "TÁ" que o músico
        // ouve como a virada — e o que a novidade espectral única apagava.
        let audio = bateria(120.0, 6, 30.0, &[1], &[4]);
        let compasso = medir(audio, &grade_de(120.0, 30.0));
        assert!(compasso.batidas_por_compasso > 0, "{}", compasso.regra);
        assert_eq!(
            maior_posicao(&compasso.bandas.bumbo),
            1,
            "bumbo fora do tempo 1"
        );
        assert_eq!(
            compasso.bandas.backbeat(),
            compasso.batidas_por_compasso + 1,
            "a caixa do tempo 4 de 6 deveria cair na virada da metade: {:?}",
            compasso.bandas.caixa
        );
    }

    #[test]
    fn a_caixa_dos_tempos_dois_e_tres_nao_e_composto() {
        // 3/4: bumbo no 1, caixa no 2 e no 3. As duas metades ficam iguais —
        // e é isso que separa 3/4 de 6/8, não a taxa de ataque (que é a mesma).
        let audio = bateria(120.0, 3, 30.0, &[1], &[2, 3]);
        let compasso = medir(audio, &grade_de(120.0, 30.0));
        assert!(compasso.batidas_por_compasso > 0, "{}", compasso.regra);
        // O bumbo marca o tempo 1 das **duas** barras do perfil; com o grid
        // refinado, a estabilidade do empate entre a 1ª e a 2ª barra pode
        // escolher a 2ª (posição m+1). O que importa é cair no tempo 1.
        let pos_bumbo = maior_posicao(&compasso.bandas.bumbo);
        assert_eq!(
            (pos_bumbo - 1) % compasso.batidas_por_compasso,
            0,
            "bumbo fora do tempo 1: posição {pos_bumbo} num compasso de {} ({:?})",
            compasso.batidas_por_compasso,
            compasso.bandas.bumbo
        );
        assert_ne!(
            compasso.bandas.backbeat(),
            compasso.batidas_por_compasso + 1,
            "a caixa do 3/4 não cai na virada da metade: {:?}",
            compasso.bandas.caixa
        );
    }

    #[test]
    fn a_correlacao_encontra_o_periodo_do_envelope() {
        // Envelope com ataques a cada 10 quadros: no deslocamento de 1,0 s
        // (10 quadros a 10 fps) a correlação é máxima; fora do período, cai.
        let mut nv = vec![0.0f32; 400];
        for i in (0..400).step_by(10) {
            nv[i] = 1.0;
        }
        assert!(
            correlacao(&nv, 10.0, 1.0) > 0.9,
            "não achou o período: {}",
            correlacao(&nv, 10.0, 1.0)
        );
        assert!(
            correlacao(&nv, 10.0, 0.7).abs() < 0.2,
            "achou período onde não há: {}",
            correlacao(&nv, 10.0, 0.7)
        );
    }

    #[test]
    fn a_correlacao_corrige_o_tamanho_da_janela() {
        // A comparação entre `T/2` e `T/3` só é justa porque a correção
        // `n/(n-k)` compensa a queda do número de pares. Sem ela, um envelope
        // perfeitamente periódico parece menos periódico no lag maior — e o
        // composto era lido como simples.
        let mut nv = vec![0.0f32; 600];
        for i in (0..600).step_by(8) {
            nv[i] = 1.0;
        }
        let perto = correlacao(&nv, 10.0, 0.8);
        let longe = correlacao(&nv, 10.0, 1.6);
        assert!(
            (perto - longe).abs() < 0.15,
            "a correção não compensou: {perto:.3} contra {longe:.3}"
        );
    }

    #[test]
    fn a_sugestao_vem_marcada_como_sugestao() {
        // O nome erra 7 de 8 no gabarito independente: apresentá-lo sem a marca
        // seria vender palpite como medida. E a alternativa é a resposta
        // principal, não um consolo.
        let leitura = Leitura {
            batidas: 3,
            compasso_s: 2.4,
            dobra: Dobra::EmDois,
            margem_dobra: 0.24,
            lag_ratio: 0.0,
            pos_harm_primaria: 1,
            pos_harm_secundaria: 0,
            razao_harm_secundaria: 0.0,
            subdivisao_6: [0.0; 6],
            nome: Some("6/8".into()),
            alternativas: vec!["3/4".into(), "6/8".into()],
            fonte: "percussão".into(),
            regra: String::new(),
        };
        let texto = leitura.sugestao();
        assert!(
            texto.contains("relação bumbo×caixa"),
            "leitura da percussão não é sugestão: {texto}"
        );
        assert!(
            texto.contains("registre com {time: 6/8}"),
            "a leitura da percussão convida a registrar: {texto}"
        );
        assert!(
            !texto.contains("(sugestão)"),
            "a percussão mede 6 de 6 — não é sugestão: {texto}"
        );

        // A leitura do **envelope** continua marcada como sugestão: ela acerta
        // 1 de 8 no gabarito, e apresentá-la sem a marca seria vender palpite.
        let envelope = Leitura {
            batidas: 3,
            compasso_s: 2.4,
            dobra: Dobra::EmDois,
            margem_dobra: 0.24,
            lag_ratio: 0.0,
            pos_harm_primaria: 1,
            pos_harm_secundaria: 0,
            razao_harm_secundaria: 0.0,
            subdivisao_6: [0.0; 6],
            nome: Some("6/8".into()),
            alternativas: vec!["3/4".into(), "6/8".into()],
            fonte: "envelope".into(),
            regra: String::new(),
        };
        let texto = envelope.sugestao();
        assert!(texto.contains("6/8 (sugestão)"), "sem a marca: {texto}");
        assert!(texto.contains("ou 3/4"), "alternativa sumiu: {texto}");
        assert!(
            !texto.contains("ou 6/8"),
            "o nome repetido na alternativa soa como erro: {texto}"
        );
        // Sem nome e sem alternativa não há o que dizer — comentário que não
        // informa é ruído na cifra.
        let mudo = Leitura {
            batidas: 4,
            ..Leitura::default()
        };
        assert!(mudo.sugestao().is_empty(), "falou sem ter o que dizer");
    }

    #[test]
    fn o_nome_do_compasso_sai_da_dobra_e_das_batidas() {
        // A mesma barra de seis subdivisões tem dois nomes: três batidas que se
        // dobram em três são `3/4` (três grupos de duas); três que se dobram em
        // dois são `6/8` (dois grupos de três). É a regra que o nome não pode
        // violar — e é por isso que contar subdivisões não nomeia nada.
        assert_eq!(nome_do_compasso(3, Dobra::EmTres), Some("3/4"));
        assert_eq!(nome_do_compasso(3, Dobra::EmDois), Some("6/8"));
        assert_eq!(nome_do_compasso(4, Dobra::EmDois), Some("4/4"));
        assert_eq!(nome_do_compasso(2, Dobra::EmDois), Some("2/4"));
        // Sem dobra decidida não há nome — e aí o motor **oferece** as duas.
        assert_eq!(nome_do_compasso(3, Dobra::Indeterminada), None);
        assert_eq!(
            alternativas_de(3),
            vec!["3/4".to_string(), "6/8".to_string()],
            "a falta de informação tem de virar escolha, não palpite"
        );
        assert!(alternativas_de(4).is_empty(), "4/4 não tem alternativa");
    }

    #[test]
    fn silencio_nao_decide_a_dobra() {
        let compasso = medir(vec![0.0; TAXA as usize * 20], &grade_de(120.0, 20.0));
        assert_eq!(compasso.dobra, Dobra::Indeterminada);
        assert_eq!(compasso.margem_dobra, 0.0);
    }

    #[test]
    fn silencio_nao_inventa_compasso() {
        let compasso = medir(vec![0.0; TAXA as usize * 20], &grade_de(120.0, 20.0));
        assert_eq!(compasso.batidas_por_compasso, 0);
        assert_eq!(compasso.compasso_s, 0.0, "barra inventada no silêncio");
    }

    #[test]
    fn a_barra_em_segundos_e_o_invariante() {
        // 120 bpm: batida de 0,5 s. Quatro batidas dão barra de 2,0 s — e é
        // esse número, não o par (BPM, batidas), que o áudio fixa: a mesma
        // barra pode ser lida como 4 batidas de 0,5 s ou 3 de 0,667 s.
        let audio = cliques(120.0, 4, 30.0);
        let compasso = medir(audio, &grade_de(120.0, 30.0));
        assert!(compasso.batidas_por_compasso > 0, "{}", compasso.regra);
        let produto = compasso.periodo_s * f32::from(compasso.batidas_por_compasso);
        assert!(
            (compasso.compasso_s - produto).abs() < 1e-4,
            "barra {} não é batida {} x {}",
            compasso.compasso_s,
            compasso.periodo_s,
            compasso.batidas_por_compasso
        );
        assert!(
            (compasso.compasso_s - 2.0).abs() < 0.15,
            "barra {} s, esperada ~2,0 s",
            compasso.compasso_s
        );
    }

    #[test]
    fn a_oitava_do_ternario_arbitra_3_4_e_6_8() {
        // 3/4 a 165 BPM (barra 1,09 s) com o tempo declarado na metade (82,5):
        // a oitava do ternário sobe a grade para o semínima e a barra fica 1×.
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
        ];
        let audio = progressao(165.0, 3, 24.0, &acordes);
        let mut tempo = grade_de(165.0, 24.0);
        tempo.bpm = 82.5;
        let compasso = medir(audio, &tempo);
        assert_eq!(
            compasso.batidas_por_compasso, 3,
            "regra: {}",
            compasso.regra
        );
        assert!(
            (compasso.compasso_s - 3.0 * 60.0 / 165.0).abs() < 0.06,
            "barra {} s, esperada ~1,09 s (regra: {})",
            compasso.compasso_s,
            compasso.regra
        );

        // 6/8: o áudio ataca a cada barra de 6/8 (2,4 s) e o tempo declarado
        // está no nível da colcheia (150, período 0,4 s): a leitura em 3
        // batidas de 0,4 s daria meia barra (1,2 s); a arbitragem sobe a
        // unidade para o semínima (0,8 s) e a barra fica 2,4 s com 3 batidas.
        let audio = progressao(25.0, 1, 24.0, &acordes);
        let compasso = medir(audio, &grade_de(150.0, 24.0));
        assert!(
            compasso.batidas_por_compasso > 0,
            "regra: {}",
            compasso.regra
        );
        assert!(
            (compasso.compasso_s - 2.4).abs() < 0.2,
            "barra {} s, esperada ~2,4 s para 6/8 (regra: {})",
            compasso.compasso_s,
            compasso.regra
        );
    }

    #[test]
    fn a_percussao_nao_sobrescreve_a_leitura_do_envelope() {
        let mut leitura = Leitura {
            batidas: 3,
            compasso_s: 2.38,
            dobra: Dobra::EmDois,
            margem_dobra: 0.4,
            nome: Some("6/8".into()),
            alternativas: vec!["3/4".into(), "6/8".into()],
            fonte: "envelope".into(),
            regra: "envelope".into(),
            ..Leitura::default()
        };
        let caixa = crate::percussao::BumboCaixa {
            periodo_bumbo_s: 2.38,
            dobra: 2,
            ..crate::percussao::BumboCaixa::default()
        };
        leitura.reconciliar(&caixa);
        assert_eq!(leitura.batidas, 3);
        assert_eq!(leitura.compasso_s, 2.38);
        assert_eq!(leitura.nome.as_deref(), Some("6/8"));
        assert_eq!(leitura.fonte, "envelope+percussão");
        assert!(leitura.regra.contains("bumbo×caixa"));
    }

    #[test]
    fn compassos_alternados_nao_ganham_grade_unica() {
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
            [98.00, 123.47, 196.00],
        ];
        // 8 compassos de 4/4: estável, grade confiável.
        let estavel = medir(progressao(120.0, 4, 32.0, &acordes), &grade_de(120.0, 32.0));
        assert!(!estavel.metrica_instavel, "regra: {}", estavel.regra);
        // 4/4 alternando com 5/4 (fórmula muda a cada barra): a grade única
        // não se sustenta em todos os blocos e o motor não publica grade.
        // Blocos de 8 barras alternando 4/4 e 5/4 (fórmula muda por seção).
        let alternado = medir(
            progressao_barras(
                120.0,
                &[4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5],
                72.0,
                &acordes,
                true,
            ),
            &grade_de(120.0, 72.0),
        );
        assert!(
            alternado.metrica_instavel,
            "alternado 4/5 devia marcar instabilidade: {}",
            alternado.regra
        );
        assert!(
            !alternado.grade_confiavel(),
            "alternado não pode publicar grade única: {}",
            alternado.regra
        );
    }

    #[test]
    fn o_cinco_por_quatro_arbitra_a_oitava_do_tempo_e_le_os_grupos() {
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
        ];
        // 5/4 a 120 BPM (barra 2,5 s) com o tempo declarado na metade (60) e no
        // dobro (240): a arbitragem de oitava do cinco devolve a barra de 2,5 s.
        let audio = progressao(120.0, 5, 24.0, &acordes);
        for bpm in [60.0f32, 240.0] {
            let compasso = medir(audio.clone(), &grade_de(bpm, 24.0));
            assert_eq!(
                compasso.batidas_por_compasso, 5,
                "bpm {bpm}: regra {}",
                compasso.regra
            );
            assert!(
                (compasso.compasso_s - 2.5).abs() < 0.15,
                "bpm {bpm}: barra {} s, esperada ~2,5 s (regra: {})",
                compasso.compasso_s,
                compasso.regra
            );
        }
        // As duas subdivisões aditivas do 5/4 (3+2 e 2+3: bumbo no 1 e caixa
        // no 4 ou no 3) continuam sendo 5/4, não 4/4 nem 3/4.
        for caixa in [4u8, 3] {
            let bateria = bateria(120.0, 5, 30.0, &[1], &[caixa]);
            let compasso = medir(bateria, &grade_de(120.0, 30.0));
            assert_eq!(
                compasso.batidas_por_compasso, 5,
                "5/4 com caixa em {caixa}: regra {}",
                compasso.regra
            );
            assert!(
                (compasso.compasso_s - 2.5).abs() < 0.15,
                "barra {} s, esperada ~2,5 s",
                compasso.compasso_s
            );
        }
    }

    #[test]
    fn a_estrutura_ternaria_so_vira_3_4_com_contraste_confirmado() {
        // Medido no corpus de 40 (2026-11-24): as 15 leituras `3/4` decididas
        // vinham de contrastes **abaixo de 1** (`0,65` contra `0,60`; `0,57`
        // contra `0,45`) — nenhuma evidência, só um número maior que o outro. O
        // gabarito independente fica em `1,24 · 1,76 · 2,08`.
        let mut caixa = crate::percussao::BumboCaixa {
            periodo_bumbo_s: 1.77,
            escore_68: 0.60,
            escore_34: 0.65,
            dobra: 3,
            ..crate::percussao::BumboCaixa::default()
        };

        let mut fraca = Leitura::default();
        fraca.reconciliar(&caixa);
        assert_eq!(fraca.nome, None, "afirmou `3/4` com contraste 0,65");
        assert!(
            fraca.alternativas.contains(&"3/4".to_owned()),
            "a oferta tem de incluir `3/4`: {:?}",
            fraca.alternativas
        );
        assert_eq!(fraca.batidas, 3, "a estrutura ternária é medida");

        // O mesmo com o contraste do `mull-of-kintyre`, do gabarito.
        caixa.escore_68 = 0.64;
        caixa.escore_34 = 2.08;
        let mut firme = Leitura::default();
        firme.reconciliar(&caixa);
        assert_eq!(firme.nome.as_deref(), Some("3/4"));
        assert!(firme.alternativas.is_empty());
        assert_eq!(firme.compasso_s, 1.77, "a barra vem da percussão");

        // **E a barra tem de ser plausível.** `Oficina G3 · Meus Passos` tem
        // contraste 2,04 — **maior que o `binky` do gabarito (1,24)** — e o
        // veredito do dono é `4/4`, com barra de 0,43 s (421 BPM por batida de
        // `3/4`). O contraste **não separa**; a barra separa.
        caixa.periodo_bumbo_s = 0.43;
        caixa.escore_34 = 2.04;
        let mut barra_impossivel = Leitura::default();
        barra_impossivel.reconciliar(&caixa);
        assert_eq!(
            barra_impossivel.nome, None,
            "afirmou `3/4` com barra de 0,43 s (421 BPM por batida)"
        );
        assert!(
            barra_impossivel.regra.contains("faixa fisiológica"),
            "{}",
            barra_impossivel.regra
        );
    }
    #[test]
    fn medir_por_janela_le_o_metro_local_de_4_4_e_de_5_4() {
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
            [98.00, 123.47, 196.00],
            [146.83, 185.00, 220.00],
        ];
        for (compasso, esperado) in [(4u8, 4u8), (5u8, 5u8)] {
            let audio = Audio {
                metadados: HashMap::new(),
                amostras: progressao(120.0, compasso, 24.0, &acordes[..usize::from(compasso)]),
                taxa: TAXA,
                canais: 1,
            };
            let spectro = Spectrogram::new(&audio, 4096, 1024);
            let blocos = medir_por_janela(&spectro, TAXA, 16.0, 8.0);
            assert!(!blocos.is_empty(), "compasso {compasso}: sem janela");
            assert!(
                blocos.iter().all(|b| b.batidas_por_compasso == esperado),
                "compasso {compasso}: {:?}",
                blocos
                    .iter()
                    .map(|b| (b.batidas_por_compasso, b.bpm, b.margem))
                    .collect::<Vec<_>>()
            );
            assert!(
                blocos.iter().all(|b| b.batidas_por_razao.is_some()),
                "compasso {compasso}: razão grave {:?}",
                blocos
                    .iter()
                    .map(|b| (
                        b.batidas_por_razao,
                        b.razao_banda,
                        b.pulso_banda_s,
                        b.barra_banda_s
                    ))
                    .collect::<Vec<_>>()
            );
            assert!(
                blocos
                    .iter()
                    .all(|b| (b.bpm - 120.0).abs() < 8.0 && b.margem > 0.0),
                "compasso {compasso}: BPM/margem fora: {:?}",
                blocos.iter().map(|b| (b.bpm, b.margem)).collect::<Vec<_>>()
            );
        }
        let vazio = Audio {
            metadados: HashMap::new(),
            amostras: progressao(120.0, 4, 8.0, &acordes[..4]),
            taxa: TAXA,
            canais: 1,
        };
        let spectro = Spectrogram::new(&vazio, 4096, 1024);
        assert!(medir_por_janela(&spectro, TAXA, 2.0, 1.0).is_empty());
    }

    #[test]
    fn a_grade_continua_rastreia_pulsos_e_le_4_4_e_5_4() {
        let acordes = [
            [130.81f32, 164.81, 196.00],
            [110.00, 130.81, 164.81],
            [87.31, 130.81, 174.61],
            [98.00, 123.47, 196.00],
            [146.83, 185.00, 220.00],
        ];
        for (compasso, esperado) in [(4u8, 4u8), (5u8, 5u8)] {
            let audio = Audio {
                metadados: HashMap::new(),
                amostras: progressao_barras(
                    120.0,
                    &[compasso],
                    30.0,
                    &acordes[..usize::from(compasso)],
                    true,
                ),
                taxa: TAXA,
                canais: 1,
            };
            let grade = rastrear_grade(&audio)
                .unwrap_or_else(|| panic!("compasso {compasso}: sem grade contínua"));
            assert_eq!(
                grade.batidas_por_compasso, esperado,
                "compasso {compasso}: escores {:?} · votos {:?} · margem {}",
                grade.escores_por_compasso, grade.votos_dos_blocos, grade.margem_compasso
            );
            assert!(
                (grade.bpm_mediano - 120.0).abs() < 4.0,
                "compasso {compasso}: BPM mediano {}",
                grade.bpm_mediano
            );
            assert!(
                grade.margem_compasso >= MARGEM_MINIMA,
                "compasso {compasso}: margem {} (escores {:?})",
                grade.margem_compasso,
                grade.escores_por_compasso
            );
            let vencedor_blocos = grade
                .votos_dos_blocos
                .iter()
                .filter(|&&k| k == esperado)
                .count();
            assert!(
                vencedor_blocos * 2 > grade.votos_dos_blocos.len(),
                "compasso {compasso}: votos {:?}",
                grade.votos_dos_blocos
            );
            assert!(
                grade.confiavel(),
                "compasso {compasso}: grade deveria ser confiável"
            );
        }
    }

    #[test]
    fn grade_continua_abstem_sem_margem_ou_sem_maioria_de_blocos() {
        let mut grade = GradeContinua {
            batidas_s: (0..40).map(|i| i as f32 * 0.5).collect(),
            bpm_mediano: 120.0,
            periodo_mediano_s: 0.5,
            periodo_min_s: 0.5,
            periodo_max_s: 0.5,
            batidas_por_compasso: 4,
            fase_compasso: 0,
            margem_compasso: 0.2,
            escore_compasso: 0.4,
            escores_por_compasso: vec![0.0; 6],
            votos_dos_blocos: vec![4, 4, 4, 5],
            compassos_estimados: 10,
        };
        assert!(grade.confiavel());
        grade.margem_compasso = 0.01;
        assert!(!grade.confiavel(), "margem abaixo do mínimo deve abster");
        grade.margem_compasso = 0.2;
        grade.votos_dos_blocos = vec![4, 4, 5, 5];
        assert!(!grade.confiavel(), "maioria dividida deve abster");
        grade.votos_dos_blocos = vec![4, 4, 4, 4];
        grade.batidas_por_compasso = 0;
        assert!(!grade.confiavel(), "compasso 0 deve abster");
    }

    #[test]
    fn grade_ritmica_acompanha_cozinha_e_resolve_tatum() {
        let audio = Audio {
            metadados: HashMap::new(),
            amostras: bateria(120.0, 4, 12.0, &[1], &[3]),
            taxa: TAXA,
            canais: 1,
        };
        let grade = grade_ritmica(&audio, 120.0, None)
            .expect("bumbo e caixa a 120 BPM devem produzir grade");
        assert!(
            (grade.bpm_mediano - 120.0).abs() < 4.0,
            "BPM mediano {}",
            grade.bpm_mediano
        );
        assert!(grade.batidas_s.len() >= 16, "batidas {:?}", grade.batidas_s);
        assert_eq!(grade.tatum_divisor, 2);
        assert_eq!(grade.periodos_locais_s.len() + 1, grade.batidas_s.len());
        let t = grade.batidas_s[2] + 0.5 * grade.periodos_locais_s[2];
        let pos = grade.posicao(t).expect("posição");
        assert!((pos.fracao_da_batida - 0.5).abs() < 0.12, "{pos:?}");
        assert!(
            pos.distancia_tatum_s.abs() < 0.04,
            "o meio da batida é tatum: {pos:?}"
        );
        assert!((pos.tatum_s - 0.25).abs() < 0.04, "{pos:?}");
    }

    #[test]
    fn grade_ritmica_escolhe_tempo_1_pelo_bumbo_no_4_4() {
        // Bumbo no tempo 1, caixa no 2 e no 4: o tempo 1 é a batida do bumbo.
        let audio = Audio {
            metadados: HashMap::new(),
            amostras: bateria(120.0, 4, 12.0, &[1], &[2, 4]),
            taxa: TAXA,
            canais: 1,
        };
        let grade = grade_ritmica(&audio, 120.0, None).expect("grade 4/4 com bumbo e caixa");
        assert_eq!(grade.batidas_por_compasso, 4, "{grade:?}");
        let k = usize::from(grade.batidas_por_compasso);
        let fase = usize::from(grade.fase_compasso);
        let downbeats: Vec<f32> = grade
            .batidas_s
            .iter()
            .enumerate()
            .filter(|(i, _)| i % k == fase)
            .map(|(_, &t)| t)
            .collect();
        let no_tempo_1 = downbeats
            .iter()
            .filter(|&&t| {
                let resto = (t / 2.0).fract();
                resto.min(1.0 - resto) * 2.0 <= 0.12
            })
            .count();
        assert!(
            no_tempo_1 >= downbeats.len().saturating_sub(1),
            "downbeats deviam cair no tempo 1 da barra (2 s): {downbeats:?}"
        );
    }

    #[test]
    fn grade_ritmica_le_seis_oito_com_seis_batidas_por_compasso() {
        // 6/8 a 150 BPM (colcheia): bumbo forte no tempo 1, caixa no 4 e
        // chimbau fraco nos seis — o ciclo de 6 batidas tem de sobreviver.
        let (bpm, compasso, duracao) = (150.0f32, 6usize, 12.0f32);
        let periodo = 60.0 / bpm;
        let n = (TAXA as f32 * duracao) as usize;
        let mut v = vec![0.0f32; n];
        let mut k = 0usize;
        while (k as f32) * periodo < duracao {
            let pos = k % compasso;
            let i0 = (k as f32 * periodo * TAXA as f32) as usize;
            if pos == 0 {
                for j in 0..(TAXA as usize / 40) {
                    if i0 + j < n {
                        let t = j as f32 / TAXA as f32;
                        v[i0 + j] += 1.0 * (-25.0 * t).exp() * (2.0 * PI * 60.0 * t).sin();
                    }
                }
            } else if pos == 3 {
                for j in 0..(TAXA as usize / 60) {
                    if i0 + j < n {
                        let t = j as f32 / TAXA as f32;
                        let x = ((i0 + j) as f32 * 12.9898).sin() * 43_758.547;
                        v[i0 + j] += 0.6 * (-40.0 * t).exp() * (x - x.floor() - 0.5);
                    }
                }
            }
            for j in 0..(TAXA as usize / 120) {
                if i0 + j < n {
                    let t = j as f32 / TAXA as f32;
                    let x = ((i0 + j) as f32 * 7.9898).sin() * 23_758.547;
                    v[i0 + j] += 0.12 * (-100.0 * t).exp() * (x - x.floor() - 0.5);
                }
            }
            k += 1;
        }
        let audio = Audio {
            metadados: HashMap::new(),
            amostras: v,
            taxa: TAXA,
            canais: 1,
        };
        let grade = grade_ritmica(&audio, bpm, None).expect("grade 6/8");
        assert_eq!(grade.batidas_por_compasso, 6, "{grade:?}");
        assert!(
            (grade.bpm_mediano - bpm).abs() < 5.0,
            "BPM mediano {}",
            grade.bpm_mediano
        );
        let fase = usize::from(grade.fase_compasso);
        let down: Vec<f32> = grade
            .batidas_s
            .iter()
            .enumerate()
            .filter(|(i, _)| i % 6 == fase)
            .map(|(_, &t)| t)
            .take(3)
            .collect();
        assert!(down.len() >= 2, "downbeats insuficientes: {down:?}");
        assert!(
            down.iter().all(|&t| {
                let r = (t / (6.0 * periodo)).fract();
                r.min(1.0 - r) * 6.0 * periodo <= 0.12
            }),
            "downbeats deviam cair no tempo 1 da barra de 6/8: {down:?}"
        );
    }

    #[test]
    fn grade_ritmica_acompanha_aceleracao_local() {
        // Kick + caixa a 100 BPM no começo e 140 BPM no fim: o pulso local tem
        // de encurtar; o BPM global sozinho não explica os dois trechos.
        let n = (20.0 * TAXA as f32) as usize;
        let mut v = vec![0.0f32; n];
        let mut t = 0.15f32;
        while t < 19.8 {
            let progresso = t / 20.0;
            let bpm = 100.0 + 40.0 * progresso;
            let periodo = 60.0 / bpm;
            let i0 = (t * TAXA as f32) as usize;
            for j in 0..(TAXA as usize / 25) {
                if i0 + j < n {
                    let tt = j as f32 / TAXA as f32;
                    let x = (((i0 + j) as f32 * 12.9898).sin()) * 43_758.547;
                    let ruido = x - x.floor() - 0.5;
                    v[i0 + j] += 0.9 * (-30.0 * tt).exp() * (2.0 * PI * 60.0 * tt).sin()
                        + 0.5 * (-70.0 * tt).exp() * ruido;
                }
            }
            t += periodo;
        }
        let audio = Audio {
            metadados: HashMap::new(),
            amostras: v,
            taxa: TAXA,
            canais: 1,
        };
        let grade = grade_ritmica(&audio, 120.0, None).expect("grade com tempo variável");
        assert!(
            grade.periodo_max_s > 0.54,
            "início (~100 BPM) devia ser mais lento: {:.3}–{:.3}",
            grade.periodo_min_s,
            grade.periodo_max_s
        );
        assert!(
            grade.periodo_min_s < 0.47,
            "fim (~140 BPM) devia ser mais rápido: {:.3}–{:.3}",
            grade.periodo_min_s,
            grade.periodo_max_s
        );
        let inicio = grade.periodos_locais_s.iter().take(3).sum::<f32>() / 3.0;
        let fim = grade.periodos_locais_s.iter().rev().take(3).sum::<f32>() / 3.0;
        assert!(
            inicio > fim + 0.06,
            "período devia encurtar: início {inicio:.3}, fim {fim:.3}"
        );
    }

    #[test]
    fn grade_ritmica_abstem_em_silencio() {
        let audio = Audio {
            metadados: HashMap::new(),
            amostras: vec![0.0f32; TAXA as usize * 4],
            taxa: TAXA,
            canais: 1,
        };
        assert!(grade_ritmica(&audio, 120.0, None).is_none());
    }

    #[test]
    fn grade_ritmica_confiavel_usa_a_margem_do_compasso() {
        let base = GradeRitmica {
            fonte: "teste".into(),
            batidas_s: (0..9).map(|i| i as f32 * 0.5).collect(),
            periodos_locais_s: vec![0.5; 8],
            tatum_divisor: 2,
            batidas_por_compasso: 4,
            fase_compasso: 0,
            escore_compasso: 0.10,
            margem_compasso: 0.02,
            bpm_mediano: 120.0,
            periodo_mediano_s: 0.5,
            periodo_min_s: 0.5,
            periodo_max_s: 0.5,
            compassos_estimados: 2,
            confianca: 0.008,
            forca_pulso: 0.2,
            desvio_periodo_relativo: 0.0,
            estabilidade_periodo: 1.0,
            margem_nivel: 0.1,
            coerencia_bumbo_caixa: None,
            fase_bumbo_coincide: true,
            margem_fase_bumbo: 0.0,
            escores_por_compasso: vec![0.0; 5],
        };
        assert!(
            !base.confiavel(),
            "margem 0,02 abaixo de MARGEM_MINIMA deve marcar fraca"
        );
        let mut forte = base.clone();
        forte.margem_compasso = MARGEM_MINIMA;
        assert!(forte.confiavel(), "margem no limiar já decide");
        let mut sem_compasso = forte.clone();
        sem_compasso.batidas_por_compasso = 0;
        assert!(!sem_compasso.confiavel(), "compasso 0 não é grade");
    }

    #[test]
    fn posicao_ritmica_distingue_tempo_3_e_o_e_do_3() {
        let grade = GradeRitmica {
            fonte: "teste".into(),
            batidas_s: (0..9).map(|i| i as f32 * 0.5).collect(),
            periodos_locais_s: vec![0.5; 8],
            tatum_divisor: 2,
            batidas_por_compasso: 4,
            fase_compasso: 0,
            escore_compasso: 0.5,
            margem_compasso: 0.2,
            bpm_mediano: 120.0,
            periodo_mediano_s: 0.5,
            periodo_min_s: 0.5,
            periodo_max_s: 0.5,
            compassos_estimados: 2,
            confianca: 0.5,
            forca_pulso: 0.5,
            desvio_periodo_relativo: 0.0,
            estabilidade_periodo: 1.0,
            margem_nivel: 0.1,
            coerencia_bumbo_caixa: None,
            fase_bumbo_coincide: true,
            margem_fase_bumbo: 0.0,
            escores_por_compasso: vec![0.0; 5],
        };
        let tempo3 = grade.posicao(1.0).expect("tempo 3");
        assert!((tempo3.batida_no_compasso - 2.0).abs() < 1e-4);
        let e_do_3 = grade.posicao(1.25).expect("e do tempo 3");
        assert!((e_do_3.batida_no_compasso - 2.5).abs() < 1e-4);
        assert!(e_do_3.distancia_tatum_s.abs() < 1e-4);
        // Meio de um tatum (entre 2 e 2&) está fora da grade e o offset é
        // assinado: perto de 2&, positivo = atrasado.
        let atrasado = grade.posicao(1.28).expect("atrasado");
        assert!(atrasado.distancia_tatum_s > 0.0);
    }
}
