//! Aderência: o que a transcrição diz da letra — medida, palavra a palavra.
//!
//! O relatório hoje diz **onde** cada linha da letra cai (por energia e sílabas,
//! `lyrics::alinhar`), mas **não** diz o que a transcrição **ouviu** — cobertura,
//! o que sobrou fora da letra, e onde o motor precisa de gente. Este módulo mede
//! isso e é a base da frente E-001 (`docs/epics/`).
//!
//! **Alinhamento global, não cursor guloso.** O casamento é Needleman-Wunsch com
//! pontas semi-globais sobre semelhança difusa de palavras. Medido no repertório
//! real (17 músicas, 2026-11-28): cobertura de **0,587** contra **0,205** do
//! cursor guloso — **2,9×** — porque um erro no começo descarrila o cursor
//! guloso e não o alinhamento global.
//!
//! **A métrica é DUPLA, e isso foi medido.** O WER de sempre soma a omissão ao
//! texto a mais, e assim pune o motor pela **natureza da gravação**: no
//! repertório, o erro "cheio" era **0,796** e o erro **só sobre a letra** 0,555;
//! em duas músicas ao vivo a inserção respondia por **quase todo** o erro
//! (`Desde os confins` 1,896 → 0,042). Por isso os campos são separados: a
//! **cobertura** mede o que o motor deixou de entregar da letra do dono, e o
//! **fora da letra** mede o que a gravação tem além da letra — fala com o
//! público, vocalização (`oh oh oh`, que é **música**, não é sobra), repetição de
//! seção que a letra lista uma vez e trechos em outro idioma.
//!
//! **O detector de linha derrubada** é o sinal que sobreviveu a todas as
//! medições: uma linha **sem nenhuma palavra casada**. Medido: **74% de recall**
//! sobre as linhas ruins e **0% de falso positivo** sobre as boas — e não usa a
//! verdade.
//!
//! **Sem LLM.** Dar a letra a um LLM como `--prompt` foi medido como **ruína**
//! (acerto de 94,9% → 9,1%: o modelo continua o prompt em vez de transcrever).
//! A letra serve para **alinhar**, nunca para adivinhar (nota técnica §10).

use serde::Serialize;

use crate::lyrics::Letra;

/// Semelhança mínima entre duas palavras para elas se casarem.
///
/// Do instrumento que decidiu a comparação com o cursor guloso (2026-11-28):
/// abaixo disso, casar por semelhança casa palavras diferentes e a cobertura
/// sobe **falsa**.
pub const LIMIAR_DE_SEMELHANCA: f32 = 0.62;

/// Palavras seguidas sem par que já caracterizam **conteúdo** fora da letra.
///
/// Uma palavra solta fora da letra é erro acústico (mal-ouvida); **cinco
/// seguidas com tempo** são conteúdo — foi assim que se separou, no repertório,
/// a fala (`nós estamos aqui nessa noite para dizer isso`), a vocalização
/// (**236 s de `oh oh oh`**) e o trecho em inglês da letra incompleta.
pub const BLOCO_DE_CONTEUDO: usize = 5;

/// Fração de conteúdo fora da letra acima da qual a letra fornecida **não fecha**
/// com a gravação e o motor avisa.
///
/// O repertório mediu **10,2%** na média e **28–39%** nas gravações com fala,
/// vocalização ou outro idioma. O corte em 0,25 é o **primeiro** — declarado
/// como corte a ajustar com o repertório, não como verdade.
pub const AVISO_LETRA_INCOMPLETA: f32 = 0.25;

/// Cobertura mínima para a letra **fechar** com a gravação.
///
/// **Corte declarado**, como o do aviso: não veio de uma curva medida no
/// repertório inteiro. A leitura é conservadora de propósito — uma linha
/// derrubada já é sinal, e 0,70 deixa passar até ~1 de 4 linhas ausentes, não
/// mais. Quando o repertório tiver referência por versão, este número se revê.
pub const COBERTURA_MINIMA: f32 = 0.70;

/// O que a tela deve **dizer** sobre a letra — dois sinais independentes:
/// conteúdo cantado fora da letra e letra que a gravação não entrega.
///
/// A redação é o produto: "incompleta" sozinho não diz ao usuário o que fazer.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DiagnosticoDaLetra {
    /// A letra cobre a gravação e não há conteúdo em bloco fora dela.
    Fecha,
    /// A letra está inteira, mas a gravação canta **mais** do que ela lista
    /// (fala, vocalização, versão com trecho a mais).
    ConteudoFora,
    /// A gravação não entrega parte da letra (outra versão, ou a transcrição
    /// falhou).
    CoberturaBaixa,
    /// Os dois: a letra e a gravação não são a mesma coisa.
    Ambos,
}

impl DiagnosticoDaLetra {
    /// O rótulo que atravessa a ponte (estável; a tela traduz).
    #[must_use]
    pub fn rotulo(self) -> &'static str {
        match self {
            Self::Fecha => "fecha",
            Self::ConteudoFora => "conteudo_fora",
            Self::CoberturaBaixa => "cobertura_baixa",
            Self::Ambos => "ambos",
        }
    }
}

/// Cobertura mínima para reconhecer um trecho sem par como **repetição de uma
/// linha da letra** (F1, 2026-11-29).
///
/// **O defeito que isto corrige, medido:** o alinhamento NW casa cada palavra da
/// letra **uma só vez**; a gravação que canta a MESMA seção três vezes tinha as
/// outras duas ocorrências contadas como **fora da letra** — e, em bloco, elas
/// **disparavam o aviso de letra incompleta**. É o viés que o dono apontou:
/// *“o aviso acusa letra incompleta onde houve repetição”*.
///
/// O corte em 0,60 é o **primeiro** — declarado como corte a ajustar com o
/// repertório, como o aviso, e não como verdade.
pub const LIMIAR_DE_REPETICAO: f32 = 0.60;

/// Abaixo disto o trecho sem par é curto demais para ser repetição de linha.
const MINIMO_PARA_REPETICAO: usize = 2;

/// De **onde** veio a transcrição que está sendo medida (F2, 2026-11-29).
///
/// **Medido:** o **mix conflaciona** voz e instrumental — a mesma repetição
/// melódica foi lida em **58 s no mix**, **32 s na voz** e **72 s no
/// instrumental**. Por isso a fonte é **declarada**, não adivinhada: repetição
/// medida na **voz** é letra cantada de novo; medida no **mix**, ela pode ser
/// **do contra-canto instrumental** — que é música, não palavra.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
pub enum Fonte {
    /// Transcrição do **stem vocal**: é a fonte confiável para a letra.
    Voz,
    /// Transcrição do **mix**: letra **e** instrumental no mesmo canal.
    Mix,
}

/// Uma palavra da transcrição, com o seu tempo.
#[derive(Debug, Clone, Serialize)]
pub struct PalavraAsr {
    pub texto: String,
    pub inicio_s: f32,
    pub fim_s: f32,
}

/// Limite fisiológico de uma palavra transcrita: acima disso o timestamp do
/// whisper esticou o token sobre silêncio/instrumental (medido em "Ousado
/// Amor": "Antes" com 21 s). O fim costuma ser mais confiável que o começo;
/// nesses casos o início é recolocado para trás a partir do fim.
const MAX_PALAVRA_S: f32 = 4.0;
/// Duração atribuída a uma palavra cujo token passou de [`MAX_PALAVRA_S`].
const PALAVRA_SUSPEITA_S: f32 = 0.6;
/// Faixa de sílabas por segundo em que uma linha ancora o tempo por ASR. Fora
/// dela a linha foi esticada por token defeituoso ou casamento esparso: o
/// tempo vem da interpolação entre as linhas vizinhas, não do ruído.
const MIN_SILABAS_POR_S: f32 = 0.55;
const MAX_SILABAS_POR_S: f32 = 10.0;
/// Fração mínima de palavras da linha casadas para ela ancorar o tempo.
const FRACAO_MINIMA_CASADA: f32 = 0.5;

