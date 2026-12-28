//! Posições de acorde no braço (E-005 F5.2): o motor **desenha**, a tela mostra.
//!
//! O dicionário de acordes é **dado**, não opinião: dada a afinação (as notas das
//! cordas soltas, em Hz) e o acorde (raiz + sufixo + baixo, o mesmo texto que a
//! cifra já escreve), aqui se procura onde a mão cabe. A busca é exaustiva sobre
//! as casas que tocam nota do acorde, com as restrições que a mão impõe:
//!
//! - a nota **mais grave** tem de ser a fundamental (ou o baixo, quando a cifra
//!   escreve a barra) — posição que inventa inversão não entra;
//! - as cordas **abafadas só podem ficar na ponta grave**: abafar no meio de
//!   cordas tocadas é dedo atravessado, não acorde;
//! - as casas pisadas cabem numa **janela de 4 casas** (a mão tem quatro dedos);
//! - **até 4 dedos**, contando a pestana como um;
//! - as **notas essenciais** (fundamental, a que decide a qualidade, e a sétima)
//!   precisam estar tocando; a quinta pode faltar (é o que a guitarra faz).
//!
//! A saída é **candidata e ordenada**: a primeira é a posição de menor esforço, e
//! a lista é o que o músico confere. Sem posição que satisfaça as restrições, a
//! resposta é **vazia com motivo** — abstém, não inventa.

use std::str::FromStr;

use notation_bundle::chord_naming::{Chord, Note};

/// A casa mais aguda que a busca considera.
///
/// 12 porque acima disso o braço do violão é o mesmo desenho uma oitava acima —
/// a posição deixa de ser "onde a mão vai" e vira repetição.
pub const MAX_CASA: u8 = 12;

/// A janela que uma mão cobre sem trocar de posição, em casas.
const JANELA_DA_MAO: u8 = 4;

/// A partir de quantas cordas a pestana é a leitura honesta de um mesmo traste.
const MINIMO_PARA_PESTANA: usize = 3;

/// A pestana: o dedo que atravessa cordas no mesmo traste.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Pestana {
    pub casa: u8,
    /// Índice da corda mais grave sob a pestana (0 = a mais grave da afinação).
    pub da_corda: usize,
    /// Índice da corda mais aguda sob a pestana.
    pub ate_corda: usize,
}

/// Uma posição: o que cada corda faz, e quanto custa.
#[derive(Debug, Clone, PartialEq)]
pub struct Posicao {
    /// Casa por corda, da **grave para a aguda**. `None` = corda abafada (`x`).
    pub casas: Vec<Option<u8>>,
    /// Nota que cada corda toca (grave→aguda); `None` onde a corda é abafada.
    pub notas: Vec<Option<String>>,
    /// A pestana, quando a posição tem uma.
    pub pestana: Option<Pestana>,
    /// A casa mais grave **pisada** (0 quando só há cordas soltas).
    pub casa_min: u8,
    /// Dedos necessários (a pestana conta como um).
    pub dedos: u8,
    /// Pontuação de esforço — maior é mais fácil. Só ordena; não é medida.
    pub pontuacao: f32,
}

/// Uma nota do acorde, para o teclado: o nome e o grau que ela exerce.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NotaDoAcorde {
    pub nota: String,
    /// `1`, `♭3`, `5`, `♭7`, `9`… — o grau em relação à fundamental.
    pub grau: String,
}

/// O acorde desenhado: as notas que o formam e as posições no braço.
#[derive(Debug, Clone, PartialEq)]
pub struct AcordeDesenhado {
    /// O acorde como veio (normalizado), ex.: `C#m7/A`.
    pub acorde: String,
    /// A fundamental escrita (ex.: `C#`).
    pub raiz: String,
    /// O sufixo como veio (ex.: `m7`); vazio no acorde maior.
    pub sufixo: String,
    /// As notas que formam o acorde, da fundamental para cima.
    pub notas: Vec<NotaDoAcorde>,
    /// A nota do baixo, quando a cifra escreve a barra (`F#` em `D/F#`).
    pub baixo: Option<String>,
    /// As posições, da mais fácil para a mais difícil.
    pub posicoes: Vec<Posicao>,
    /// Por que não há posição — `None` quando há.
    pub motivo: Option<String>,
}

