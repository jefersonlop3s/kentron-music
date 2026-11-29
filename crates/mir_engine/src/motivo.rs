//! Motivo repetido — a **nota** do instrumental (F2b, 2026-11-29).
//!
//! O dono: *“eu, sendo guitarrista, faço isto melodicamente, repetindo a melodia do
//! canto, mas **na guitarra**.”* No instrumento **não há palavra**: a melodia que
//! volta é **música** — e por isso não pode entrar como repetição de letra nem
//! como omissão. Ela entra como **NOTA**: um **motivo** que já apareceu antes.
//!
//! ## O método, e por que ele
//!
//! Medido nesta frente (E-001, F1): a **direção do contorno** (sobe/desce/igual)
//! separa a repetição do controle — **0,669 × 0,485** — e é **invariante à
//! transposição e à re-harmonização**, que é o caso que o dono descreveu
//! (*“harmonias diferentes, mas melodias dentro da estrutura”*). Classe de altura
//! deu 0,500 × 0,331; intervalo em semitons saiu **pior** (0,277), porque a
//! quantização por trecho come a informação.
//!
//! ## Limite declarado
//!
//! O motor publica **classe de altura** por trecho (`report::MelodiaSegment`), não
//! a fundamental com oitava — decisão da ADR-0014. Então o “passo” aqui é o
//! **intervalo assinado mais curto entre classes** (C→E = +4), uma aproximação do
//! contorno: ela **não** distingue oitavas. Se a oitava passar a importar, é o
//! rastreador de pitch da **ADR-0019** que a traz.

use serde::Serialize;

use crate::report::MelodiaSegment;

/// Quantos trechos formam um motivo comparado.
const TRECHOS_DO_MOTIVO: usize = 5;

/// Fração mínima dos passos que têm de coincidir. **Medido:** a repetição deu
/// **0,669** e o controle **0,485** — 0,75 fica acima do controle e exige **3 de
/// 4** passos iguais. É o **primeiro** corte, a ajustar com o repertório.
pub const LIMIAR_DO_MOTIVO: f32 = 0.75;

/// Distância mínima, em segundos, entre a volta e onde o motivo já estava.
///
/// **Medido no instrumental real (`Desde os confins`, 2026-11-29):** sem esta
/// guarda o detector devolveu **35 motivos** em 228 s — uma “volta” a cada 6,5 s,
/// com casos como *“em 83,7 s (já em 4,9 s)”*, que é a **janela se sobrepondo a
/// si mesma**, não um motivo. A repetição **verdadeira** daquela gravação
/// apareceu como *“em 71,6 s (já em 27,9 s)”* — **27,9 s de distância**. Com o
/// corte em 15 s, o ruído de curta distância (4,9 / 8,1 / 9,9 / 14,8 s) cai e a
/// repetição real fica.
const DISTANCIA_MINIMA_S: f32 = 15.0;

/// Um motivo que **voltou** — música, não palavra.
#[derive(Debug, Clone, Serialize)]
pub struct Motivo {
    /// Onde o motivo reaparece (o trecho **novo**).
    pub inicio_s: f32,
    pub fim_s: f32,
    /// Onde ele **já tinha** aparecido.
    pub ja_em_s: f32,
    /// Fração dos passos de contorno que coincidem (0 a 1).
    pub semelhanca: f32,
}

/// Índice da classe a partir do nome que o motor publica (`C`, `Db`, …).
///
/// A tabela é a **do próprio motor** (`chords::nome_da_classe`): abrir uma segunda
/// lista de nomes é como as duas divergem.
fn indice_da_classe(nome: &str) -> usize {
    (0..12)
        .find(|i| crate::chords::nome_da_classe(*i) == nome)
        .unwrap_or(0)
}

/// Passo assinado mais curto entre duas classes de altura (C→E = `+4`).
fn passo(de: usize, para: usize) -> i32 {
    let bruto = para as i32 - de as i32;
    if bruto > 6 {
        bruto - 12
    } else if bruto < -6 {
        bruto + 12
    } else {
        bruto
    }
}

/// Classes de altura dos trechos, na ordem — só os que deram F0 e dominante.
fn classes(segmentos: &[MelodiaSegment]) -> Vec<(usize, f32, f32)> {
    segmentos
        .iter()
        .filter(|s| s.quadros_com_f0 > 0 && s.fracao_dominante > 0.0)
        .filter_map(|s| {
            s.dominante
                .as_ref()
                .map(|nome| (indice_da_classe(nome), s.inicio_s, s.fim_s))
        })
        .collect()
}

/// Contorno do motivo: os passos entre classes consecutivas.
fn contorno(classes: &[(usize, f32, f32)], inicio: usize, fim: usize) -> Vec<i32> {
    (inicio + 1..fim)
        .map(|i| passo(classes[i - 1].0, classes[i].0))
        .collect()
}

/// Semelhança média entre dois contornos do mesmo tamanho.
fn semelhanca(a: &[i32], b: &[i32]) -> f32 {
    if a.is_empty() || a.len() != b.len() {
        return 0.0;
    }
    let iguais = a.iter().zip(b).filter(|(x, y)| x == y).count();
    iguais as f32 / a.len() as f32
}

