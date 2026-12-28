//! Acordes: casamento por template sobre o croma, com suavização temporal.
//!
//! Cada quadro recebe o acorde de maior similaridade de cosseno e a **margem**
//! sobre o segundo colocado vira a confiança. Quadros vizinhos iguais são
//! agrupados em trechos; trechos curtos demais são absorvidos pelo vizinho
//! (flicker de detector não é mudança de acorde).
//!
//! A saída é **candidata**. Em mixagem real, instrumentação e percussão
//! deslocam o croma; por isso o trecho carrega confiança e o músico confirma.

use serde::Serialize;

use crate::baixo::Baixo;
use crate::compasso::GradeRitmica;
use crate::melody::Melodia;
use crate::spectrum::Chroma;

/// Qualidade do acorde reconhecida por este incremento.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
pub enum Qualidade {
    Maior,
    Menor,
    Sete,
    MenorSete,
    MaiorSete,
    SusQuatro,
    Diminuto,
    /// `m7(b5)` — o meio-diminuto: `Bm7(b5)` = B D F A. **Não é detectado** pelo
    /// croma: a revisão pelas notas o escreve (`cifra_harmonica`).
    MeioDiminuto,
    Potencia,
    /// `6` e `sus2` **não são detectados** — não estão em `QUALIDADES`. Existem
    /// como nome porque o mesmo conjunto de notas tem dois nomes legítimos e
    /// **o baixo decide qual**: `Dm7` com o baixo na terça é `F6` em estado
    /// fundamental, e `Bbsus4` com o baixo na quarta é `Ebsus2`. Medido no
    /// repertório (2026-11-22): 39,5% das inversões são esse par de nomes, não
    /// inversão.
    Seis,
    SusDois,
    /// `9` — a **nona acrescentada**, sem sétima (ADR-0030): `C9` = C E G D.
    Nona,
    /// `m9` — o menor com a nona acrescentada: `Cm9` = C Eb G D.
    MenorNona,
    /// `7(9)` — o dominante com sétima **e** nona: `C7(9)` = C E G Bb D.
    SeteNona,
}

impl Qualidade {
    #[must_use]
    pub fn sufixo(self) -> &'static str {
        match self {
            Self::Maior => "",
            Self::Menor => "m",
            Self::Sete => "7",
            Self::MenorSete => "m7",
            Self::MaiorSete => "maj7",
            Self::SusQuatro => "sus4",
            Self::Diminuto => "dim",
            Self::MeioDiminuto => "m7(b5)",
            Self::Potencia => "5",
            Self::Seis => "6",
            Self::SusDois => "sus2",
            Self::Nona => "9",
            Self::MenorNona => "m9",
            Self::SeteNona => "7(9)",
        }
    }

    fn intervalos(self) -> &'static [usize] {
        match self {
            Self::Maior => &[0, 4, 7],
            Self::Menor => &[0, 3, 7],
            Self::Sete => &[0, 4, 7, 10],
            Self::MenorSete => &[0, 3, 7, 10],
            Self::MaiorSete => &[0, 4, 7, 11],
            Self::SusQuatro => &[0, 5, 7],
            Self::Diminuto => &[0, 3, 6],
            Self::MeioDiminuto => &[0, 3, 6, 10],
            Self::Potencia => &[0, 7],
            Self::Seis => &[0, 4, 7, 9],
            Self::SusDois => &[0, 2, 7],
            Self::Nona => &[0, 4, 7, 2],
            Self::MenorNona => &[0, 3, 7, 2],
            Self::SeteNona => &[0, 4, 7, 10, 2],
        }
    }

    /// Qualidades com terça definida.
    ///
    /// Só nelas a inversão não muda a identidade: em `sus4` e em potência a
    /// "fundamental" é convenção, e `Csus4/F` e `Fsus2` são o mesmo conjunto
    /// de notas — escrever a barra ali seria decidir nomenclatura, não medir.
    fn tem_terca(self) -> bool {
        !matches!(self, Self::SusQuatro | Self::SusDois | Self::Potencia)
    }
}

/// Qualidades que podem **nomear** o conjunto quando o baixo vira a raiz.
///
/// Inclui `6` e `sus2`, que não são detectados mas são o outro nome legítimo do
/// mesmo conjunto de notas.
const QUALIDADES_NOME: [Qualidade; 13] = [
    Qualidade::Maior,
    Qualidade::Menor,
    Qualidade::Sete,
    Qualidade::MenorSete,
    Qualidade::MaiorSete,
    Qualidade::SusQuatro,
    Qualidade::SusDois,
    Qualidade::Diminuto,
    Qualidade::Potencia,
    Qualidade::Seis,
    Qualidade::Nona,
    Qualidade::MenorNona,
    Qualidade::SeteNona,
];

/// O mesmo conjunto de notas lido com o **baixo como raiz**, se isso for um
/// acorde conhecido.
///
/// É a decisão que o croma não pode tomar: `Dm7` e `F6` têm as mesmas quatro
/// classes de altura, então a correlação é idêntica e a escolha seria arbitrária.
/// O baixo desempata — e só ele.
#[must_use]
pub fn nome_pelo_baixo(
    tonica: usize,
    qualidade: Qualidade,
    baixo_midi: u8,
) -> Option<(usize, Qualidade)> {
    let classe = usize::from(baixo_midi) % 12;
    let notas: Vec<usize> = qualidade
        .intervalos()
        .iter()
        .map(|i| (tonica + i) % 12)
        .collect();
    if classe == tonica || !notas.contains(&classe) {
        return None;
    }
    let mut reordenado: Vec<usize> = notas.iter().map(|n| (n + 12 - classe) % 12).collect();
    reordenado.sort_unstable();
    QUALIDADES_NOME
        .iter()
        .find(|q| {
            let mut ivs = q.intervalos().to_vec();
            ivs.sort_unstable();
            ivs == reordenado
        })
        .map(|&q| (classe, q))
}

/// Cifra com o baixo: **renomeia** quando o conjunto tem outro nome, e escreve
/// a barra quando é inversão de verdade.
///
/// `None` quando o baixo não informa nada: fora do acorde, igual à fundamental,
/// quarta ou segunda (que são adição, não inversão) e acordes sem terça.
#[must_use]
pub fn com_baixo(tonica: usize, qualidade: Qualidade, baixo_midi: u8) -> Option<String> {
    com_baixo_com(tonica, qualidade, baixo_midi, Grafia::default())
}

/// Como [`com_baixo`], com a grafia da **escala do tom** — `A/C#`, não `A/Db`.
#[must_use]
pub fn com_baixo_com(
    tonica: usize,
    qualidade: Qualidade,
    baixo_midi: u8,
    grafia: Grafia,
) -> Option<String> {
    let classe = usize::from(baixo_midi) % 12;
    // 1. O conjunto lido pelo baixo é acorde conhecido: o baixo é a raiz.
    if let Some((t, q)) = nome_pelo_baixo(tonica, qualidade, baixo_midi) {
        return Some(nome_com(t, q, grafia));
    }
    // 2. Senão é inversão — e a barra só entra onde a identidade não muda.
    let intervalo = (classe + 12 - tonica) % 12;
    if intervalo == 0 || !qualidade.tem_terca() || !qualidade.intervalos().contains(&intervalo) {
        return None;
    }
    Some(format!(
        "{}/{}",
        nome_com(tonica, qualidade, grafia),
        grafia.classe(classe)
    ))
}

/// O nome do acorde com a barra do baixo quando ela informa (`C/E`, `D/F#`),
/// caindo no nome sem barra quando o baixo é a fundamental ou não pertence ao
/// acorde. É o que a cifra e o relatório usam para mostrar a inversão medida.
#[must_use]
pub fn nome_com_baixo(
    tonica: usize,
    qualidade: Qualidade,
    baixo_midi: u8,
    grafia: Grafia,
) -> String {
    com_baixo_com(tonica, qualidade, baixo_midi, grafia)
        .unwrap_or_else(|| nome_com(tonica, qualidade, grafia))
}

const QUALIDADES: [Qualidade; 11] = [
    Qualidade::Maior,
    Qualidade::Menor,
    Qualidade::Sete,
    Qualidade::MenorSete,
    Qualidade::MaiorSete,
    Qualidade::SusQuatro,
    Qualidade::Diminuto,
    Qualidade::Potencia,
    Qualidade::Nona,
    Qualidade::MenorNona,
    Qualidade::SeteNona,
];

/// Nomes de tônica na convenção da tela: bemóis nas teclas pretas.
/// As sete notas de cada **escala maior**, na grafia da armadura. É a autoridade
/// de escrita que o músico usa: em B a terça é `F#`, não `Gb`; em Bb é `Eb`, não
/// `D#` (dono, 2026-12-04).
const ESCALAS: [[&str; 7]; 12] = [
    ["C", "D", "E", "F", "G", "A", "B"],
    ["Db", "Eb", "F", "Gb", "Ab", "Bb", "C"],
    ["D", "E", "F#", "G", "A", "B", "C#"],
    ["Eb", "F", "G", "Ab", "Bb", "C", "D"],
    ["E", "F#", "G#", "A", "B", "C#", "D#"],
    ["F", "G", "A", "Bb", "C", "D", "E"],
    ["Gb", "Ab", "Bb", "Cb", "Db", "Eb", "F"],
    ["G", "A", "B", "C", "D", "E", "F#"],
    ["Ab", "Bb", "C", "Db", "Eb", "F", "G"],
    ["A", "B", "C#", "D", "E", "F#", "G#"],
    ["Bb", "C", "D", "Eb", "F", "G", "A"],
    ["B", "C#", "D#", "E", "F#", "G#", "A#"],
];

/// Como escrever a nota **fora da escala** do tom (a tecla preta de empréstimo):
/// `Eb` ou `D#`. Dentro da escala a armadura decide, sempre.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub enum Acidentes {
    /// `Eb`, `Ab`, `Bb` (o padrão do motor e do repertório salvo).
    #[default]
    Bemois,
    /// `D#`, `G#`, `A#`.
    Sustenidos,
}

/// A grafia de uma classe de altura **no tom**: a escala manda; fora dela, a
/// preferência do usuário (bemóis × sustenidos).
#[derive(Debug, Clone, Copy, Default)]
pub struct Grafia {
    /// Classe da tônica do tom (0 = C).
    pub tom: usize,
    /// Modo menor natural (usa a armadura da relativa maior).
    pub menor: bool,
    /// Normaliza o nome **impraticável na cifra** para o enarmônico simples
    /// (`Cb` → `B`, `Fb` → `E`, `E#` → `F`, `B#` → `C`).
    ///
    /// A armadura é a autoridade da **partitura** — em Gb o 4º grau é `Cb` —, mas
    /// o músico que lê cifra trava em `Cbmaj7`: o songbook e o Real Book escrevem
    /// `Bmaj7` (dono, 2026-12-04). A grafia teórica continua disponível com
    /// `pratica: false`.
    pub pratica: bool,
    /// Grafia das notas fora da escala.
    pub acidentes: Acidentes,
}

/// O enarmônico simples de um nome que a cifra não deve carregar.
fn enarmonico_pratico(nome: &'static str) -> &'static str {
    match nome {
        "Cb" => "B",
        "Fb" => "E",
        "E#" => "F",
        "B#" => "C",
        "Cbb" => "A#",
        "Fbb" => "D#",
        "Bbb" => "A",
        "Ebb" => "D",
        "Abb" => "G",
        "F##" => "G",
        "C##" => "D",
        "G##" => "A",
        outro => outro,
    }
}

impl Grafia {
    #[must_use]
    pub fn classe(&self, classe: usize) -> &'static str {
        const GRAUS: [usize; 7] = [0, 2, 4, 5, 7, 9, 11];
        let relativa = if self.menor {
            (self.tom + 3) % 12
        } else {
            self.tom % 12
        };
        for (i, grau) in GRAUS.iter().enumerate() {
            if (relativa + grau) % 12 == classe % 12 {
                let nome = ESCALAS[relativa][i];
                return if self.pratica {
                    enarmonico_pratico(nome)
                } else {
                    nome
                };
            }
        }
        match self.acidentes {
            Acidentes::Bemois => TONICAS[classe % 12],
            Acidentes::Sustenidos => SUSTENIDAS[classe % 12],
        }
    }
}

/// Nomes com **sustenido** (para a preferência do usuário, fora da escala).
const SUSTENIDAS: [&str; 12] = [
    "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B",
];

const TONICAS: [&str; 12] = [
    "C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B",
];