/// Intervalos (em semitons, a partir da fundamental) de cada sufixo conhecido.
///
/// A tabela cobre o que o motor **detecta** e o que a cifra de hinário usa. Um
/// sufixo fora dela **não vira posição**: inventar a composição de um acorde que
/// não se entendeu é pior que dizer que não sabe.
fn intervalos(sufixo: &str) -> Option<&'static [u8]> {
    Some(match sufixo {
        "" | "M" | "maj" => &[0, 4, 7],
        "m" | "min" => &[0, 3, 7],
        "7" => &[0, 4, 7, 10],
        "m7" | "min7" => &[0, 3, 7, 10],
        "maj7" | "M7" | "7M" | "Δ7" | "Δ" => &[0, 4, 7, 11],
        "6" => &[0, 4, 7, 9],
        "m6" | "min6" => &[0, 3, 7, 9],
        "sus2" => &[0, 2, 7],
        "sus4" | "sus" | "4" => &[0, 5, 7],
        "7sus4" => &[0, 5, 7, 10],
        "dim" | "°" => &[0, 3, 6],
        "dim7" | "°7" => &[0, 3, 6, 9],
        "m7b5" | "m7(b5)" | "ø" | "ø7" => &[0, 3, 6, 10],
        "aug" | "+" => &[0, 4, 8],
        "5" => &[0, 7],
        "9" => &[0, 4, 7, 10, 14],
        "maj9" | "M9" => &[0, 4, 7, 11, 14],
        "m9" | "min9" => &[0, 3, 7, 10, 14],
        "add9" => &[0, 4, 7, 14],
        _ => return None,
    })
}

/// O grau que um intervalo exerce, na grafia da cifra (`♭3`, `5`, `9`…).
fn grau(intervalo: u8) -> &'static str {
    match intervalo {
        0 => "1",
        1 => "♭2",
        2 => "2",
        3 => "♭3",
        4 => "3",
        5 => "4",
        6 => "♭5",
        7 => "5",
        8 => "♯5",
        9 => "6",
        10 => "♭7",
        11 => "7",
        14 => "9",
        _ => "?",
    }
}

/// Quantas letras acima da fundamental o grau fica (terça = 2, quinta = 4).
fn letras_do_grau(intervalo: u8) -> usize {
    match intervalo {
        0 => 0,
        1 | 2 | 14 => 1,
        3 | 4 => 2,
        5 => 3,
        6..=8 => 4,
        9 => 5,
        _ => 6,
    }
}

/// Como cada altura se escreve **neste** acorde: as notas dele, e o baixo da
/// barra como a cifra o escreveu.
struct Grafia {
    fundamental: Note,
    notas: Vec<Note>,
    baixo: Option<Note>,
}

impl Grafia {
    fn nova(fundamental: Note, intervalos: &[u8], baixo: Option<Note>) -> Self {
        Self {
            fundamental,
            notas: intervalos
                .iter()
                .map(|&i| fundamental.acima(i32::from(i), letras_do_grau(i)))
                .collect(),
            baixo,
        }
    }

    /// O nome com oitava da nota que a corda toca (`F#2`).
    fn com_oitava(&self, midi: u8) -> String {
        let classe = i32::from(midi) % 12;
        let nota = self
            .baixo
            .iter()
            .chain(&self.notas)
            .find(|nota| nota.pitch_class() == classe)
            .copied()
            .unwrap_or(self.fundamental);
        let oitava = (i32::from(midi) - i32::from(nota.accidental)).div_euclid(12) - 1;
        format!("{nota}{oitava}")
    }
}

/// Converte uma frequência em nota MIDI arredondada.
///
/// A afinação de referência é **A4 = 440 Hz**; a tela pode passar a afinação que
/// quiser (as cordas soltas em Hz), e o motor arredonda para a nota mais próxima.
fn midi_de_hz(hz: f32) -> Option<u8> {
    if !(hz.is_finite()) || hz <= 0.0 {
        return None;
    }
    let semitons = 69.0 + 12.0 * (hz / 440.0).log2();
    if !(0.0..=127.0).contains(&semitons) {
        return None;
    }
    Some(semitons.round() as u8)
}

/// A nota que uma corda toca, em `casa` — `None` fora do alcance MIDI.
fn nota_da_corda(aberta: u8, casa: u8) -> Option<u8> {
    aberta.checked_add(casa).filter(|midi| *midi <= 127)
}

