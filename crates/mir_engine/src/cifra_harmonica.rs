//! A cifra revista pelas notas: um acorde por compasso. A nota e a inversão saem
//! do que soa nos instrumentos e no baixo, com o detector de acordes como mais um
//! indício; a cor (sétima, nona, sexta, `sus`, `dim`) é a que o detector ouviu,
//! quando não contradiz o que foi decidido.
//!
//! O detector lê o croma da mixagem. Com o leitor de notas instalado há mais
//! dois indícios: as notas (dos stems, se a gravação já foi separada; senão, da
//! própria mixagem) e o baixo. Sem ele, ou com métrica instável, a cifra do
//! detector fica como está. Os pesos foram ajustados em quatro músicas
//! (ADR-0073).

use std::fmt::Write as _;
use std::path::Path;

use crate::chords::{
    self, Acidentes, ChordSegment, FRACAO_DA_TERCA, Grafia, OrigemDaTerca, Qualidade,
};
use crate::compasso::Compasso;
use crate::decode;
use crate::pitch_polifonico::{self, Limiares};
use crate::report::Report;
use crate::spectrum::Spectrogram;
use crate::wav::Audio;

/// Stems em que se leem as notas do acorde.
const STEMS_DA_HARMONIA: [&str; 3] = ["other", "piano", "guitar"];
const STEM_DO_BAIXO: &str = "bass";
const STEM_DA_VOZ: &str = "vocals";
/// Fração da fundamental e da quinta a partir da qual os instrumentos tocam a
/// terça; abaixo disso é resíduo.
const TERCA_TOCADA: f32 = 0.1;
/// Os stems que, somados, são a gravação sem a bateria.
const STEMS_SEM_BATERIA: [&str; 5] = ["bass", "other", "vocals", "guitar", "piano"];

/// Uma nota lida. `forca` é a amplitude das notas soltas; no baixo não pesa.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Nota {
    pub inicio_s: f32,
    pub fim_s: f32,
    pub midi: u8,
    pub forca: f32,
}

/// Um trecho que o detector de acordes nomeou.
#[derive(Debug, Clone, Copy)]
pub struct Ouvido<'a> {
    pub inicio_s: f32,
    pub fim_s: f32,
    pub nome: &'a str,
}

/// A grade de compasso em que a cifra é escrita.
#[derive(Debug, Clone, Copy)]
pub struct Grade<'a> {
    pub inicio_s: f32,
    pub compasso_s: f32,
    pub batidas: u8,
    /// O rastreador treinado já ouviu o tempo 1 (ADR-0075): as trocas de acorde
    /// não o mudam.
    pub tempo_um_ouvido: bool,
    /// O instante de cada batida a partir de `inicio_s`, para os compassos
    /// acompanharem a gravação. Vazio é grade regular.
    pub tempos_s: &'a [f32],
}

/// O que se sabe da gravação.
pub struct Entrada<'a> {
    pub soltas: &'a [Nota],
    /// A melodia cantada: traz a terça que os instrumentos não tocam. Vazia sem
    /// os stems, quando a voz já está nas notas soltas.
    pub voz: &'a [Nota],
    pub baixo: &'a [Nota],
    pub ouvidos: &'a [Ouvido<'a>],
    /// Tom na convenção da tela (`Eb`, `Cm`).
    pub tom: Option<&'a str>,
    pub grade: Grade<'a>,
    pub duracao_s: f32,
}

/// Um acorde revisto. Compassos seguidos com o mesmo acorde viram um trecho só.
#[derive(Debug, Clone, PartialEq)]
pub struct Acorde {
    pub inicio_s: f32,
    pub fim_s: f32,
    pub tonica: usize,
    pub qualidade: Qualidade,
    /// Classe do baixo quando é a terça ou a quinta (`A/C#`).
    pub baixo: Option<usize>,
    /// Quanto o vencedor passou o segundo, de 0 a 1.
    pub confianca: f32,
}

impl Acorde {
    #[must_use]
    pub fn nome(&self, grafia: Grafia) -> String {
        let mut nome = chords::nome_com(self.tonica, self.qualidade, grafia);
        if let Some(baixo) = self.baixo {
            let _ = write!(nome, "/{}", grafia.classe(baixo));
        }
        nome
    }
}

/// A grade, com o primeiro tempo que o baixo indicou, e os acordes.
#[derive(Debug, Clone)]
pub struct Revisao {
    pub inicio_s: f32,
    /// O mapa de batidas recomeçado no tempo 1; vazio na grade regular.
    pub tempos_s: Vec<f32>,
    pub acordes: Vec<Acorde>,
}

/// A grafia do tom, com a preferência do usuário para o que fica fora dele.
#[must_use]
pub fn grafia(tom: Option<&str>, acidentes: Acidentes) -> Grafia {
    let (tonica, menor) = tom
        .and_then(crate::sheet::tom_do_rotulo)
        .unwrap_or((0, false));
    Grafia {
        tom: tonica,
        menor,
        pratica: true,
        acidentes,
    }
}

/// Revê os acordes da gravação, um por compasso.
#[must_use]
pub fn rever(entrada: &Entrada) -> Revisao {
    let Grade {
        inicio_s,
        compasso_s,
        batidas,
        tempo_um_ouvido,
        tempos_s,
    } = entrada.grade;
    let mut revisao = Revisao {
        inicio_s,
        tempos_s: Vec::new(),
        acordes: Vec::new(),
    };
    if batidas == 0 || !compasso_s.is_finite() || compasso_s <= 0.0 {
        return revisao;
    }
    let batida_s = compasso_s / f32::from(batidas);

    let mut trocas: Vec<f32> = entrada
        .baixo
        .windows(2)
        .filter(|w| w[0].midi != w[1].midi)
        .map(|w| w[1].inicio_s)
        .collect();
    if trocas.len() < 8 {
        trocas = entrada.ouvidos.iter().map(|o| o.inicio_s).collect();
    }
    if !tempo_um_ouvido {
        revisao.inicio_s = primeiro_tempo(inicio_s, batida_s, batidas, &trocas).unwrap_or(inicio_s);
    }

    // As trocas podem ter mudado o tempo 1: o mapa recomeça na batida certa.
    let desvio = ((revisao.inicio_s - inicio_s) / batida_s).round() as i64;
    revisao.tempos_s = crate::batidas::a_partir_de(tempos_s, batida_s, desvio);
    if let Some(&t) = revisao.tempos_s.first() {
        revisao.inicio_s = t;
    }

    let antes = (revisao.inicio_s / compasso_s).ceil().max(0.0) as i64;
    let primeiro = revisao.inicio_s - antes as f32 * compasso_s;
    // Multiplicar pelo índice não acumula erro como somar o compasso.
    let borda = |indice: i64| {
        if revisao.tempos_s.is_empty() {
            primeiro + indice as f32 * compasso_s
        } else {
            let batida = (indice - antes) * i64::from(batidas);
            crate::batidas::instante(&revisao.tempos_s, batida_s, batida)
        }
    };
    let mut lidos = Vec::new();
    for indice in 0i64.. {
        let de = borda(indice);
        if de >= entrada.duracao_s {
            break;
        }
        let ate = borda(indice + 1);
        let Some((acorde, ouvida)) = acorde_do_compasso(entrada, de, ate, batida_s, None) else {
            continue;
        };
        lidos.push(Lido {
            de,
            ate,
            acorde,
            ouvida,
        });
    }
    // Decide sobre o que se ouviu, e só depois troca: uma decisão não vira
    // evidência da seguinte.
    let tom = entrada.tom.and_then(crate::sheet::tom_do_rotulo);
    let decididos: Vec<Option<bool>> = (0..lidos.len())
        .map(|i| (!lidos[i].ouvida).then(|| modo_pela_harmonia(entrada, &lidos, i, tom))?)
        .collect();
    let mut acordes: Vec<Acorde> = Vec::new();
    for (lido, modo) in lidos.into_iter().zip(decididos) {
        let mut acorde = modo
            .and_then(|m| acorde_do_compasso(entrada, lido.de, lido.ate, batida_s, Some(m)))
            .map_or(lido.acorde, |(a, _)| a);
        acorde.inicio_s = lido.de.max(0.0);
        acorde.fim_s = lido.ate.min(entrada.duracao_s);
        match acordes.last_mut() {
            Some(anterior) if mesmo(anterior, &acorde) => anterior.fim_s = acorde.fim_s,
            _ => acordes.push(acorde),
        }
    }
    revisao.acordes = acordes;
    revisao
}

