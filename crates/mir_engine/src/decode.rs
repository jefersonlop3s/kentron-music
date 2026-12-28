//! Decodificação de arquivo de áudio (ADR-0016).
//!
//! WAV PCM fica com o leitor próprio (`wav`), que não tem dependência e serve o
//! caminho em memória; todo o resto vai pelo **Symphonia** (Rust puro,
//! MPL-2.0), que lê mp3/mp2, AAC-LC, ALAC, FLAC, Vorbis e ADPCM nos
//! contêineres isomp4, mkv, ogg, riff e caf. **Opus e WavPack ficam de fora**:
//! o Symphonia 0.5 não traz decodificador deles (`symphonia-codec-opus` não
//! existe publicado, medido em 2026-11-22); [`formato_recusado`] os reconhece
//! pelo **conteúdo** e a recusa diz o motivo e o que fazer.
//!
//! O dispatch é por **conteúdo**, não por extensão: extensão mente, e um `.wav`
//! renomeado não pode virar erro de formato.
//!
//! O produto **não** embarca `ffmpeg` (ADR-0016). Formato fora da matriz vira
//! erro explícito com o motivo; converter é decisão do usuário, não do produto.

use std::collections::HashMap;
use std::io::Cursor;
use std::path::Path;

use symphonia::core::audio::{AudioBuffer, Signal};
use symphonia::core::codecs::DecoderOptions;
use symphonia::core::errors::Error as SymphoniaError;
use symphonia::core::formats::FormatOptions;
use symphonia::core::io::MediaSourceStream;
use symphonia::core::meta::{
    MetadataOptions, MetadataRevision, StandardTagKey, Value as MetaValue,
};
use symphonia::core::probe::{Hint, ProbeResult};
use symphonia::default::{get_codecs, get_probe};

use crate::wav::{self, Audio};

/// Abre um arquivo de áudio: WAV PCM pelo leitor próprio, o resto pelo Symphonia.
///
/// # Errors
///
/// Arquivo ilegível, formato fora da matriz e decodificação quebrada devolvem
/// mensagem legível dizendo o que falhou.
pub fn abrir(caminho: &Path) -> Result<Audio, String> {
    Ok(abrir_estereo(caminho)?.0)
}

/// Como [`abrir`], mas devolve também os **canais intercalados** quando o
/// arquivo é estéreo — o separador de stems foi treinado em estéreo e o motor
/// só usa mono no resto.
pub fn abrir_estereo(caminho: &Path) -> Result<(Audio, Option<Vec<f32>>), String> {
    let bytes = std::fs::read(caminho).map_err(|erro| format!("{caminho:?}: {erro}"))?;
    if eh_wav(&bytes) {
        return wav::ler_estereo(&bytes);
    }
    decodificar_estereo(&bytes, caminho.extension().and_then(|ext| ext.to_str()))
}

/// A duração do arquivo em segundos, **sem decodificar** quando o contêiner
/// declara (o cabeçalho diz o número de quadros); só decodifica quando não diz.
///
/// # Errors
///
/// Arquivo ilegível, formato recusado ([`formato_recusado`]) ou fora da matriz.
pub fn duracao_s(caminho: &Path) -> Result<f32, String> {
    let bytes = std::fs::read(caminho).map_err(|erro| format!("{caminho:?}: {erro}"))?;
    duracao_dos_bytes(&bytes, caminho.extension().and_then(|ext| ext.to_str()))
}

/// Como [`duracao_s`], sobre bytes já lidos.
///
/// # Errors
///
/// Os mesmos de [`duracao_s`].
pub fn duracao_dos_bytes(bytes: &[u8], extensao: Option<&str>) -> Result<f32, String> {
    if let Some(motivo) = formato_recusado(bytes) {
        return Err(motivo);
    }
    if !eh_wav(bytes) {
        let fonte =
            MediaSourceStream::new(Box::new(Cursor::new(bytes.to_vec())), Default::default());
        let mut dica = Hint::new();
        if let Some(ext) = extensao {
            dica.with_extension(ext);
        }
        if let Ok(sondado) = get_probe().format(
            &dica,
            fonte,
            &FormatOptions::default(),
            &MetadataOptions::default(),
        ) {
            if let Some(faixa) = sondado.format.default_track() {
                if let (Some(quadros), Some(taxa)) =
                    (faixa.codec_params.n_frames, faixa.codec_params.sample_rate)
                {
                    if taxa > 0 {
                        return Ok(quadros as f32 / taxa as f32);
                    }
                }
            }
        }
    }
    let audio = if eh_wav(bytes) {
        wav::ler(bytes)?
    } else {
        decodificar(bytes, extensao)?
    };
    Ok(audio.amostras.len() as f32 / audio.taxa.max(1) as f32)
}