/// O acorde desenhado para uma afinação dada pelas cordas soltas, em Hz.
///
/// `abertura_hz` vai da corda **grave para a aguda** (E2 … E4 no violão).
/// Devolve `posicoes` vazias e `motivo` preenchido quando não há posição — e
/// também quando o sufixo não é conhecido ou a afinação é inválida.
#[must_use]
pub fn desenhar(acorde: &str, abertura_hz: &[f32]) -> AcordeDesenhado {
    let mut resultado = AcordeDesenhado {
        acorde: acorde.to_owned(),
        raiz: String::new(),
        sufixo: String::new(),
        notas: Vec::new(),
        baixo: None,
        posicoes: Vec::new(),
        motivo: None,
    };

    let parsed = match Chord::from_str(acorde.trim()) {
        Ok(parsed) => parsed,
        Err(erro) => {
            resultado.motivo = Some(format!("acorde não reconhecido: {erro}"));
            return resultado;
        }
    };
    let raiz = usize::try_from(parsed.root.pitch_class()).unwrap_or(0) % 12;
    let sufixo = parsed.suffix.clone();
    let baixo = parsed
        .bass
        .map(|nota| usize::try_from(nota.pitch_class()).unwrap_or(0) % 12);

    resultado.raiz = parsed.root.to_string();
    resultado.baixo = parsed.bass.map(|nota| nota.to_string());
    resultado.sufixo = sufixo.clone();

    let Some(intervalos) = intervalos(&sufixo) else {
        resultado.notas = vec![NotaDoAcorde {
            nota: parsed.root.to_string(),
            grau: grau(0).to_owned(),
        }];
        resultado.motivo = Some(format!("sufixo não reconhecido: {sufixo:?}"));
        return resultado;
    };

    // As notas do acorde escritas como a cifra o escreveu: a terça de `D` é `F#`,
    // a de `Db` é `F`, e nunca uma tabela só de bemóis.
    let grafia = Grafia::nova(parsed.root, intervalos, parsed.bass);
    resultado.notas = grafia
        .notas
        .iter()
        .zip(intervalos)
        .map(|(nota, &intervalo)| NotaDoAcorde {
            nota: nota.to_string(),
            grau: grau(intervalo).to_owned(),
        })
        .collect();

    let mut abertura: Vec<u8> = Vec::with_capacity(abertura_hz.len());
    for &hz in abertura_hz {
        match midi_de_hz(hz) {
            Some(midi) => abertura.push(midi),
            None => {
                resultado.motivo = Some(format!("afinação inválida: {hz} Hz"));
                return resultado;
            }
        }
    }
    if abertura.len() < 3 {
        resultado.motivo = Some("afinação com menos de 3 cordas".to_owned());
        return resultado;
    }

    resultado.posicoes = posicoes(raiz, intervalos, baixo, &abertura, &grafia);
    if resultado.posicoes.is_empty() {
        resultado.motivo = Some(format!(
            "sem posição com a fundamental no baixo em {} casas",
            MAX_CASA
        ));
    }
    resultado
}

/// As classes de altura do acorde.
fn classes(raiz: usize, intervalos: &[u8]) -> Vec<usize> {
    let mut classes: Vec<usize> = intervalos
        .iter()
        .map(|&i| (raiz + usize::from(i)) % 12)
        .collect();
    classes.sort_unstable();
    classes.dedup();
    classes
}

/// As classes que **precisam** tocar: tudo, menos a quinta justa.
///
/// A quinta é a única omissível: a guitarra a deixa de fora em posições fechadas
/// e o acorde continua sendo o mesmo. A terça (ou a suspensão), a sétima, a sexta,
/// a nona e a quinta alterada **são** a identidade — sem elas, um `C6` viraria
/// `C` e o dicionário estaria desenhando outro acorde.
fn essenciais(raiz: usize, intervalos: &[u8]) -> Vec<usize> {
    let mut essenciais: Vec<usize> = intervalos
        .iter()
        .filter(|intervalo| **intervalo != 7)
        .map(|&intervalo| (raiz + usize::from(intervalo)) % 12)
        .collect();
    essenciais.push(raiz);
    essenciais.sort_unstable();
    essenciais.dedup();
    essenciais
}

/// Os dedos necessários: a pestana conta um, cada corda pisada fora dela, um.
///
/// Só o **menor traste** pode virar pestana — é onde o dedo indicador atravessa —
/// e só se todas as cordas entre as duas pontas estiverem **pisadas** (uma corda
/// solta no meio seria abafada pela pestana, isso não é a posição que se desenha).
/// Pressupõe a invariante de que não há corda abafada entre duas tocadas.
fn dedos_e_pestana(casas: &[Option<u8>]) -> (u8, Option<Pestana>) {
    let pisadas: Vec<(usize, u8)> = casas
        .iter()
        .enumerate()
        .filter_map(|(corda, casa)| casa.filter(|c| *c > 0).map(|c| (corda, c)))
        .collect();
    if pisadas.is_empty() {
        return (0, None);
    }
    let Some(casa_min) = pisadas.iter().map(|(_, casa)| *casa).min() else {
        return (0, None);
    };
    let no_minimo: Vec<usize> = pisadas
        .iter()
        .filter(|(_, casa)| *casa == casa_min)
        .map(|(corda, _)| *corda)
        .collect();
    let (da_corda, ate_corda) = (
        *no_minimo.first().expect("não vazio"),
        *no_minimo.last().expect("não vazio"),
    );
    let pestana = if no_minimo.len() >= MINIMO_PARA_PESTANA
        && (da_corda..=ate_corda).all(|corda| matches!(casas[corda], Some(casa) if casa > 0))
    {
        Some(Pestana {
            casa: casa_min,
            da_corda,
            ate_corda,
        })
    } else {
        None
    };
    let dedos = match &pestana {
        // A pestana prende todas as cordas até `ate_corda`; cada corda pisada
        // acima dela pede mais um dedo.
        Some(pestana) => {
            1 + pisadas
                .iter()
                .filter(|(_, casa)| *casa > pestana.casa)
                .count()
        }
        None => pisadas.len(),
    };
    (u8::try_from(dedos).unwrap_or(u8::MAX), pestana)
}