/// Um trecho com acorde detectado.
#[derive(Debug, Clone, Serialize)]
pub struct ChordSegment {
    pub inicio_s: f32,
    pub fim_s: f32,
    /// O nome **simplificado** — o que o músico lê (ADR-0030). É o campo que a
    /// cifra e a tela usam por padrão.
    pub acorde: String,
    /// O nome **avançado**, com as extensões detectadas. Igual a `acorde` quando
    /// não há extensão ou quando todas sobrevivem ao simplificado.
    #[serde(default)]
    pub acorde_avancado: String,
    /// Margem sobre o segundo colocado, média do trecho. Baixa = incerto.
    pub confianca: f32,
    /// Tônica e qualidade ficam fora do JSON: existem para a inversão ser
    /// montada sem reparsear o nome (`crate::chords::com_baixo`).
    #[serde(skip)]
    pub tonica: usize,
    #[serde(skip)]
    pub qualidade: Qualidade,
    /// De onde veio a terça que o nome carrega. Publicado porque **a terça é a
    /// decisão de que o croma mais erra**: sem isto, um `C` que veio do croma
    /// (razão 0,45 da fundamental) e um `C` que veio da melodia são o mesmo
    /// texto na tela, e nenhum dos dois é conferível.
    pub origem_terca: OrigemDaTerca,
    /// Razão terça/fundamental medida no croma. É o número que a regra usa
    /// (`LIMIAR_DA_TERCA`); `0,0` quando o template já tinha terça.
    pub terca_razao: f32,
    /// A maioria dos quadros do trecho **cru** era potência: só aí a regra pôde
    /// agir. É o denominador honesto de "quantos trechos ganharam terça".
    pub potencia_no_croma: bool,
    /// O **grau** no tom fundido (0 = tônica), quando o tom foi estimado.
    #[serde(default)]
    pub grau: Option<u8>,
    /// `true` quando o acorde é **diatônico** ao tom (união das menores ou as
    /// sete do maior). Fora dele é empréstimo/dominante secundária — marcado.
    #[serde(default)]
    pub diatonico: Option<bool>,
    /// As extensões (6ª/7ª/9ª) que a qualidade carrega, com a **evidência** de
    /// sustentação: é o que separa a cor que a banda toca do ornamento que cai
    /// no simplificado (ADR-0030, item 6).
    #[serde(default)]
    pub extensoes: Vec<Extensao>,
    /// A qualidade que o **simplificado** escreve — a avançada sem as extensões
    /// que não sustentam. O avançado continua em `qualidade`.
    #[serde(skip)]
    pub qualidade_simplificada: Qualidade,
    /// Fração dos quadros em que cada classe sustentou o trecho (0–1). É a base
    /// da evidência da extensão — publicada porque **a formação do acorde** tem
    /// de ser conferível, não só o resultado (ADR-0030).
    pub sustentacao: [f32; 12],
    /// `true` para **micro-acorde** (curto e envolvido pelo mesmo acorde): o
    /// simplificado o absorve, o avançado o mostra em outra cor (ADR-0030).
    #[serde(default)]
    pub micro: bool,
    /// Posição do início do acorde no compasso expressivo, em batidas
    /// (0 = tempo 1; 2,5 = "e" do tempo 3). `None` quando não há grade.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub posicao_compasso: Option<f32>,
    /// Offset expressivo do início em relação ao tatum mais próximo, em
    /// frações de tatum (negativo = push/antecipado; positivo = laid-back).
    /// É preservado, não quantizado (ADR-0042).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub deslocamento_tatum: Option<f32>,
}

/// Uma extensão do acorde (6ª, 7ª, 9ª, 11ª) com a evidência de sustentação.
///
/// O modo simplificado só a mantém quando ela **sustenta** o trecho ou é a nota
/// do baixo (`C9/D`); o pontual cai. O avançado mostra todas (ADR-0030, item 6).
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Extensao {
    /// Classe de altura (0–11).
    pub classe: usize,
    /// O grau que o músico lê: 6, 7, 9 ou 11.
    pub grau: u8,
    /// Fração dos quadros do trecho em que a nota sustentou.
    pub sustentacao: f32,
    /// `true` quando a nota é o **baixo** — a extensão vira a barra (`C9/D`).
    pub no_baixo: bool,
    /// `true` quando sobrevive ao modo simplificado.
    pub sobrevive: bool,
}

/// De onde veio a terça (ou a ausência dela) no nome do trecho.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
pub enum OrigemDaTerca {
    /// O template já tinha terça: nada foi acrescentado.
    Template,
    /// O croma tinha terça acima do limiar e a regra devolveu o acorde inteiro.
    Croma,
    /// O croma perdeu a terça e a **melodia** a trouxe (`com_a_melodia`).
    Melodia,
    /// O nome final **não tem terça** — ficou em potência (ou `sus`). É a leitura
    /// honesta quando a terça não está no áudio, e é o denominador do risco:
    /// "ganhou terça" só significa alguma coisa contra quantos ficaram sem ela.
    Ausente,
}

/// Vetor do template: 1.0 nas classes do acorde, 0.0 no resto (normalizado).
fn template(tonica: usize, qualidade: Qualidade) -> [f32; 12] {
    let mut vetor = [0.0f32; 12];
    for intervalo in qualidade.intervalos() {
        vetor[(tonica + intervalo) % 12] = 1.0;
    }
    let norma = (vetor.iter().map(|v| v * v).sum::<f32>()).sqrt();
    if norma > 0.0 {
        for valor in &mut vetor {
            *valor /= norma;
        }
    }
    vetor
}

/// Nome do acorde como a tela escreve.
#[must_use]
pub fn nome(tonica: usize, qualidade: Qualidade) -> String {
    format!("{}{}", nome_da_classe(tonica), qualidade.sufixo())
}

/// O nome do **tom** na grafia prática: `Bm`, não `Cbm` (a mesma regra da cifra).
#[must_use]
pub fn nome_do_tom(tonica: usize, menor: bool) -> String {
    let grafia = Grafia {
        tom: tonica,
        menor,
        pratica: true,
        acidentes: Acidentes::Bemois,
    };
    format!("{}{}", grafia.classe(tonica), if menor { "m" } else { "" })
}

/// Como [`nome`], com a grafia da **escala do tom**.
#[must_use]
pub fn nome_com(tonica: usize, qualidade: Qualidade, grafia: Grafia) -> String {
    format!("{}{}", grafia.classe(tonica), qualidade.sufixo())
}

/// O nome do acorde **transposto**: o grau no tom de origem, o nome no tom novo.
///
/// É o que a estrutura em graus destrava (ADR-0030): o `grau` é **invariante**
/// sob transposição; só a classe da tônica muda. `Dm` (o `i` de D) em C vira
/// `Cm`; `G` (o `IV` de D) em C vira `F`.
#[must_use]
pub fn nome_transposto(
    tonica: usize,
    qualidade: Qualidade,
    de_tonica: usize,
    para_tonica: usize,
) -> String {
    let grau = (tonica + 12 - de_tonica % 12) % 12;
    nome((para_tonica + grau) % 12, qualidade)
}

/// Qualidade da tríade diatônica do **grau** na escala do tom (ADR-0030).
///
/// É a régua para nomear acorde **sem terça**: `D5` no tom de D menor é `i` e a
/// cifra escreve `Dm`; `G5` no mesmo tom é `IV` e escreve `G`. O que soa (a
/// quinta) não é o que se lê (a função). Menor natural: `i ii° III iv v VI VII`.
#[must_use]
pub fn qualidade_do_grau(tonica: usize, menor: bool, raiz: usize) -> Option<Qualidade> {
    let grau = (raiz + 12 - (tonica % 12)) % 12;
    let escala: [(usize, Qualidade); 7] = if menor {
        [
            (0, Qualidade::Menor),
            (2, Qualidade::Diminuto),
            (3, Qualidade::Maior),
            (5, Qualidade::Menor),
            (7, Qualidade::Menor),
            (8, Qualidade::Maior),
            (10, Qualidade::Maior),
        ]
    } else {
        [
            (0, Qualidade::Maior),
            (2, Qualidade::Menor),
            (4, Qualidade::Menor),
            (5, Qualidade::Maior),
            (7, Qualidade::Maior),
            (9, Qualidade::Menor),
            (11, Qualidade::Diminuto),
        ]
    };
    escala.iter().find(|(g, _)| *g == grau).map(|(_, q)| *q)
}

/// Nome do acorde **pelo tom**: a voz (`5`, `sus4`, `sus2`) vira a tríade do grau.
///
/// `D5` em D menor é `Dm`; `G5` em D menor é `G`. `None` quando a qualidade já
/// tem terça (não se mexe), a raiz não é diatônica (fica `5`) ou o grau é
/// **diminuto** (nomear `Edim` um `E5` seria inventar a `b5` que não foi tocada).
#[must_use]
pub fn nome_pelo_tom(
    tonica_acorde: usize,
    qualidade: Qualidade,
    tonica_tom: usize,
    menor: bool,
) -> Option<String> {
    if !matches!(
        qualidade,
        Qualidade::Potencia | Qualidade::SusQuatro | Qualidade::SusDois
    ) {
        return None;
    }
    // Só os graus **estáveis** do modo nomeiam. Os de mistura modal ficam `5`,
    // porque o nome depende da terça que não soou: no menor, o `IV` pode ser
    // `iv` (natural) ou `IV` (dórico — medido no Redemption, `G`); no maior, o
    // `II`/`III`/`VI` podem ser empréstimo. Nomear pelo modo seria chutar.
    let grau = (tonica_acorde + 12 - (tonica_tom % 12)) % 12;
    let estaveis: &[usize] = if menor { &[0, 3, 8, 10] } else { &[0, 5, 7] };
    if !estaveis.contains(&grau) {
        return None;
    }
    let q = qualidade_do_grau(tonica_tom, menor, tonica_acorde)?;
    if q == Qualidade::Diminuto {
        return None;
    }
    Some(nome(tonica_acorde, q))
}

/// A qualidade carrega a **terça**? Potência e `sus` não — o acorde confirma a
/// raiz, não a qualidade (é o que a cobertura com terça mede).
#[must_use]
pub fn tem_terca(q: Qualidade) -> bool {
    !matches!(
        q,
        Qualidade::Potencia | Qualidade::SusQuatro | Qualidade::SusDois
    )
}

/// Fração dos quadros de um trecho em que cada classe **sustenta**.
///
/// A referência é a média das três classes mais fortes do quadro (a tríade que
/// soa); uma nota presente em metade dela conta. O vetor é **independente da
/// tônica** — serve para qualquer rename por baixo (Dm7 → F6) sem recomputar.
///
/// É a evidência que o croma sozinho não dá: o `Gmaj7` do arranjo e o `G` com o
/// `F#` de passagem têm o mesmo template em alguns quadros; o que os separa é a
/// **sustentação** ao longo do trecho.
#[must_use]
pub fn sustentacao(chroma: &Chroma, inicio_s: f32, fim_s: f32) -> [f32; 12] {
    let inicio = ((inicio_s * chroma.fps) as usize).min(chroma.quadros.len());
    let fim = ((fim_s * chroma.fps) as usize).min(chroma.quadros.len());
    if inicio >= fim {
        return [0.0; 12];
    }
    let mut contagem = [0usize; 12];
    for quadro in &chroma.quadros[inicio..fim] {
        let mut ordenado = *quadro;
        ordenado.sort_by(|a, b| b.partial_cmp(a).unwrap_or(std::cmp::Ordering::Equal));
        let referencia = (ordenado[0] + ordenado[1] + ordenado[2]) / 3.0;
        if referencia <= f32::EPSILON {
            continue;
        }
        for classe in 0..12 {
            if quadro[classe] >= LIMIAR_PRESENCA * referencia {
                contagem[classe] += 1;
            }
        }
    }
    let n = (fim - inicio) as f32;
    std::array::from_fn(|i| contagem[i] as f32 / n)
}

/// Evidência mínima de uma cor (6ª/7ª/9ª/11ª) **sobre a tríade** para ela
/// aparecer na camada avançada. Abaixo disso é ornamento/passagem e fica fora;
/// acima de [`LIMIAR_EXTENSAO`] ela marca `sobrevive`.
///
/// 0,35 é conservador de propósito: o croma do mix tem muita cor de arranjo
/// (medido 2026-12-16: p75 ≈0,22–0,37, p90 ≈0,33–0,50 nas três gravações), e
/// a camada avançada deve mostrar só o que tem alguma evidência — o
/// simplificado continua sendo a tríade.
pub const LIMIAR_COR_MIN: f32 = 0.35;