/// Janela de uma palavra da transcrição, saneada para a cifra.
fn janela_plausivel(inicio_s: f32, fim_s: f32) -> (f32, f32) {
    if !inicio_s.is_finite() || !fim_s.is_finite() {
        return (0.0, 0.2);
    }
    let (i, f) = if fim_s < inicio_s {
        (inicio_s, inicio_s)
    } else {
        (inicio_s, fim_s)
    };
    let dur = f - i;
    if dur > MAX_PALAVRA_S {
        (f - PALAVRA_SUSPEITA_S, f)
    } else if dur < 0.05 {
        (i, i + 0.2)
    } else {
        (i, f)
    }
}

/// As palavras de uma linha com o intervalo de **caracteres** (`inicio..fim`)
/// que ocupam no texto original. A normalização é a mesma de [`palavras`], então
/// a ordem casa com a letra achatada do casamento global.
fn palavras_com_posicao(texto: &str) -> Vec<(usize, usize, String)> {
    let mut saida: Vec<(usize, usize, String)> = Vec::new();
    let mut atual = String::new();
    let mut inicio = 0usize;
    for (pos, ch) in texto.chars().enumerate() {
        let normal = normalizar(&ch.to_string());
        let valido = !normal.is_empty() && normal.chars().all(|c| c.is_alphanumeric());
        if valido {
            if atual.is_empty() {
                inicio = pos;
            }
            atual.push_str(&normal);
        } else if !atual.is_empty() {
            saida.push((inicio, pos, std::mem::take(&mut atual)));
        }
    }
    if !atual.is_empty() {
        let fim = texto.chars().count();
        saida.push((inicio, fim, atual));
    }
    saida
}

/// Tempo de início de cada sílaba da linha, pelas palavras transcritas.
///
/// Sílabas dentro de uma palavra casada interpolam o tempo daquela palavra;
/// palavras sem tempo interpolam entre as casadas vizinhas (ou entre o início e
/// o fim da linha). É o que faz o acorde cair sobre a sílaba que está sendo
/// cantada quando ele entra, em vez de distribuir o tempo uniformemente.
fn tempos_das_silabas(
    texto: &str,
    palavras: &[(usize, usize, String)],
    tempos: &[Option<(f32, f32)>],
    inicio: f32,
    fim: f32,
) -> Vec<f32> {
    if palavras.is_empty() || tempos.len() != palavras.len() {
        return Vec::new();
    }
    let inicios = crate::lyrics::silabas(texto);
    if inicios.is_empty() {
        return Vec::new();
    }
    let limite_fim = fim.max(inicio);
    let total_chars = texto.chars().count().max(1) as f32;
    let mut saida: Vec<f32> = Vec::with_capacity(inicios.len());
    for &s in &inicios {
        let indice = palavras
            .iter()
            .position(|&(a, b, _)| s >= a && s < b)
            .or_else(|| palavras.iter().position(|&(a, _, _)| s < a))
            .unwrap_or_else(|| palavras.len().saturating_sub(1));
        let (wa, wb, _) = &palavras[indice];
        let tempo = match tempos.get(indice).copied().flatten() {
            Some((ws, we)) => {
                let fracao = if wb > wa {
                    (s.saturating_sub(*wa) as f32) / ((wb - wa) as f32)
                } else {
                    0.0
                };
                ws + (we - ws) * fracao
            }
            None => {
                let anterior = (0..indice)
                    .rev()
                    .find_map(|k| tempos.get(k).copied().flatten().map(|t| (k, t)));
                let proximo = (indice + 1..palavras.len())
                    .find_map(|k| tempos.get(k).copied().flatten().map(|t| (k, t)));
                let (t0, c0) = match anterior {
                    Some((k, (_, e))) => (e, palavras[k].1 as f32),
                    None => (inicio, 0.0),
                };
                let (t1, c1) = match proximo {
                    Some((k, (s2, _))) => (s2, palavras[k].0 as f32),
                    None => (limite_fim, total_chars),
                };
                let denom = (c1 - c0).max(1.0);
                let fracao = (s as f32 - c0).clamp(0.0, denom) / denom;
                t0 + (t1 - t0) * fracao
            }
        };
        saida.push(tempo.clamp(inicio, limite_fim));
    }
    let mut anterior = inicio;
    for t in &mut saida {
        if *t < anterior {
            *t = anterior;
        }
        anterior = *t;
    }
    saida
}

/// Distribui o intervalo `[inicio, fim]` entre as linhas `indices`, por peso de
/// sílabas (cada linha tem pelo menos uma). Devolve `(linha, início, fim)`.
fn distribuir_linhas(
    letra: &Letra,
    indices: &[usize],
    inicio: f32,
    fim: f32,
) -> Vec<(usize, f32, f32)> {
    if indices.is_empty() {
        return Vec::new();
    }
    let pesos: Vec<f32> = indices
        .iter()
        .map(|&i| crate::lyrics::silabas(&letra.linhas[i]).len().max(1) as f32)
        .collect();
    let total: f32 = pesos.iter().sum::<f32>().max(1.0);
    let start = inicio.max(0.0);
    let end = fim.max(start);
    let span = end - start;
    let mut acumulado = 0.0f32;
    let mut saida = Vec::with_capacity(indices.len());
    for (k, &i) in indices.iter().enumerate() {
        let a = start + span * (acumulado / total);
        acumulado += pesos[k];
        let b = if k + 1 == indices.len() {
            end
        } else {
            start + span * (acumulado / total)
        };
        saida.push((i, a, b.max(a)));
    }
    saida
}

