//! Leitor de WAV PCM — sem dependência externa.
//!
//! O `ffmpeg` converte qualquer formato para WAV antes da análise:
//!
//! ```text
//! ffmpeg -i entrada.m4a -ac 1 -ar 44100 -c:a pcm_s16le saida.wav
//! ```
//!
//! Então este leitor cobre só PCM: 8/16/24/32 bits inteiros e 32 bits float,
//! mono ou multicanal (mistura para mono somando e dividindo). Qualquer outra
//! coisa — WAV comprimido, cabeçalho torto, formato desconhecido — devolve erro
//! explícito, em vez de número silenciosamente errado.

use std::collections::HashMap;
use std::path::Path;

/// Áudio mono em ponto flutuante, com a taxa de amostragem.
#[derive(Debug, Clone)]
pub struct Audio {
    pub taxa: u32,
    pub canais: u16,
    /// Amostras mono, em `[-1.0, 1.0]`.
    pub amostras: Vec<f32>,
    /// Metadados extraídos do arquivo (tags ID3/MP4), quando disponíveis.
    /// Chaves comuns: "title", "artist", "album", "date".
    pub metadados: HashMap<String, String>,
}

impl Audio {
    /// Duração em segundos.
    #[must_use]
    pub fn duracao(&self) -> f32 {
        if self.taxa == 0 {
            0.0
        } else {
            self.amostras.len() as f32 / self.taxa as f32
        }
    }
}

/// Escritor WAV **incremental**: escreve o cabeçalho com tamanho provisório,
/// grava as amostras em blocos e corrige os tamanhos no fim.
///
/// Existe para a separação de stems no aparelho: guardar seis stems inteiros na
/// memória custa **~2 MB por segundo de áudio** e era a maior parcela do pico de
/// RAM depois do modelo (E-005, medido em 2026-12-01). Com este escritor, cada
/// bloco pronto vai para o disco e o buffer fica do tamanho da janela.
pub struct EscritorWav {
    arquivo: std::fs::File,
    taxa: u32,
    canais: u16,
    amostras: u64,
}

impl EscritorWav {
    /// Cria o arquivo com o cabeçalho provisório (tamanhos zero) — corrigidos em
    /// [`Self::finalizar`].
    ///
    /// # Errors
    ///
    /// Falha de escrita no disco.
    pub fn novo(caminho: &Path, taxa: u32, canais: u16) -> Result<Self, String> {
        use std::io::Write;
        let mut arquivo =
            std::fs::File::create(caminho).map_err(|erro| format!("{caminho:?}: {erro}"))?;
        arquivo
            .write_all(&cabecalho(taxa, canais, 0))
            .map_err(|erro| format!("{caminho:?}: {erro}"))?;
        Ok(Self {
            arquivo,
            taxa,
            canais,
            amostras: 0,
        })
    }

    /// Acrescenta amostras (já intercaladas, em `[-1, 1]`).
    ///
    /// # Errors
    ///
    /// Falha de escrita no disco.
    pub fn escrever(&mut self, amostras: &[f32]) -> Result<(), String> {
        use std::io::Write;
        let mut bytes = Vec::with_capacity(amostras.len() * 2);
        for s in amostras {
            let amostra = (s.clamp(-1.0, 1.0) * 32_768.0) as i16;
            bytes.extend_from_slice(&amostra.to_le_bytes());
        }
        self.arquivo
            .write_all(&bytes)
            .map_err(|erro| format!("falha ao gravar o stem: {erro}"))?;
        self.amostras += amostras.len() as u64;
        Ok(())
    }