/// As extensões da qualidade, com a evidência de cada uma.
///
/// `baixo` é a classe do baixo quando ele é firme: a extensão no baixo **sempre
/// sobrevive** — é a barra que o músico lê (`C9/D`).
///
/// Numa **tríade** (`Maior`/`Menor`), o vocabulário base continua sendo a
/// tríade — o nome simplificado não muda por causa de cor. A camada avançada
/// (ADR-0042 F4) recebe as cores com evidência sustentada no croma (6ª, 7ª,
/// 9ª, 11ª), com o mesmo critério de `sobrevive`; entre 7ª menor e 7ª maior
/// fica só a mais sustentada, para não publicar dois `+7` no mesmo acorde.
#[must_use]
pub fn extensoes(
    tonica: usize,
    qualidade: Qualidade,
    sustentacao: &[f32; 12],
    baixo: Option<usize>,
) -> Vec<Extensao> {
    // Sus e potência carregam a própria identidade: o 2º/4º/5º não é extensão.
    let identidade: &[usize] = match qualidade {
        Qualidade::SusQuatro => &[5],
        Qualidade::SusDois => &[2],
        Qualidade::Diminuto => &[6],
        Qualidade::MeioDiminuto => &[6, 10],
        _ => &[],
    };
    let mut extensoes: Vec<Extensao> = qualidade
        .intervalos()
        .iter()
        .filter(|intervalo| {
            matches!(**intervalo, 2 | 5 | 6 | 9 | 10 | 11) && !identidade.contains(intervalo)
        })
        .map(|&intervalo| {
            let classe = (tonica + intervalo) % 12;
            let grau = match intervalo {
                2 => 9,
                5 => 11,
                9 => 6,
                10 | 11 => 7,
                _ => 0,
            };
            let no_baixo = baixo == Some(classe);
            let sustentacao = sustentacao[classe];
            Extensao {
                classe,
                grau,
                sustentacao,
                no_baixo,
                sobrevive: no_baixo || sustentacao >= LIMIAR_EXTENSAO,
            }
        })
        .collect();
    if matches!(qualidade, Qualidade::Maior | Qualidade::Menor) {
        // Cores sobre a tríade: candidatos fora do template, só com evidência.
        // 10 (sétima menor) e 11 (sétima maior) competem pela mesma posição
        // `+7`; fica o que sustenta mais (ou o que é o baixo, se for o caso).
        let candidatos = [2usize, 5, 9, 10, 11];
        let mut sete: Option<Extensao> = None;
        for intervalo in candidatos {
            let classe = (tonica + intervalo) % 12;
            if qualidade.intervalos().contains(&intervalo) || identidade.contains(&intervalo) {
                continue;
            }
            let sust = sustentacao[classe];
            let no_baixo = baixo == Some(classe);
            if !no_baixo && sust < LIMIAR_COR_MIN {
                continue;
            }
            let grau = match intervalo {
                2 => 9,
                5 => 11,
                9 => 6,
                10 | 11 => 7,
                _ => continue,
            };
            let extensao = Extensao {
                classe,
                grau,
                sustentacao: sust,
                no_baixo,
                sobrevive: no_baixo || sust >= LIMIAR_EXTENSAO,
            };
            if grau == 7 {
                match &sete {
                    Some(anterior)
                        if anterior.no_baixo
                            || (!extensao.no_baixo
                                && anterior.sustentacao >= extensao.sustentacao) => {}
                    _ => sete = Some(extensao),
                }
            } else {
                extensoes.push(extensao);
            }
        }
        if let Some(sete) = sete {
            extensoes.push(sete);
        }
    }
    extensoes
}

/// A qualidade que o **simplificado** escreve: a avançada sem as extensões que
/// não sustentam.
///
/// `sus4`, `sus2`, `dim` e `5` não se simplificam (ADR-0030, item 7): são a
/// identidade, não cor. A sétima e a nona só ficam quando sobrevivem.
#[must_use]
pub fn qualidade_simplificada(
    tonica: usize,
    qualidade: Qualidade,
    extensoes: &[Extensao],
) -> Qualidade {
    let sobrevive = |intervalo: usize| {
        let classe = (tonica + intervalo) % 12;
        extensoes
            .iter()
            .any(|extensao| extensao.classe == classe && extensao.sobrevive)
    };
    match qualidade {
        Qualidade::MaiorSete => {
            if sobrevive(11) {
                Qualidade::MaiorSete
            } else {
                Qualidade::Maior
            }
        }
        Qualidade::Sete => {
            if sobrevive(10) {
                Qualidade::Sete
            } else {
                Qualidade::Maior
            }
        }
        Qualidade::MenorSete => {
            if sobrevive(10) {
                Qualidade::MenorSete
            } else {
                Qualidade::Menor
            }
        }
        Qualidade::Seis => {
            if sobrevive(9) {
                Qualidade::Seis
            } else {
                Qualidade::Maior
            }
        }
        Qualidade::Nona => {
            if sobrevive(2) {
                Qualidade::Nona
            } else {
                Qualidade::Maior
            }
        }
        Qualidade::MenorNona => {
            if sobrevive(2) {
                Qualidade::MenorNona
            } else {
                Qualidade::Menor
            }
        }
        Qualidade::SeteNona => match (sobrevive(10), sobrevive(2)) {
            (true, true) => Qualidade::SeteNona,
            (true, false) => Qualidade::Sete,
            (false, true) => Qualidade::Nona,
            (false, false) => Qualidade::Maior,
        },
        outra => outra,
    }
}

/// Classe de altura a partir do nome na convenção da tela (`C`, `Db`, …).
#[must_use]
pub fn classe_do_nome(nome: &str) -> Option<usize> {
    // A tela escreve bemol; o músico digita sustenido no editor de tom — os dois
    // são a mesma classe (`F#` = `Gb`). E o acidente pode ser **duplo** (`Bbb`,
    // `F##`): as fixtures da R1-A (2026-12-10) mostraram que a tabela de nomes
    // não os lia, e a transposição caía em C.
    let mut chars = nome.chars();
    let base = match chars.next()? {
        'C' => 0i32,
        'D' => 2,
        'E' => 4,
        'F' => 5,
        'G' => 7,
        'A' => 9,
        'B' => 11,
        _ => return None,
    };
    let mut acidente = 0i32;
    for c in chars {
        match c {
            '#' => acidente += 1,
            'b' => acidente -= 1,
            _ => return None,
        }
    }
    Some((((base + acidente) % 12 + 12) % 12) as usize)
}

/// Nome da classe de altura na convenção da tela: bemóis nas teclas pretas.
///
/// É a mesma convenção que o acorde usa — quem nomeia tonalidade e quem nomeia
/// acorde não podem divergir num `Db` que virou `C#`.
#[must_use]
pub fn nome_da_classe(classe: usize) -> &'static str {
    TONICAS[classe % 12]
}

/// Melhor acorde para um croma, com a margem sobre o segundo colocado — e o que
/// a terça mediu: a razão terça/fundamental, a qualidade **crua** do template e a
/// margem.
///
/// A razão sai junto porque a decisão da terça era invisível: o nome final não
/// diz se veio do template, do croma ou da melodia, nem com que número. Sem isso
/// não há como medir "quantos trechos ganharam terça que não têm".
fn melhor(croma: &[f32; 12]) -> (usize, Qualidade, f32, Qualidade, f32) {
    let norma = (croma.iter().map(|v| v * v).sum::<f32>()).sqrt();
    if norma <= f32::EPSILON {
        return (0, Qualidade::Maior, 0.0, Qualidade::Maior, 0.0);
    }
    let normalizado: [f32; 12] = std::array::from_fn(|i| croma[i] / norma);
    let mut pontuacoes: Vec<(usize, Qualidade, f32)> = Vec::new();
    for tonica in 0..12 {
        for qualidade in QUALIDADES {
            let t = template(tonica, qualidade);
            let similaridade: f32 = (0..12).map(|i| t[i] * normalizado[i]).sum();
            // A **nona** precisa pagar para vencer a tríade: o 2º grau do croma
            // costuma ser nota de passagem, e o template de quatro notas roubava
            // votos (medido: o Redemption virava `C`). O peso só decide o
            // **empate técnico**; com a nona forte, ela vence.
            let similaridade = match qualidade {
                Qualidade::Nona | Qualidade::MenorNona | Qualidade::SeteNona => similaridade * 0.9,
                _ => similaridade,
            };
            pontuacoes.push((tonica, qualidade, similaridade));
        }
    }
    pontuacoes.sort_by(|a, b| b.2.partial_cmp(&a.2).unwrap_or(std::cmp::Ordering::Equal));
    let (tonica, qualidade, primeira) = pontuacoes[0];
    let segunda = pontuacoes[1].2;
    let (final_q, razao) = com_terca(croma, tonica, qualidade);
    (
        tonica,
        final_q,
        razao,
        qualidade,
        (primeira - segunda).max(0.0),
    )
}

/// Terça mínima (fração da fundamental) para o croma devolver o acorde inteiro.
///
/// **0,40 é medido, não escolhido** (2026-11-22): nos 91 trechos rotulados `5`
/// da primeira música real, a razão terça/fundamental tem mediana **0,28** e fica
/// abaixo de 0,4 em **80%** deles — ali a terça não está audível e `5` é a
/// leitura honesta. Nos 20% restantes o template de duas notas ganhava por
/// diluição do croma, e o motor volta a dizer o acorde completo. **Limite
/// declarado:** medido em uma música; o número de cada trecho passou a sair em
/// `ChordSegment::terca_razao` para a decisão ser conferível no repertório.
const LIMIAR_DA_TERCA: f32 = 0.4;

/// Presença mínima de uma nota num quadro, relativa à média das três classes
/// mais fortes (a tríade que soa). Abaixo disso a nota é resíduo de mixagem ou
/// um pico de ornamento — não é a camada harmônica.
pub const LIMIAR_PRESENCA: f32 = 0.5;

/// Fração dos quadros em que uma extensão precisa **sustentar** para sobreviver
/// ao modo simplificado (ADR-0030, item 6). A extensão que só aparece como pico
/// melódico ou ornamento pontual cai; a que sustenta o compasso com a tríade
/// fica.
///
/// **0,50 é operacional, não calibrado** (2026-12-03, *Tudo é Teu*): o `F#` do
/// `Gmaj7` do arranjo sustenta **0,42–0,55**, o `B` do `Cmaj7` **0,41–0,52** e o
/// `B` do `Bm7` **0,56–0,65** — os três se sobrepõem, e o croma do **mix** não
/// separa a guitarra (ornamento) da banda (harmonia). O limite é **declarado**:
/// o `Gmaj7` que o dono ouve `G` continua `Gmaj7` no simplificado; separar
/// camada exige stem ou conjunto rotulado (GAP). O avançado mostra a
/// sustentação para o músico discordar com informação.
pub const LIMIAR_EXTENSAO: f32 = 0.5;

/// Diz o acorde inteiro quando a terça **está** no áudio; senão, fica em potência.
///
/// Devolve também **a razão medida**: um número ao lado da decisão é o que
/// permite ver se o limiar corta perto da fronteira (risco de inventar terça) ou
/// no vazio (decisão folgada). `(qualidade, razao)`, com `razao = 0,0` quando o
/// template já tinha terça.
fn com_terca(croma: &[f32; 12], tonica: usize, qualidade: Qualidade) -> (Qualidade, f32) {
    if qualidade != Qualidade::Potencia {
        return (qualidade, 0.0);
    }
    let fundamental = croma[tonica].max(1e-6);
    let terca_maior = croma[(tonica + 4) % 12];
    let terca_menor = croma[(tonica + 3) % 12];
    let razao = terca_maior.max(terca_menor) / fundamental;
    if razao > LIMIAR_DA_TERCA {
        let decidida = if terca_maior >= terca_menor {
            Qualidade::Maior
        } else {
            Qualidade::Menor
        };
        (decidida, razao)
    } else {
        (Qualidade::Potencia, razao)
    }
}

/// Detecta a sequência de acordes e agrupa em trechos.
#[must_use]
pub fn detect(chroma: &Chroma) -> Vec<ChordSegment> {
    detect_com_melodia(chroma, None)
}