/// A pontuação de esforço de uma posição.
///
/// Não é medida de nada: é a ordem em que o dicionário apresenta. Corda tocada e
/// corda solta somam; casa alta e pestana custam.
fn pontuar(
    casas: &[Option<u8>],
    pestana: Option<&Pestana>,
    dedos: u8,
    quinta_faltando: bool,
) -> f32 {
    let tocadas = casas.iter().filter(|casa| casa.is_some()).count() as f32;
    let pisadas: Vec<u8> = casas
        .iter()
        .filter_map(|casa| casa.filter(|c| *c > 0))
        .collect();
    let casa_min = pisadas.iter().copied().min().unwrap_or(0);
    // Corda solta só é vantagem em posição baixa. Solta com casa 7+ é efeito
    // especial, não a posição do dicionário — e era o que fazia um Ré "canônico"
    // de 4 cordas perder para um desenho de 10ª casa.
    let abertas = if casa_min <= 4 {
        casas.iter().filter(|casa| **casa == Some(0)).count() as f32
    } else {
        0.0
    };
    let span = pisadas
        .iter()
        .copied()
        .max()
        .unwrap_or(0)
        .saturating_sub(casa_min);
    // Corda abafada na **ponta aguda** é efeito, não posição de dicionário; na
    // ponta grave (`x`, `xx`) é o desenho normal. Só a da aguda custa.
    let ultima_tocada = casas.iter().rposition(Option::is_some).unwrap_or(0);
    let abafadas_no_fim = casas[ultima_tocada..]
        .iter()
        .filter(|casa| casa.is_none())
        .count() as f32;
    // Corda tocada vale, mas menos que a solta: a posição do dicionário é a que
    // aproveita o braço aberto, não a que empilha seis cordas em décima casa.
    let mut pontuacao = 2.5 * tocadas + 3.0 * abertas - 1.0 * f32::from(casa_min);
    pontuacao -= 1.0 * f32::from(span);
    pontuacao -= 1.0 * f32::from(dedos);
    pontuacao -= 3.0 * abafadas_no_fim;
    if pestana.is_none() {
        pontuacao += 2.0;
    }
    if quinta_faltando {
        pontuacao -= 3.0;
    }
    pontuacao
}

/// Quantas posições o dicionário devolve por acorde.
pub const POSICOES_POR_ACORDE: usize = 3;