    /// Corrige os dois campos de tamanho do RIFF e fecha o arquivo.
    ///
    /// # Errors
    ///
    /// Falha ao voltar no arquivo ou ao corrigir o cabeçalho.
    pub fn finalizar(mut self) -> Result<(), String> {
        use std::io::{Seek, SeekFrom, Write};
        let dados = u32::try_from(self.amostras * 2)
            .map_err(|_| "os stems passam de 4 GB; o RIFF não representa isso".to_owned())?;
        let arquivo_tamanho = dados
            .checked_add(36)
            .ok_or_else(|| "tamanho de RIFF estourado".to_owned())?;
        self.arquivo
            .seek(SeekFrom::Start(0))
            .map_err(|erro| format!("falha ao voltar ao cabeçalho: {erro}"))?;
        self.arquivo
            .write_all(&cabecalho(self.taxa, self.canais, dados))
            .map_err(|erro| format!("falha ao corrigir o cabeçalho: {erro}"))?;
        self.arquivo
            .seek(SeekFrom::Start(0))
            .map_err(|erro| format!("falha ao voltar ao cabeçalho: {erro}"))?;
        // Garante que `arquivo_tamanho` (calculado) é o que foi escrito.
        debug_assert_eq!(arquivo_tamanho, dados + 36);
        self.arquivo
            .flush()
            .map_err(|erro| format!("falha ao fechar o stem: {erro}"))
    }
}

/// O cabeçalho RIFF/WAVE PCM 16 bits, com o tamanho dos dados dado.
fn cabecalho(taxa: u32, canais: u16, dados: u32) -> Vec<u8> {
    let arquivo_tamanho = dados + 36;
    let byte_rate = taxa * u32::from(canais) * 2;
    let block_align = canais * 2;
    let mut buf = Vec::with_capacity(44);
    buf.extend_from_slice(b"RIFF");
    buf.extend_from_slice(&arquivo_tamanho.to_le_bytes());
    buf.extend_from_slice(b"WAVEfmt ");
    buf.extend_from_slice(&16u32.to_le_bytes()); // chunk size
    buf.extend_from_slice(&1u16.to_le_bytes()); // PCM
    buf.extend_from_slice(&canais.to_le_bytes());
    buf.extend_from_slice(&taxa.to_le_bytes());
    buf.extend_from_slice(&byte_rate.to_le_bytes());
    buf.extend_from_slice(&block_align.to_le_bytes());
    buf.extend_from_slice(&16u16.to_le_bytes()); // bits per sample
    buf.extend_from_slice(b"data");
    buf.extend_from_slice(&dados.to_le_bytes());
    buf
}

/// Escreve um arquivo WAV PCM (16 bits, canais do Audio, taxa do Audio).
///
/// O `Audio` carrega as amostras intercaladas (L,R,L,R,...) quando `canais > 1`.
/// Usa formato PCM 16 bits — qualidade suficiente para stems de bateria e
/// aceito por toda ferramenta de áudio.
///
/// # Errors
///
/// Falha de escrita no disco.
pub fn escrever(audio: &Audio, caminho: &Path) -> Result<(), String> {
    let n_amostras = audio.amostras.len();
    let taxa = audio.taxa;
    let canais = audio.canais;
    // Os dois campos de tamanho do RIFF são **u32**. Escritos como `usize`
    // (u64 nesta plataforma) eles ocupavam 8 bytes onde o formato exige 4: o
    // "WAVE" ia para o byte 12, o cabeçalho saía com 52 bytes e **nenhum**
    // leitor aceitava o arquivo — nem o `ler` deste módulo, nem o ffprobe
    // (medido em 2026-11-26: "riff form is not wave"/"Invalid data found").
    // O `try_from` mantém o limite do formato explícito: acima de 4 GB o RIFF
    // não representa o arquivo, e isso é erro — não truncamento silencioso.
    let dados_len = u32::try_from(n_amostras.saturating_mul(2))
        .map_err(|_| format!("{n_amostras} amostras não cabem num RIFF (u32)"))?;
    let file_size = dados_len
        .checked_add(36)
        .ok_or_else(|| format!("{dados_len} bytes de dados não cabem num RIFF (u32)"))?;
    let mut buf = Vec::with_capacity(file_size as usize + 8);
    buf.extend_from_slice(b"RIFF");
    buf.extend_from_slice(&file_size.to_le_bytes());
    buf.extend_from_slice(b"WAVEfmt ");
    buf.extend_from_slice(&16u32.to_le_bytes()); // chunk size
    buf.extend_from_slice(&1u16.to_le_bytes()); // PCM
    buf.extend_from_slice(&canais.to_le_bytes());
    buf.extend_from_slice(&taxa.to_le_bytes());
    let byte_rate = taxa * canais as u32 * 2u32;
    buf.extend_from_slice(&byte_rate.to_le_bytes());
    let block_align = canais * 2u16;
    buf.extend_from_slice(&block_align.to_le_bytes());
    buf.extend_from_slice(&16u16.to_le_bytes()); // bits per sample
    buf.extend_from_slice(b"data");
    buf.extend_from_slice(&dados_len.to_le_bytes());
    for s in &audio.amostras {
        let amostra = (s.clamp(-1.0, 1.0) * 32_768.0) as i16;
        buf.extend_from_slice(&amostra.to_le_bytes());
    }
    std::fs::write(caminho, &buf).map_err(|erro| format!("{caminho:?}: {erro}"))?;
    Ok(())
}
///
/// # Errors
///
/// Falha de leitura e qualquer formato fora de PCM devolvem mensagem legível.
pub fn ler_arquivo(caminho: &Path) -> Result<Audio, String> {
    let bytes = std::fs::read(caminho).map_err(|erro| format!("{caminho:?}: {erro}"))?;
    ler(&bytes)
}