/// Detecta os acordes e deixa a **melodia** arbitrar a terça que o croma perdeu.
///
/// A melodia só é consultada para promover `5` (potência) a maior/menor; o que
/// já foi decidido pelo croma não é sobrescrito.
#[must_use]
pub fn detect_com_melodia(chroma: &Chroma, melodia: Option<&Melodia>) -> Vec<ChordSegment> {
    if chroma.quadros.is_empty() || chroma.fps <= 0.0 {
        return Vec::new();
    }
    // 1. Voto por quadro. Cada voto carrega o **cru** (qualidade do template) e a
    //    razão da terça: a agregação precisa deles para dizer de onde veio a terça.
    let votos: Vec<Voto> = chroma.quadros.iter().map(melhor).collect();
    // 2. Suavização: moda do rótulo numa janela de ~0,5 s.
    let meia = ((0.25 * chroma.fps) as usize).max(1);
    let mut suave = votos.clone();
    for i in 0..votos.len() {
        let inicio = i.saturating_sub(meia);
        let fim = (i + meia + 1).min(votos.len());
        let mut contagem: Vec<(usize, Qualidade, usize)> = Vec::new();
        for voto in &votos[inicio..fim] {
            match contagem
                .iter_mut()
                .find(|(t, q, _)| *t == voto.0 && *q == voto.1)
            {
                Some((_, _, n)) => *n += 1,
                None => contagem.push((voto.0, voto.1, 1)),
            }
        }
        contagem.sort_by_key(|&(_, _, n)| std::cmp::Reverse(n));
        let (t, q, _) = contagem[0];
        suave[i] = (t, q, votos[i].2, votos[i].3, votos[i].4);
    }
    // 3. Agrupa quadros iguais em trechos, guardando a **estrutura** — tônica e
    //    qualidade — até o fim. O nome é a última coisa montada, porque o
    //    árbitro da melodia ainda pode mudar a qualidade.
    let mut trechos: Vec<Bruto> = Vec::new();
    let mut inicio = 0usize;
    while inicio < suave.len() {
        let mut fim = inicio + 1;
        while fim < suave.len()
            && suave[fim].0 == suave[inicio].0
            && suave[fim].1 == suave[inicio].1
        {
            fim += 1;
        }
        let confianca = suave[inicio..fim].iter().map(|v| v.4).sum::<f32>() / (fim - inicio) as f32;
        let potencia_no_croma = fatia_potencia(&votos[inicio..fim]);
        let crua = qualidade_mais_frequente(&votos[inicio..fim]);
        let razoes: Vec<f32> = votos[inicio..fim]
            .iter()
            .filter(|v| v.3 == Qualidade::Potencia)
            .map(|v| v.2)
            .collect();
        let terca_razao = if razoes.is_empty() {
            0.0
        } else {
            razoes.iter().sum::<f32>() / razoes.len() as f32
        };
        trechos.push(Bruto {
            inicio_s: inicio as f32 / chroma.fps,
            fim_s: fim as f32 / chroma.fps,
            tonica: suave[inicio].0,
            qualidade: suave[inicio].1,
            confianca,
            potencia_no_croma,
            crua,
            terca_razao,
            micro: false,
        });
        inicio = fim;
    }
    // 4. Trecho curto demais deixa de existir — **exceto** o micro-acorde: curto
    //    e **envolvido** pelo mesmo acorde (`G → Bm7 → G`). Ele fica no relatório
    //    com a marca, porque o simplificado o absorve mas o avançado o mostra.
    //    O flicker (curto e não envolvido) continua sendo absorvido.
    let minimo = 0.6f32;
    let mut limpos: Vec<Bruto> = Vec::with_capacity(trechos.len());
    for (indice, trecho) in trechos.iter().enumerate() {
        let curto = trecho.fim_s - trecho.inicio_s < minimo;
        // Envolvido = o mesmo acorde dos dois lados, uma raiz diferente no meio
        // e o meio **mais curto** que os dois (`G 2s → Bm7 0,3s → G 2s`). A
        // oscilação da terça na mesma raiz (`G5 ↔ G`) e o trecho **mais longo**
        // entre flickers são incerteza do detector, não micro-acorde.
        let duracao = trecho.fim_s - trecho.inicio_s;
        let envolvido = indice > 0
            && indice + 1 < trechos.len()
            && trechos[indice - 1].tonica == trechos[indice + 1].tonica
            && trechos[indice - 1].qualidade == trechos[indice + 1].qualidade
            && trecho.tonica != trechos[indice - 1].tonica
            && duracao >= 0.15
            && duracao < trechos[indice - 1].fim_s - trechos[indice - 1].inicio_s
            && duracao < trechos[indice + 1].fim_s - trechos[indice + 1].inicio_s;
        if curto && envolvido {
            let mut micro = trecho.clone();
            micro.micro = true;
            limpos.push(micro);
        } else if curto {
            match limpos.last_mut() {
                Some(anterior) => anterior.fim_s = trecho.fim_s,
                None => limpos.push(trecho.clone()),
            }
        } else {
            limpos.push(trecho.clone());
        }
    }
    // 5. A melodia fecha a conta do que ficou em `5`.
    limpos
        .into_iter()
        .map(|trecho| {
            let qualidade = melodia.map_or(trecho.qualidade, |melodia| {
                com_a_melodia(
                    trecho.tonica,
                    trecho.qualidade,
                    trecho.inicio_s,
                    trecho.fim_s,
                    melodia,
                )
            });
            // Quem acrescentou a terça: ninguém (o template já a tinha), o croma
            // (razão acima do limiar) ou a melodia. Sem isto, os três casos
            // chegam à tela com o mesmo nome.
            let origem_terca = if qualidade != trecho.qualidade {
                OrigemDaTerca::Melodia
            } else if trecho.qualidade != trecho.crua {
                OrigemDaTerca::Croma
            } else if trecho.crua.tem_terca() {
                OrigemDaTerca::Template
            } else {
                OrigemDaTerca::Ausente
            };
            // A evidência da extensão (ADR-0030, item 6): o que sustenta o
            // trecho sobrevive ao simplificado; o pico/ornamento cai.
            let sustentacao = sustentacao(chroma, trecho.inicio_s, trecho.fim_s);
            let extensoes = extensoes(trecho.tonica, qualidade, &sustentacao, None);
            let qualidade_simplificada =
                qualidade_simplificada(trecho.tonica, qualidade, &extensoes);
            ChordSegment {
                inicio_s: trecho.inicio_s,
                fim_s: trecho.fim_s,
                acorde: nome(trecho.tonica, qualidade_simplificada),
                acorde_avancado: nome(trecho.tonica, qualidade),
                confianca: trecho.confianca,
                tonica: trecho.tonica,
                qualidade,
                origem_terca,
                terca_razao: trecho.terca_razao,
                potencia_no_croma: trecho.potencia_no_croma,
                grau: None,
                diatonico: None,
                extensoes,
                qualidade_simplificada,
                sustentacao,
                micro: trecho.micro,
                posicao_compasso: None,
                deslocamento_tatum: None,
            }
        })
        .collect()
}

/// Detecta acordes **simples (tríades maiores/menores)** com Viterbi na grade de
/// ~0,1 s, com leve prior para as tríades diatônicas do tom.
///
/// Nasceu da validação contra as cifras de uso real (2026-12-16): o detector
/// genérico (`detect_com_melodia`) escolhe `G5`, `Gsus2`, `Asus2`, `Dsus4`,
/// `Bm7` num mix onde a cifra do músico lê `G`, `D`, `Em`, `C`, `Am`. A causa é
/// o template: no mix, o modelo de duas notas (`G5`) ou de quatro (`Bm7`) ganha
/// do template de três, e notas de arranjo/voz trocam a qualidade. Aqui o
/// vocabulário são as **24 tríades maiores/menores** (empréstimo como `Fm` em
/// C continua possível; a tríade diatônica do tom leva um pequeno bônus) e a
/// decisão é suavizada por Viterbi, para o acorde durar e trocar onde a
/// harmonia muda — não a cada pico de voz.
///
/// Devolve vazio quando nenhum quadro tem energia; o chamador cai no detector
/// genérico. É usado só quando o tom é confiante (`lib.rs`).
#[must_use]
pub fn detect_triades(chroma: &Chroma, tonica: usize, menor: bool) -> Vec<ChordSegment> {
    if chroma.quadros.is_empty() || chroma.fps <= 0.0 {
        return Vec::new();
    }
    let mut candidatos: Vec<(usize, Qualidade)> = Vec::new();
    for raiz in 0..12usize {
        candidatos.push((raiz, Qualidade::Maior));
        candidatos.push((raiz, Qualidade::Menor));
    }
    let diatonicos: Vec<bool> = candidatos
        .iter()
        .map(|&(raiz, q)| qualidade_do_grau(tonica, menor, raiz) == Some(q))
        .collect();
    let blocos = ((0.10 * chroma.fps).round() as usize).max(1);
    let n_blocos = chroma.quadros.len().div_ceil(blocos);
    if n_blocos == 0 {
        return Vec::new();
    }
    // Cada bloco: média do croma, normalizada; escores por cosseno com a tríade.
    let mut escores: Vec<Vec<f32>> = Vec::with_capacity(n_blocos);
    let mut margens: Vec<f32> = Vec::with_capacity(n_blocos);
    let mut algum_energia = false;
    let templates: Vec<[f32; 12]> = candidatos
        .iter()
        .map(|&(raiz, q)| template(raiz, q))
        .collect();
    for b in 0..n_blocos {
        let i0 = b * blocos;
        let i1 = ((b + 1) * blocos).min(chroma.quadros.len());
        let mut media = [0.0f32; 12];
        for quadro in &chroma.quadros[i0..i1] {
            for i in 0..12 {
                media[i] += quadro[i];
            }
        }
        let n = (i1 - i0) as f32;
        for v in &mut media {
            *v /= n;
        }
        let norma = media.iter().map(|v| v * v).sum::<f32>().sqrt();
        if norma > f32::EPSILON {
            algum_energia = true;
        }
        let normalizado: [f32; 12] = if norma > f32::EPSILON {
            std::array::from_fn(|i| media[i] / norma)
        } else {
            [0.0; 12]
        };
        let mut linha = Vec::with_capacity(candidatos.len());
        for (c, t) in templates.iter().enumerate() {
            let mut s: f32 = (0..12).map(|i| t[i] * normalizado[i]).sum();
            // A tríade diatônica do tom desempata a favor do vocabulário da
            // cifra; o empréstimo continua podendo vencer com evidência.
            if diatonicos[c] {
                s += 0.10;
            }
            linha.push(s);
        }
        let mut max = f32::MIN;
        let mut segundo = f32::MIN;
        for &s in &linha {
            if s > max {
                segundo = max;
                max = s;
            } else if s > segundo {
                segundo = s;
            }
        }
        margens.push((max - segundo).max(0.0));
        escores.push(linha);
    }
    if !algum_energia {
        return Vec::new();
    }
    // Viterbi com bônus de permanência: trocar de acorde tem de valer a pena.
    const BONUS_PERMANENCIA: f32 = 0.8;
    let k = candidatos.len();
    let mut dp = escores[0].clone();
    let mut volta: Vec<Vec<u8>> = vec![vec![0; k]; n_blocos];
    for b in 1..n_blocos {
        let (melhor_anterior, arg_melhor) =
            dp.iter()
                .copied()
                .enumerate()
                .fold(
                    (f32::MIN, 0usize),
                    |(v, i), (j, x)| {
                        if x > v { (x, j) } else { (v, i) }
                    },
                );
        let mut novo = vec![0.0f32; k];
        for c in 0..k {
            let fica = dp[c] + BONUS_PERMANENCIA;
            let (anterior, base) = if fica >= melhor_anterior {
                (c, fica)
            } else {
                (arg_melhor, melhor_anterior)
            };
            novo[c] = base + escores[b][c];
            volta[b][c] = anterior as u8;
        }
        dp = novo;
    }
    let mut estado = dp
        .iter()
        .copied()
        .enumerate()
        .fold(
            (f32::MIN, 0usize),
            |(v, i), (j, x)| {
                if x > v { (x, j) } else { (v, i) }
            },
        )
        .1;
    let mut caminho = vec![0usize; n_blocos];
    caminho[n_blocos - 1] = estado;
    for b in (1..n_blocos).rev() {
        estado = usize::from(volta[b][estado]);
        caminho[b - 1] = estado;
    }
    // Junta blocos consecutivos iguais em trechos.
    let mut trechos: Vec<(usize, usize, usize)> = Vec::new(); // (ini_bloco, fim_bloco, cand)
    let mut ini = 0usize;
    for b in 1..=n_blocos {
        if b == n_blocos || caminho[b] != caminho[ini] {
            trechos.push((ini, b, caminho[ini]));
            ini = b;
        }
    }
    let fps = chroma.fps;
    let duracao_s = chroma.quadros.len() as f32 / fps;
    trechos
        .into_iter()
        .filter_map(|(ini_b, fim_b, c)| {
            let inicio_s = ini_b as f32 * blocos as f32 / fps;
            let fim_s = if fim_b == n_blocos {
                duracao_s
            } else {
                fim_b as f32 * blocos as f32 / fps
            };
            if fim_s <= inicio_s {
                return None;
            }
            let (raiz, qualidade) = candidatos[c];
            let confianca =
                margens[ini_b..fim_b].iter().sum::<f32>() / (fim_b - ini_b).max(1) as f32;
            let sus = sustentacao(chroma, inicio_s, fim_s);
            let ext = extensoes(raiz, qualidade, &sus, None);
            let simples = qualidade_simplificada(raiz, qualidade, &ext);
            Some(ChordSegment {
                inicio_s,
                fim_s,
                acorde: nome(raiz, simples),
                acorde_avancado: nome(raiz, qualidade),
                confianca,
                tonica: raiz,
                qualidade,
                origem_terca: OrigemDaTerca::Template,
                terca_razao: 0.0,
                potencia_no_croma: false,
                grau: None,
                diatonico: None,
                extensoes: ext,
                qualidade_simplificada: simples,
                sustentacao: sus,
                micro: false,
                posicao_compasso: None,
                deslocamento_tatum: None,
            })
        })
        .collect()
}