/// Os dois acordes de um compasso que troca no meio. A regra é um acorde por
/// compasso; a troca só se afirma quando as metades têm fundamentais
/// diferentes, o baixo está na fundamental de cada uma e o acorde do compasso inteiro
/// é um dos dois — que então empresta a cor a essa metade.
#[must_use]
pub fn troca_no_meio(entrada: &Entrada, de: f32, ate: f32) -> Option<(Acorde, Acorde)> {
    let batida_s = entrada.grade.compasso_s / f32::from(entrada.grade.batidas.max(1));
    let meio = (de + ate) / 2.0;
    let firme = |de: f32, ate: f32| {
        let (acorde, _) = acorde_do_compasso(entrada, de, ate, batida_s, None)?;
        let (mut na_fundamental, mut soa) = (0.0, 0.0);
        for n in entrada.baixo {
            let t = (n.fim_s.min(ate) - n.inicio_s.max(de)).max(0.0);
            soa += t;
            if usize::from(n.midi % 12) == acorde.tonica {
                na_fundamental += t;
            }
        }
        (soa >= batida_s && na_fundamental >= 0.6 * soa).then_some(acorde)
    };
    let (mut antes, mut depois) = (firme(de, meio)?, firme(meio, ate)?);
    let triade = |a: &Acorde| (a.tonica, e_menor(a.qualidade));
    // Maior e menor sobre o mesmo baixo, num compasso, é leitura que oscila.
    if antes.tonica == depois.tonica {
        return None;
    }
    let (inteiro, _) = acorde_do_compasso(entrada, de, ate, batida_s, None)?;
    let metade = if triade(&inteiro) == triade(&antes) {
        &mut antes
    } else if triade(&inteiro) == triade(&depois) {
        &mut depois
    } else {
        return None;
    };
    // Só a cor: a barra do compasso inteiro sai do baixo das duas metades.
    metade.qualidade = inteiro.qualidade;
    Some((antes, depois))
}

/// O mesmo acorde, colado no anterior.
fn mesmo(a: &Acorde, b: &Acorde) -> bool {
    a.tonica == b.tonica
        && a.qualidade == b.qualidade
        && a.baixo == b.baixo
        && (b.inicio_s - a.fim_s).abs() < 0.01
}

/// O motor marca os tempos mas pode contar o "um" no tempo errado. Cada troca
/// de nota do baixo (ou de acorde) vota no tempo em que cai; só muda quando um
/// tempo tem o dobro de votos de qualquer outro.
#[must_use]
pub fn primeiro_tempo(marcado: f32, batida_s: f32, batidas: u8, trocas: &[f32]) -> Option<f32> {
    let n = i64::from(batidas.max(1));
    let mut votos = vec![0usize; usize::from(batidas.max(1))];
    for &t in trocas {
        let tempo = (((t - marcado) / batida_s).round() as i64).rem_euclid(n);
        votos[tempo as usize] += 1;
    }
    let (melhor, &maior) = votos.iter().enumerate().max_by_key(|(_, v)| **v)?;
    let segundo = votos
        .iter()
        .enumerate()
        .filter(|(i, _)| *i != melhor)
        .map(|(_, &v)| v)
        .max()
        .unwrap_or(0);
    (maior >= 8 && maior >= 2 * segundo).then_some(marcado + melhor as f32 * batida_s)
}

/// Classe da fundamental e a qualidade de um nome de acorde.
fn ler_nome(nome: &str) -> Option<(usize, Qualidade)> {
    const QUALIDADES: [Qualidade; 14] = [
        Qualidade::Maior,
        Qualidade::Menor,
        Qualidade::Sete,
        Qualidade::MenorSete,
        Qualidade::MaiorSete,
        Qualidade::SusQuatro,
        Qualidade::Diminuto,
        Qualidade::MeioDiminuto,
        Qualidade::Potencia,
        Qualidade::Seis,
        Qualidade::SusDois,
        Qualidade::Nona,
        Qualidade::MenorNona,
        Qualidade::SeteNona,
    ];
    let corpo = nome.split('/').next()?;
    let fim = if matches!(corpo.as_bytes().get(1), Some(b'#' | b'b')) {
        2
    } else {
        1
    };
    let classe = chords::classe_do_nome(corpo.get(..fim)?)?;
    let sufixo = corpo.get(fim..)?;
    let qualidade = QUALIDADES.into_iter().find(|q| q.sufixo() == sufixo)?;
    Some((classe, qualidade))
}

fn e_menor(qualidade: Qualidade) -> bool {
    matches!(
        qualidade,
        Qualidade::Menor | Qualidade::MenorSete | Qualidade::MenorNona | Qualidade::MeioDiminuto
    )
}

/// Os intervalos que fazem a cor; vazio na tríade e na potência.
fn notas_da_cor(qualidade: Qualidade) -> &'static [usize] {
    match qualidade {
        Qualidade::Sete | Qualidade::MenorSete | Qualidade::MeioDiminuto => &[10],
        Qualidade::MaiorSete => &[11],
        Qualidade::Nona | Qualidade::MenorNona => &[2],
        Qualidade::SeteNona => &[10, 2],
        Qualidade::Seis => &[9],
        Qualidade::SusQuatro => &[5],
        Qualidade::SusDois => &[2],
        Qualidade::Diminuto => &[6],
        Qualidade::Maior | Qualidade::Menor | Qualidade::Potencia => &[],
    }
}

/// A cor do detector cabe no acorde decidido: não contradiz a terça. O `sus` e
/// o `dim` trocam uma nota do acorde e só entram se as notas lidas não disserem o
/// contrário. As outras cores não são reconferidas: o nome do detector já passou
/// pelo filtro de sustentação (ADR-0030, item 6).
fn cor_cabe(qualidade: Qualidade, raiz: usize, menor: bool, soa: &[f32; 12]) -> bool {
    let nada_lido = soa.iter().sum::<f32>() <= 0.0;
    let parte = |intervalo: usize| soa[(raiz + intervalo) % 12];
    let terca = if menor { 3 } else { 4 };
    match qualidade {
        Qualidade::Sete
        | Qualidade::MaiorSete
        | Qualidade::Nona
        | Qualidade::SeteNona
        | Qualidade::Seis => !menor,
        Qualidade::MenorSete | Qualidade::MenorNona => menor,
        Qualidade::SusQuatro => nada_lido || parte(5) > parte(terca),
        Qualidade::SusDois => nada_lido || parte(2) > parte(terca),
        Qualidade::Diminuto | Qualidade::MeioDiminuto => {
            menor && (nada_lido || parte(6) > parte(7))
        }
        Qualidade::Maior | Qualidade::Menor | Qualidade::Potencia => false,
    }
}