/// Reconhece, pelo **conteúdo**, o áudio que o produto recusa de propósito
/// (Opus e WavPack, sem decodificador) e devolve o motivo legível. A extensão
/// não decide: um `.ogg` pode ser Vorbis (aceito) ou Opus (recusado).
#[must_use]
pub fn formato_recusado(bytes: &[u8]) -> Option<String> {
    const CONVERTER: &str =
        "converta o arquivo para FLAC, M4A, MP3 ou WAV (o produto não embarca conversor, ADR-0016)";
    let inicio = &bytes[..bytes.len().min(8192)];
    let contem = |agulha: &[u8]| inicio.windows(agulha.len()).any(|janela| janela == agulha);
    if inicio.starts_with(b"wvpk") {
        return Some(format!(
            "WavPack não é suportado: o decodificador não existe na biblioteca de áudio; {CONVERTER}"
        ));
    }
    let ogg = inicio.starts_with(b"OggS") && contem(b"OpusHead");
    let matroska = inicio.starts_with(&[0x1A, 0x45, 0xDF, 0xA3]) && contem(b"A_OPUS");
    if ogg || matroska {
        return Some(format!(
            "Opus não é suportado: o decodificador não existe publicado na biblioteca de áudio; {CONVERTER}"
        ));
    }
    None
}

/// Um arquivo é WAV quando o cabeçalho diz isso — não quando o nome diz.
fn eh_wav(bytes: &[u8]) -> bool {
    bytes.len() >= 12 && &bytes[0..4] == b"RIFF" && &bytes[8..12] == b"WAVE"
}

/// Decodifica um buffer que não é WAV PCM, com o Symphonia.
///
/// A extensão entra só como **dica** para o sondador; quem decide é o conteúdo.
/// Áudio multicanal é misturado para mono, como o leitor de WAV faz — o resto do
/// motor assume mono.
///
/// # Errors
///
/// Formato não reconhecido, faixa sem taxa, códec não suportado e fluxo que não
/// produz amostra nenhuma devolvem erro com o motivo.
pub fn decodificar(bytes: &[u8], extensao: Option<&str>) -> Result<Audio, String> {
    Ok(decodificar_estereo(bytes, extensao)?.0)
}

/// As etiquetas do arquivo, com os nomes que o app lê (`title`, `artist`,
/// `album_artist`, `album`, `date`, `track`).
///
/// Cada formato dá o seu nome à mesma etiqueta (`TIT2` no MP3, `©nam` no M4A, que
/// chega sem nome nenhum), por isso vale a chave padrão do Symphonia. O ID3 do
/// MP3 vem antes do fluxo, no resultado da sondagem, e não no formato.
fn etiquetas(sondado: &mut ProbeResult) -> HashMap<String, String> {
    fn juntar(saida: &mut HashMap<String, String>, revisao: &MetadataRevision) {
        for tag in revisao.tags() {
            let nome = match tag.std_key {
                Some(StandardTagKey::TrackTitle) => "title",
                Some(StandardTagKey::Artist) => "artist",
                Some(StandardTagKey::AlbumArtist) => "album_artist",
                Some(StandardTagKey::Album) => "album",
                Some(StandardTagKey::Date) => "date",
                Some(StandardTagKey::TrackNumber) => "track",
                _ => continue,
            };
            let valor = match &tag.value {
                MetaValue::String(v) => v.clone(),
                MetaValue::UnsignedInt(v) => v.to_string(),
                // O `trkn` do M4A vem em bytes: o número é o quarto.
                MetaValue::Binary(b) if nome == "track" => match b.get(3) {
                    Some(&v) if v > 0 => v.to_string(),
                    _ => continue,
                },
                _ => continue,
            };
            let valor = valor.trim();
            if !valor.is_empty() {
                saida
                    .entry(nome.to_owned())
                    .or_insert_with(|| valor.to_owned());
            }
        }
    }
    let mut saida = HashMap::new();
    if let Some(mut antes) = sondado.metadata.get() {
        if let Some(revisao) = antes.skip_to_latest() {
            juntar(&mut saida, revisao);
        }
    }
    if let Some(revisao) = sondado.format.metadata().skip_to_latest() {
        juntar(&mut saida, revisao);
    }
    saida
}