/// Detector de tríades **expressivo** do repertório popular (ADR-0042).
///
/// Diferenças deliberadas em relação a [`detect_triades`]:
/// - blocos de ~0,05 s (resolução de fronteira melhor que 0,1 s);
/// - **prior métrico suave** vindo da `GradeRitmica` (downbeat > tempo 3 >
///   demais tempos > tatum): a troca é *preferida* em posição forte, mas o
///   acorde no tempo 3 e no `3&` é permitido (prior não é regra);
/// - **prior de baixo** só quando a nota é grave e tem timbre de baixo
///   (`midi <= 55` e `tonalidade >= 0,12`): pequeno bônus para a raiz do baixo,
///   nunca suficiente para vencer sozinho;
/// - duração mínima em **tatuns** locais e rejeição de passagem curta/fraca
///   (segmento curto com margem baixa ou sem vantagem sobre o vizinho é
///   absorvido pelo acorde real);
/// - sem grade (`None`), cai no detector anterior para não regredir em tom
///   frágil/áudio sem pulso.
///
/// Devolve vazio quando não há energia; o chamador cai no detector antigo.
#[must_use]
pub fn detect_triades_expressivo(
    chroma: &Chroma,
    tonica: usize,
    menor: bool,
    grade: Option<&GradeRitmica>,
    baixo: Option<&Baixo>,
) -> Vec<ChordSegment> {
    let Some(grade) = grade else {
        return detect_triades(chroma, tonica, menor);
    };
    if chroma.quadros.is_empty() || chroma.fps <= 0.0 {
        return Vec::new();
    }
    let mut candidatos: Vec<(usize, Qualidade)> = Vec::new();
    for raiz in 0..12usize {
        candidatos.push((raiz, Qualidade::Maior));
        candidatos.push((raiz, Qualidade::Menor));
    }
    let diatonicos: Vec<bool> = candidatos
        .iter()
        .map(|&(raiz, q)| qualidade_do_grau(tonica, menor, raiz) == Some(q))
        .collect();
    let templates: Vec<[f32; 12]> = candidatos
        .iter()
        .map(|&(raiz, q)| template(raiz, q))
        .collect();
    // ~0,093 s por bloco (4 quadros a 43 fps): a mesma resolução do detector
    // anterior, para o custo de troca (0,8) não ficar 2,5× mais barato só por
    // haver mais blocos — o que fazia `Bm`/`F#m` aparecerem em cada ornamento.
    let blocos = ((0.10 * chroma.fps).round() as usize).max(1);
    let n_blocos = chroma.quadros.len().div_ceil(blocos);
    if n_blocos == 0 {
        return Vec::new();
    }
    let dt_bloco = blocos as f32 / chroma.fps;
    // Custo de troca equivalente ao detector anterior (0,8 por bloco). O prior
    // métrico só o reduz levemente em posição forte (máx. 0,08) — nunca o
    // elimina; a limpeza por tatum cuida dos flickers/passagens.
    let bonus_permanencia = 0.8;
    let mut escores: Vec<Vec<f32>> = Vec::with_capacity(n_blocos);
    let mut margens: Vec<f32> = Vec::with_capacity(n_blocos);
    let mut algum_energia = false;
    for b in 0..n_blocos {
        let i0 = b * blocos;
        let i1 = ((b + 1) * blocos).min(chroma.quadros.len());
        let mut media = [0.0f32; 12];
        for quadro in &chroma.quadros[i0..i1] {
            for i in 0..12 {
                media[i] += quadro[i];
            }
        }
        let n = (i1 - i0) as f32;
        for v in &mut media {
            *v /= n;
        }
        let norma = media.iter().map(|v| v * v).sum::<f32>().sqrt();
        if norma > f32::EPSILON {
            algum_energia = true;
        }
        let normalizado: [f32; 12] = if norma > f32::EPSILON {
            std::array::from_fn(|i| media[i] / norma)
        } else {
            [0.0; 12]
        };
        let centro_s = (i0 + i1) as f32 * 0.5 / chroma.fps;
        // Prior de raiz do baixo: só em registro de baixo e com nota estável.
        // Eb4 a 311 Hz é guitarra/teclado, não baixo — o gate `midi <= 55`
        // (G3) evita que um falso baixo mande no acorde.
        let raiz_baixo = baixo.and_then(|baixo| {
            if baixo.fps <= 0.0 || baixo.quadros.is_empty() {
                return None;
            }
            let i = ((centro_s * baixo.fps) as usize).min(baixo.quadros.len() - 1);
            let midi = baixo.quadros[i]?;
            (midi <= 55 && baixo.tonalidade.get(i).copied().unwrap_or(0.0) >= 0.12)
                .then_some(usize::from(midi) % 12)
        });
        let mut linha = Vec::with_capacity(candidatos.len());
        for (c, t) in templates.iter().enumerate() {
            let mut s: f32 = (0..12).map(|i| t[i] * normalizado[i]).sum();
            if diatonicos[c] {
                s += 0.10;
            }
            if let Some(raiz) = raiz_baixo {
                if candidatos[c].0 == raiz {
                    s += 0.06;
                }
            }
            linha.push(s);
        }
        let mut max = f32::MIN;
        let mut segundo = f32::MIN;
        for &s in &linha {
            if s > max {
                segundo = max;
                max = s;
            } else if s > segundo {
                segundo = s;
            }
        }
        margens.push((max - segundo).max(0.0));
        escores.push(linha);
    }
    if !algum_energia {
        return Vec::new();
    }
    // Prior métrico suave da troca (não da permanência): downbeat > tempo 3 >
    // demais tempos > tatum em contratempo. O acorde no 3& recebe prior
    // pequeno, mas positivo — a síncope não é proibida.
    let prior_metrico = |b: usize| -> f32 {
        let inicio_s = b as f32 * dt_bloco;
        let centro_s = inicio_s + 0.5 * dt_bloco;
        let Some(pos) = grade.posicao(centro_s) else {
            return 0.0;
        };
        let divisor = f32::from(grade.tatum_divisor.max(1));
        let k = grade.batidas_por_compasso.max(1);
        let fracao_tatum = pos.fracao_da_batida * divisor;
        let indice_tatum = fracao_tatum.round();
        let erro = (fracao_tatum - indice_tatum).abs();
        if erro > 0.40 {
            return -0.02;
        }
        if indice_tatum.rem_euclid(divisor) == 0.0 {
            let no_compasso = (pos.batida_no_compasso.round() as i32).rem_euclid(i32::from(k));
            if no_compasso == 0 {
                0.08
            } else if k == 4 && no_compasso == 2 {
                0.05
            } else {
                0.025
            }
        } else {
            0.01
        }
    };
    // Viterbi com penalidade de troca dependente do tempo (prior métrico).
    let k = candidatos.len();
    let mut dp = escores[0].clone();
    let mut volta: Vec<Vec<u8>> = vec![vec![0; k]; n_blocos];
    for b in 1..n_blocos {
        let (melhor_anterior, arg_melhor) =
            dp.iter()
                .copied()
                .enumerate()
                .fold(
                    (f32::MIN, 0usize),
                    |(v, i), (j, x)| {
                        if x > v { (x, j) } else { (v, i) }
                    },
                );
        let troca = melhor_anterior + prior_metrico(b);
        let mut novo = vec![0.0f32; k];
        for c in 0..k {
            let fica = dp[c] + bonus_permanencia;
            let (anterior, base) = if fica >= troca {
                (c, fica)
            } else {
                (arg_melhor, troca)
            };
            novo[c] = base + escores[b][c];
            volta[b][c] = anterior as u8;
        }
        dp = novo;
    }
    let mut estado = dp
        .iter()
        .copied()
        .enumerate()
        .fold(
            (f32::MIN, 0usize),
            |(v, i), (j, x)| {
                if x > v { (x, j) } else { (v, i) }
            },
        )
        .1;
    let mut caminho = vec![0usize; n_blocos];
    caminho[n_blocos - 1] = estado;
    for b in (1..n_blocos).rev() {
        estado = usize::from(volta[b][estado]);
        caminho[b - 1] = estado;
    }
    // Agrupa blocos em segmentos brutos.
    let mut brutos: Vec<(usize, usize, usize)> = Vec::new();
    let mut ini = 0usize;
    for b in 1..=n_blocos {
        if b == n_blocos || caminho[b] != caminho[ini] {
            brutos.push((ini, b, caminho[ini]));
            ini = b;
        }
    }
    let media_segmento = |ini_b: usize, fim_b: usize| -> [f32; 12] {
        let i0 = ini_b * blocos;
        let i1 = (fim_b * blocos).min(chroma.quadros.len());
        let mut media = [0.0f32; 12];
        let n = (i1.saturating_sub(i0)).max(1) as f32;
        for quadro in &chroma.quadros[i0.min(chroma.quadros.len())..i1] {
            for i in 0..12 {
                media[i] += quadro[i];
            }
        }
        for v in &mut media {
            *v /= n;
        }
        media
    };
    let score_cand = |cand: usize, media: &[f32; 12]| -> f32 {
        let norma = media.iter().map(|v| v * v).sum::<f32>().sqrt();
        if norma <= f32::EPSILON {
            return 0.0;
        }
        let t = &templates[cand];
        (0..12).map(|i| t[i] * media[i] / norma).sum::<f32>()
    };
    // Limpeza por tatum: flickers e passagens curtas/fracas são absorvidos
    // pelo vizinho que melhor ajusta o croma do segmento; um acorde curto de
    // verdade (tempo 3/`3&` com tríade clara) sobrevive porque tem margem e
    // vantagem sobre os vizinhos.
    loop {
        if brutos.len() <= 1 {
            break;
        }
        let mut mudou = false;
        let mut idx_remover: Option<usize> = None;
        let mut fundir_em: Option<usize> = None;
        for i in 0..brutos.len() {
            let (ini_b, fim_b, cand) = brutos[i];
            let inicio_s = ini_b as f32 * dt_bloco;
            let fim_s = (fim_b as f32 * dt_bloco).min(chroma.quadros.len() as f32 / chroma.fps);
            let dur = (fim_s - inicio_s).max(0.0);
            let tatum_s = grade
                .posicao((inicio_s + fim_s) * 0.5)
                .map_or(0.25, |p| p.tatum_s);
            let beat_s = tatum_s * f32::from(grade.tatum_divisor.max(1));
            let margem = margens[ini_b..fim_b].iter().sum::<f32>() / (fim_b - ini_b).max(1) as f32;
            let media = media_segmento(ini_b, fim_b);
            let score_atual = score_cand(cand, &media);
            let vizinho = [i.checked_sub(1), (i + 1 < brutos.len()).then_some(i + 1)]
                .into_iter()
                .flatten()
                .map(|j| (j, score_cand(brutos[j].2, &media)))
                .max_by(|a, b| a.1.partial_cmp(&b.1).unwrap_or(std::cmp::Ordering::Equal));
            let vantagem = vizinho.map_or(1.0, |(_, sv)| score_atual - sv);
            let curto_demais = dur < 0.55 * tatum_s;
            let curto_fraco = dur < 0.95 * tatum_s && margem < 0.10;
            let curto_sem_vantagem = dur < beat_s && vantagem < 0.06;
            if (curto_demais || curto_fraco || curto_sem_vantagem) && vizinho.is_some() {
                idx_remover = Some(i);
                fundir_em = vizinho.map(|(j, _)| j);
                mudou = true;
                break;
            }
        }
        if !mudou {
            break;
        }
        let Some(i) = idx_remover else { break };
        let Some(j) = fundir_em else { break };
        // Funde i em j mantendo a ordem: se o vizinho é anterior, estende-o até
        // o fim de i; se é posterior, começa em i.
        let (ini_i, fim_i, _) = brutos[i];
        if j < i {
            brutos[j].1 = fim_i;
            let (ini_j, _, _) = brutos[j];
            brutos[j].0 = ini_j.min(ini_i);
        } else {
            brutos[j].0 = ini_i;
            brutos[j].1 = brutos[j].1.max(fim_i);
        }
        brutos.remove(i);
    }
    // O vizinho absorvido pode deixar dois segmentos do mesmo acorde separados
    // pelo flicker removido: junta de novo para não publicar `C … C` Artificial.
    let mut colapsados: Vec<(usize, usize, usize)> = Vec::with_capacity(brutos.len());
    for (ini_b, fim_b, cand) in brutos {
        match colapsados.last_mut() {
            Some(ultimo) if ultimo.2 == cand && ultimo.1 == ini_b => ultimo.1 = fim_b,
            _ => colapsados.push((ini_b, fim_b, cand)),
        }
    }
    let duracao_s = chroma.quadros.len() as f32 / chroma.fps;
    colapsados
        .into_iter()
        .filter_map(|(ini_b, fim_b, c)| {
            let inicio_s = ini_b as f32 * dt_bloco;
            let fim_s = if fim_b == n_blocos {
                duracao_s
            } else {
                (fim_b as f32 * dt_bloco).min(duracao_s)
            };
            if fim_s <= inicio_s {
                return None;
            }
            let (raiz, qualidade) = candidatos[c];
            let confianca =
                margens[ini_b..fim_b].iter().sum::<f32>() / (fim_b - ini_b).max(1) as f32;
            let sus = sustentacao(chroma, inicio_s, fim_s);
            let ext = extensoes(raiz, qualidade, &sus, None);
            let simples = qualidade_simplificada(raiz, qualidade, &ext);
            Some(ChordSegment {
                inicio_s,
                fim_s,
                acorde: nome(raiz, simples),
                acorde_avancado: nome(raiz, qualidade),
                confianca,
                tonica: raiz,
                qualidade,
                origem_terca: OrigemDaTerca::Template,
                terca_razao: 0.0,
                potencia_no_croma: false,
                grau: None,
                diatonico: None,
                extensoes: ext,
                qualidade_simplificada: simples,
                sustentacao: sus,
                micro: false,
                posicao_compasso: None,
                deslocamento_tatum: None,
            })
        })
        .collect()
}

