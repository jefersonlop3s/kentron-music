//! Modelo canônico de **partitura/tablatura** para escrita de MusicXML e GPIF.
//!
//! O `Song` do [`crate::chordpro`] é a cifra (seções, linhas, acordes sobre a
//! letra). Para **exportar** uma partitura ou uma tablatura é preciso o que a
//! cifra não carrega: compasso com eventos posicionados no tempo, notas com
//! altura MIDI e, na tablatura, corda e traste. Este módulo é esse modelo
//! intermediário; ele não substitui o `Song` nem cria um segundo formato de
//! persistência — os arquivos continuam sendo `score.musicxml` e
//! `tabs/*.atex` dentro do bundle (ADR-0006).
//!
//! A unidade de tempo é o **tick**, com [`TICKS_POR_SEMINIMA`] ticks por
//! semínima (resolução de semicolcheia): 4/4 tem 16 ticks por compasso, 3/4 e
//! 6/8 têm 12, 5/4 tem 20. É a mesma unidade que o MusicXML usa em
//! `<divisions>` e que o escritor GPIF converte em duração de batida.

/// Ticks por semínima: resolução de semicolcheia (`divisions = 4`).
pub const TICKS_POR_SEMINIMA: u32 = 4;

/// Maior traste aceito na validação de tablatura (24 casas é o braço padrão).
pub const TRASTE_MAX: u8 = 24;

/// Uma obra pronta para ser escrita em partitura ou tablatura.
#[derive(Debug, Clone, PartialEq)]
pub struct Partitura {
    /// Título da obra. Obrigatório: sem título não há partitura a exportar.
    pub titulo: String,
    /// Intérprete/compositor, quando conhecido.
    pub artista: Option<String>,
    /// Tom da obra (`C`, `Am`, `Eb`…), quando conhecido.
    pub tom: Option<String>,
    /// Compasso `(numerador, denominador)` — o denominador é figura de nota
    /// (`2`, `4`, `8`, `16`, `32`), pela mesma regra de [`crate::chordpro::metro_valido`].
    pub compasso: (u8, u8),
    /// Andamento em semínimas por minuto.
    pub bpm: f32,
    /// Instrumento da pauta; na tablatura, as cordas soltas (MIDI, da mais
    /// grave para a mais aguda) definem a afinação.
    pub instrumento: Instrumento,
    /// Compassos completos, na ordem.
    pub compassos: Vec<CompassoNotado>,
}

/// Instrumento da pauta/braço.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Instrumento {
    /// Nome que aparece na pauta (`Contrabaixo`, `Violão`…).
    pub nome: String,
    /// Cordas soltas em MIDI, da mais grave para a mais aguda. `None` = pauta
    /// sem tablatura (a tablatura exige a afinação).
    pub cordas: Option<Vec<u8>>,
}

/// Um compasso: eventos posicionados em ticks a partir do início da barra.
#[derive(Debug, Clone, PartialEq)]
pub struct CompassoNotado {
    pub eventos: Vec<EventoNotado>,
}

/// Um evento (uma ou mais notas no mesmo instante, e/ou a cifra acima do tempo).
#[derive(Debug, Clone, PartialEq)]
pub struct EventoNotado {
    /// Posição no compasso, em ticks (`0..ticks_da_barra`).
    pub inicio_ticks: u32,
    /// Duração em ticks. Zero é permitido só para evento só de acorde.
    pub duracao_ticks: u32,
    /// Notas do evento (vazio para um evento só de acorde).
    pub notas: Vec<NotaNotada>,
    /// Cifra do acorde no ponto do evento (`C`, `Am7`, `C/E`…).
    pub acorde: Option<String>,
}

/// Uma nota escrita: altura MIDI e, quando é tablatura, corda e traste.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct NotaNotada {
    /// Altura MIDI (0–127).
    pub midi: u8,
    /// Corda na numeração GPIF/ATEX (1 = mais aguda). `None` = sem tablatura.
    pub corda: Option<u8>,
    /// Traste na corda. `None` = sem tablatura.
    pub traste: Option<u8>,
}

impl Partitura {
    /// Ticks de um compasso inteiro na fórmula `(numerador, denominador)`.
    ///
    /// # Errors
    ///
    /// Devolve a razão quando a fórmula não é notação convencional (denominador
    /// que não é figura de nota, numerador fora de 1..=32).
    pub fn ticks_da_barra(&self) -> Result<u32, String> {
        metro_valido_em_ticks(self.compasso)
    }