/// A busca: todas as combinações válidas, ordenadas pelo esforço.
fn posicoes(
    raiz: usize,
    intervalos: &[u8],
    baixo: Option<usize>,
    abertura: &[u8],
    grafia: &Grafia,
) -> Vec<Posicao> {
    let classes_do_acorde = classes(raiz, intervalos);
    let essenciais = essenciais(raiz, intervalos);
    let baixo_alvo = baixo.unwrap_or(raiz);

    // Opções por corda: abafar, ou pisar numa casa que toque nota do acorde.
    let opcoes: Vec<Vec<Option<u8>>> = abertura
        .iter()
        .map(|&aberta| {
            let mut casas: Vec<Option<u8>> = Vec::with_capacity(usize::from(MAX_CASA) + 2);
            casas.push(None);
            for casa in 0..=MAX_CASA {
                let Some(nota) = nota_da_corda(aberta, casa) else {
                    continue;
                };
                // O baixo da barra pode ser de fora do acorde (`G/A`): ele entra
                // como opção, e `avaliar` só o aceita na corda mais grave.
                let classe = usize::from(nota) % 12;
                if classes_do_acorde.contains(&classe) || classe == baixo_alvo {
                    casas.push(Some(casa));
                }
            }
            casas
        })
        .collect();

    let mut candidatas: Vec<Posicao> = Vec::new();
    let mut casas: Vec<Option<u8>> = vec![None; abertura.len()];
    let mut estado = Estado {
        casas: &mut casas,
        opcoes: &opcoes,
        abertura,
        essenciais: &essenciais,
        do_acorde: &classes_do_acorde,
        baixo_alvo,
        grafia,
        quinta: (raiz + 7) % 12,
        tem_quinta: intervalos.contains(&7),
        candidatas: &mut candidatas,
    };
    estado.buscar(0, &mut Vec::new(), false);

    // A ordem é de esforço; o empate é resolvido pela casa (mais grave primeiro)
    // para a saída não depender da ordem de enumeração.
    candidatas.sort_by(|a, b| {
        b.pontuacao
            .partial_cmp(&a.pontuacao)
            .unwrap_or(std::cmp::Ordering::Equal)
            .then_with(|| a.casa_min.cmp(&b.casa_min))
            .then_with(|| a.casas.cmp(&b.casas))
    });

    // Posições distintas: uma é subconjunto de cordas da outra, mas o desenho é
    // outro. Dedup pelo vetor de casas.
    let mut unicas: Vec<Posicao> = Vec::with_capacity(POSICOES_POR_ACORDE);
    for candidata in candidatas {
        if unicas.iter().any(|u| u.casas == candidata.casas) {
            continue;
        }
        unicas.push(candidata);
        if unicas.len() == POSICOES_POR_ACORDE {
            break;
        }
    }
    unicas
}

/// O estado da busca em profundidade — um struct só para não passar oito
/// parâmetros em cada chamada.
struct Estado<'a> {
    casas: &'a mut Vec<Option<u8>>,
    opcoes: &'a [Vec<Option<u8>>],
    abertura: &'a [u8],
    essenciais: &'a [usize],
    /// As classes do acorde, sem o baixo da barra.
    do_acorde: &'a [usize],
    baixo_alvo: usize,
    grafia: &'a Grafia,
    quinta: usize,
    /// O acorde tem quinta justa na composição? Sem ela (potência, diminuto) não
    /// faz sentido cobrar a quinta na posição.
    tem_quinta: bool,
    candidatas: &'a mut Vec<Posicao>,
}