/// Alinha as linhas da letra ao **tempo das palavras transcritas** (2026-12-06).
///
/// A transcrição com timestamps diz **quando** cada palavra foi cantada. O
/// casamento letra ↔ transcrição é o mesmo Needleman-Wunsch da aderência; a
/// linha herda o tempo da **primeira** e da **última** palavra casada e recebe
/// o trecho que contém esse instante. Linha sem casamento confiável (poucas
/// palavras, ou velocidade de fala absurda) **não** fica com o tempo da base de
/// energia, que podia cruzar as vizinhas: ela é interpolada entre as linhas
/// ancoradas antes e depois, por sílabas. Sem nenhuma âncora, devolve `base`.
///
/// Cada linha ancora também o tempo das **sílabas** (`tempos_silabas`), para a
/// cifra colocar o acorde na sílaba que está sendo cantada — não numa divisão
/// uniforme do tempo da linha.
#[must_use]
pub fn alinhar_por_tempos(
    letra: &Letra,
    palavras_asr: &[PalavraAsr],
    secoes: &[crate::structure::Section],
    base: &[crate::lyrics::LinhaAlinhada],
) -> Vec<crate::lyrics::LinhaAlinhada> {
    if base.is_empty() || palavras_asr.is_empty() {
        return base.to_vec();
    }

    // Palavras da letra, com posição no texto, e de qual **linha** cada uma veio.
    let palavras_das_linhas: Vec<Vec<(usize, usize, String)>> = letra
        .linhas
        .iter()
        .map(|linha| palavras_com_posicao(linha))
        .collect();
    let mut linha_de: Vec<usize> = Vec::new();
    let mut letra_palavras: Vec<String> = Vec::new();
    for (indice, palavras) in palavras_das_linhas.iter().enumerate() {
        for (_, _, palavra) in palavras {
            linha_de.push(indice);
            letra_palavras.push(palavra.clone());
        }
    }
    if letra_palavras.is_empty() {
        return base.to_vec();
    }

    // A transcrição também é quebrada em palavras (a pontuação não cola).
    let mut asr_palavras: Vec<String> = Vec::new();
    let mut asr_tempos: Vec<(f32, f32)> = Vec::new();
    for p in palavras_asr {
        for palavra in palavras(&p.texto) {
            asr_palavras.push(palavra);
            asr_tempos.push(janela_plausivel(p.inicio_s, p.fim_s));
        }
    }
    if asr_palavras.is_empty() {
        return base.to_vec();
    }

    let pares = casar(&letra_palavras, &asr_palavras);
    let mut tempos_de_palavra: Vec<Option<(f32, f32)>> = vec![None; letra_palavras.len()];
    for (i, j) in pares {
        let Some(&(inicio, fim)) = asr_tempos.get(j) else {
            continue;
        };
        let Some(alvo) = tempos_de_palavra.get_mut(i) else {
            continue;
        };
        *alvo = Some(match *alvo {
            None => (inicio, fim.max(inicio)),
            Some((a, b)) => (a.min(inicio), b.max(fim)),
        });
    }

    // Fatia os tempos de palavra por linha.
    let mut tempos_por_linha: Vec<Vec<Option<(f32, f32)>>> = Vec::with_capacity(letra.linhas.len());
    let mut cursor = 0usize;
    for palavras in &palavras_das_linhas {
        let n = palavras.len();
        let fim = (cursor + n).min(tempos_de_palavra.len());
        tempos_por_linha.push(tempos_de_palavra[cursor..fim].to_vec());
        cursor = fim;
    }

    // Candidatos a âncora: casamento suficiente, ordem temporal real e
    // velocidade de canto plausível.
    let mut tempos_linha: Vec<Option<(f32, f32)>> = vec![None; letra.linhas.len()];
    for (i, palavras) in palavras_das_linhas.iter().enumerate() {
        let total = palavras.len();
        if total == 0 {
            continue;
        }
        let casadas: Vec<(f32, f32)> = tempos_por_linha
            .get(i)
            .into_iter()
            .flatten()
            .filter_map(|t| *t)
            .collect();
        if (casadas.len() as f32) < total as f32 * FRACAO_MINIMA_CASADA {
            continue;
        }
        if casadas.len() < 2 && total > 1 {
            continue;
        }
        let inicio = casadas
            .iter()
            .map(|(s, _)| *s)
            .fold(f32::INFINITY, f32::min);
        let fim = casadas
            .iter()
            .map(|(_, e)| *e)
            .fold(f32::NEG_INFINITY, f32::max);
        if !inicio.is_finite() || !fim.is_finite() || fim <= inicio + 0.02 {
            continue;
        }
        let n_sil = crate::lyrics::silabas(&letra.linhas[i]).len().max(1) as f32;
        let taxa = n_sil / (fim - inicio).max(0.001);
        if (MIN_SILABAS_POR_S..=MAX_SILABAS_POR_S).contains(&taxa) {
            tempos_linha[i] = Some((inicio, fim));
        }
    }

    // Ordem e sobreposição: uma linha não pode começar antes da anterior nem o
    // fim da anterior invadir o começo desta; o corte fica no começo da atual.
    let mut ancoras: Vec<usize> = Vec::new();
    for i in 0..tempos_linha.len() {
        let Some((s, e)) = tempos_linha[i] else {
            continue;
        };
        if e <= s + 0.02 {
            tempos_linha[i] = None;
            continue;
        }
        let mut valida = true;
        while let Some(&p) = ancoras.last() {
            let Some((ps, pe)) = tempos_linha[p] else {
                ancoras.pop();
                continue;
            };
            if s < ps + 0.05 {
                valida = false;
                break;
            }
            if s < pe {
                if s - ps < 0.1 {
                    tempos_linha[p] = None;
                    ancoras.pop();
                    continue;
                }
                tempos_linha[p] = Some((ps, s));
            }
            break;
        }
        if valida {
            ancoras.push(i);
        }
    }

    if ancoras.is_empty() {
        return base.to_vec();
    }

    // Linhas sem âncora: interpoladas entre a âncora anterior e a próxima (ou
    // entre o fim da última e o fim estimado do áudio).
    let mut inicio_do_trecho = 0usize;
    let mut fim_anterior = 0.0f32;
    for &ancora in &ancoras {
        if inicio_do_trecho < ancora {
            let fim_do_trecho = tempos_linha
                .get(ancora)
                .and_then(|t| *t)
                .map_or(fim_anterior, |(s, _)| s);
            let indices: Vec<usize> = (inicio_do_trecho..ancora).collect();
            for (i, s, e) in distribuir_linhas(letra, &indices, fim_anterior, fim_do_trecho) {
                if i < tempos_linha.len() {
                    tempos_linha[i] = Some((s, e));
                }
            }
        }
        if let Some((_, e)) = tempos_linha[ancora] {
            fim_anterior = e;
        }
        inicio_do_trecho = ancora + 1;
    }
    if inicio_do_trecho < letra.linhas.len() {
        let fim_do_audio = base.iter().map(|l| l.fim_s).fold(fim_anterior, f32::max);
        let indices: Vec<usize> = (inicio_do_trecho..letra.linhas.len()).collect();
        for (i, s, e) in distribuir_linhas(letra, &indices, fim_anterior, fim_do_audio) {
            if i < tempos_linha.len() {
                tempos_linha[i] = Some((s, e));
            }
        }
    }

    let mut saida = base.to_vec();
    for (indice, linha) in saida.iter_mut().enumerate() {
        let Some((inicio, fim)) = tempos_linha.get(indice).copied().flatten() else {
            continue;
        };
        linha.inicio_s = inicio;
        linha.fim_s = fim;
        if let Some(secao) = secoes
            .iter()
            .find(|s| inicio >= s.inicio_s && inicio < s.fim_s)
        {
            linha.trecho = secao.rotulo.clone();
            linha.papel = secao.papel.clone();
        }
        let ancora = ancoras.contains(&indice);
        linha.tempos_silabas = if ancora {
            let palavras = palavras_das_linhas
                .get(indice)
                .map(Vec::as_slice)
                .unwrap_or(&[]);
            let tempos = tempos_por_linha
                .get(indice)
                .map(Vec::as_slice)
                .unwrap_or(&[]);
            tempos_das_silabas(&linha.texto, palavras, tempos, inicio, fim)
        } else {
            Vec::new()
        };
    }
    saida
}

/// O que a transcrição entregou de uma linha da letra.
#[derive(Debug, Clone, Serialize)]
pub struct LinhaMedida {
    pub indice: usize,
    pub texto: String,
    /// Palavras da linha.
    pub palavras: usize,
    /// Palavras da linha que a transcrição casou.
    pub casadas: usize,
    /// **O detector**: nenhuma palavra casada — o motor precisa de gente aqui.
    pub derrubada: bool,
    /// Tempo da primeira e da última palavra casada, quando houver.
    pub inicio_s: Option<f32>,
    pub fim_s: Option<f32>,
}