    /// Valida o modelo antes de qualquer escritor.
    ///
    /// A validação é **alto**, não silenciosa: tablatura sem afinação, corda fora
    /// da afinação, traste que não fecha a altura MIDI ou evento sem acorde nem
    /// nota são erros reportados com o índice do compasso/evento.
    ///
    /// # Errors
    ///
    /// Devolve a primeira inconsistência encontrada.
    pub fn validar(&self) -> Result<(), String> {
        if self.titulo.trim().is_empty() {
            return Err("partitura sem título".to_owned());
        }
        let ticks_barra = self.ticks_da_barra()?;
        if !self.bpm.is_finite() || self.bpm <= 0.0 {
            return Err(format!("andamento inválido: {} bpm", self.bpm));
        }
        if self.instrumento.nome.trim().is_empty() {
            return Err("instrumento sem nome".to_owned());
        }
        if let Some(cordas) = &self.instrumento.cordas {
            if cordas.is_empty() {
                return Err("afinação sem cordas".to_owned());
            }
            if cordas.iter().any(|&m| m > 127) {
                return Err("afinação com nota MIDI fora de 0..=127".to_owned());
            }
            if cordas.windows(2).any(|par| par[0] >= par[1]) {
                return Err("afinação deve ir da corda mais grave para a mais aguda".to_owned());
            }
        }
        for (ci, compasso) in self.compassos.iter().enumerate() {
            for (ei, evento) in compasso.eventos.iter().enumerate() {
                let onde = format!("compasso {ci}, evento {ei}");
                if evento.acorde.is_none() && evento.notas.is_empty() {
                    return Err(format!("{onde}: evento sem acorde e sem nota"));
                }
                if !evento.notas.is_empty() && evento.duracao_ticks == 0 {
                    return Err(format!("{onde}: nota com duração zero"));
                }
                if evento
                    .inicio_ticks
                    .checked_add(evento.duracao_ticks)
                    .is_none_or(|fim| fim > ticks_barra)
                {
                    return Err(format!(
                        "{onde}: evento passa do compasso (início {} + duração {} > {} ticks)",
                        evento.inicio_ticks, evento.duracao_ticks, ticks_barra
                    ));
                }
                for (ni, nota) in evento.notas.iter().enumerate() {
                    if nota.midi > 127 {
                        return Err(format!("{onde}, nota {ni}: MIDI fora de 0..=127"));
                    }
                    match (nota.corda, nota.traste) {
                        (Some(_), None) | (None, Some(_)) => {
                            return Err(format!(
                                "{onde}, nota {ni}: corda e traste têm de vir juntos"
                            ));
                        }
                        (None, None) => {}
                        (Some(corda), Some(traste)) => {
                            let cordas = self.instrumento.cordas.as_ref().ok_or_else(|| {
                                format!("{onde}, nota {ni}: tablatura sem afinação no instrumento")
                            })?;
                            if corda == 0 || usize::from(corda) > cordas.len() {
                                return Err(format!(
                                    "{onde}, nota {ni}: corda {corda} fora da afinação de {} corda(s)",
                                    cordas.len()
                                ));
                            }
                            if traste > TRASTE_MAX {
                                return Err(format!(
                                    "{onde}, nota {ni}: traste {traste} acima do máximo {TRASTE_MAX}"
                                ));
                            }
                            let indice = cordas.len() - usize::from(corda);
                            let aberta = u16::from(cordas[indice]);
                            if aberta + u16::from(traste) != u16::from(nota.midi) {
                                return Err(format!(
                                    "{onde}, nota {ni}: corda {corda} + traste {traste} = midi {}, não {}",
                                    aberta + u16::from(traste),
                                    nota.midi
                                ));
                            }
                        }
                    }
                }
            }
        }
        Ok(())
    }
}

/// Escapa texto para conteúdo/atributo XML (os cinco caracteres reservados).
pub(crate) fn escapar_xml(texto: &str) -> String {
    texto
        .replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&apos;")
}

/// Converte a fórmula de compasso em ticks de uma barra.
///
/// # Errors
///
/// A mesma de [`crate::chordpro::metro_valido`].
pub fn metro_valido_em_ticks(compasso: (u8, u8)) -> Result<u32, String> {
    let texto = format!("{}/{}", compasso.0, compasso.1);
    let (numerador, denominador) = crate::chordpro::metro_valido(&texto)?;
    // ticks da figura que vale um tempo = 4 * TICKS_POR_SEMINIMA / denominador.
    let ticks_do_tempo = TICKS_POR_SEMINIMA * 4 / u32::from(denominador);
    Ok(u32::from(numerador) * ticks_do_tempo)
}