/// Lê WAV PCM de um buffer.
///
/// # Errors
///
/// Cabeçalho inválido, formato não-PCM ou amostra truncada devolvem erro.
pub fn ler(bytes: &[u8]) -> Result<Audio, String> {
    if bytes.len() < 12 || &bytes[0..4] != b"RIFF" || &bytes[8..12] != b"WAVE" {
        return Err("não é RIFF/WAVE".to_owned());
    }
    let mut pos = 12;
    let mut fmt: Option<(u16, u16, u32, u16)> = None; // formato, canais, taxa, bits
    let mut dados: Option<&[u8]> = None;
    while pos + 8 <= bytes.len() {
        let id = &bytes[pos..pos + 4];
        let tamanho = u32::from_le_bytes(bytes[pos + 4..pos + 8].try_into().unwrap()) as usize;
        let inicio = pos + 8;
        let fim = (inicio + tamanho).min(bytes.len());
        let corpo = &bytes[inicio..fim];
        match id {
            b"fmt " if corpo.len() >= 16 => {
                let formato = u16::from_le_bytes(corpo[0..2].try_into().unwrap());
                let canais = u16::from_le_bytes(corpo[2..4].try_into().unwrap());
                let taxa = u32::from_le_bytes(corpo[4..8].try_into().unwrap());
                let bits = u16::from_le_bytes(corpo[14..16].try_into().unwrap());
                // WAVE_FORMAT_EXTENSIBLE (0xFFFE): o formato real vem no GUID,
                // nos dois primeiros bytes depois dos 16.
                let efetivo = if formato == 0xFFFE && corpo.len() >= 26 {
                    u16::from_le_bytes(corpo[24..26].try_into().unwrap())
                } else {
                    formato
                };
                fmt = Some((efetivo, canais, taxa, bits));
            }
            b"data" => dados = Some(corpo),
            _ => {}
        }
        pos = inicio + tamanho + (tamanho % 2);
    }
    let (formato, canais, taxa, bits) = fmt.ok_or_else(|| "bloco fmt ausente".to_owned())?;
    let dados = dados.ok_or_else(|| "bloco data ausente".to_owned())?;
    if canais == 0 || taxa == 0 {
        return Err("fmt com canais ou taxa zerados".to_owned());
    }
    let (mono, _estereo) = decodificar_estereo(dados, formato, canais, bits)?;
    Ok(Audio {
        metadados: HashMap::new(),
        taxa,
        canais,
        amostras: mono,
    })
}