/// O baixo escreve a barra quando é outra nota do acorde: terça, quinta ou a
/// própria cor (`C9/D`, ADR-0030).
fn faz_barra(qualidade: Qualidade, menor: bool, intervalo: usize) -> bool {
    let terca = if menor { 3 } else { 4 };
    match qualidade {
        Qualidade::SusQuatro | Qualidade::SusDois => intervalo == 7,
        Qualidade::Diminuto => intervalo == 3 || intervalo == 6,
        Qualidade::MeioDiminuto => matches!(intervalo, 3 | 6 | 10),
        _ => intervalo == terca || intervalo == 7 || notas_da_cor(qualidade).contains(&intervalo),
    }
}

/// Os graus do tom são contados na relativa maior.
fn relativa_maior(tom: Option<(usize, bool)>) -> Option<usize> {
    tom.map(|(t, menor)| if menor { (t + 3) % 12 } else { t })
}

/// De onde vem o modo de um compasso.
enum Terca {
    /// Soa: os instrumentos a tocam ou a voz a canta. `true` é menor.
    Ouvida(bool),
    /// Os instrumentos tocam as duas quase igual: decidem o baixo, o detector e
    /// o tom.
    Disputada,
    /// Não soa: o que o campo do tom espera, se o grau está nele.
    DoTom(Option<bool>),
}

/// A terça tocada vale mais que o tom e o detector; a que os instrumentos não
/// tocam (quinta, o normal da guitarra) vem da voz; sem terça em camada nenhuma,
/// o modo é o do tom (dono, 2026-12-02).
///
/// **A exceção é a *blue note*** (dono, 2026-12-28: "cuidado com blues/bluesy"):
/// no grau que o campo espera maior **e** o detector ouve maior, a terça menor
/// tocada ou cantada não muda o acorde. Sem o detector afirmar (quinta, ou
/// nada), a melodia decide.
fn terca(
    entrada: &Entrada,
    (de, ate): (f32, f32),
    batida_s: f32,
    raiz: usize,
    soa: &[f32; 12],
    tom: Option<(usize, bool)>,
    detector_maior: bool,
) -> Terca {
    let do_campo = relativa_maior(tom).and_then(|tonica| {
        let grau = (raiz + 12 - tonica) % 12;
        if [0, 5, 7].contains(&grau) {
            Some(false)
        } else {
            [2, 4, 9].contains(&grau).then_some(true)
        }
    });
    let vale = |e_menor: bool| !e_menor || !detector_maior || do_campo != Some(false);
    let (menor, maior) = ((raiz + 3) % 12, (raiz + 4) % 12);
    let tocada = soa[menor].max(soa[maior]);
    let toca = tocada > 0.0 && tocada >= TERCA_TOCADA * (soa[raiz] + soa[(raiz + 7) % 12]);
    let disputada = toca && soa[menor].min(soa[maior]) > 0.5 * tocada;
    if toca && !disputada && vale(soa[menor] > soa[maior]) {
        return Terca::Ouvida(soa[menor] > soa[maior]);
    }
    let mut canta = [0.0f32; 12];
    for n in entrada.voz {
        let t = n.fim_s.min(ate) - n.inicio_s.max(de);
        if t > 0.0 {
            canta[usize::from(n.midi % 12)] += t;
        }
    }
    let cantado: f32 = canta.iter().sum();
    let piso = (FRACAO_DA_TERCA * cantado).max(batida_s / 2.0);
    if canta[menor].max(canta[maior]) >= piso
        && canta[menor] != canta[maior]
        && vale(canta[menor] > canta[maior])
    {
        return Terca::Ouvida(canta[menor] > canta[maior]);
    }
    if disputada {
        return Terca::Disputada;
    }
    Terca::DoTom(do_campo)
}