/// Trecho antes de virar nome: a estrutura sobrevive até a última decisão.
#[derive(Clone)]
struct Bruto {
    inicio_s: f32,
    fim_s: f32,
    tonica: usize,
    qualidade: Qualidade,
    confianca: f32,
    /// A maioria dos quadros tinha qualidade **crua** de potência: só aí a regra
    /// da terça pôde agir. É o denominador de "quantos trechos ganharam terça".
    potencia_no_croma: bool,
    /// Qualidade mais frequente **no template**, antes da regra da terça.
    crua: Qualidade,
    /// Razão terça/fundamental média dos quadros de potência do trecho.
    terca_razao: f32,
    /// Curto e envolvido pelo mesmo acorde — o avançado mostra, o simplificado
    /// absorve.
    micro: bool,
}

/// Voto de um quadro: tônica, qualidade final, razão da terça, qualidade **crua**
/// do template e margem sobre o segundo colocado.
type Voto = (usize, Qualidade, f32, Qualidade, f32);

/// A maioria dos quadros da fatia era potência no template.
fn fatia_potencia(fatia: &[Voto]) -> bool {
    if fatia.is_empty() {
        return false;
    }
    fatia.iter().filter(|v| v.3 == Qualidade::Potencia).count() * 2 > fatia.len()
}

/// Qualidade crua mais frequente da fatia: o que o template escolheu, sem regra.
fn qualidade_mais_frequente(fatia: &[Voto]) -> Qualidade {
    let mut contagem: Vec<(Qualidade, usize)> = Vec::new();
    for voto in fatia {
        match contagem.iter_mut().find(|(q, _)| *q == voto.3) {
            Some((_, n)) => *n += 1,
            None => contagem.push((voto.3, 1)),
        }
    }
    contagem
        .iter()
        .max_by_key(|(_, n)| *n)
        .map_or(Qualidade::Maior, |&(q, _)| q)
}

/// Quantos quadros com F0 a melodia precisa ter no trecho para opinar.
pub const MINIMO_DE_QUADROS: usize = 3;

/// Fração dos quadros com F0 que a terça precisa somar para decidir.
///
/// **0,20 é medido, não escolhido** (2026-11-22): nos três acordes de `Me Derramar`
/// com verdade conhecida, a terça aparece em **21%** (`G5` → `G9`, terça B),
/// **29%** (`Gsus2` → `G9`) e **20%** (`C5` → `C9`, terça E) dos quadros com F0.
/// O 0,40 anterior só servia para melodia parada — **melodia de verdade se move**,
/// e toca a fundamental, a quinta, a nona e a terça no mesmo trecho. **Limite
/// declarado:** calibrado em três acordes de uma música; o piso precisa de casos
/// negativos para não disparar terça onde não há. É o mesmo critério que
/// `Report.melodia[].terca_confirmada` usa para confirmar a terça do croma.
pub const FRACAO_DA_TERCA: f32 = 0.2;