/// Número de **quintas** (`fifths`) do tom, no vocabulário do MusicXML.
///
/// Aceita maior (`C`, `Eb`) e menor (`Am`, `F#m`), convertendo o relativo
/// maior da menor. `None` quando o rótulo não é um tom reconhecível.
#[must_use]
pub fn quintas_do_tom(tom: &str) -> Option<i32> {
    let tom = tom.trim();
    let (base, menor) = match tom.strip_suffix('m') {
        Some(sem_m) => (sem_m, true),
        None => (tom, false),
    };
    let mut chars = base.chars();
    let step = chars.next()?;
    let alter = match chars.next() {
        None => 0i32,
        Some('#') | Some('♯') => 1,
        Some('b') | Some('♭') => -1,
        Some(_) => return None,
    };
    if chars.next().is_some() {
        return None;
    }
    // Régua das quintas do modo maior (Fá é −1, não +6).
    let maior = match step.to_ascii_uppercase() {
        'C' => 0,
        'D' => 2,
        'E' => 4,
        'F' => -1,
        'G' => 1,
        'A' => 3,
        'B' => 5,
        _ => return None,
    };
    let fifths = maior + 7 * alter;
    // A relativa maior da menor está uma terça menor acima (três quintas abaixo
    // na régua): Am → C (0), Em → G (1), Dm → F (−1).
    let fifths = if menor { fifths - 3 } else { fifths };
    if (-7..=7).contains(&fifths) {
        Some(fifths)
    } else {
        None
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn partitura_minima() -> Partitura {
        Partitura {
            titulo: "Teste".to_owned(),
            artista: None,
            tom: Some("C".to_owned()),
            compasso: (4, 4),
            bpm: 120.0,
            instrumento: Instrumento {
                nome: "Contrabaixo".to_owned(),
                cordas: Some(vec![28, 33, 38, 43]),
            },
            compassos: vec![CompassoNotado {
                eventos: vec![EventoNotado {
                    inicio_ticks: 0,
                    duracao_ticks: 4,
                    notas: vec![NotaNotada {
                        midi: 36,
                        corda: Some(3),
                        traste: Some(3),
                    }],
                    acorde: Some("C".to_owned()),
                }],
            }],
        }
    }

    #[test]
    fn ticks_da_barra_respeita_a_figura() {
        assert_eq!(metro_valido_em_ticks((4, 4)), Ok(16));
        assert_eq!(metro_valido_em_ticks((3, 4)), Ok(12));
        assert_eq!(metro_valido_em_ticks((6, 8)), Ok(12));
        assert_eq!(metro_valido_em_ticks((5, 4)), Ok(20));
        assert!(metro_valido_em_ticks((7, 5)).is_err());
    }

    #[test]
    fn quintas_do_tom_cobre_maiores_e_menores() {
        assert_eq!(quintas_do_tom("C"), Some(0));
        assert_eq!(quintas_do_tom("G"), Some(1));
        assert_eq!(quintas_do_tom("F"), Some(-1));
        assert_eq!(quintas_do_tom("Eb"), Some(-3));
        assert_eq!(quintas_do_tom("F#"), Some(6));
        assert_eq!(quintas_do_tom("Am"), Some(0));
        assert_eq!(quintas_do_tom("Em"), Some(1));
        assert_eq!(quintas_do_tom("Dm"), Some(-1));
        assert_eq!(quintas_do_tom("?"), None);
    }

    #[test]
    fn validacao_recusa_tablatura_incoerente() {
        let mut p = partitura_minima();
        assert!(p.validar().is_ok());
        p.compassos[0].eventos[0].notas[0].traste = Some(4);
        let erro = p.validar().expect_err("traste que não fecha o MIDI");
        assert!(erro.contains("não 36"), "{erro}");

        let mut p = partitura_minima();
        p.compassos[0].eventos[0].duracao_ticks = 17;
        assert!(p.validar().is_err(), "evento passa do compasso");

        let mut p = partitura_minima();
        p.instrumento.cordas = None;
        assert!(p.validar().is_err(), "tablatura sem afinação");
    }
}