/// Das 24 tríades maiores e menores, a que melhor junta três indícios: o que
/// soa, a nota do baixo e o que o detector ouviu. O tom só desempata, porque há
/// acorde emprestado.
/// O acorde do trecho e se a terça dele soa. `modo` é o que a harmonia decidiu
/// para um compasso em que ela não soa.
fn acorde_do_compasso(
    entrada: &Entrada,
    de: f32,
    ate: f32,
    batida_s: f32,
    modo: Option<bool>,
) -> Option<(Acorde, bool)> {
    let trecho = |inicio: f32, fim: f32| fim.min(ate) - inicio.max(de);
    let mut soa = [0.0f32; 12];
    let mut duram = [0.0f32; 128];
    for n in entrada.soltas {
        let t = trecho(n.inicio_s, n.fim_s);
        if t > 0.05 {
            soa[usize::from(n.midi % 12)] += t * n.forca;
            duram[usize::from(n.midi.min(127))] += t;
        }
    }
    let total: f32 = soa.iter().sum();
    let mut graves = [0.0f32; 12];
    for n in entrada.baixo {
        let t = trecho(n.inicio_s, n.fim_s);
        if t > 0.03 {
            graves[usize::from(n.midi % 12)] += t;
        }
    }
    // O baixo só conta se soa ao menos um tempo.
    let tempo_de_baixo: f32 = graves.iter().sum();
    let tem_baixo = tempo_de_baixo >= batida_s;
    let ouvidos: Vec<(usize, Qualidade, f32)> = entrada
        .ouvidos
        .iter()
        .map(|o| (o, trecho(o.inicio_s, o.fim_s)))
        .filter(|(_, t)| *t > 0.03)
        .filter_map(|(o, t)| ler_nome(o.nome).map(|(r, q)| (r, q, t)))
        .collect();
    let tempo_ouvido: f32 = ouvidos.iter().map(|o| o.2).sum();
    let novo = |tonica, qualidade, baixo, confianca| Acorde {
        inicio_s: de,
        fim_s: ate,
        tonica,
        qualidade,
        baixo,
        confianca,
    };
    if total <= 0.0 && !tem_baixo {
        return ouvidos
            .iter()
            .max_by(|a, b| a.2.total_cmp(&b.2))
            .map(|&(r, q, t)| {
                let confianca = (t / tempo_ouvido).clamp(0.0, 1.0);
                (novo(r, q, None, confianca), false)
            });
    }
    // Sem baixo, a altura mais grave que dura um tempo faz as vezes dele.
    let grave = duram.iter().position(|&d| d >= batida_s).map(|m| m % 12);
    let tom = entrada.tom.and_then(crate::sheet::tom_do_rotulo);
    let relativa = relativa_maior(tom);
    let mut melhor: Option<(f32, usize, bool)> = None;
    let mut segunda = f32::MIN;
    for raiz in 0..12 {
        for menor in [false, true] {
            let terca = (raiz + if menor { 3 } else { 4 }) % 12;
            let quinta = (raiz + 7) % 12;
            let mut nota = 0.0;
            if total > 0.0 {
                let [r, t, q] = [raiz, terca, quinta].map(|i| soa[i] / total);
                nota += r + t + q - 0.5 * (1.0 - r - t - q);
            }
            if tem_baixo {
                nota += 1.2 * (graves[raiz] + 0.5 * graves[terca]) / tempo_de_baixo;
            } else if grave == Some(raiz) {
                nota += 0.6;
            }
            let do_tom = relativa.is_some_and(|tonica| {
                let grau = (raiz + 12 - tonica) % 12;
                if menor {
                    [2, 4, 9].contains(&grau)
                } else {
                    [0, 5, 7].contains(&grau)
                }
            });
            if do_tom {
                nota += 0.3;
            }
            if tempo_ouvido > 0.0 {
                // Quinta e `sus` não têm terça: não votam em maior contra menor.
                let concorda: f32 = ouvidos
                    .iter()
                    .filter(|o| o.0 == raiz && (!chords::tem_terca(o.1) || e_menor(o.1) == menor))
                    .map(|o| o.2)
                    .sum();
                nota += 0.5 * concorda / tempo_ouvido;
            }
            match melhor {
                Some((maior, ..)) if nota <= maior => segunda = segunda.max(nota),
                _ => {
                    segunda = melhor.map_or(segunda, |m| m.0);
                    melhor = Some((nota, raiz, menor));
                }
            }
        }
    }
    let (nota, raiz, menor) = melhor?;
    // Mais da metade do que o detector ouviu com terça nesta fundamental.
    let com_terca = |so_maior: bool| -> f32 {
        ouvidos
            .iter()
            .filter(|o| o.0 == raiz && chords::tem_terca(o.1) && !(so_maior && e_menor(o.1)))
            .map(|o| o.2)
            .sum()
    };
    let detector_maior = com_terca(true) > 0.5 * com_terca(false);
    let (menor, ouvida) = match terca(
        entrada,
        (de, ate),
        batida_s,
        raiz,
        &soa,
        tom,
        detector_maior,
    ) {
        Terca::Ouvida(m) => (m, true),
        Terca::Disputada => (modo.unwrap_or(menor), false),
        Terca::DoTom(m) => (modo.or(m).unwrap_or(menor), false),
    };
    let tríade = if menor {
        Qualidade::Menor
    } else {
        Qualidade::Maior
    };
    // A cor é a que o detector mais ouviu nesta fundamental. A potência fica de
    // fora: é terça que ele não ouviu, não cor.
    let mut por_qualidade: Vec<(Qualidade, f32)> = Vec::new();
    for &(_, q, t) in ouvidos
        .iter()
        .filter(|o| o.0 == raiz && o.1 != Qualidade::Potencia)
    {
        match por_qualidade.iter_mut().find(|(outra, _)| *outra == q) {
            Some((_, soma)) => *soma += t,
            None => por_qualidade.push((q, t)),
        }
    }
    let qualidade = if menor && meio_diminuto(raiz, &soa, relativa) {
        Qualidade::MeioDiminuto
    } else {
        por_qualidade
            .iter()
            .max_by(|a, b| a.1.total_cmp(&b.1))
            .map(|&(q, _)| q)
            .filter(|&q| cor_cabe(q, raiz, menor, &soa))
            .unwrap_or(tríade)
    };
    let baixo = tem_baixo
        .then(|| (0..12).max_by(|&a, &b| graves[a].total_cmp(&graves[b])))
        .flatten()
        .filter(|&b| faz_barra(qualidade, menor, (b + 12 - raiz) % 12));
    let confianca = ((nota - segunda) / nota.abs().max(f32::EPSILON)).clamp(0.0, 1.0);
    Some((novo(raiz, qualidade, baixo, confianca), ouvida))
}

/// Soam a quinta diminuta, no lugar da justa, e a sétima. **Só no grau em que o
/// tom tem a quinta diminuta** (o sétimo da relativa maior: `ii` do menor,
/// `vii` do maior): em outro, essa nota é a *blue note*.
fn meio_diminuto(raiz: usize, soa: &[f32; 12], relativa: Option<usize>) -> bool {
    let parte = |intervalo: usize| soa[(raiz + intervalo) % 12];
    let piso = TERCA_TOCADA * (parte(0) + parte(3));
    relativa.is_some_and(|tonica| (raiz + 12 - tonica) % 12 == 11)
        && piso > 0.0
        && parte(6) >= piso
        && parte(7) <= 0.5 * parte(6)
        && parte(10) >= piso
}

/// Um compasso antes de colar os iguais.
struct Lido {
    de: f32,
    ate: f32,
    acorde: Acorde,
    ouvida: bool,
}

/// A fundamental diferente antes e a depois de um acorde.
type Vizinhos = (Option<usize>, Option<usize>);

/// Os compassos seguidos com a mesma fundamental em volta de `i`.
fn bloco(lidos: &[Lido], i: usize) -> (usize, usize) {
    let raiz = lidos[i].acorde.tonica;
    let (mut ini, mut fim) = (i, i);
    while ini > 0 && lidos[ini - 1].acorde.tonica == raiz {
        ini -= 1;
    }
    while fim + 1 < lidos.len() && lidos[fim + 1].acorde.tonica == raiz {
        fim += 1;
    }
    (ini, fim)
}

/// A fundamental diferente antes e a depois do acorde em `i`.
fn vizinhos(lidos: &[Lido], i: usize) -> Vizinhos {
    let (ini, fim) = bloco(lidos, i);
    (
        ini.checked_sub(1).map(|j| lidos[j].acorde.tonica),
        lidos.get(fim + 1).map(|l| l.acorde.tonica),
    )
}

/// **A função na progressão**: o que este grau é onde se ouve, com os mesmos
/// vizinhos; na falta, com o mesmo destino, ou a mesma origem. Só vale se a
/// música não se contradiz.
fn modo_pela_funcao(lidos: &[Lido], i: usize) -> Option<bool> {
    let raiz = lidos[i].acorde.tonica;
    let (ini, fim) = bloco(lidos, i);
    let meus = vizinhos(lidos, i);
    let ouvidos: Vec<(Vizinhos, bool)> = (0..lidos.len())
        .filter(|&j| !(ini..=fim).contains(&j))
        .filter(|&j| lidos[j].ouvida && lidos[j].acorde.tonica == raiz)
        .map(|j| (vizinhos(lidos, j), e_menor(lidos[j].acorde.qualidade)))
        .collect();
    let iguais = [(true, true), (false, true), (true, false)];
    iguais.into_iter().find_map(|(origem, destino)| {
        let mut ditos = ouvidos
            .iter()
            .filter(|(v, _)| (!origem || v.0 == meus.0) && (!destino || v.1 == meus.1))
            .map(|&(_, menor)| menor);
        let primeiro = ditos.next()?;
        ditos.all(|m| m == primeiro).then_some(primeiro)
    })
}

/// Na contradição ou no silêncio: o modo que o grau tem **em todo lugar** onde
/// se ouve na música, em ao menos dois compassos.
fn modo_sempre_igual(lidos: &[Lido], i: usize) -> Option<bool> {
    let raiz = lidos[i].acorde.tonica;
    let ouvidos: Vec<bool> = lidos
        .iter()
        .filter(|l| l.ouvida && l.acorde.tonica == raiz)
        .map(|l| e_menor(l.acorde.qualidade))
        .collect();
    let primeiro = *ouvidos.first()?;
    (ouvidos.len() >= 2 && ouvidos.iter().all(|&m| m == primeiro)).then_some(primeiro)
}