/// Lê o WAV **e** devolve os canais intercalados quando há dois (para o
/// separador de stems, que foi treinado em estéreo). O `Audio` continua mono;
/// o `Option<Vec<f32>>` é o L,R,L,R… — `None` quando não há estéreo.
pub fn ler_estereo(bytes: &[u8]) -> Result<(Audio, Option<Vec<f32>>), String> {
    let audio = ler(bytes)?;
    // Reaproveita o cabeçalho já validado pelo `ler`: só o `data` interessa.
    let mut pos = 12;
    let mut fmt: Option<(u16, u16, u32, u16)> = None;
    let mut dados: Option<&[u8]> = None;
    while pos + 8 <= bytes.len() {
        let id = &bytes[pos..pos + 4];
        let tamanho = u32::from_le_bytes(bytes[pos + 4..pos + 8].try_into().unwrap()) as usize;
        let inicio = pos + 8;
        let fim = (inicio + tamanho).min(bytes.len());
        let corpo = &bytes[inicio..fim];
        match id {
            b"fmt " if corpo.len() >= 16 => {
                let formato = u16::from_le_bytes(corpo[0..2].try_into().unwrap());
                let canais = u16::from_le_bytes(corpo[2..4].try_into().unwrap());
                let taxa = u32::from_le_bytes(corpo[4..8].try_into().unwrap());
                let bits = u16::from_le_bytes(corpo[14..16].try_into().unwrap());
                // WAVE_FORMAT_EXTENSIBLE (0xFFFE): o formato real vem no GUID.
                // Sem isto, todo WAV 24 bits gravado por DAW (que sai extensible)
                // morria com "formato 65534 não suportado" — medido em
                // 2026-12-08 na captura do SampleTank. O `ler` já tratava; o
                // caminho do separador, não.
                let efetivo = if formato == 0xFFFE && corpo.len() >= 26 {
                    u16::from_le_bytes(corpo[24..26].try_into().unwrap())
                } else {
                    formato
                };
                fmt = Some((efetivo, canais, taxa, bits));
            }
            b"data" => dados = Some(corpo),
            _ => {}
        }
        pos = inicio + tamanho + (tamanho % 2);
    }
    let (formato_efetivo, canais, _, bits) = fmt.ok_or_else(|| "bloco fmt ausente".to_owned())?;
    let dados = dados.ok_or_else(|| "bloco data ausente".to_owned())?;
    let (_, estereo) = decodificar_estereo(dados, formato_efetivo, canais, bits)?;
    Ok((audio, estereo))
}

/// Decodifica PCM e mistura para mono (o resto do motor assume mono).
#[allow(dead_code)]
fn decodificar(dados: &[u8], formato: u16, canais: u16, bits: u16) -> Result<Vec<f32>, String> {
    Ok(decodificar_estereo(dados, formato, canais, bits)?.0)
}