impl Estado<'_> {
    /// Explora a corda `corda`, com as notas já tocadas em `tocadas`.
    ///
    /// `encerrando` marca que uma corda foi abafada **depois** de já haver som:
    /// daí em diante só se abafa, porque abafar no meio é dedo atravessado.
    fn buscar(&mut self, corda: usize, tocadas: &mut Vec<u8>, encerrando: bool) {
        if corda == self.casas.len() {
            self.avaliar(tocadas);
            return;
        }
        let opcoes = self.opcoes[corda].clone();
        if encerrando {
            // Já houve corda abafada depois de som: daqui para a aguda, só
            // abafa — corda tocada no meio de abafadas é a mão atravessada.
            self.casas[corda] = None;
            self.buscar(corda + 1, tocadas, true);
            self.casas[corda] = None;
            return;
        }
        for opcao in opcoes {
            if opcao.is_none() {
                // Abafar antes de qualquer som é permitido (as pontas graves
                // mudas do `x32010`); depois do primeiro som, encerra.
                self.casas[corda] = None;
                self.buscar(corda + 1, tocadas, !tocadas.is_empty());
                continue;
            }
            let casa = opcao.expect("opção não vazia");
            // Janela da mão: a casa nova precisa caber com as já pisadas.
            if casa > 0 {
                let mut minimo = casa;
                let mut maximo = casa;
                for ja in self.casas.iter().flatten().filter(|c| **c > 0) {
                    minimo = minimo.min(*ja);
                    maximo = maximo.max(*ja);
                }
                if maximo - minimo > JANELA_DA_MAO {
                    continue;
                }
            }
            let Some(nota) = nota_da_corda(self.abertura[corda], casa) else {
                continue;
            };
            self.casas[corda] = Some(casa);
            tocadas.push(nota);
            self.buscar(corda + 1, tocadas, false);
            tocadas.pop();
            self.casas[corda] = None;
        }
    }

    /// Julga uma combinação completa: as restrições do acorde e o custo.
    fn avaliar(&mut self, tocadas: &[u8]) {
        if tocadas.len() < 3 {
            return;
        }
        let classes: Vec<usize> = tocadas.iter().map(|midi| usize::from(*midi) % 12).collect();
        if !self.essenciais.iter().all(|c| classes.contains(c)) {
            return;
        }
        // A nota mais grave é a primeira tocada — as cordas vão da grave para a
        // aguda, então `tocadas[0]` é o baixo real da posição.
        if classes[0] != self.baixo_alvo {
            return;
        }
        if !classes[1..].iter().all(|c| self.do_acorde.contains(c)) {
            return;
        }
        let (dedos, pestana) = dedos_e_pestana(self.casas);
        if dedos > 4 {
            return;
        }
        let quinta_faltando = self.tem_quinta && !classes.contains(&self.quinta);
        let pontuacao = pontuar(self.casas, pestana.as_ref(), dedos, quinta_faltando);
        let notas: Vec<Option<String>> = self
            .casas
            .iter()
            .enumerate()
            .map(|(corda, casa)| {
                casa.and_then(|casa| nota_da_corda(self.abertura[corda], casa))
                    .map(|midi| self.grafia.com_oitava(midi))
            })
            .collect();
        let casa_min = self
            .casas
            .iter()
            .flatten()
            .filter(|c| **c > 0)
            .copied()
            .min()
            .unwrap_or(0);
        self.candidatas.push(Posicao {
            casas: self.casas.clone(),
            notas,
            pestana,
            casa_min,
            dedos,
            pontuacao,
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// E standard: E2 A2 D3 G3 B3 E4, da grave para a aguda.
    const E_STANDARD: [f32; 6] = [
        82.406_89, 110.0, 146.832_38, 195.997_72, 246.941_65, 329.627_56,
    ];
    /// Drop D: D2 A2 D3 G3 B3 E4.
    const DROP_D: [f32; 6] = [
        73.416_19, 110.0, 146.832_38, 195.997_72, 246.941_65, 329.627_56,
    ];
    /// DADGAD: D2 A2 D3 G3 A3 D4.
    const DADGAD: [f32; 6] = [73.416_19, 110.0, 146.832_38, 195.997_72, 220.0, 293.664_77];

    fn casas(posicao: &Posicao) -> Vec<Option<u8>> {
        posicao.casas.clone()
    }

    fn primeira(acorde: &str, abertura: &[f32]) -> AcordeDesenhado {
        let desenhado = desenhar(acorde, abertura);
        assert!(
            !desenhado.posicoes.is_empty(),
            "{acorde}: sem posição (motivo: {:?})",
            desenhado.motivo
        );
        desenhado
    }

    #[test]
    fn acordes_abertos_canonicos_em_e_standard() {
        // O dicionário tem de dar o desenho que o violonista toca, não um
        // geométrico qualquer.
        let casos: [(&str, [Option<u8>; 6]); 7] = [
            ("C", [None, Some(3), Some(2), Some(0), Some(1), Some(0)]),
            ("G", [Some(3), Some(2), Some(0), Some(0), Some(0), Some(3)]),
            ("D", [None, None, Some(0), Some(2), Some(3), Some(2)]),
            ("A", [None, Some(0), Some(2), Some(2), Some(2), Some(0)]),
            ("E", [Some(0), Some(2), Some(2), Some(1), Some(0), Some(0)]),
            ("Am", [None, Some(0), Some(2), Some(2), Some(1), Some(0)]),
            ("Em", [Some(0), Some(2), Some(2), Some(0), Some(0), Some(0)]),
        ];
        for (acorde, esperado) in casos {
            let desenhado = primeira(acorde, &E_STANDARD);
            assert_eq!(
                casas(&desenhado.posicoes[0]),
                esperado.to_vec(),
                "{acorde}: posição canônica não veio primeiro"
            );
        }
    }

    #[test]
    fn pestana_quando_o_dedo_atravessa() {
        // Fá maior é pestana na 1ª casa: 4 dedos, um deles atravessando.
        let desenhado = primeira("F", &E_STANDARD);
        let posicao = &desenhado.posicoes[0];
        assert_eq!(
            casas(posicao),
            vec![Some(1), Some(3), Some(3), Some(2), Some(1), Some(1)]
        );
        let pestana = posicao.pestana.as_ref().expect("F tem pestana");
        assert_eq!(pestana.casa, 1);
        assert_eq!((pestana.da_corda, pestana.ate_corda), (0, 5));
        assert_eq!(posicao.dedos, 4);
    }

    #[test]
    fn a_fundamental_fica_no_baixo() {
        // A regra que impede inversão inventada: em toda posição devolvida, a
        // corda mais grave tocada é a fundamental.
        for acorde in [
            "C", "G", "D", "A", "E", "F", "Am", "Bm", "Dm", "C#m7", "F#m",
        ] {
            let desenhado = primeira(acorde, &E_STANDARD);
            let fundamental = nome_para_classe(&desenhado.notas[0].nota);
            for posicao in &desenhado.posicoes {
                let (corda, _) = posicao
                    .casas
                    .iter()
                    .enumerate()
                    .find(|(_, casa)| casa.is_some())
                    .expect("posição tem corda tocada");
                let nota = posicao.notas[corda]
                    .as_ref()
                    .expect("corda tocada tem nota");
                assert_eq!(
                    nome_para_classe(nota),
                    fundamental,
                    "{acorde}: baixo {nota} não é a fundamental {}",
                    desenhado.notas[0].nota
                );
            }
        }
    }

    #[test]
    fn separa_acorde_com_barra_quando_o_baixo_e_outro() {
        // `C/E` exige o baixo em Mi — a corda mais grave tocada tem de ser E.
        let desenhado = primeira("C/E", &E_STANDARD);
        for posicao in &desenhado.posicoes {
            let (corda, _) = posicao
                .casas
                .iter()
                .enumerate()
                .find(|(_, casa)| casa.is_some())
                .expect("corda tocada");
            let nota = posicao.notas[corda].as_ref().expect("nota");
            assert_eq!(nome_para_classe(nota), 4, "C/E com baixo {nota}");
        }
    }

    #[test]
    fn abafada_so_na_ponta_grave() {
        // Nenhuma posição abafa corda entre duas tocadas.
        let desenhado = primeira("C", &E_STANDARD);
        for posicao in &desenhado.posicoes {
            let tocadas: Vec<usize> = posicao
                .casas
                .iter()
                .enumerate()
                .filter(|(_, casa)| casa.is_some())
                .map(|(corda, _)| corda)
                .collect();
            let (primeira, ultima) = (tocadas[0], *tocadas.last().expect("tocada"));
            for corda in primeira..=ultima {
                assert!(
                    posicao.casas[corda].is_some(),
                    "C: corda {corda} abafada no meio da posição"
                );
            }
        }
    }

    #[test]
    fn sem_posicao_abstem_com_motivo() {
        // Um acorde que não cabe: a fundamental não existe como nota grave
        // tocável abaixo do baixo... na prática todo acorde cabe; então
        // testamos o caminho de sufixo desconhecido, que é a abstenção real.
        let desenhado = desenhar("Cxyz", &E_STANDARD);
        assert!(desenhado.posicoes.is_empty());
        assert!(desenhado.motivo.is_some());
        let desenhado = desenhar("C13#11", &E_STANDARD);
        assert!(desenhado.posicoes.is_empty());
        assert!(desenhado.motivo.as_deref().unwrap_or("").contains("sufixo"));
    }

    #[test]
    fn afinacao_invalida_abstem() {
        let desenhado = desenhar("C", &[82.4, 0.0, 146.8, 196.0, 246.9, 329.6]);
        assert!(desenhado.posicoes.is_empty());
        assert!(desenhado.motivo.is_some());
        let desenhado = desenhar("C", &[82.4, 110.0]);
        assert!(desenhado.posicoes.is_empty());
        assert!(
            desenhado
                .motivo
                .as_deref()
                .unwrap_or("")
                .contains("3 cordas")
        );
    }

    #[test]
    fn drop_d_usa_a_sexta_em_re() {
        // Em Drop D a corda grave é Ré: o acorde de Ré usa a corda solta e a
        // posição é a que o violonista toca — 000232.
        let desenhado = primeira("D", &DROP_D);
        assert_eq!(
            casas(&desenhado.posicoes[0]),
            vec![Some(0), Some(0), Some(0), Some(2), Some(3), Some(2)]
        );
    }

    #[test]
    fn dadgad_tem_posicao_propria() {
        let desenhado = primeira("D", &DADGAD);
        let posicao = &desenhado.posicoes[0];
        // Todas as notas tocadas pertencem a D maior e a mais grave é Ré.
        for nota in posicao.notas.iter().flatten() {
            assert!(
                [2, 6, 9].contains(&nome_para_classe(nota)),
                "DADGAD/D: nota {nota} fora do acorde"
            );
        }
    }

    fn nome_para_classe(nota: &str) -> usize {
        let sem_oitava = nota.trim_end_matches(|c: char| c.is_ascii_digit());
        let acorde = Chord::from_str(sem_oitava).expect("nota do dicionário");
        usize::try_from(acorde.root.pitch_class()).expect("classe de altura")
    }

    #[test]
    fn notas_do_acorde_com_grau() {
        let desenhado = desenhar("C#m7", &E_STANDARD);
        let notas: Vec<(&str, &str)> = desenhado
            .notas
            .iter()
            .map(|n| (n.nota.as_str(), n.grau.as_str()))
            .collect();
        assert_eq!(
            notas,
            vec![("C#", "1"), ("E", "♭3"), ("G#", "5"), ("B", "♭7")]
        );
        // A grafia é a da cifra (E-016 F5.3): quem escreveu C# lê C#.
        assert_eq!(desenhado.raiz, "C#");
        assert_eq!(desenhado.sufixo, "m7");
    }

    fn nomes(acorde: &str) -> Vec<String> {
        desenhar(acorde, &E_STANDARD)
            .notas
            .into_iter()
            .map(|nota| nota.nota)
            .collect()
    }

    #[test]
    fn as_notas_saem_na_grafia_da_cifra() {
        assert_eq!(nomes("D/F#"), ["D", "F#", "A"]);
        assert_eq!(nomes("Db"), ["Db", "F", "Ab"]);
        assert_eq!(nomes("E7"), ["E", "G#", "B", "D"]);
        assert_eq!(nomes("Bbm"), ["Bb", "Db", "F"]);
        assert_eq!(nomes("F#maj7"), ["F#", "A#", "C#", "E#"]);
        assert_eq!(nomes("Cadd9"), ["C", "E", "G", "D"]);
        // Dobrado acidente vira a grafia que se lê.
        assert_eq!(nomes("Cdim7"), ["C", "Eb", "Gb", "A"]);
        assert_eq!(nomes("G#aug"), ["G#", "B#", "E"]);
    }

    #[test]
    fn o_meio_diminuto_com_parenteses_tem_diagrama() {
        assert!(intervalos("m7(b5)") == intervalos("m7b5"));
    }

    #[test]
    fn o_baixo_da_barra_vem_como_na_cifra() {
        let desenhado = primeira("D/F#", &E_STANDARD);
        assert_eq!(desenhado.baixo.as_deref(), Some("F#"));
        assert_eq!(
            desenhado.posicoes[0].notas.iter().flatten().next().unwrap(),
            "F#2"
        );
        assert_eq!(desenhar("D", &E_STANDARD).baixo, None);
    }

    #[test]
    fn baixo_de_fora_do_acorde_tambem_tem_desenho() {
        let desenhado = primeira("G/A", &E_STANDARD);
        for posicao in &desenhado.posicoes {
            let classes: Vec<usize> = posicao
                .notas
                .iter()
                .flatten()
                .map(|nota| nome_para_classe(nota))
                .collect();
            assert_eq!(classes[0], 9, "G/A sem o lá no baixo");
            assert!(
                classes[1..].iter().all(|c| [7, 11, 2].contains(c)),
                "o baixo da barra só entra na corda mais grave: {classes:?}"
            );
        }
    }

    #[test]
    fn a_quinta_pode_faltar_mas_a_terca_nao() {
        // Posições com 4 cordas (sem quinta) são aceitas; sem terça, não.
        let desenhado = primeira("C", &E_STANDARD);
        assert!(
            desenhado
                .posicoes
                .iter()
                .any(|p| p.casas.iter().filter(|c| c.is_some()).count() >= 4)
        );
        for posicao in &desenhado.posicoes {
            let classes: Vec<usize> = posicao
                .notas
                .iter()
                .flatten()
                .map(|nota| nome_para_classe(nota))
                .collect();
            assert!(classes.contains(&0), "C sem fundamental");
            assert!(classes.contains(&4), "C sem terça");
        }
    }

    #[test]
    fn a_nota_que_nomeia_o_acorde_nao_pode_sumir() {
        // `C6` sem o lá é `C`; a sexta (como a nona e a quinta alterada) é a
        // identidade do acorde e não pode ser omitida como a quinta justa.
        for (acorde, cor) in [("C6", 9), ("C9", 2), ("Cadd9", 2), ("Cdim", 6), ("Caug", 8)] {
            let desenhado = primeira(acorde, &E_STANDARD);
            for posicao in &desenhado.posicoes {
                let classes: Vec<usize> = posicao
                    .notas
                    .iter()
                    .flatten()
                    .map(|nota| nome_para_classe(nota))
                    .collect();
                assert!(
                    classes.contains(&cor),
                    "{acorde}: posição {:?} sem a nota característica",
                    posicao.casas
                );
            }
        }
    }

    #[test]
    fn midi_de_hz_ancora_em_a440() {
        assert_eq!(midi_de_hz(440.0), Some(69));
        assert_eq!(midi_de_hz(82.406_89), Some(40)); // E2
        assert_eq!(midi_de_hz(329.627_56), Some(64)); // E4
        assert_eq!(midi_de_hz(0.0), None);
        assert_eq!(midi_de_hz(f32::NAN), None);
    }
}