/// **A sexta (no IV) ou a sétima (no V) que soa em volta**: natural dá menor,
/// elevada dá maior. Cala quando as duas soam parecido.
fn modo_pelas_notas(entrada: &Entrada, lidos: &[Lido], i: usize, natural: usize) -> Option<bool> {
    let (ini, fim) = bloco(lidos, i);
    let perto = (ini.saturating_sub(2)..ini).chain(fim + 1..(fim + 3).min(lidos.len()));
    let (mut nat, mut alt) = (0.0f32, 0.0f32);
    for j in perto {
        let Lido { de, ate, .. } = lidos[j];
        for (notas, pela_forca) in [
            (entrada.soltas, true),
            (entrada.voz, false),
            (entrada.baixo, false),
        ] {
            for n in notas {
                let t = n.fim_s.min(ate) - n.inicio_s.max(de);
                if t <= 0.05 {
                    continue;
                }
                let peso = if pela_forca { t * n.forca } else { t };
                let classe = usize::from(n.midi % 12);
                if classe == natural {
                    nat += peso;
                } else if classe == (natural + 1) % 12 {
                    alt += peso;
                }
            }
        }
    }
    let (maior, menor) = (nat.max(alt), nat.min(alt));
    (maior > 0.0 && menor <= 0.5 * maior).then_some(nat > alt)
}

/// **A harmonia decide o IV e o V do tom menor** quando a terça não soa: cada
/// escala menor os trata de um jeito, e não há um modo que valha para sempre
/// (dono, 2026-12-28). `None` fica com o campo do tom.
fn modo_pela_harmonia(
    entrada: &Entrada,
    lidos: &[Lido],
    i: usize,
    tom: Option<(usize, bool)>,
) -> Option<bool> {
    let (tonica, true) = tom? else {
        return None;
    };
    let raiz = lidos[i].acorde.tonica;
    let natural = match (raiz + 12 - tonica) % 12 {
        5 => (tonica + 8) % 12,
        7 => (tonica + 10) % 12,
        _ => return None,
    };
    // O mesmo acorde sustentado: a terça ouvida num compasso vale para ele.
    let (ini, fim) = bloco(lidos, i);
    let ouvidas: Vec<bool> = lidos[ini..=fim]
        .iter()
        .filter(|l| l.ouvida)
        .map(|l| e_menor(l.acorde.qualidade))
        .collect();
    let menores = ouvidas.iter().filter(|&&m| m).count();
    if menores * 2 != ouvidas.len() {
        return Some(menores * 2 > ouvidas.len());
    }
    let funcao = modo_pela_funcao(lidos, i);
    let notas = modo_pelas_notas(entrada, lidos, i, natural);
    let dito = match (funcao, notas) {
        (Some(a), Some(b)) => (a == b).then_some(a),
        (a, b) => a.or(b),
    };
    dito.or_else(|| modo_sempre_igual(lidos, i))
}

/// Diz se a grade serve para agrupar os acordes. Pouca confiança no compasso
/// não impede: agrupar não desenha barra. Métrica que muda no meio impede.
#[must_use]
pub fn grade_serve(compasso: &Compasso) -> bool {
    !compasso.metrica_instavel
        && compasso.batidas_por_compasso > 0
        && compasso.compasso_s.is_finite()
        && compasso.compasso_s > 0.0
}

/// Troca os acordes do relatório pelos revistos e acerta o primeiro tempo.
///
/// Devolve `false`, sem mexer em nada, quando a grade não serve ou não sai
/// acorde nenhum.
pub fn revisar(relatorio: &mut Report, notas: &Notas, acidentes: Acidentes) -> bool {
    let compasso = &relatorio.compasso;
    if !grade_serve(compasso) {
        return false;
    }
    // O tom fundido é o que grafa os acordes do detector: a revisão usa o mesmo.
    let tom = relatorio
        .fundida
        .as_ref()
        .map_or_else(|| crate::sheet::tom_da_cifra(relatorio), |f| f.nome.clone());
    let ouvidos: Vec<Ouvido> = relatorio
        .chords
        .iter()
        .map(|c| Ouvido {
            inicio_s: c.inicio_s,
            fim_s: c.fim_s,
            nome: &c.acorde,
        })
        .collect();
    let revisao = rever(&Entrada {
        soltas: &notas.soltas,
        voz: &notas.voz,
        baixo: &notas.baixo,
        ouvidos: &ouvidos,
        tom: Some(&tom),
        grade: Grade {
            inicio_s: compasso.inicio_s,
            compasso_s: compasso.compasso_s,
            batidas: compasso.batidas_por_compasso,
            tempo_um_ouvido: compasso.tempo_um_ouvido(),
            tempos_s: &compasso.tempos_s,
        },
        duracao_s: relatorio.audio.duracao_s,
    });
    if revisao.acordes.is_empty() {
        return false;
    }
    let grafia = grafia(Some(&tom), acidentes);
    let tonica_do_tom = relatorio.fundida.as_ref().map(|f| f.tonica);
    relatorio.chords = revisao
        .acordes
        .iter()
        .map(|a| trecho(a, grafia, tonica_do_tom))
        .collect();
    relatorio.compasso.inicio_s = revisao.inicio_s;
    relatorio.compasso.tempos_s = revisao.tempos_s;
    true
}

/// O acorde revisto na forma que o relatório carrega.
fn trecho(acorde: &Acorde, grafia: Grafia, tonica_do_tom: Option<usize>) -> ChordSegment {
    let nome = acorde.nome(grafia);
    ChordSegment {
        inicio_s: acorde.inicio_s,
        fim_s: acorde.fim_s,
        acorde: nome.clone(),
        acorde_avancado: nome,
        confianca: acorde.confianca,
        tonica: acorde.tonica,
        qualidade: acorde.qualidade,
        origem_terca: OrigemDaTerca::Template,
        terca_razao: 0.0,
        potencia_no_croma: false,
        grau: tonica_do_tom.map(|t| ((acorde.tonica + 12 - t % 12) % 12) as u8),
        diatonico: None,
        extensoes: Vec::new(),
        qualidade_simplificada: acorde.qualidade,
        sustentacao: [0.0; 12],
        micro: false,
        posicao_compasso: None,
        deslocamento_tatum: None,
    }
}

/// As notas de um áudio como o modelo as ouve, sobrepostas, com o limiar
/// frouxo: servem para achar o acorde, não para escrever.
///
/// # Errors
///
/// Peso ausente ou inferência que falha.
pub fn notas_do_audio(audio: &Audio, modelo: &Path) -> Result<Vec<Nota>, String> {
    let ativacoes = pitch_polifonico::inferir(audio, modelo)?;
    Ok(
        pitch_polifonico::decodificar_com(&ativacoes, &Limiares::oficial())
            .iter()
            .map(|n| Nota {
                inicio_s: n.inicio_s,
                fim_s: n.fim_s,
                midi: n.midi,
                forca: n.amplitude,
            })
            .collect(),
    )
}