/// Aderência da transcrição à letra — métrica **dupla**, como a medição exigiu.
#[derive(Debug, Clone, Serialize)]
pub struct Aderencia {
    /// Palavras da letra do dono.
    pub palavras_letra: usize,
    /// Quantas dessas a transcrição casou.
    pub casadas: usize,
    /// `casadas / palavras_letra` — o que o motor **deixou de entregar** da letra.
    pub cobertura: f32,
    /// Palavras da transcrição **sem par** na letra (inclui a mal-ouvida: ela é
    /// falta **e** sobra ao mesmo tempo, e por isso é contada nos dois lados).
    pub fora_da_letra: usize,
    /// Fração do que a transcrição emitiu que não está na letra.
    pub fora_da_letra_fracao: f32,
    /// Palavras em **blocos** de [`BLOCO_DE_CONTEUDO`] ou mais sem par — o
    /// sinal de **conteúdo** (fala, vocalização, outro idioma), não de erro.
    pub fora_da_letra_em_bloco: usize,
    /// **Ocorrências múltiplas** da mesma linha da letra reconhecidas na
    /// gravação (F1). Elas **não** são sobra: são a mesma letra cantada de novo.
    pub repeticoes: usize,
    /// Palavras que as repetições carregam (saíram de `fora_da_letra`).
    pub repetidas_palavras: usize,
    /// Índices das linhas da letra que a gravação repetiu.
    pub linhas_repetidas: Vec<usize>,
    /// Uma entrada por linha da letra, na ordem.
    pub linhas: Vec<LinhaMedida>,
    /// Quantas linhas ficaram derrubadas.
    pub linhas_derrubadas: usize,
    /// A letra fornecida **não fecha** com esta gravação (falta parte dela, ou a
    /// gravação tem conteúdo que ela não lista).
    pub aviso_letra_incompleta: bool,
    /// **De onde** veio a transcrição (F2). Repetição medida no **mix** pode ser
    /// do **contra-canto instrumental** — música, não palavra.
    pub fonte: Fonte,
}

impl Aderencia {
    /// O diagnóstico da letra a partir dos dois sinais.
    #[must_use]
    pub fn diagnostico(&self) -> DiagnosticoDaLetra {
        match (
            self.cobertura < COBERTURA_MINIMA,
            self.aviso_letra_incompleta,
        ) {
            (false, false) => DiagnosticoDaLetra::Fecha,
            (false, true) => DiagnosticoDaLetra::ConteudoFora,
            (true, false) => DiagnosticoDaLetra::CoberturaBaixa,
            (true, true) => DiagnosticoDaLetra::Ambos,
        }
    }
}

/// Normaliza para casar palavras: sem acento e em minúsculas.
///
/// Mesma tabela que `fichas::normalizar` usa — o projeto não abre dependência de
/// Unicode por isto.
fn normalizar(texto: &str) -> String {
    let dobrado: String = texto
        .chars()
        .map(|c| match c {
            'á' | 'à' | 'â' | 'ã' | 'ä' | 'Á' | 'À' | 'Â' | 'Ã' | 'Ä' => 'a',
            'é' | 'è' | 'ê' | 'ë' | 'É' | 'È' | 'Ê' | 'Ë' => 'e',
            'í' | 'ì' | 'î' | 'ï' | 'Í' | 'Ì' | 'Î' | 'Ï' => 'i',
            'ó' | 'ò' | 'ô' | 'õ' | 'ö' | 'Ó' | 'Ò' | 'Ô' | 'Õ' | 'Ö' => 'o',
            'ú' | 'ù' | 'û' | 'ü' | 'Ú' | 'Ù' | 'Û' | 'Ü' => 'u',
            'ç' | 'Ç' => 'c',
            outro => outro,
        })
        .collect();
    dobrado.to_lowercase()
}

/// Palavras normalizadas de um texto, separando por tudo que não é alfanumérico.
fn palavras(texto: &str) -> Vec<String> {
    normalizar(texto)
        .split(|c: char| !c.is_alphanumeric())
        .filter(|p| !p.is_empty())
        .map(str::to_owned)
        .collect()
}

/// Semelhança entre duas palavras já normalizadas: `1 − distância / maior`.
///
/// Levenshtein escrito aqui — o motor não abre dependência por 20 linhas.
fn semelhanca(a: &str, b: &str) -> f32 {
    if a == b {
        return 1.0;
    }
    let (x, y): (Vec<char>, Vec<char>) = (a.chars().collect(), b.chars().collect());
    if x.is_empty() || y.is_empty() {
        return 0.0;
    }
    let mut anterior: Vec<usize> = (0..=y.len()).collect();
    let mut atual = vec![0usize; y.len() + 1];
    for (i, cx) in x.iter().enumerate() {
        atual[0] = i + 1;
        for (j, cy) in y.iter().enumerate() {
            let custo = usize::from(cx != cy);
            atual[j + 1] = (anterior[j] + custo)
                .min(anterior[j + 1] + 1)
                .min(atual[j] + 1);
        }
        std::mem::swap(&mut anterior, &mut atual);
    }
    let maior = x.len().max(y.len());
    1.0 - anterior[y.len()] as f32 / maior as f32
}

/// Casamento global (Needleman-Wunsch com pontas semi-globais).
///
/// Devolve os pares `(índice na letra, índice na transcrição)` que **casaram**
/// acima de [`LIMIAR_DE_SEMELHANCA`]. Erro no começo custa uma palavra, não o
/// alinhamento inteiro — é o que separa esta função do cursor guloso.
pub(crate) fn casar(letra: &[String], asr: &[String]) -> Vec<(usize, usize)> {
    const GAP: f32 = -0.45;
    const TROCA: f32 = -0.55;
    let (n, m) = (letra.len(), asr.len());
    let mut d = vec![vec![0.0f32; m + 1]; n + 1];
    for i in 1..=n {
        for j in 1..=m {
            let s = if semelhanca(&letra[i - 1], &asr[j - 1]) >= LIMIAR_DE_SEMELHANCA {
                1.0
            } else {
                TROCA
            };
            d[i][j] = (d[i - 1][j - 1] + s)
                .max(d[i - 1][j] + GAP)
                .max(d[i][j - 1] + GAP);
        }
    }
    // Pontas semi-globais: termina no melhor da última linha ou da última coluna.
    let mut melhor = (n, m);
    if n > 0 {
        for j in 0..=m {
            if d[n][j] > d[melhor.0][melhor.1] {
                melhor = (n, j);
            }
        }
    }
    if m > 0 {
        for i in 0..=n {
            if d[i][m] > d[melhor.0][melhor.1] {
                melhor = (i, m);
            }
        }
    }
    let (mut i, mut j) = melhor;
    let mut pares = Vec::new();
    while i > 0 && j > 0 {
        let s = if semelhanca(&letra[i - 1], &asr[j - 1]) >= LIMIAR_DE_SEMELHANCA {
            1.0
        } else {
            TROCA
        };
        let diagonal = d[i - 1][j - 1] + s;
        if (d[i][j] - diagonal).abs() < 1e-6 {
            if s > 0.0 {
                pares.push((i - 1, j - 1));
            }
            i -= 1;
            j -= 1;
        } else if (d[i][j] - (d[i - 1][j] + GAP)).abs() < 1e-6 {
            i -= 1;
        } else {
            j -= 1;
        }
    }
    pares.reverse();
    pares
}