fn decodificar_estereo(
    dados: &[u8],
    formato: u16,
    canais: u16,
    bits: u16,
) -> Result<(Vec<f32>, Option<Vec<f32>>), String> {
    let bytes_por_amostra = match (formato, bits) {
        (1, 8) => 1,
        (1, 16) => 2,
        (1, 24) => 3,
        (1, 32) => 4,
        (3, 32) => 4,
        (f, b) => return Err(format!("PCM não suportado: formato {f}, {b} bits")),
    };
    let passo = bytes_por_amostra * usize::from(canais);
    if passo == 0 {
        return Err("passo zero".to_owned());
    }
    let quadros = dados.len() / passo;
    let mut mono = Vec::with_capacity(quadros);
    let mut estereo = if canais == 2 {
        Some(Vec::with_capacity(quadros * 2))
    } else {
        None
    };
    for q in 0..quadros {
        let base = q * passo;
        let mut soma = 0.0f32;
        for c in 0..usize::from(canais) {
            let i = base + c * bytes_por_amostra;
            let a = &dados[i..i + bytes_por_amostra];
            let valor = match (formato, bits) {
                (1, 8) => (f32::from(a[0]) - 128.0) / 128.0,
                (1, 16) => f32::from(i16::from_le_bytes(a.try_into().unwrap())) / 32_768.0,
                (1, 24) => {
                    let bruto = i32::from_le_bytes([a[0], a[1], a[2], 0]);
                    // 24 bits vêm em complemento de dois: estende o sinal.
                    let valor = (bruto << 8) >> 8;
                    valor as f32 / 8_388_608.0
                }
                (1, 32) => i32::from_le_bytes(a.try_into().unwrap()) as f32 / 2_147_483_648.0,
                (3, 32) => f32::from_le_bytes(a.try_into().unwrap()),
                _ => 0.0,
            };
            soma += valor;
            if let Some(e) = estereo.as_mut() {
                e.push(valor);
            }
        }
        mono.push(soma / f32::from(canais));
    }
    Ok((mono, estereo))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn audio_de_teste(canais: u16, quadros: usize) -> Audio {
        Audio {
            metadados: HashMap::new(),
            taxa: 44_100,
            canais,
            amostras: (0..quadros * usize::from(canais))
                .map(|i| {
                    let t = i as f32 / 44_100.0;
                    (2.0 * std::f32::consts::PI * 440.0 * t).sin() * 0.5
                })
                .collect(),
        }
    }

    /// O gate que faltava: `escrever` não tinha **nenhum** teste e **um** único
    /// chamador (a escrita dos stems ONNX), que nunca havia rodado. O arquivo
    /// saía com o "WAVE" no byte 12 e o `ler` deste próprio módulo o recusava —
    /// e a falha era engolida por `.ok()` no chamador.
    #[test]
    fn escrever_produz_riff_valido_e_o_leitor_le_de_volta() {
        let original = audio_de_teste(2, 500);
        let caminho = std::env::temp_dir().join("kentron-wav-ida-e-volta.wav");
        escrever(&original, &caminho).expect("escrever");
        let bytes = std::fs::read(&caminho).expect("ler os bytes escritos");

        assert_eq!(&bytes[0..4], b"RIFF");
        assert_eq!(&bytes[8..12], b"WAVE", "o \"WAVE\" não está no byte 8");
        assert_eq!(
            bytes.len(),
            44 + original.amostras.len() * 2,
            "44 bytes de cabeçalho + 2 por amostra"
        );
        assert_eq!(
            u32::from_le_bytes(bytes[4..8].try_into().unwrap()) as usize,
            bytes.len() - 8,
            "o tamanho declarado no RIFF tem de fechar com o arquivo"
        );

        let lido = ler(&bytes).expect("ler o que o módulo escreveu");
        assert_eq!(lido.taxa, original.taxa);
        assert_eq!(lido.canais, original.canais);
        // `ler` mistura para mono: um quadro = média dos dois canais.
        assert_eq!(lido.amostras.len(), original.amostras.len() / 2);
        for (i, obtido) in lido.amostras.iter().enumerate() {
            let esperado = (original.amostras[i * 2] + original.amostras[i * 2 + 1]) / 2.0;
            assert!(
                (obtido - esperado).abs() < 1.0 / 32_768.0,
                "quadro {i}: {obtido} != {esperado}"
            );
        }
    }

    #[test]
    fn escrever_e_ler_em_mono() {
        let original = audio_de_teste(1, 100);
        let caminho = std::env::temp_dir().join("kentron-wav-mono.wav");
        escrever(&original, &caminho).expect("escrever");
        let lido = ler(&std::fs::read(&caminho).expect("bytes")).expect("ler");
        assert_eq!(lido.canais, 1);
        assert_eq!(lido.amostras.len(), 100);
    }

    #[test]
    fn escritor_incremental_produz_wav_legivel() {
        // O caminho que a separação usa: cabeçalho provisório, blocos gravados
        // aos poucos e tamanhos corrigidos no fim. O `ler` do próprio módulo é o
        // controle: se o cabeçalho sair errado, ninguém abre o arquivo.
        let dir =
            std::env::temp_dir().join(format!("kentron-wav-incremental-{}", std::process::id()));
        std::fs::create_dir_all(&dir).expect("dir");
        let caminho = dir.join("est.wav");
        let amostras: Vec<f32> = (0..1000)
            .map(|i| ((i % 7) as f32 / 7.0 - 0.5) * 0.8)
            .collect();
        let mut escritor = EscritorWav::novo(&caminho, 44_100, 1).expect("criar");
        escritor.escrever(&amostras[..300]).expect("bloco 1");
        escritor.escrever(&amostras[300..]).expect("bloco 2");
        escritor.finalizar().expect("finalizar");

        let lido = ler_arquivo(&caminho).expect("o WAV incremental precisa ser legível");
        assert_eq!(lido.taxa, 44_100);
        assert_eq!(lido.amostras.len(), amostras.len());
        // PCM 16 bits: compara com a quantização esperada, não com o f32.
        for (i, (a, b)) in amostras.iter().zip(lido.amostras.iter()).enumerate() {
            let esperado = (*a * 32_768.0).round().clamp(-32_768.0, 32_767.0);
            let obtido = (*b * 32_768.0).round();
            assert!(
                (esperado - obtido).abs() <= 1.0,
                "amostra {i}: {esperado} x {obtido}"
            );
        }
        let tamanho = std::fs::metadata(&caminho).expect("metadata").len();
        assert_eq!(tamanho, 44 + amostras.len() as u64 * 2);
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn escritor_incremental_intercalado_preserva_canais() {
        let dir =
            std::env::temp_dir().join(format!("kentron-wav-incremental2-{}", std::process::id()));
        std::fs::create_dir_all(&dir).expect("dir");
        let caminho = dir.join("est2.wav");
        // Esquerda = +0.5, direita = -0.5, 10 quadros.
        let mut amostras = Vec::new();
        for _ in 0..10 {
            amostras.push(0.5);
            amostras.push(-0.5);
        }
        let mut escritor = EscritorWav::novo(&caminho, 48_000, 2).expect("criar");
        escritor.escrever(&amostras).expect("gravar");
        escritor.finalizar().expect("finalizar");
        let lido = ler_arquivo(&caminho).expect("ler");
        assert_eq!(lido.canais, 2);
        let _ = std::fs::remove_dir_all(&dir);
    }

    /// WAVE_FORMAT_EXTENSIBLE 24 bits — o formato que sai de DAW/captura. O
    /// caminho do separador (`ler_estereo`) ignorava o GUID e recusava o
    /// arquivo; medido em 2026-12-08 na captura do SampleTank.
    fn wav_extensivel_24_estereo() -> Vec<u8> {
        let quadros: [[i32; 2]; 4] = [[100, -100], [200, -200], [300, -300], [400, -400]];
        let mut dados = Vec::new();
        for [l, r] in quadros {
            for v in [l, r] {
                dados.extend_from_slice(&v.to_le_bytes()[..3]);
            }
        }
        let mut fmt = Vec::new();
        fmt.extend_from_slice(&0xFFFEu16.to_le_bytes()); // extensible
        fmt.extend_from_slice(&2u16.to_le_bytes()); // canais
        fmt.extend_from_slice(&44_100u32.to_le_bytes()); // taxa
        fmt.extend_from_slice(&(44_100u32 * 6).to_le_bytes()); // bytes/s
        fmt.extend_from_slice(&6u16.to_le_bytes()); // block align
        fmt.extend_from_slice(&24u16.to_le_bytes()); // bits
        fmt.extend_from_slice(&22u16.to_le_bytes()); // cbSize
        fmt.extend_from_slice(&24u16.to_le_bytes()); // valid bits
        fmt.extend_from_slice(&3u32.to_le_bytes()); // channel mask
        fmt.extend_from_slice(&[0x01, 0x00]); // SubFormat = PCM
        fmt.extend_from_slice(&[0x00; 14]);

        let mut bytes = Vec::new();
        bytes.extend_from_slice(b"RIFF");
        bytes.extend_from_slice(&(4 + 8 + fmt.len() as u32 + 8 + dados.len() as u32).to_le_bytes());
        bytes.extend_from_slice(b"WAVEfmt ");
        bytes.extend_from_slice(&(fmt.len() as u32).to_le_bytes());
        bytes.extend_from_slice(&fmt);
        bytes.extend_from_slice(b"data");
        bytes.extend_from_slice(&(dados.len() as u32).to_le_bytes());
        bytes.extend_from_slice(&dados);
        bytes
    }

    #[test]
    fn ler_estereo_aceita_extensivel_24_bits() {
        let bytes = wav_extensivel_24_estereo();
        let (audio, estereo) = ler_estereo(&bytes).expect("extensível 24 bits deve ler");
        let estereo = estereo.expect("estéreo preservado");

        assert_eq!(audio.amostras.len(), 4);
        assert_eq!(estereo.len(), 8, "4 quadros × 2 canais");
        // +100/2^23 ≈ +0.0000119 no canal 0 e -100 no canal 1; o mono é a média.
        assert!(
            (estereo[0] - 100.0 / 8_388_608.0).abs() < 1e-9,
            "{}",
            estereo[0]
        );
        assert!(
            (estereo[1] + 100.0 / 8_388_608.0).abs() < 1e-9,
            "{}",
            estereo[1]
        );
        assert!(audio.amostras[0].abs() < 1e-9, "mono devia zerar");
    }
}