/// A linha do baixo que o próprio motor lê, na forma desta revisão.
#[must_use]
pub fn notas_do_baixo(linha: &[crate::baixo::NotaBaixo]) -> Vec<Nota> {
    linha
        .iter()
        .map(|n| Nota {
            inicio_s: n.inicio_s,
            fim_s: n.fim_s,
            midi: n.midi,
            forca: n.confianca,
        })
        .collect()
}

/// A linha do baixo de um stem: o mesmo leitor da análise, sem o resto dela.
fn linha_do_baixo(audio: &Audio) -> Vec<Nota> {
    let opts = crate::Opts::default();
    let espectro = Spectrogram::new(audio, opts.janela, opts.salto);
    let baixo = crate::baixo::extrair(&espectro, audio.taxa, Some(audio));
    notas_do_baixo(&baixo.linha_com_espectro(Some((&espectro, audio.taxa))))
}

/// A melodia cantada no stem vocal.
fn notas_da_voz(audio: &Audio) -> Vec<Nota> {
    crate::partitura_banda::voz::melodia(audio)
        .iter()
        .map(|n| Nota {
            inicio_s: n.inicio_s,
            fim_s: n.fim_s,
            midi: n.midi,
            forca: n.amplitude,
        })
        .collect()
}

/// O que se leu da gravação para rever a cifra.
#[derive(Debug, Clone, Default)]
pub struct Notas {
    pub soltas: Vec<Nota>,
    pub baixo: Vec<Nota>,
    /// Vazia quando as notas saíram da mixagem.
    pub voz: Vec<Nota>,
}

/// Notas soltas e baixo lidos dos stems. `None` quando a gravação não tem os
/// stems todos.
///
/// # Errors
///
/// Stem ilegível, peso ausente ou inferência que falha.
pub fn notas_dos_stems(pasta: &Path, modelo: &Path) -> Result<Option<Notas>, String> {
    let stem = |nome: &str| pasta.join(format!("{nome}.wav"));
    if !STEMS_DA_HARMONIA
        .iter()
        .chain([&STEM_DO_BAIXO])
        .all(|nome| stem(nome).is_file())
    {
        return Ok(None);
    }
    let mut soltas = Vec::new();
    for nome in STEMS_DA_HARMONIA {
        soltas.extend(notas_do_audio(&decode::abrir(&stem(nome))?, modelo)?);
    }
    Ok(Some(Notas {
        soltas,
        baixo: linha_do_baixo(&decode::abrir(&stem(STEM_DO_BAIXO))?),
        voz: if stem(STEM_DA_VOZ).is_file() {
            notas_da_voz(&decode::abrir(&stem(STEM_DA_VOZ))?)
        } else {
            Vec::new()
        },
    }))
}

/// A gravação sem a bateria, somada dos stems: é o que o detector de acordes
/// ouve, porque um tambor afinado soa como nota e troca a terça. `None` quando a
/// separação não terminou.
///
/// # Errors
///
/// Stem ilegível.
pub fn sem_bateria(pasta: &Path) -> Result<Option<Audio>, String> {
    let stem = |nome: &str| pasta.join(format!("{nome}.wav"));
    // O manifesto é o último arquivo que a separação escreve.
    if !pasta.join("manifest.json").is_file()
        || !STEMS_SEM_BATERIA.iter().all(|nome| stem(nome).is_file())
    {
        return Ok(None);
    }
    let [primeiro, outros @ ..] = STEMS_SEM_BATERIA;
    let mut soma = decode::abrir(&stem(primeiro))?;
    for nome in outros {
        let lido = decode::abrir(&stem(nome))?;
        for (amostra, outra) in soma.amostras.iter_mut().zip(&lido.amostras) {
            *amostra += outra;
        }
    }
    Ok(Some(soma))
}

#[cfg(test)]
mod testes {
    use super::{Entrada, Grade, Nota, Ouvido, grafia, primeiro_tempo, rever, troca_no_meio};
    use crate::chords::Acidentes;

    fn nota(inicio_s: f32, fim_s: f32, midi: u8) -> Nota {
        Nota {
            inicio_s,
            fim_s,
            midi,
            forca: 1.0,
        }
    }

    /// Os acordes de um compasso de 2 s em quatro tempos, como a tela os lê.
    fn cifra(tom: &str, baixo: &[Nota], soltas: &[Nota], ouvidos: &[Ouvido]) -> Vec<String> {
        cifra_com_voz(tom, baixo, soltas, &[], ouvidos)
    }

    fn cifra_com_voz(
        tom: &str,
        baixo: &[Nota],
        soltas: &[Nota],
        voz: &[Nota],
        ouvidos: &[Ouvido],
    ) -> Vec<String> {
        let revisao = rever(&Entrada {
            voz,
            soltas,
            baixo,
            ouvidos,
            tom: Some(tom),
            grade: Grade {
                inicio_s: 0.0,
                compasso_s: 2.0,
                batidas: 4,
                tempo_um_ouvido: false,
                tempos_s: &[],
            },
            duracao_s: 2.0,
        });
        let grafia = grafia(Some(tom), Acidentes::Bemois);
        revisao.acordes.iter().map(|a| a.nome(grafia)).collect()
    }

    /// A troca no meio de um compasso de 2 s, com este baixo.
    fn metades(baixo: &[Nota], ouvidos: &[Ouvido]) -> Option<(String, String)> {
        let entrada = Entrada {
            voz: &[],
            soltas: &[],
            baixo,
            ouvidos,
            tom: Some("Db"),
            grade: Grade {
                inicio_s: 0.0,
                compasso_s: 2.0,
                batidas: 4,
                tempo_um_ouvido: false,
                tempos_s: &[],
            },
            duracao_s: 2.0,
        };
        let grafia = grafia(Some("Db"), Acidentes::Bemois);
        troca_no_meio(&entrada, 0.0, 2.0).map(|(a, b)| (a.nome(grafia), b.nome(grafia)))
    }

    #[test]
    fn o_compasso_so_troca_no_meio_quando_o_baixo_confirma() {
        let troca = metades(&[nota(0.0, 1.0, 27), nota(1.0, 2.0, 30)], &[]);
        assert_eq!(troca, Some(("Ebm".to_owned(), "Gb".to_owned())));
        // O mesmo baixo o compasso inteiro não é troca.
        assert_eq!(metades(&[nota(0.0, 2.0, 27)], &[]), None);
        // Uma nota de passagem curta na segunda metade também não.
        let passagem = [nota(0.0, 1.8, 27), nota(1.8, 2.0, 30)];
        assert_eq!(metades(&passagem, &[]), None);
    }

    #[test]
    fn as_trocas_do_baixo_decidem_o_primeiro_tempo() {
        // Batida de 0,5 s; as trocas caem sempre um tempo depois do marcado.
        let trocas: Vec<f32> = (0..10).map(|c| 2.5 + 2.0 * c as f32).collect();
        assert_eq!(primeiro_tempo(2.0, 0.5, 4, &trocas), Some(2.5));
        let divididas: Vec<f32> = (0..20).map(|c| 2.0 + 0.5 * c as f32).collect();
        assert_eq!(primeiro_tempo(2.0, 0.5, 4, &divididas), None);
    }