/// Motivos que **voltaram** na sessão melódica, em ordem de tempo.
///
/// Devolve, para cada reaparição, o trecho novo, o trecho antigo e a semelhança.
/// **Não inventa**: sem um trecho anterior que coincida, não há motivo.
#[must_use]
pub fn repetidos(segmentos: &[MelodiaSegment]) -> Vec<Motivo> {
    let classes = classes(segmentos);
    if classes.len() < TRECHOS_DO_MOTIVO * 2 {
        return Vec::new();
    }
    let mut motivos: Vec<Motivo> = Vec::new();
    let mut k = TRECHOS_DO_MOTIVO;
    while k <= classes.len() {
        let janela = contorno(&classes, k - TRECHOS_DO_MOTIVO, k);
        if janela.is_empty() {
            k += 1;
            continue;
        }
        // procura o melhor trecho ANTERIOR que não se sobreponha **e que esteja
        // longe o bastante**: um “motivo” que volta 5 s depois é a janela
        // encostando em si mesma (medido: 35 falsos em 228 s sem esta guarda).
        let anterior = classes[k - TRECHOS_DO_MOTIVO].1 - DISTANCIA_MINIMA_S;
        let mut melhor: Option<(usize, f32)> = None;
        let mut j = 0usize;
        while j + TRECHOS_DO_MOTIVO <= k - TRECHOS_DO_MOTIVO && classes[j].1 <= anterior {
            let antigo = contorno(&classes, j, j + TRECHOS_DO_MOTIVO);
            let s = semelhanca(&antigo, &janela);
            if s >= LIMIAR_DO_MOTIVO && melhor.is_none_or(|(_, m)| s > m) {
                melhor = Some((j, s));
            }
            j += 1;
        }
        if let Some((antigo, s)) = melhor {
            let (inicio_s, fim_s) = (classes[k - TRECHOS_DO_MOTIVO].1, classes[k - 1].2);
            let ja_em_s = classes[antigo].1;
            // FUNDE detecções contíguas num motivo só. **Medido:** sem a fusão o
            // instrumental de `Desde os confins` devolveu **35** entradas — as
            // janelas se sobrepõem e cada passo virava uma “volta” distinta. O que
            // o músico lê é o **motivo**, não a janela: se a volta encosta na
            // anterior **e** aponta para a mesma região antiga, é o mesmo motivo.
            match motivos.last_mut() {
                Some(ultimo)
                    if inicio_s - ultimo.fim_s < 10.0
                        && (ja_em_s - ultimo.ja_em_s).abs() < 10.0 =>
                {
                    ultimo.fim_s = ultimo.fim_s.max(fim_s);
                    if s > ultimo.semelhanca {
                        ultimo.semelhanca = s;
                    }
                }
                _ => motivos.push(Motivo {
                    inicio_s,
                    fim_s,
                    ja_em_s,
                    semelhanca: s,
                }),
            }
        }
        k += 1;
    }
    motivos
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Segmentos sintéticos: uma classe de altura por trecho, **5 s cada** (é o
    /// espaçamento que dá distância real entre uma volta e outra — 1 s por trecho
    /// deixaria a janela encostando em si mesma, que é o que a guarda de 15 s
    /// existe para barrar).
    fn segmentos(classes: &[usize]) -> Vec<MelodiaSegment> {
        classes
            .iter()
            .enumerate()
            .map(|(i, c)| MelodiaSegment {
                inicio_s: i as f32 * 5.0,
                fim_s: i as f32 * 5.0 + 4.0,
                quadros_com_f0: 10,
                dominante: Some(crate::chords::nome_da_classe(*c).to_owned()),
                fracao_dominante: 0.8,
                contagem: [0; 12],
                terca_confirmada: None,
            })
            .collect()
    }

    /// **CONTROLE POSITIVO:** o mesmo contorno duas vezes ⇒ o motivo volta, e o
    /// motor diz **onde ele já tinha aparecido**.
    #[test]
    fn contorno_repetido_e_motivo() {
        let mut c = vec![0, 2, 4, 5, 7]; // C D E F G → passos +2 +2 +1 +2
        c.extend_from_slice(&[0, 2, 4, 5, 7]); // o mesmo contorno de novo
        let m = repetidos(&segmentos(&c));
        assert!(!m.is_empty(), "não achou o motivo repetido");
        assert!(m[0].semelhanca >= LIMIAR_DO_MOTIVO, "{:?}", m[0]);
        assert!(
            (m[0].ja_em_s - 0.0).abs() < 0.1,
            "onde já apareceu: {}",
            m[0].ja_em_s
        );
        // O segundo bloco começa no índice 5 → 5 × 5 s = 25 s.
        assert!(
            (m[0].inicio_s - 25.0).abs() < 0.1,
            "onde reaparece: {}",
            m[0].inicio_s
        );
    }

    /// **O caso que o dono descreveu:** *“harmonias diferentes, mas melodias
    /// dentro da estrutura”* — a repetição **transposta** é o mesmo motivo.
    #[test]
    fn contorno_transposto_tambem_e_motivo() {
        let mut c = vec![0, 2, 4, 5, 7];
        c.extend_from_slice(&[3, 5, 7, 8, 10]); // mesmo contorno, outra região
        let m = repetidos(&segmentos(&c));
        assert!(!m.is_empty(), "a repetição transposta não foi reconhecida");
        assert!(m[0].semelhanca >= LIMIAR_DO_MOTIVO);
    }

    /// **CONTROLE NEGATIVO:** contorno que **não** volta ⇒ nenhum motivo. O motor
    /// não inventa repetição.
    #[test]
    fn contorno_sem_repeticao_nao_e_motivo() {
        let c = vec![0, 3, 1, 6, 2, 9, 4, 11, 7, 5]; // ziguezague sem padrão
        let m = repetidos(&segmentos(&c));
        assert!(m.is_empty(), "inventou motivo: {m:?}");
    }
}