/// Como [`decodificar`], mas devolve os canais intercalados quando há dois.
pub fn decodificar_estereo(
    bytes: &[u8],
    extensao: Option<&str>,
) -> Result<(Audio, Option<Vec<f32>>), String> {
    if let Some(motivo) = formato_recusado(bytes) {
        return Err(motivo);
    }
    let fonte = MediaSourceStream::new(Box::new(Cursor::new(bytes.to_vec())), Default::default());
    let mut dica = Hint::new();
    if let Some(ext) = extensao {
        dica.with_extension(ext);
    }
    let mut sondado = get_probe()
        .format(
            &dica,
            fonte,
            &FormatOptions::default(),
            &MetadataOptions::default(),
        )
        .map_err(|erro| format!("formato não reconhecido: {erro}"))?;
    let metadados = etiquetas(&mut sondado);

    let mut formato = sondado.format;
    let faixa = formato
        .default_track()
        .ok_or_else(|| "o arquivo não tem faixa de áudio".to_owned())?;
    let id = faixa.id;
    let parametros = faixa.codec_params.clone();
    let taxa = parametros
        .sample_rate
        .ok_or_else(|| "faixa sem taxa de amostragem".to_owned())?;
    let canais = parametros.channels.map_or(1, |c| c.count()).max(1);
    let mut decodificador = get_codecs()
        .make(&parametros, &DecoderOptions::default())
        .map_err(|erro| format!("códec não suportado: {erro}"))?;

    let mut amostras: Vec<f32> = Vec::new();
    let mut estereo: Option<Vec<f32>> = None;
    loop {
        let pacote = match formato.next_packet() {
            Ok(pacote) => pacote,
            // Fim do fluxo é como o Symphonia reporta o término; qualquer outro
            // erro de I/O é erro de verdade e sobe.
            Err(SymphoniaError::IoError(erro))
                if erro.kind() == std::io::ErrorKind::UnexpectedEof =>
            {
                break;
            }
            Err(erro) => return Err(format!("leitura do fluxo: {erro}")),
        };
        if pacote.track_id() != id {
            continue;
        }
        match decodificador.decode(&pacote) {
            Ok(decodificado) => {
                let especificacao = *decodificado.spec();
                let mut buffer =
                    AudioBuffer::<f32>::new(decodificado.capacity() as u64, especificacao);
                decodificado.convert(&mut buffer);
                let quantos = especificacao.channels.count().max(1);
                if quantos == 2 && estereo.is_none() {
                    estereo = Some(Vec::with_capacity(buffer.frames() * 2));
                }
                for quadro in 0..buffer.frames() {
                    let soma: f32 = (0..quantos).map(|canal| buffer.chan(canal)[quadro]).sum();
                    amostras.push(soma / quantos as f32);
                    if quantos == 2 {
                        if let Some(e) = estereo.as_mut() {
                            e.push(buffer.chan(0)[quadro]);
                            e.push(buffer.chan(1)[quadro]);
                        }
                    }
                }
            }
            // Pacote corrompido no meio não derruba a análise inteira: pula.
            Err(SymphoniaError::DecodeError(_)) => continue,
            Err(erro) => return Err(format!("decodificação: {erro}")),
        }
    }
    if amostras.is_empty() {
        return Err("o arquivo não produziu amostra nenhuma".to_owned());
    }
    Ok((
        Audio {
            metadados,
            taxa,
            canais: u16::try_from(canais).unwrap_or(u16::MAX),
            amostras,
        },
        estereo,
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    /// WAV PCM 16 bits mono com uma senoide — o mínimo para o Symphonia ter o
    /// que decodificar. Gerado aqui: áudio de terceiro não entra em fixture.
    fn wav_de_senoide(amostras: usize) -> Vec<u8> {
        let taxa: u32 = 44_100;
        let dados: Vec<u8> = (0..amostras)
            .flat_map(|i| {
                let t = i as f32 / taxa as f32;
                let valor = 0.5 * (2.0 * std::f32::consts::PI * 440.0 * t).sin();
                ((valor * 32_768.0).round() as i16).to_le_bytes()
            })
            .collect();
        let mut bytes = Vec::new();
        bytes.extend_from_slice(b"RIFF");
        bytes.extend_from_slice(&(36 + dados.len() as u32).to_le_bytes());
        bytes.extend_from_slice(b"WAVEfmt ");
        bytes.extend_from_slice(&16u32.to_le_bytes());
        bytes.extend_from_slice(&1u16.to_le_bytes()); // PCM
        bytes.extend_from_slice(&1u16.to_le_bytes()); // mono
        bytes.extend_from_slice(&taxa.to_le_bytes());
        bytes.extend_from_slice(&(taxa * 2).to_le_bytes());
        bytes.extend_from_slice(&2u16.to_le_bytes());
        bytes.extend_from_slice(&16u16.to_le_bytes());
        bytes.extend_from_slice(b"data");
        bytes.extend_from_slice(&(dados.len() as u32).to_le_bytes());
        bytes.extend_from_slice(&dados);
        bytes
    }

    #[test]
    fn titulo_e_artista_saem_das_etiquetas_do_mp3_e_do_m4a() {
        for (bytes, extensao) in [
            (
                &include_bytes!("../tests/fixtures/etiquetas.mp3")[..],
                "mp3",
            ),
            (
                &include_bytes!("../tests/fixtures/etiquetas.m4a")[..],
                "m4a",
            ),
        ] {
            let etiquetas = decodificar(bytes, Some(extensao)).unwrap().metadados;
            for (nome, valor) in [
                ("title", "Canção de Teste"),
                ("artist", "Banda de Teste"),
                ("album", "Disco de Teste"),
                ("date", "2024"),
                ("track", "3"),
            ] {
                assert_eq!(
                    etiquetas.get(nome).map(String::as_str),
                    Some(valor),
                    "{extensao}: {nome} em {etiquetas:?}"
                );
            }
        }
    }

    #[test]
    fn symphonia_percorre_o_mesmo_caminho_do_leitor_proprio() {
        // O dispatch manda WAV para `wav::ler`; aqui o WAV vai **de propósito**
        // pelo Symphonia, para provar o encanamento — conversão para mono, taxa
        // e contagem de amostras — sem colocar arquivo comprimido em fixture.
        let bytes = wav_de_senoide(4_410);
        let proprio = wav::ler(&bytes).expect("leitor próprio");
        let symphonia = decodificar(&bytes, Some("wav")).expect("symphonia");
        assert_eq!(symphonia.taxa, proprio.taxa);
        assert_eq!(symphonia.canais, proprio.canais);
        assert_eq!(symphonia.amostras.len(), proprio.amostras.len());
        let maior_diferenca = proprio
            .amostras
            .iter()
            .zip(&symphonia.amostras)
            .map(|(a, b)| (a - b).abs())
            .fold(0.0f32, f32::max);
        assert!(
            maior_diferenca < 1e-3,
            "diferença máxima: {maior_diferenca}"
        );
    }

    #[test]
    fn buffer_que_nao_e_audio_falha_alto() {
        let erro = decodificar(&[0u8; 256], None).expect_err("lixo não é áudio");
        assert!(erro.contains("formato não reconhecido"), "{erro}");
    }

    fn ogg_com(codec: &[u8]) -> Vec<u8> {
        let mut bytes = b"OggS\x00\x02".to_vec();
        bytes.extend_from_slice(&[0u8; 20]);
        bytes.extend_from_slice(codec);
        bytes.extend_from_slice(&[0u8; 64]);
        bytes
    }

    #[test]
    fn opus_e_wavpack_sao_recusados_pelo_conteudo_com_o_motivo() {
        let opus = ogg_com(b"OpusHead\x01\x02");
        let erro = decodificar(&opus, Some("ogg")).expect_err("opus recusado");
        assert!(erro.contains("Opus não é suportado"), "{erro}");
        assert!(
            erro.contains("FLAC, M4A, MP3 ou WAV"),
            "diz o que fazer: {erro}"
        );

        // O nome não decide: o mesmo conteúdo com extensão enganosa é recusado igual.
        assert!(decodificar(&opus, Some("mp3")).is_err());
        assert!(formato_recusado(&opus).is_some());

        let wavpack = [b"wvpk".as_slice(), &[0u8; 64]].concat();
        let erro = decodificar(&wavpack, Some("wv")).expect_err("wavpack recusado");
        assert!(erro.contains("WavPack não é suportado"), "{erro}");

        let mkv = [
            &[0x1A, 0x45, 0xDF, 0xA3][..],
            &[0u8; 16],
            b"A_OPUS",
            &[0u8; 16],
        ]
        .concat();
        assert!(formato_recusado(&mkv).is_some_and(|m| m.contains("Opus")));
    }

    #[test]
    fn vorbis_e_wav_nao_sao_recusados_como_opus() {
        // Ogg Vorbis não carrega `OpusHead`: segue para o sondador (que pode
        // falhar por outro motivo, mas não por esta recusa).
        let vorbis = ogg_com(b"\x01vorbis");
        assert!(formato_recusado(&vorbis).is_none());
        assert!(formato_recusado(&wav_de_senoide(64)).is_none());
        assert!(formato_recusado(&[0u8; 32]).is_none());
        assert!(formato_recusado(&[]).is_none());
    }

    #[test]
    fn wav_e_reconhecido_pelo_conteudo_e_nao_pelo_nome() {
        assert!(eh_wav(&wav_de_senoide(64)));
        assert!(!eh_wav(b"nao sou wav"));
    }
}