    #[test]
    fn quinta_sem_voz_leva_o_modo_do_tom() {
        // Si e fá#: o detector ouviu `Bm` num tambor afinado, o tom é si maior.
        let quinta = [nota(0.0, 2.0, 59), nota(0.0, 2.0, 66)];
        assert_eq!(cifra("B", &[], &quinta, &ouvido("Bm")), ["B"]);
        // O quarto grau de sol# menor é menor, e a quinta não vale como maior.
        let quinta = [nota(0.0, 2.0, 61), nota(0.0, 2.0, 68)];
        assert_eq!(cifra("G#m", &[], &quinta, &ouvido("C#5")), ["C#m"]);
        // Ré#5 em si maior é o terceiro grau: menor.
        let quinta = [nota(0.0, 2.0, 63), nota(0.0, 2.0, 70)];
        assert_eq!(cifra("B", &[], &quinta, &ouvido("D#5")), ["D#m"]);
    }

    /// Vários compassos de 2 s, cada um com as suas notas sustentadas.
    fn cifra_de(tom: &str, compassos: &[&[u8]], voz: &[Nota]) -> Vec<String> {
        let soltas: Vec<Nota> = compassos
            .iter()
            .enumerate()
            .flat_map(|(i, notas)| {
                let de = 2.0 * i as f32;
                notas.iter().map(move |&m| nota(de, de + 2.0, m))
            })
            .collect();
        let revisao = rever(&Entrada {
            voz,
            soltas: &soltas,
            baixo: &[],
            ouvidos: &[],
            tom: Some(tom),
            grade: Grade {
                inicio_s: 0.0,
                compasso_s: 2.0,
                batidas: 4,
                tempo_um_ouvido: true,
                tempos_s: &[],
            },
            duracao_s: 2.0 * compassos.len() as f32,
        });
        let grafia = grafia(Some(tom), Acidentes::Bemois);
        revisao.acordes.iter().map(|a| a.nome(grafia)).collect()
    }

    const DM: &[u8] = &[50, 53, 57];
    const G: &[u8] = &[55, 59, 62];
    const G5: &[u8] = &[55, 62];

    #[test]
    fn a_terca_tocada_vence_o_tom_e_o_detector() {
        // Si natural fraco sobre sol e ré, com o tom lido em fá e o detector
        // ouvindo `Gm`: soa a terça maior, e só ela.
        let soltas = [nota(0.0, 2.0, 55), nota(0.0, 0.5, 59), nota(0.0, 2.0, 62)];
        assert_eq!(cifra("F", &[], &soltas, &ouvido("Gm")), ["G"]);
    }

    #[test]
    fn o_quinto_grau_menor_e_maior_na_mesma_musica_sai_como_soa() {
        // O solista alterna `Gm` e `G` em dó menor: nenhuma regra de função ou
        // de unanimidade pode uniformizar o que soa.
        const CM: &[u8] = &[48, 51, 55];
        const GM: &[u8] = &[55, 58, 62];
        assert_eq!(
            cifra_de("Cm", &[CM, GM, CM, G, CM, GM, CM], &[]),
            ["Cm", "Gm", "Cm", "G", "Cm", "Gm", "Cm"]
        );
    }

    #[test]
    fn a_quinta_diminuta_no_grau_do_tom_faz_o_meio_diminuto() {
        // Si, ré, fá e lá em lá menor: o `ii` é meio-diminuto.
        let soltas = [
            nota(0.0, 2.0, 59),
            nota(0.0, 2.0, 62),
            nota(0.0, 2.0, 65),
            nota(0.0, 2.0, 69),
        ];
        let baixo = [nota(0.0, 2.0, 35)];
        assert_eq!(cifra("Am", &baixo, &soltas, &ouvido("Bm")), ["Bm7(b5)"]);
    }

    #[test]
    fn a_quinta_diminuta_fora_do_grau_e_blue_note() {
        // Mi bemol sobre lá menor, com a sétima: em lá menor o `i` não vira
        // meio-diminuto.
        let soltas = [
            nota(0.0, 2.0, 57),
            nota(0.0, 2.0, 60),
            nota(0.0, 2.0, 63),
            nota(0.0, 2.0, 67),
        ];
        let baixo = [nota(0.0, 2.0, 33)];
        assert_eq!(cifra("Am", &baixo, &soltas, &ouvido("Am")), ["Am"]);
    }

    #[test]
    fn a_blue_note_nao_faz_o_acorde_menor() {
        // Mi bemol sobre dó e sol, em dó maior: tocada ou cantada, é *blue note*
        // enquanto o detector ouve `C`; com o detector mudo, a voz decide (teste da
        // voz, acima).
        let soltas = [nota(0.0, 2.0, 48), nota(0.0, 2.0, 51), nota(0.0, 2.0, 55)];
        assert_eq!(cifra("C", &[], &soltas, &ouvido("C")), ["C"]);
        let quintas = [nota(0.0, 2.0, 48), nota(0.0, 2.0, 55)];
        let voz = [nota(0.0, 2.0, 63)];
        assert_eq!(cifra_com_voz("C", &[], &quintas, &voz, &ouvido("C")), ["C"]);
    }

    #[test]
    fn o_menor_que_o_detector_tambem_ouve_nao_e_blue_note() {
        let soltas = [nota(0.0, 2.0, 48), nota(0.0, 2.0, 51), nota(0.0, 2.0, 55)];
        assert_eq!(cifra("C", &[], &soltas, &ouvido("Cm")), ["Cm"]);
    }

    #[test]
    fn duas_tercas_quase_iguais_nao_sao_terca_ouvida() {
        // Mi e mi bemol soando juntos sobre dó: não desmente o detector e o tom.
        let soltas = [
            nota(0.0, 2.0, 48),
            nota(0.0, 2.0, 51),
            nota(0.0, 1.7, 52),
            nota(0.0, 2.0, 55),
        ];
        assert_eq!(cifra("F", &[], &soltas, &ouvido("C")), ["C"]);
    }

    #[test]
    fn na_contradicao_vale_o_grau_que_a_musica_sempre_toca_igual() {
        const DS: &[u8] = &[63, 67, 70];
        const DS5: &[u8] = &[63, 70];
        const FS: &[u8] = &[54, 58, 61];
        // A função diz `D#`; o fá# dos `F#` em volta diz menor. Todo ré# que se
        // ouve na música é maior.
        assert_eq!(
            cifra_de("G#m", &[FS, DS, FS, DS, FS, DS5, FS], &[]),
            ["F#", "D#", "F#", "D#", "F#", "D#", "F#"]
        );
    }

    #[test]
    fn o_iv_sem_terca_segue_a_mesma_funcao_na_musica() {
        // O `G` que se ouve entre dois `Dm` responde pelo que só tem a quinta.
        assert_eq!(
            cifra_de("Dm", &[DM, G, DM, DM, DM, DM, G5, DM], &[]),
            ["Dm", "G", "Dm", "G", "Dm"]
        );
    }

    #[test]
    fn a_sexta_que_soa_ao_redor_decide_o_iv() {
        // O si natural cantado no compasso vizinho.
        let canto = [nota(0.0, 1.0, 71)];
        assert_eq!(cifra_de("Dm", &[DM, G5, DM], &canto), ["Dm", "G", "Dm"]);
        // Sem nada que o diga, fica o do tom.
        assert_eq!(cifra_de("Dm", &[DM, G5, DM], &[]), ["Dm", "Gm", "Dm"]);
    }