/// Mede a aderência de uma transcrição à letra.
///
/// `palavras_asr` é o fluxo de palavras da transcrição, **com tempo** — o que o
/// ASR entrega. **Não há áudio aqui**: a medição é hermética, verificável com
/// casos sintéticos e sem gabarito de áudio.
#[must_use]
pub fn medir(letra: &Letra, palavras_asr: &[PalavraAsr]) -> Aderencia {
    medir_com_fonte(letra, palavras_asr, Fonte::Mix)
}

/// Como [`medir`], com a **fonte declarada** (F2, 2026-11-29).
///
/// A fonte **não muda o número**; muda a **leitura** dele. A repetição medida no
/// **mix** é suspeita por construção — o mix conflaciona voz e instrumental, e a
/// medição já mostrou a mesma repetição em **58 s (mix)**, **32 s (voz)** e
/// **72 s (instrumental)**. Quem lê o relatório precisa saber disso.
#[must_use]
pub fn medir_com_fonte(letra: &Letra, palavras_asr: &[PalavraAsr], fonte: Fonte) -> Aderencia {
    // A palavra vem com o seu tempo; se ela trouxer pontuação, cada pedaço
    // normalizado herda o mesmo tempo (o tempo é da palavra, não da sílaba).
    let mut asr: Vec<(String, f32, f32)> = Vec::new();
    for p in palavras_asr {
        for w in palavras(&p.texto) {
            asr.push((w, p.inicio_s, p.fim_s));
        }
    }
    let linhas: Vec<Vec<String>> = letra.linhas.iter().map(|l| palavras(l)).collect();
    let letra_palavras: Vec<String> = linhas.iter().flatten().cloned().collect();
    let asr_palavras: Vec<String> = asr.iter().map(|(w, _, _)| w.clone()).collect();
    let pares = casar(&letra_palavras, &asr_palavras);

    // Onde a transcrição casou, por palavra da transcrição.
    let mut casada_em: Vec<Option<usize>> = vec![None; asr_palavras.len()];
    for (i, j) in pares.iter().copied() {
        casada_em[j] = Some(i);
    }

    // REPETIÇÃO (F1, 2026-11-29): a gravação canta a MESMA linha mais de uma vez
    // e o alinhamento casa cada palavra UMA só vez — as outras ocorrências caíam
    // em `fora_da_letra` e, em bloco, **disparavam o aviso de letra incompleta**.
    // Aqui o material sem par é comparado de novo com as LINHAS da letra: o que
    // casa é **repetição**, não sobra. Não casa ⇒ segue sobra (fala, vocalização,
    // outro idioma), porque o motor **não inventa** repetição.
    let mut repetida_em: Vec<bool> = vec![false; asr_palavras.len()];
    let mut linhas_repetidas: Vec<usize> = Vec::new();
    let mut ocorrencias = 0usize;
    let mut k = 0usize;
    while k < casada_em.len() {
        if casada_em[k].is_some() {
            k += 1;
            continue;
        }
        let inicio = k;
        while k < casada_em.len() && casada_em[k].is_none() {
            k += 1;
        }
        let trecho = &asr_palavras[inicio..k];
        if trecho.len() < MINIMO_PARA_REPETICAO {
            continue;
        }
        let mut melhor: Option<(usize, f32)> = None;
        for (indice, palavras_da_linha) in linhas.iter().enumerate() {
            if palavras_da_linha.len() < MINIMO_PARA_REPETICAO {
                continue;
            }
            // Cobertura da LINHA pelo trecho: quantas palavras da linha o trecho
            // casa — a repetição canta a linha de novo, não um pedaço solto.
            let cobertura =
                casar(palavras_da_linha, trecho).len() as f32 / palavras_da_linha.len() as f32;
            if cobertura >= LIMIAR_DE_REPETICAO && melhor.is_none_or(|(_, m)| cobertura > m) {
                melhor = Some((indice, cobertura));
            }
        }
        if let Some((indice, _)) = melhor {
            // Fatia o trecho em ocorrências do TAMANHO DA LINHA: é assim que se
            // conta “3 vezes” em vez de “um bloco sem par”. O que sobrar (menor
            // que uma linha) fica como está — o motor não estica a repetição.
            let tamanho = linhas[indice].len();
            let mut ponto = inicio;
            let mut aqui = 0usize;
            while ponto + tamanho <= k {
                let fatia = &asr_palavras[ponto..ponto + tamanho];
                let cobertura = casar(&linhas[indice], fatia).len() as f32 / tamanho as f32;
                if cobertura >= LIMIAR_DE_REPETICAO {
                    for alvo in repetida_em.iter_mut().take(ponto + tamanho).skip(ponto) {
                        *alvo = true;
                    }
                    aqui += 1;
                }
                ponto += tamanho;
            }
            if aqui > 0 {
                if !linhas_repetidas.contains(&indice) {
                    linhas_repetidas.push(indice);
                }
                ocorrencias += aqui;
            }
        }
    }
    let repeticoes = ocorrencias;
    let repetidas_palavras = repetida_em.iter().filter(|x| **x).count();

    // Por linha: quantas casaram, os tempos, e se ela foi derrubada.
    let mut medidas = Vec::with_capacity(linhas.len());
    let mut base = 0usize;
    for (indice, palavras_da_linha) in linhas.iter().enumerate() {
        let fim = base + palavras_da_linha.len();
        let mut casadas = 0usize;
        let (mut inicio_s, mut fim_s) = (None, None);
        for (j, alvo) in casada_em.iter().enumerate() {
            if let Some(i) = *alvo {
                if (base..fim).contains(&i) {
                    casadas += 1;
                    inicio_s.get_or_insert(asr[j].1);
                    fim_s = Some(asr[j].2);
                }
            }
        }
        medidas.push(LinhaMedida {
            indice,
            texto: letra.linhas[indice].clone(),
            palavras: palavras_da_linha.len(),
            casadas,
            derrubada: !palavras_da_linha.is_empty() && casadas == 0,
            inicio_s,
            fim_s,
        });
        base = fim;
    }

    // O que a transcrição emitiu e a letra não tem: erro acústico **ou** conteúdo
    // (fala, vocalização, outro idioma). O bloco seguido é o que separa os dois.
    // As **repetições já foram reconhecidas** acima e saem daqui: a letra cantada
    // de novo não é sobra.
    let fora_da_letra = asr_palavras
        .len()
        .saturating_sub(pares.len())
        .saturating_sub(repetidas_palavras);
    let mut em_bloco = 0usize;
    let mut seguidos = 0usize;
    for (j, alvo) in casada_em.iter().enumerate() {
        if alvo.is_none() && !repetida_em[j] {
            seguidos += 1;
        } else {
            if seguidos >= BLOCO_DE_CONTEUDO {
                em_bloco += seguidos;
            }
            seguidos = 0;
        }
    }
    if seguidos >= BLOCO_DE_CONTEUDO {
        em_bloco += seguidos;
    }

    let emitidas = asr_palavras.len();
    let fracao = if emitidas == 0 {
        0.0
    } else {
        fora_da_letra as f32 / emitidas as f32
    };
    let aviso = if emitidas == 0 {
        !letra_palavras.is_empty()
    } else {
        em_bloco as f32 / emitidas as f32 > AVISO_LETRA_INCOMPLETA
    };
    let casadas_total = pares.len();
    let cobertura = if letra_palavras.is_empty() {
        0.0
    } else {
        casadas_total as f32 / letra_palavras.len() as f32
    };
    let derrubadas = medidas.iter().filter(|l| l.derrubada).count();

    Aderencia {
        palavras_letra: letra_palavras.len(),
        casadas: casadas_total,
        cobertura,
        fora_da_letra,
        fora_da_letra_fracao: fracao,
        fora_da_letra_em_bloco: em_bloco,
        repeticoes,
        repetidas_palavras,
        linhas_repetidas,
        linhas: medidas,
        linhas_derrubadas: derrubadas,
        aviso_letra_incompleta: aviso,
        fonte,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lyrics;

    fn letra(texto: &str) -> Letra {
        lyrics::do_usuario(texto, None).expect("letra de teste")
    }

    /// Palavras da transcrição, uma por segundo, começando em 0.
    fn asr(palavras_txt: &[&str]) -> Vec<PalavraAsr> {
        palavras_txt
            .iter()
            .enumerate()
            .map(|(i, w)| PalavraAsr {
                texto: (*w).to_owned(),
                inicio_s: i as f32,
                fim_s: i as f32 + 0.9,
            })
            .collect()
    }

    #[test]
    fn a_linha_herda_o_tempo_das_palavras_transcritas() {
        let l = letra("Santo santo\nÉ o Senhor");
        // Base por energia: tempos errados, de propósito.
        let base = vec![
            crate::lyrics::LinhaAlinhada {
                indice: 0,
                inicio_s: 1.0,
                fim_s: 2.0,
                texto: "Santo santo".to_owned(),
                trecho: "A".to_owned(),
                papel: "introducao".to_owned(),
                lufs_medio: 0.0,
                repetida: false,
                confianca: 0.5,
                tempos_silabas: Vec::new(),
            },
            crate::lyrics::LinhaAlinhada {
                indice: 1,
                inicio_s: 3.0,
                fim_s: 4.0,
                texto: "É o Senhor".to_owned(),
                trecho: "A".to_owned(),
                papel: "introducao".to_owned(),
                lufs_medio: 0.0,
                repetida: false,
                confianca: 0.5,
                tempos_silabas: Vec::new(),
            },
        ];
        let secoes = vec![
            crate::structure::Section {
                inicio_s: 0.0,
                fim_s: 10.0,
                rotulo: "A".to_owned(),
                papel: "introducao".to_owned(),
                energia_relativa: 1.0,
            },
            crate::structure::Section {
                inicio_s: 10.0,
                fim_s: 20.0,
                rotulo: "B".to_owned(),
                papel: "refrao_candidato".to_owned(),
                energia_relativa: 1.2,
            },
        ];
        let palavras_asr = asr_times(&[
            ("santo", 12.0, 12.4),
            ("santo", 12.5, 12.9),
            ("e", 13.0, 13.1),
            ("o", 13.1, 13.2),
            ("senhor", 13.2, 13.8),
        ]);
        let alinhadas = alinhar_por_tempos(&l, &palavras_asr, &secoes, &base);
        assert_eq!(alinhadas[0].inicio_s, 12.0);
        assert_eq!(alinhadas[0].fim_s, 12.9);
        assert_eq!(alinhadas[0].trecho, "B");
        assert_eq!(alinhadas[1].inicio_s, 13.0);
        assert_eq!(alinhadas[1].fim_s, 13.8);
    }

    fn base_falsa(inicio: f32, fim: f32) -> Vec<crate::lyrics::LinhaAlinhada> {
        vec![
            crate::lyrics::LinhaAlinhada {
                indice: 0,
                inicio_s: inicio,
                fim_s: fim,
                texto: "Santo santo".to_owned(),
                trecho: "A".to_owned(),
                papel: "introducao".to_owned(),
                lufs_medio: 0.0,
                repetida: false,
                confianca: 0.5,
                tempos_silabas: Vec::new(),
            },
            crate::lyrics::LinhaAlinhada {
                indice: 1,
                inicio_s: 30.0,
                fim_s: 35.0,
                texto: "Linha sem par".to_owned(),
                trecho: "A".to_owned(),
                papel: "introducao".to_owned(),
                lufs_medio: 0.0,
                repetida: false,
                confianca: 0.5,
                tempos_silabas: Vec::new(),
            },
            crate::lyrics::LinhaAlinhada {
                indice: 2,
                inicio_s: 5.0,
                fim_s: 6.0,
                texto: "É o Senhor".to_owned(),
                trecho: "A".to_owned(),
                papel: "introducao".to_owned(),
                lufs_medio: 0.0,
                repetida: false,
                confianca: 0.5,
                tempos_silabas: Vec::new(),
            },
        ]
    }

    #[test]
    fn linha_sem_casamento_e_interpolada_entre_as_vizinhas() {
        let l = letra("Santo santo\nLinha sem par\nÉ o Senhor");
        let base = base_falsa(50.0, 51.0);
        let palavras = asr_times(&[
            ("santo", 10.0, 10.4),
            ("santo", 10.5, 10.9),
            ("e", 20.0, 20.2),
            ("o", 20.2, 20.4),
            ("senhor", 20.5, 21.0),
        ]);
        let saida = alinhar_por_tempos(&l, &palavras, &[], &base);
        assert_eq!(saida[0].inicio_s, 10.0);
        assert_eq!(saida[2].inicio_s, 20.0);
        assert!(
            saida[1].inicio_s >= saida[0].fim_s - 0.001
                && saida[1].fim_s <= saida[2].inicio_s + 0.001,
            "linha sem par tem de caber entre as ancoradas: {:?}",
            (
                saida[0].fim_s,
                saida[1].inicio_s,
                saida[1].fim_s,
                saida[2].inicio_s
            )
        );
        assert!(
            !(saida[1].inicio_s >= 29.0 && saida[1].inicio_s <= 36.0),
            "não pode herdar a base 30–35 s: {:?}",
            (saida[1].inicio_s, saida[1].fim_s)
        );
        assert!(
            saida[1].tempos_silabas.is_empty(),
            "linha interpolada não afirma tempo de sílaba"
        );
        assert!(
            saida[0].tempos_silabas.len() == lyrics::silabas("Santo santo").len(),
            "linha ancorada mede as sílabas: {:?}",
            saida[0].tempos_silabas
        );
        assert_eq!(saida[0].tempos_silabas[0], 10.0);
    }

    #[test]
    fn palavra_transcrita_absurda_nao_estica_a_linha() {
        let l = letra("Antes de eu falar");
        let base = vec![crate::lyrics::LinhaAlinhada {
            indice: 0,
            inicio_s: 0.0,
            fim_s: 2.0,
            texto: "Antes de eu falar".to_owned(),
            trecho: "A".to_owned(),
            papel: "introducao".to_owned(),
            lufs_medio: 0.0,
            repetida: false,
            confianca: 0.5,
            tempos_silabas: Vec::new(),
        }];
        let palavras = asr_times(&[
            ("antes", 2.0, 26.0),
            ("de", 26.0, 26.3),
            ("eu", 26.4, 26.7),
            ("falar", 26.8, 27.5),
        ]);
        let saida = alinhar_por_tempos(&l, &palavras, &[], &base);
        assert!(
            saida[0].inicio_s >= 24.0,
            "o 'Antes' de 24 s não pode puxar a linha para 2 s: {}–{}",
            saida[0].inicio_s,
            saida[0].fim_s
        );
        assert!(
            saida[0].fim_s - saida[0].inicio_s < 4.0,
            "linha esticada: {}–{}",
            saida[0].inicio_s,
            saida[0].fim_s
        );
        let n = lyrics::silabas("Antes de eu falar").len();
        assert_eq!(saida[0].tempos_silabas.len(), n);
        for par in saida[0].tempos_silabas.windows(2) {
            assert!(
                par[0] <= par[1],
                "sílabas fora de ordem: {:?}",
                saida[0].tempos_silabas
            );
        }
        assert!(
            saida[0]
                .tempos_silabas
                .iter()
                .all(|t| *t >= saida[0].inicio_s && *t <= saida[0].fim_s)
        );
    }

    #[test]
    fn a_silaba_segue_o_tempo_das_palavras() {
        let l = letra("Antes de eu falar");
        let base = vec![crate::lyrics::LinhaAlinhada {
            indice: 0,
            inicio_s: 0.0,
            fim_s: 2.0,
            texto: "Antes de eu falar".to_owned(),
            trecho: "A".to_owned(),
            papel: "introducao".to_owned(),
            lufs_medio: 0.0,
            repetida: false,
            confianca: 0.5,
            tempos_silabas: Vec::new(),
        }];
        let palavras = asr_times(&[
            ("antes", 10.0, 10.8),
            ("de", 10.8, 11.2),
            ("eu", 11.2, 11.6),
            ("falar", 13.0, 14.0),
        ]);
        let saida = alinhar_por_tempos(&l, &palavras, &[], &base);
        let t = &saida[0].tempos_silabas;
        assert_eq!(t.len(), 6, "{t:?}");
        assert!((t[0] - 10.0).abs() < 0.05, "{t:?}");
        assert!((t[2] - 10.8).abs() < 0.05, "o 'de' começa em 10,8: {t:?}");
        assert!((t[3] - 11.2).abs() < 0.05, "o 'eu' começa em 11,2: {t:?}");
        assert!((t[4] - 13.0).abs() < 0.05, "o 'fa-' só vem em 13,0: {t:?}");
        assert!(
            (t[5] - 13.4).abs() < 0.06,
            "o '-lar' divide o tempo de 'falar': {t:?}"
        );
    }

    #[test]
    fn linha_com_uma_palavra_casada_nao_ancora_o_tempo() {
        let l = letra("E ousado amor de Deus\nSanto santo");
        let base = vec![
            crate::lyrics::LinhaAlinhada {
                indice: 0,
                inicio_s: 40.0,
                fim_s: 41.0,
                texto: "E ousado amor de Deus".to_owned(),
                trecho: "A".to_owned(),
                papel: "introducao".to_owned(),
                lufs_medio: 0.0,
                repetida: false,
                confianca: 0.5,
                tempos_silabas: Vec::new(),
            },
            crate::lyrics::LinhaAlinhada {
                indice: 1,
                inicio_s: 2.0,
                fim_s: 3.0,
                texto: "Santo santo".to_owned(),
                trecho: "A".to_owned(),
                papel: "introducao".to_owned(),
                lufs_medio: 0.0,
                repetida: false,
                confianca: 0.5,
                tempos_silabas: Vec::new(),
            },
        ];
        let palavras = asr_times(&[
            ("e", 2.0, 2.2),
            ("santo", 20.0, 20.4),
            ("santo", 20.5, 21.0),
        ]);
        let saida = alinhar_por_tempos(&l, &palavras, &[], &base);
        assert!(
            !(saida[0].inicio_s >= 39.0 && saida[0].inicio_s <= 42.0),
            "1 de 5 palavras não ancora: {:?}",
            (saida[0].inicio_s, saida[0].fim_s)
        );
        assert!(saida[0].tempos_silabas.is_empty());
        assert!((saida[1].inicio_s - 20.0).abs() < 0.01);
    }

    fn asr_times(itens: &[(&str, f32, f32)]) -> Vec<PalavraAsr> {
        itens
            .iter()
            .map(|(texto, inicio, fim)| PalavraAsr {
                texto: (*texto).to_owned(),
                inicio_s: *inicio,
                fim_s: *fim,
            })
            .collect()
    }

    #[test]
    fn transcricao_perfeita_da_cobertura_total_e_nao_avisa() {
        // Controle NEGATIVO do aviso: sem conteúdo fora da letra, ele não dispara.
        let l = letra("Troquei as cores ao redor\nPra te mostrar");
        let a = medir(
            &l,
            &asr(&[
                "troquei", "as", "cores", "ao", "redor", "pra", "te", "mostrar",
            ]),
        );
        assert_eq!(a.palavras_letra, 8);
        assert!(
            (a.cobertura - 1.0).abs() < 1e-6,
            "cobertura {}",
            a.cobertura
        );
        assert_eq!(a.fora_da_letra, 0);
        assert_eq!(a.linhas_derrubadas, 0);
        assert!(!a.aviso_letra_incompleta);
        assert_eq!(a.linhas[0].inicio_s, Some(0.0));
        assert_eq!(a.linhas[1].fim_s, Some(7.9));
    }

    #[test]
    fn fala_com_o_publico_vira_conteudo_fora_da_letra_e_avisa() {
        // Caso real medido: `nós estamos aqui nessa noite para dizer isso`.
        let l = letra("Troquei as cores ao redor\nPra te mostrar\nEu acredito em voce");
        let a = medir(
            &l,
            &asr(&[
                "troquei", "as", "cores", "ao", "redor", "pra", "te", "mostrar", "nos", "estamos",
                "aqui", "nessa", "noite", "para", "dizer", "isso", "eu", "acredito", "em", "voce",
            ]),
        );
        assert!(a.fora_da_letra >= 8, "fora da letra: {}", a.fora_da_letra);
        assert!(
            a.fora_da_letra_em_bloco >= BLOCO_DE_CONTEUDO,
            "bloco: {}",
            a.fora_da_letra_em_bloco
        );
        assert!(a.aviso_letra_incompleta, "devia avisar");
        assert_eq!(a.linhas_derrubadas, 0);
        assert!(a.cobertura > 0.9, "cobertura {}", a.cobertura);
    }

    #[test]
    fn o_diagnostico_separa_conteudo_fora_de_letra_que_nao_aparece() {
        // (1) letra inteira, gravação inteira → fecha.
        let l = letra("Troquei as cores ao redor\nPra te mostrar");
        let perfeita = medir(
            &l,
            &asr(&[
                "troquei", "as", "cores", "ao", "redor", "pra", "te", "mostrar",
            ]),
        );
        assert_eq!(perfeita.diagnostico(), DiagnosticoDaLetra::Fecha);

        // (2) fala em bloco fora da letra: a letra está inteira, a gravação canta
        // mais — "conteúdo fora", não "letra errada".
        let com_fala = medir(
            &l,
            &asr(&[
                "troquei", "as", "cores", "ao", "redor", "pra", "te", "mostrar", "nos", "estamos",
                "aqui", "nessa", "noite", "para", "dizer", "isso",
            ]),
        );
        assert_eq!(
            com_fala.diagnostico(),
            DiagnosticoDaLetra::ConteudoFora,
            "cobertura {} e bloco {}",
            com_fala.cobertura,
            com_fala.fora_da_letra_em_bloco
        );

        // (3) a gravação entrega só parte da letra e não canta nada fora dela:
        // é a letra que não é desta versão (ou a transcrição falhou).
        let outra_versao = medir(&l, &asr(&["troquei", "as", "cores"]));
        assert_eq!(
            outra_versao.diagnostico(),
            DiagnosticoDaLetra::CoberturaBaixa,
            "cobertura {}",
            outra_versao.cobertura
        );

        // (4) as duas coisas: cobertura baixa E bloco fora da letra.
        let ambos = medir(
            &l,
            &asr(&[
                "troquei", "as", "cores", "nos", "estamos", "aqui", "nessa", "noite", "para",
                "dizer",
            ]),
        );
        assert_eq!(ambos.diagnostico(), DiagnosticoDaLetra::Ambos);
    }

    #[test]
    fn linha_sem_nenhuma_palavra_casada_e_derrubada() {
        // O detector medido: 74% de recall nas ruins, 0% de falso positivo nas boas.
        let l = letra("Primeira linha inteira\nSegunda linha que some\nTerceira linha inteira");
        let a = medir(
            &l,
            &asr(&[
                "primeira", "linha", "inteira", "terceira", "linha", "inteira",
            ]),
        );
        assert_eq!(a.linhas_derrubadas, 1);
        assert!(a.linhas[1].derrubada);
        assert!(!a.linhas[0].derrubada);
        // 10 palavras na letra, 6 casadas (linhas 1 e 3): cobertura exata 0,6.
        assert!(
            (a.cobertura - 0.6).abs() < 1e-6,
            "cobertura {}",
            a.cobertura
        );
    }

    #[test]
    fn palavra_trocada_nao_derruba_a_linha() {
        // Caso real: `trazer` → `transir`. A linha NÃO cai; a cobertura cai.
        let l = letra("Trazer a minha luz");
        let a = medir(&l, &asr(&["transir", "a", "minha", "luz"]));
        assert_eq!(a.linhas_derrubadas, 0);
        assert!(!a.linhas[0].derrubada);
        assert!(
            a.cobertura > 0.7 && a.cobertura < 1.0,
            "cobertura {}",
            a.cobertura
        );
    }

    #[test]
    fn transcricao_vazia_zera_a_cobertura_e_avisa() {
        let l = letra("Uma linha qualquer");
        let a = medir(&l, &[]);
        assert!(a.cobertura.abs() < 1e-6);
        assert!(a.aviso_letra_incompleta);
        assert_eq!(a.linhas_derrubadas, 1);
    }

    #[test]
    fn erro_no_comeco_nao_descarrila_o_resto() {
        // A vantagem medida sobre o cursor guloso (2,9x de cobertura): uma palavra
        // errada no início custa UMA palavra, não o alinhamento inteiro.
        let l = letra("alfa beta gama delta epsilon zeta eta teta");
        let a = medir(
            &l,
            &asr(&[
                "xxx", "beta", "gama", "delta", "epsilon", "zeta", "eta", "teta",
            ]),
        );
        assert!(a.cobertura >= 0.8, "cobertura {}", a.cobertura);
        assert_eq!(a.linhas_derrubadas, 0);
    }

    #[test]
    fn a_medicao_e_deterministica() {
        let l = letra("Troquei as cores ao redor\nPra te mostrar");
        let p = asr(&[
            "troquei", "as", "cores", "ao", "redor", "pra", "te", "mostrar",
        ]);
        let (a, b) = (medir(&l, &p), medir(&l, &p));
        assert_eq!(a.cobertura, b.cobertura);
        assert_eq!(a.fora_da_letra, b.fora_da_letra);
        assert_eq!(a.linhas_derrubadas, b.linhas_derrubadas);
        assert_eq!(a.aviso_letra_incompleta, b.aviso_letra_incompleta);
    }

    /// **F1 (2026-11-29): a MESMA linha cantada mais de uma vez é REPETIÇÃO**
    /// (ocorrências múltiplas), não sobra — e por isso **não** dispara o aviso.
    /// É o viés que o dono apontou: *“o aviso acusa letra incompleta onde houve
    /// repetição”*.
    #[test]
    fn linha_repetida_e_repeticao_e_nao_avisa() {
        let l = letra("Troquei as cores ao redor\nPra te mostrar");
        let mut palavras: Vec<&str> = Vec::new();
        let linha1 = ["troquei", "as", "cores", "ao", "redor"];
        for _ in 0..3 {
            palavras.extend_from_slice(&linha1); // a gravação canta a seção TRÊS vezes
        }
        palavras.extend_from_slice(&["pra", "te", "mostrar"]);
        let a = medir(&l, &asr(&palavras));
        assert!(a.repeticoes >= 2, "repetições contadas: {}", a.repeticoes);
        assert_eq!(a.repetidas_palavras, 10, "dez palavras repetidas (2 × 5)");
        assert_eq!(a.linhas_repetidas, vec![0]);
        assert!(
            !a.aviso_letra_incompleta,
            "o aviso disparou na repetição: {a:?}"
        );
        assert_eq!(a.fora_da_letra, 0, "a repetição virou sobra: {a:?}");
        assert_eq!(a.cobertura, 1.0);
    }

    /// **CONTROLE da taxonomia do dono:** vocalização (`oh oh oh`) é **música**,
    /// não repetição de letra — o motor não pode rotulá-la como tal.
    #[test]
    fn vocalizacao_nao_e_repeticao() {
        let l = letra("Troquei as cores ao redor");
        let a = medir(
            &l,
            &asr(&[
                "troquei", "as", "cores", "ao", "redor", "oh", "oh", "oh", "oh",
            ]),
        );
        assert_eq!(a.repeticoes, 0, "vocalização virou repetição: {a:?}");
        assert_eq!(a.repetidas_palavras, 0);
        assert!(a.fora_da_letra >= 4, "a vocalização sumiu da sobra");
    }

    /// **CONTROLE:** fala (conteúdo que não é a letra) também **não** é repetição.
    #[test]
    fn fala_nao_e_repeticao() {
        let l = letra("Troquei as cores ao redor");
        let a = medir(
            &l,
            &asr(&[
                "troquei", "as", "cores", "ao", "redor", "bom", "dia", "irmaos", "vamos", "orar",
            ]),
        );
        assert_eq!(a.repeticoes, 0, "fala virou repetição: {a:?}");
        assert_eq!(a.repetidas_palavras, 0);
    }

    /// **F2 (2026-11-29): a FONTE é declarada, e a repetição no mix é suspeita.**
    /// A fonte **não muda o número**; muda a **leitura** dele — o mix conflaciona
    /// voz e instrumental, então repetição no mix pode ser do **contra-canto
    /// instrumental** (música, não palavra).
    #[test]
    fn fonte_declarada_qualifica_a_repeticao() {
        let l = letra("Troquei as cores ao redor\nPra te mostrar");
        let mut palavras: Vec<&str> = Vec::new();
        for _ in 0..3 {
            palavras.extend_from_slice(&["troquei", "as", "cores", "ao", "redor"]);
        }
        palavras.extend_from_slice(&["pra", "te", "mostrar"]);
        let da_voz = medir_com_fonte(&l, &asr(&palavras), Fonte::Voz);
        let do_mix = medir_com_fonte(&l, &asr(&palavras), Fonte::Mix);
        assert_eq!(da_voz.fonte, Fonte::Voz);
        assert_eq!(do_mix.fonte, Fonte::Mix);
        // O NÚMERO é o mesmo: o que muda é a leitura (voz ⇒ letra; mix ⇒ suspeita).
        assert_eq!(da_voz.repeticoes, do_mix.repeticoes);
        assert_eq!(da_voz.repetidas_palavras, do_mix.repetidas_palavras);
        assert!(da_voz.repeticoes >= 2, "repetições: {}", da_voz.repeticoes);
    }
}