/// Promove `5`/`sus` para maior/menor quando a melodia canta a terça e resolve
/// a **terça já decidida** pelo croma quando a melodia mostra o lado oposto
/// (`Am` lido como A maior, E-009 H2).
///
/// A primeira parte é a regra histórica (2026-11-22): só toca em `5`/`sus4`/
/// `sus2`, que perderam a terça no croma. A segunda fecha o defeito medido na
/// ADR-0014: o 5º harmônico da fundamental coincide com a terça maior (5/4), e
/// o template maior vence por construção; a melodia, que é outra testemunha,
/// desempata o **modo** quando canta a terça menor (ou a maior no acorde
/// menor) com a mesma fração mínima [`FRACAO_DA_TERCA`]. Só troca a família
/// equivalente (`Maior ↔ Menor`, `Sete ↔ MenorSete`, `Nona ↔ MenorNona`): não
/// inventa sétima maior/menor que a qualidade não tinha, e sem terça na
/// melodia não mexe em nada.
fn com_a_melodia(
    tonica: usize,
    qualidade: Qualidade,
    inicio_s: f32,
    fim_s: f32,
    melodia: &Melodia,
) -> Qualidade {
    let com_f0 = melodia.quadros_com_f0(inicio_s, fim_s);
    if com_f0 < MINIMO_DE_QUADROS {
        return qualidade;
    }
    let contagem = melodia.contagem(inicio_s, fim_s);
    let maior = contagem[(tonica + 4) % 12] as f32;
    let menor = contagem[(tonica + 3) % 12] as f32;
    let limite = FRACAO_DA_TERCA * com_f0 as f32;
    let canta_maior = maior >= limite && maior > menor;
    let canta_menor = menor >= limite && menor > maior;
    if matches!(
        qualidade,
        Qualidade::Potencia | Qualidade::SusQuatro | Qualidade::SusDois
    ) {
        return if canta_maior {
            Qualidade::Maior
        } else if canta_menor {
            Qualidade::Menor
        } else {
            qualidade
        };
    }
    if canta_menor {
        match qualidade {
            Qualidade::Maior => Qualidade::Menor,
            Qualidade::Sete => Qualidade::MenorSete,
            Qualidade::Nona => Qualidade::MenorNona,
            outra => outra,
        }
    } else if canta_maior {
        match qualidade {
            Qualidade::Menor => Qualidade::Maior,
            Qualidade::MenorSete => Qualidade::Sete,
            Qualidade::MenorNona => Qualidade::Nona,
            outra => outra,
        }
    } else {
        qualidade
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_transposicao_preserva_o_grau() {
        // D → C: o `i` (Dm) vira `Cm`; o `IV` (G) vira `F`; o `V` (A) vira `G`.
        assert_eq!(nome_transposto(2, Qualidade::Menor, 2, 0), "Cm");
        assert_eq!(nome_transposto(7, Qualidade::Maior, 2, 0), "F");
        assert_eq!(nome_transposto(9, Qualidade::Maior, 2, 0), "G");
        // D → Bb: o `i` de D é o `i` de Bb menor.
        assert_eq!(nome_transposto(2, Qualidade::Menor, 2, 10), "Bbm");
        // e a nona acompanha: o `IV9` de D (G9) em C é `F9`.
        assert_eq!(nome_transposto(7, Qualidade::Nona, 2, 0), "F9");
    }

    #[test]
    fn a_extensao_sustentada_sobrevive_e_o_pontual_cai() {
        // A sétima em 80% do trecho sustenta; em 20% é ornamento e cai.
        let mut sustentacao = [0.0f32; 12];
        sustentacao[10] = 0.8; // Bb sobre C
        let ext = super::extensoes(0, Qualidade::Sete, &sustentacao, None);
        assert!(ext[0].sobrevive, "80% sustenta: {ext:?}");
        assert_eq!(
            super::qualidade_simplificada(0, Qualidade::Sete, &ext),
            Qualidade::Sete
        );

        sustentacao[10] = 0.2;
        let ext = super::extensoes(0, Qualidade::Sete, &sustentacao, None);
        assert!(!ext[0].sobrevive, "20% é ornamento: {ext:?}");
        assert_eq!(
            super::qualidade_simplificada(0, Qualidade::Sete, &ext),
            Qualidade::Maior,
            "sem a sétima, o simplificado é a tríade"
        );
    }

    #[test]
    fn a_extensao_no_baixo_sobrevive_mesmo_pontual() {
        // `C9/D`: a nona é o baixo — sobrevive por ser a barra, não por sustentar.
        let mut sustentacao = [0.0f32; 12];
        sustentacao[2] = 0.1;
        let ext = super::extensoes(0, Qualidade::Nona, &sustentacao, Some(2));
        assert!(ext[0].no_baixo);
        assert!(ext[0].sobrevive);
        assert_eq!(
            super::qualidade_simplificada(0, Qualidade::Nona, &ext),
            Qualidade::Nona
        );
    }

    #[test]
    fn a_sete_nona_cai_em_partes() {
        // `7(9)` = sétima + nona: cada uma sobrevive por si.
        let mut sustentacao = [0.0f32; 12];
        sustentacao[10] = 0.9; // Bb (7ª) sustenta
        sustentacao[2] = 0.0; // D (9ª) não
        let ext = super::extensoes(0, Qualidade::SeteNona, &sustentacao, None);
        assert_eq!(
            super::qualidade_simplificada(0, Qualidade::SeteNona, &ext),
            Qualidade::Sete
        );

        sustentacao[10] = 0.0;
        sustentacao[2] = 0.9;
        let ext = super::extensoes(0, Qualidade::SeteNona, &sustentacao, None);
        assert_eq!(
            super::qualidade_simplificada(0, Qualidade::SeteNona, &ext),
            Qualidade::Nona
        );

        sustentacao[10] = 0.9;
        let ext = super::extensoes(0, Qualidade::SeteNona, &sustentacao, None);
        assert_eq!(
            super::qualidade_simplificada(0, Qualidade::SeteNona, &ext),
            Qualidade::SeteNona
        );
    }

    #[test]
    fn a_sustentacao_conta_os_quadros_em_que_a_nota_esta() {
        // 100 quadros: D em 20 (pico) e C/E/G em todos. A referência é a média
        // das três mais fortes; o pico não passa de ornamento.
        let mut quadros = Vec::new();
        for i in 0..100 {
            let mut q = [0.0f32; 12];
            q[0] = 1.0; // C
            q[4] = 1.0; // E
            q[7] = 1.0; // G
            if i < 20 {
                q[2] = 1.0; // D só no começo
            }
            quadros.push(q);
        }
        let croma = crate::spectrum::Chroma { quadros, fps: 10.0 };
        let s = super::sustentacao(&croma, 0.0, 10.0);
        assert!(s[0] > 0.99 && s[4] > 0.99 && s[7] > 0.99, "{s:?}");
        assert!((s[2] - 0.2).abs() < 0.01, "D em 20%: {s:?}");
    }

    #[test]
    fn o_micro_acorde_e_curto_e_envolvido_pelo_mesmo_acorde() {
        // G (2 s) → Bm7 (0,3 s) → G (2 s): o Bm7 é micro. O G5 ↔ G (mesma raiz)
        // é flicker de detector e continua absorvido.
        let mut quadros = Vec::new();
        let g = |q: &mut [f32; 12]| {
            q[7] = 1.0; // G
            q[11] = 1.0; // B
            q[2] = 1.0; // D
        };
        let bm7 = |q: &mut [f32; 12]| {
            q[11] = 1.0; // B
            q[2] = 1.0; // D
            q[6] = 1.0; // F#
            q[9] = 1.0; // A
        };
        for _ in 0..20 {
            let mut q = [0.0f32; 12];
            g(&mut q);
            quadros.push(q);
        }
        for _ in 0..3 {
            let mut q = [0.0f32; 12];
            bm7(&mut q);
            quadros.push(q);
        }
        for _ in 0..20 {
            let mut q = [0.0f32; 12];
            g(&mut q);
            quadros.push(q);
        }
        let croma = crate::spectrum::Chroma { quadros, fps: 10.0 };
        let trechos = super::detect(&croma);
        let micro = trechos
            .iter()
            .find(|t| t.micro)
            .unwrap_or_else(|| panic!("o Bm7 devia ser micro: {trechos:?}"));
        assert_eq!(micro.tonica, 11, "o micro é o Bm7");
    }

    #[test]
    fn a_nona_nao_rouba_a_triade_de_um_grau_de_passagem() {
        // A penalidade de 0,9 existe por isto: o 2º grau do croma costuma ser
        // nota de passagem, e o template de quatro notas roubava a tríade
        // (medido: o Redemption virava C). Com a nona **forte**, ela vence.
        // O 2º grau em 0,6 é a faixa em que o template de quatro notas vence a
        // tríade **sem** a penalidade (medido no Redemption).
        let triade_com_passagem = croma(&[(0, 1.0), (2, 0.6), (4, 1.0), (7, 1.0)]);
        // A qualidade **do template** é a que a penalidade decide (o
        // `com_terca` ainda pode normalizar a saída).
        let (tonica, _, _, qualidade, _) = melhor(&triade_com_passagem);
        assert_eq!((tonica, qualidade), (0, Qualidade::Maior));

        let nona_forte = croma(&[(0, 1.0), (2, 1.0), (4, 1.0), (7, 1.0)]);
        let (tonica, _, _, qualidade, _) = melhor(&nona_forte);
        assert_eq!((tonica, qualidade), (0, Qualidade::Nona));
    }

    #[test]
    fn a_nona_e_acrescentada_sem_setima() {
        // ADR-0030: `9` = a nona **sem** sétima; o dominante é `7(9)`.
        assert_eq!(nome(0, Qualidade::Nona), "C9");
        assert_eq!(nome(0, Qualidade::MenorNona), "Cm9");
        assert_eq!(nome(0, Qualidade::SeteNona), "C7(9)");
        assert_eq!(Qualidade::Nona.intervalos(), &[0, 4, 7, 2]);
        assert_eq!(Qualidade::SeteNona.intervalos(), &[0, 4, 7, 10, 2]);
    }

    #[test]
    fn o_grau_nomeia_o_acorde_sem_terca() {
        // D menor natural: i Dm, III F, iv Gm, v Am, VI Bb, VII C.
        assert_eq!(qualidade_do_grau(2, true, 2), Some(Qualidade::Menor), "i");
        assert_eq!(qualidade_do_grau(2, true, 5), Some(Qualidade::Maior), "III");
        assert_eq!(qualidade_do_grau(2, true, 7), Some(Qualidade::Menor), "iv");
        assert_eq!(
            qualidade_do_grau(2, true, 10),
            Some(Qualidade::Maior),
            "VII"
        );
        // C maior: ii Dm, vii° Bdim.
        assert_eq!(qualidade_do_grau(0, false, 2), Some(Qualidade::Menor), "ii");
        assert_eq!(
            qualidade_do_grau(0, false, 11),
            Some(Qualidade::Diminuto),
            "vii"
        );
        // Nomeiam só os graus estáveis: i, III, VI, VII (menor) e I, IV, V (maior).
        assert_eq!(
            nome_pelo_tom(2, Qualidade::Potencia, 2, true).as_deref(),
            Some("Dm")
        );
        assert_eq!(
            nome_pelo_tom(10, Qualidade::Potencia, 2, true).as_deref(),
            Some("Bb")
        );
        assert_eq!(
            nome_pelo_tom(5, Qualidade::Potencia, 2, true).as_deref(),
            Some("F")
        );
        assert_eq!(
            nome_pelo_tom(7, Qualidade::Potencia, 2, true),
            None,
            "iv/IV é mistura"
        );
        assert_eq!(
            nome_pelo_tom(9, Qualidade::Potencia, 2, true),
            None,
            "v/V é mistura"
        );
        assert_eq!(
            nome_pelo_tom(2, Qualidade::Potencia, 0, false),
            None,
            "ii é mistura"
        );
        assert_eq!(
            nome_pelo_tom(7, Qualidade::Potencia, 0, false).as_deref(),
            Some("G")
        );
        assert_eq!(
            nome_pelo_tom(6, Qualidade::Potencia, 0, false),
            None,
            "fora do tom"
        );
        assert_eq!(
            nome_pelo_tom(2, Qualidade::Menor, 2, true),
            None,
            "já tem terça"
        );
    }

    #[test]
    fn a_terca_fraca_da_melodia_promove_potencia_e_sus() {
        // Medido em `Me Derramar` (2026-11-22): a melodia toca a terça em **21%**
        // dos quadros com F0, porque no mesmo trecho ela também toca a
        // fundamental, a quinta e a nona. Com o limiar antigo de 0,40 o motor
        // ficava em `G5` onde a verdade é `G` — melodia de verdade se move.
        let mut classes = vec![Some(11usize); 7]; // B = terça maior de G
        classes.extend(vec![Some(7usize); 20]); // G = fundamental
        classes.extend(vec![Some(2usize); 4]); // D = quinta
        classes.push(None); // um quadro sem F0
        let melodia = Melodia { classes, fps: 10.0 };
        assert_eq!(
            com_a_melodia(7, Qualidade::Potencia, 0.0, 3.1, &melodia),
            Qualidade::Maior,
            "terça a 23% dos quadros com F0 tem de promover"
        );
        assert_eq!(
            com_a_melodia(7, Qualidade::SusQuatro, 0.0, 3.1, &melodia),
            Qualidade::Maior,
            "sus4 sem terça no croma também é promovido pela melodia"
        );
    }

    #[test]
    fn sem_terca_na_melodia_nao_inventa_qualidade() {
        // Prova negativa: melodia que só toca fundamental e quinta não decide.
        let classes = vec![Some(7usize); 20]
            .into_iter()
            .chain(vec![Some(2usize); 5])
            .collect();
        let melodia = Melodia { classes, fps: 10.0 };
        assert_eq!(
            com_a_melodia(7, Qualidade::Potencia, 0.0, 2.5, &melodia),
            Qualidade::Potencia,
            "sem terça o motor não inventa qualidade"
        );
    }

    #[test]
    fn a_melodia_desfaz_am_lido_como_a_maior() {
        // Croma de A maior (A C# E): o template maior vence. A melodia canta o
        // C natural (terça menor) em 25% dos quadros com F0 — é o `Am` do trecho
        // modulado, que o croma sozinho lia como A.
        let mut quadros = Vec::new();
        for _ in 0..30 {
            let mut q = [0.0f32; 12];
            q[9] = 1.0; // A
            q[1] = 0.8; // C# (terça maior, reforçada pelo 5º harmônico)
            q[4] = 0.7; // E
            quadros.push(q);
        }
        let croma = crate::spectrum::Chroma { quadros, fps: 10.0 };
        let mut classes = vec![Some(9usize); 12]; // A
        classes.extend(vec![Some(4usize); 6]); // E
        classes.extend(vec![Some(0usize); 6]); // C natural (terça menor)
        let melodia = Melodia { classes, fps: 10.0 };
        let trechos = super::detect_com_melodia(&croma, Some(&melodia));
        assert_eq!(trechos.len(), 1, "um trecho só: {trechos:?}");
        assert_eq!(trechos[0].acorde, "Am");
        assert_eq!(trechos[0].origem_terca, OrigemDaTerca::Melodia);
    }

    #[test]
    fn a_melodia_maior_desfaz_menor_quando_o_croma_ficou_no_menor() {
        // O inverso: croma de A menor (A C E), melodia canta C# (terça maior).
        let mut quadros = Vec::new();
        for _ in 0..30 {
            let mut q = [0.0f32; 12];
            q[9] = 1.0;
            q[0] = 0.8;
            q[4] = 0.7;
            quadros.push(q);
        }
        let croma = crate::spectrum::Chroma { quadros, fps: 10.0 };
        let mut classes = vec![Some(9usize); 12];
        classes.extend(vec![Some(4usize); 6]);
        classes.extend(vec![Some(1usize); 6]); // C#
        let melodia = Melodia { classes, fps: 10.0 };
        let trechos = super::detect_com_melodia(&croma, Some(&melodia));
        assert_eq!(trechos[0].acorde, "A");
        assert_eq!(trechos[0].origem_terca, OrigemDaTerca::Melodia);
    }

    #[test]
    fn sem_terca_da_melodia_o_modo_do_croma_fica() {
        // Prova negativa: a melodia só canta fundamental e quinta; não muda A.
        let mut quadros = Vec::new();
        for _ in 0..30 {
            let mut q = [0.0f32; 12];
            q[9] = 1.0;
            q[1] = 0.8;
            q[4] = 0.7;
            quadros.push(q);
        }
        let croma = crate::spectrum::Chroma { quadros, fps: 10.0 };
        let mut classes = vec![Some(9usize); 12];
        classes.extend(vec![Some(4usize); 12]);
        let melodia = Melodia { classes, fps: 10.0 };
        let trechos = super::detect_com_melodia(&croma, Some(&melodia));
        assert_eq!(trechos[0].acorde, "A");
        assert_ne!(trechos[0].origem_terca, OrigemDaTerca::Melodia);
    }

    #[test]
    fn a_barra_entra_so_quando_o_baixo_informa() {
        // C2=36, E2=40, F2=41, G2=43
        assert_eq!(
            com_baixo(0, Qualidade::Maior, 40).as_deref(),
            Some("C/E"),
            "terça no baixo é 1ª inversão"
        );
        assert_eq!(
            com_baixo(0, Qualidade::Maior, 43).as_deref(),
            Some("C/G"),
            "quinta no baixo é 2ª inversão"
        );
        assert_eq!(
            com_baixo(7, Qualidade::Sete, 41).as_deref(),
            Some("G7/F"),
            "sétima no baixo"
        );
        assert_eq!(
            com_baixo(9, Qualidade::Menor, 48).as_deref(),
            Some("Am/C"),
            "terça menor no baixo"
        );
        // O baixo **renomeia** quando o conjunto tem dois nomes legítimos:
        // Dm7 (D-F-A-C) com o baixo na terça é F6 (F-A-C-D) em fundamental, e
        // Bbsus4 com o baixo na quarta é Ebsus2. O croma empata nos dois.
        assert_eq!(
            com_baixo(2, Qualidade::MenorSete, 41).as_deref(),
            Some("F6"),
            "Dm7 com F no baixo é F6"
        );
        assert_eq!(
            com_baixo(10, Qualidade::SusQuatro, 51).as_deref(),
            Some("Ebsus2"),
            "Bbsus4 com Eb no baixo é Ebsus2"
        );
        // O caso do dono (2026-12-07): Em7 (E-G-B-D) com G no baixo é G6
        // (G-B-D-E), não `Em7/G` — o baixo na terça renomeia o conjunto.
        assert_eq!(
            com_baixo(4, Qualidade::MenorSete, 55).as_deref(),
            Some("G6"),
            "Em7 com G no baixo é G6"
        );
        assert_eq!(
            nome_pelo_baixo(2, Qualidade::MenorSete, 41),
            Some((5, Qualidade::Seis)),
            "a leitura pelo baixo devolve Fá com sexta"
        );
        // Sem barra e sem renome: fundamental, nota estranha ao acorde, e
        // potência (que não tem outro nome nem terça).
        assert_eq!(com_baixo(0, Qualidade::Maior, 36), None, "fundamental");
        assert_eq!(com_baixo(0, Qualidade::Maior, 41), None, "F não é de C");
        assert_eq!(com_baixo(0, Qualidade::Potencia, 43), None, "potência");
    }

    /// Croma sintético: só as classes dadas têm energia.
    fn croma(pares: &[(usize, f32)]) -> [f32; 12] {
        let mut vetor = [0.0f32; 12];
        for &(classe, valor) in pares {
            vetor[classe] = valor;
        }
        vetor
    }

    #[test]
    fn terca_presente_troca_potencia_por_acorde_completo() {
        // Dó com terça maior em 0,45 e quinta forte: o casamento cru prefere a
        // potência (é o caso que a medição na música real mostrou), e a regra da
        // terça devolve o acorde inteiro.
        let valor = croma(&[(0, 1.0), (4, 0.45), (7, 1.5)]);
        let (qualidade, razao) = com_terca(&valor, 0, Qualidade::Potencia);
        assert_eq!(
            qualidade,
            Qualidade::Maior,
            "terça acima de 0,4 da fundamental tem de virar acorde completo"
        );
        // A razão medida sai junto da decisão: é ela que diz o quanto a decisão
        // está perto do limiar.
        assert!(
            (razao - 0.45).abs() < 1e-5,
            "a razão medida tem de acompanhar a decisão: {razao}"
        );
        assert_eq!(melhor(&valor).1, Qualidade::Maior);
    }

    #[test]
    fn terca_ausente_ou_fraca_fica_potencia_e_nao_inventa() {
        // Sem terça nenhuma: potência é o que se pode defender — e a razão zero é
        // o que prova que não havia nada para promover.
        assert_eq!(
            com_terca(&croma(&[(0, 1.0), (7, 0.9)]), 0, Qualidade::Potencia),
            (Qualidade::Potencia, 0.0)
        );
        // 0,3 da fundamental fica abaixo do limiar medido (0,4): não vira menor —
        // e a razão 0,3 é o que mostra que a decisão ali estava perto da borda.
        let (q, r) = com_terca(
            &croma(&[(0, 1.0), (3, 0.3), (7, 0.9)]),
            0,
            Qualidade::Potencia,
        );
        assert_eq!(q, Qualidade::Potencia, "0,3 fica abaixo do limiar de 0,4");
        assert!((r - 0.3).abs() < 1e-5, "razão medida 0,3: {r}");
        // Terça menor presente: escolhe menor, não maior.
        assert_eq!(
            com_terca(
                &croma(&[(0, 1.0), (3, 0.6), (7, 0.9)]),
                0,
                Qualidade::Potencia
            )
            .0,
            Qualidade::Menor
        );
        // Qualidade já decidida não é mexida — e a razão sai 0, porque a regra não
        // foi consultada.
        assert_eq!(
            com_terca(&croma(&[(0, 1.0)]), 0, Qualidade::MaiorSete),
            (Qualidade::MaiorSete, 0.0)
        );
    }

    /// Croma sintético de potência pura: fundamental e quinta, sem terça nenhuma.
    fn chroma_de_potencia() -> Chroma {
        Chroma {
            quadros: (0..40).map(|_| croma(&[(0, 1.0), (7, 1.2)])).collect(),
            fps: 10.0,
        }
    }

    #[test]
    fn o_trecho_publica_de_onde_veio_a_terca() {
        // Potência pura: o nome tem de sair sem terça e o trecho tem de DIZER
        // isso (`Ausente`), com a razão medida perto de zero. Sem este campo, o
        // relatório mostrava o mesmo `C5` sem dizer que a terça foi procurada.
        let trechos = detect(&chroma_de_potencia());
        assert!(!trechos.is_empty(), "croma de potência não gerou trecho");
        for trecho in &trechos {
            assert_eq!(trecho.qualidade, Qualidade::Potencia, "{}", trecho.acorde);
            assert_eq!(trecho.origem_terca, OrigemDaTerca::Ausente);
            assert!(trecho.potencia_no_croma, "{}", trecho.acorde);
            assert!(
                trecho.terca_razao < LIMIAR_DA_TERCA,
                "razão acima do limiar sem terça no croma: {}",
                trecho.terca_razao
            );
        }

        // Com a terça no croma — fraca o bastante para o template de potência
        // ainda ganhar no cru, que é o caso medido na música real —, o MESMO
        // caminho tem de dizer `Croma` e publicar a razão: é a prova de que o
        // campo mede a decisão, e não repete uma constante.
        let mut com_terca_no_croma = chroma_de_potencia();
        for quadro in &mut com_terca_no_croma.quadros {
            *quadro = croma(&[(0, 1.0), (4, 0.45), (7, 1.5)]);
        }
        let trechos = detect(&com_terca_no_croma);
        assert!(!trechos.is_empty());
        for trecho in &trechos {
            assert_eq!(
                trecho.origem_terca,
                OrigemDaTerca::Croma,
                "{}",
                trecho.acorde
            );
            assert_eq!(
                trecho.acorde, "C",
                "a terça presente devolve o acorde inteiro"
            );
            assert!(
                trecho.terca_razao > LIMIAR_DA_TERCA,
                "a razão publicada tem de estar acima do limiar: {}",
                trecho.terca_razao
            );
        }
    }

    #[test]
    fn a_cor_da_triade_exige_evidencia_e_nao_muda_a_triade() {
        // C E G sustentos; D (9ª) com evidência diferente por caso.
        let mut sustentacao = [0.0f32; 12];
        sustentacao[0] = 1.0;
        sustentacao[4] = 1.0;
        sustentacao[7] = 1.0;
        sustentacao[2] = 0.1; // passageira: abaixo de LIMIAR_COR_MIN
        assert!(super::extensoes(0, Qualidade::Maior, &sustentacao, None).is_empty());

        sustentacao[2] = 0.35; // cor visível na camada avançada, mas não sobrevive
        let ext = super::extensoes(0, Qualidade::Maior, &sustentacao, None);
        assert_eq!(ext.len(), 1, "{ext:?}");
        assert_eq!((ext[0].classe, ext[0].grau), (2, 9));
        assert!(!ext[0].sobrevive, "0,35 < 0,50: cor sem sobrevivência");
        assert_eq!(
            super::qualidade_simplificada(0, Qualidade::Maior, &ext),
            Qualidade::Maior,
            "a cor não altera o nome simplificado da tríade"
        );

        sustentacao[2] = 0.6; // sustenta
        let ext = super::extensoes(0, Qualidade::Maior, &sustentacao, None);
        assert!(ext.iter().any(|e| e.grau == 9 && e.sobrevive), "{ext:?}");

        // Sétima menor (Bb) vs maior (B): fica só a mais sustentada, sem dois +7.
        sustentacao[2] = 0.0;
        sustentacao[10] = 0.30; // Bb pouco
        sustentacao[11] = 0.55; // B mais
        let ext = super::extensoes(0, Qualidade::Maior, &sustentacao, None);
        let setes: Vec<&Extensao> = ext.iter().filter(|e| e.grau == 7).collect();
        assert_eq!(setes.len(), 1, "{ext:?}");
        assert_eq!(setes[0].classe, 11);
        assert!(setes[0].sobrevive);
    }

    #[test]
    fn o_detector_de_triades_segue_a_harmonia_e_preserva_emprestimo() {
        // C maior (tríade diatônica) seguido de F menor (empréstimo em C):
        // o detector simples pelo tom não pode apagar o empréstimo nem trocar
        // C por C5/sus.
        let mut quadros = Vec::new();
        for _ in 0..30 {
            quadros.push(croma(&[(0, 1.0), (4, 1.0), (7, 1.0)]));
        }
        for _ in 0..30 {
            quadros.push(croma(&[(5, 1.0), (8, 1.0), (0, 1.0)]));
        }
        let chroma = Chroma { quadros, fps: 10.0 };
        let trechos = detect_triades(&chroma, 0, false);
        let nomes: Vec<&str> = trechos.iter().map(|t| t.acorde.as_str()).collect();
        assert_eq!(nomes, vec!["C", "Fm"], "{trechos:?}");
        assert!(trechos[0].fim_s <= 3.2 && trechos[0].inicio_s <= 0.2);
        assert!((trechos[1].inicio_s - 3.0).abs() < 0.3);
    }

    fn grade_teste(duracao_s: f32) -> GradeRitmica {
        let periodo = 0.5f32; // 120 BPM
        let n = (duracao_s / periodo).ceil() as usize + 1;
        GradeRitmica {
            fonte: "teste".into(),
            batidas_s: (0..n).map(|i| i as f32 * periodo).collect(),
            periodos_locais_s: vec![periodo; n.saturating_sub(1)],
            tatum_divisor: 2,
            batidas_por_compasso: 4,
            fase_compasso: 0,
            escore_compasso: 0.5,
            margem_compasso: 0.2,
            bpm_mediano: 120.0,
            periodo_mediano_s: periodo,
            periodo_min_s: periodo,
            periodo_max_s: periodo,
            compassos_estimados: n / 4,
            confianca: 0.6,
            forca_pulso: 0.5,
            desvio_periodo_relativo: 0.0,
            estabilidade_periodo: 1.0,
            margem_nivel: 0.1,
            coerencia_bumbo_caixa: None,
            fase_bumbo_coincide: true,
            margem_fase_bumbo: 0.0,
            escores_por_compasso: vec![0.0; 5],
        }
    }

    fn chroma_de_timeline(
        duracao_s: f32,
        fps: f32,
        acorde_em: &dyn Fn(f32) -> [f32; 12],
    ) -> Chroma {
        let n = (duracao_s * fps).ceil() as usize;
        let quadros = (0..n).map(|i| acorde_em((i as f32 + 0.5) / fps)).collect();
        Chroma { quadros, fps }
    }

    #[test]
    fn o_detector_expressivo_aceita_acorde_no_tempo_3_e_no_e_do_3() {
        let grade = grade_teste(4.0);
        let chroma = chroma_de_timeline(4.0, 100.0, &|t| {
            if t < 1.0 {
                template(0, Qualidade::Maior) // C
            } else if t < 1.5 {
                template(5, Qualidade::Maior) // F no tempo 3
            } else if t < 3.25 {
                template(0, Qualidade::Maior) // C até o 3& do compasso 2
            } else {
                template(7, Qualidade::Maior) // G no "e" do tempo 3 (3,25 s)
            }
        });
        let trechos = detect_triades_expressivo(&chroma, 0, false, Some(&grade), None);
        let nomes: Vec<&str> = trechos.iter().map(|t| t.acorde.as_str()).collect();
        assert_eq!(nomes, vec!["C", "F", "C", "G"], "{trechos:?}");
        let f = trechos
            .iter()
            .find(|t| t.acorde == "F")
            .expect("F no tempo 3");
        assert!(
            (f.inicio_s - 1.0).abs() < 0.12,
            "F devia começar no tempo 3 (~1,0 s): {f:?}"
        );
        let g = trechos
            .iter()
            .find(|t| t.acorde == "G")
            .expect("G no e do 3");
        assert!(
            (g.inicio_s - 3.25).abs() < 0.12,
            "G devia começar no e do tempo 3 (~3,25 s): {g:?}"
        );
    }

    #[test]
    fn o_detector_expressivo_expoe_cor_sem_trocar_a_triade() {
        let grade = grade_teste(2.0);
        // C E G + D (9ª) sustentada: a tríade é a base ('C'), a nona fica na
        // camada de extensões com evidência.
        let chroma = chroma_de_timeline(2.0, 100.0, &|_| {
            croma(&[(0, 1.0), (4, 1.0), (7, 1.0), (2, 0.9)])
        });
        let trechos = detect_triades_expressivo(&chroma, 0, false, Some(&grade), None);
        assert_eq!(trechos.len(), 1, "{trechos:?}");
        assert_eq!(trechos[0].acorde, "C", "o nome base continua tríade");
        let cor = trechos[0]
            .extensoes
            .iter()
            .find(|e| e.classe == 2 && e.grau == 9)
            .unwrap_or_else(|| panic!("9ª (D) devia aparecer: {:?}", trechos[0].extensoes));
        assert!(cor.sustentacao >= 0.9, "sustentação {:.2}", cor.sustentacao);
        assert!(cor.sobrevive, "9ª sustentada sobrevive");
    }

    #[test]
    fn o_detector_expressivo_rejeita_passagem_e_absorve_flicker() {
        let grade = grade_teste(4.0);
        let chroma = chroma_de_timeline(4.0, 100.0, &|t| {
            if (1.25..1.55).contains(&t) {
                // Nota de passagem (Ré) sobre C: croma com C E G + D.
                croma(&[(0, 1.0), (4, 0.9), (7, 0.8), (2, 0.7)])
            } else if (2.5..2.62).contains(&t) {
                // Flicker de tríade inteira por ~0,12 s (menos que meio tatum).
                template(2, Qualidade::Maior)
            } else {
                croma(&[(0, 1.0), (4, 0.9), (7, 0.8)])
            }
        });
        let trechos = detect_triades_expressivo(&chroma, 0, false, Some(&grade), None);
        let nomes: Vec<&str> = trechos.iter().map(|t| t.acorde.as_str()).collect();
        assert_eq!(
            nomes,
            vec!["C"],
            "passagem não pode virar acorde: {trechos:?}"
        );
        assert!(
            trechos[0].inicio_s <= 0.1 && trechos[0].fim_s >= 3.8,
            "C devia atravessar a passagem e o flicker: {trechos:?}"
        );
    }
}