    #[test]
    fn o_quinto_grau_do_tom_menor_so_e_maior_quando_a_harmonia_diz() {
        const GSM: &[u8] = &[56, 59, 63];
        const DS5: &[u8] = &[63, 70];
        // Sem a sensível em lugar nenhum, não se afirma o maior.
        assert_eq!(
            cifra_de("G#m", &[GSM, DS5, GSM], &[]),
            ["G#m", "D#m", "G#m"]
        );
        // Sol natural (a sensível de sol#) no compasso vizinho.
        let canto = [nota(0.0, 1.0, 67)];
        assert_eq!(
            cifra_de("G#m", &[GSM, DS5, GSM], &canto),
            ["G#m", "D#", "G#m"]
        );
    }

    #[test]
    fn a_voz_traz_a_terca_que_a_guitarra_nao_toca() {
        // Fá# cantado sobre ré#5: a voz traz a menor contra a dominante do tom.
        let quinta = [nota(0.0, 2.0, 63), nota(0.0, 2.0, 70)];
        let canto = [nota(0.0, 1.0, 66)];
        assert_eq!(
            cifra_com_voz("G#m", &[], &quinta, &canto, &ouvido("D#5")),
            ["D#m"]
        );
        // Mi bemol cantado em dó maior.
        let quinta = [nota(0.0, 2.0, 60), nota(0.0, 2.0, 67)];
        let canto = [nota(0.0, 1.0, 63)];
        assert_eq!(cifra_com_voz("C", &[], &quinta, &canto, &[]), ["Cm"]);
    }

    #[test]
    fn a_terca_tocada_vale_mais_que_a_cantada() {
        let acorde = [nota(0.0, 2.0, 60), nota(0.0, 2.0, 64), nota(0.0, 2.0, 67)];
        let canto = [nota(0.0, 1.0, 63)];
        assert_eq!(cifra_com_voz("C", &[], &acorde, &canto, &[]), ["C"]);
    }

    #[test]
    fn a_cifra_segue_o_baixo_e_o_tom() {
        // Em Ré bemol: Mi bemol é menor e Sol bemol é maior.
        assert_eq!(cifra("Db", &[nota(0.0, 2.0, 27)], &[], &[]), ["Ebm"]);
        assert_eq!(cifra("Db", &[nota(0.0, 2.0, 30)], &[], &[]), ["Gb"]);
        // Um toque curto de baixo não define o compasso.
        assert!(cifra("Db", &[nota(0.0, 0.2, 27)], &[], &[]).is_empty());
    }

    #[test]
    fn o_que_soa_vale_mais_que_o_tom() {
        // Fá maior (emprestado) num tom que pediria Fá menor.
        let fa = [nota(0.0, 2.0, 65), nota(0.0, 2.0, 69), nota(0.0, 2.0, 72)];
        assert_eq!(cifra("Ab", &[nota(0.0, 2.0, 29)], &fa, &[]), ["F"]);
    }

    #[test]
    fn a_terca_no_baixo_vira_baixo_trocado() {
        let la = [nota(0.0, 2.0, 57), nota(0.0, 2.0, 61), nota(0.0, 2.0, 64)];
        assert_eq!(cifra("D", &[nota(0.0, 2.0, 37)], &la, &[]), ["A/C#"]);
    }

    #[test]
    fn sem_baixo_a_cifra_vem_das_notas() {
        // Um Ré bemol parado com o Lá bemol por cima, sem terça: é o I.
        let pedal = [nota(0.0, 2.0, 61), nota(0.0, 1.0, 80)];
        assert_eq!(cifra("Db", &[], &pedal, &[]), ["Db"]);
    }

    #[test]
    fn sem_notas_vale_o_detector_e_a_setima_dele_fica() {
        let ouvido = |nome| {
            [Ouvido {
                inicio_s: 0.0,
                fim_s: 2.0,
                nome,
            }]
        };
        assert_eq!(cifra("C", &[], &[], &ouvido("Am7/G")), ["Am7"]);
        let sol = [nota(0.0, 2.0, 55), nota(0.0, 2.0, 59), nota(0.0, 2.0, 62)];
        assert_eq!(cifra("C", &[], &sol, &ouvido("G7")), ["G7"]);
    }

    fn ouvido(nome: &str) -> [Ouvido<'_>; 1] {
        [Ouvido {
            inicio_s: 0.0,
            fim_s: 2.0,
            nome,
        }]
    }

    #[test]
    fn a_cor_do_detector_entra_sobre_o_acorde_das_notas() {
        let sol = [nota(0.0, 2.0, 55), nota(0.0, 2.0, 59), nota(0.0, 2.0, 62)];
        assert_eq!(cifra("G", &[], &sol, &ouvido("G9")), ["G9"]);
        assert_eq!(cifra("G", &[], &sol, &ouvido("G6")), ["G6"]);
        // A fundamental é a das notas: a cor de outro acorde não passa para ele.
        assert_eq!(cifra("G", &[], &sol, &ouvido("Em7")), ["G"]);
    }

    #[test]
    fn a_cor_que_contradiz_a_terca_fica_de_fora() {
        let lam = [nota(0.0, 2.0, 57), nota(0.0, 2.0, 60), nota(0.0, 2.0, 64)];
        assert_eq!(cifra("C", &[], &lam, &ouvido("Amaj7")), ["Am"]);
        // Com a terça soando, não é `sus4`.
        let re = [
            nota(0.0, 2.0, 62),
            nota(0.0, 2.0, 66),
            nota(0.0, 0.3, 67),
            nota(0.0, 2.0, 69),
        ];
        assert_eq!(cifra("D", &[], &re, &ouvido("Dsus4")), ["D"]);
        // Sem a terça e com a quarta, é.
        let suspenso = [nota(0.0, 2.0, 62), nota(0.0, 2.0, 67), nota(0.0, 2.0, 69)];
        assert_eq!(
            cifra("D", &[nota(0.0, 2.0, 38)], &suspenso, &ouvido("Dsus4")),
            ["Dsus4"]
        );
    }

    #[test]
    fn a_nona_no_baixo_vira_barra() {
        let do9 = [
            nota(0.0, 2.0, 60),
            nota(0.0, 2.0, 64),
            nota(0.0, 2.0, 67),
            nota(0.0, 2.0, 74),
        ];
        // Ré no baixo por um tempo e meio: o acorde segue sendo o de Dó.
        let baixo = [nota(0.0, 0.8, 38)];
        assert_eq!(cifra("C", &baixo, &do9, &ouvido("C9")), ["C9/D"]);
    }

    #[test]
    fn compassos_iguais_viram_um_trecho_e_a_introducao_entra() {
        let fundamental = [nota(0.0, 6.0, 36)];
        let revisao = rever(&Entrada {
            voz: &[],
            soltas: &[],
            baixo: &fundamental,
            ouvidos: &[],
            tom: Some("C"),
            grade: Grade {
                inicio_s: 4.0,
                compasso_s: 2.0,
                batidas: 4,
                tempo_um_ouvido: false,
                tempos_s: &[],
            },
            duracao_s: 6.0,
        });
        assert_eq!(revisao.acordes.len(), 1, "{:?}", revisao.acordes);
        assert_eq!(revisao.acordes[0].inicio_s, 0.0);
        assert_eq!(revisao.acordes[0].fim_s, 6.0);
    }
}
