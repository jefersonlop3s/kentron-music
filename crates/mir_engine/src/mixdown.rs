//! O **mixdown** do estudo: soma canais com ganho, em streaming, num WAV só.
//!
//! Por que existe: tocar seis `just_audio` independentes soma seis relógios. A
//! defasagem de alguns milissegundos entre eles vira *flam*, cancelamento de fase
//! e timbre deformado — foi o "só bateria, voz grave, meia velocidade" do uso real
//! (2026-12-01). A correção estrutural é **um player só**: a seleção do mixer
//! (solo/mute/fader) é renderizada aqui num arquivo, e o Estudo toca **esse**
//! arquivo. Loop e velocidade voltam a ser operações de um único player.
//!
//! O processamento é **em blocos**: 6 stems de 284 s não cabem em memória com
//! folga (≈ 600 MB em f32), e a ADR-0028 já trata memória como requisito.

use std::io::{Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};

use crate::wav;

/// Quantos quadros por bloco (≈ 0,74 s a 44,1 kHz).
const QUADROS_POR_BLOCO: usize = 32_768;

/// Um canal do mixdown: o arquivo e o ganho linear (0..1+).
pub struct CanalMix {
    /// O WAV de origem.
    pub caminho: PathBuf,
    /// Ganho linear (0 = fora, 1 = como está).
    pub ganho: f32,
}

/// Um WAV PCM 16-bit aberto para leitura em blocos.
struct LeitorPcm {
    arquivo: std::fs::File,
    taxa: u32,
    canais: u16,
    quadros: u64,
}

impl LeitorPcm {
    fn abrir(caminho: &Path) -> Result<Self, String> {
        let mut arquivo =
            std::fs::File::open(caminho).map_err(|erro| format!("{caminho:?}: {erro}"))?;
        // O cabeçalho pode ter chunks extras (LIST, fact); lê até achar `data`.
        let mut pos = 12u64;
        let mut fmt: Option<(u16, u32, u16, u16)> = None;
        let mut dados: Option<(u64, u64)> = None;
        let tamanho = arquivo
            .metadata()
            .map_err(|erro| format!("{caminho:?}: {erro}"))?
            .len();
        while pos + 8 <= tamanho {
            arquivo
                .seek(SeekFrom::Start(pos))
                .map_err(|erro| format!("{caminho:?}: {erro}"))?;
            let mut chunk = [0u8; 8];
            arquivo
                .read_exact(&mut chunk)
                .map_err(|erro| format!("{caminho:?}: {erro}"))?;
            let id = &chunk[0..4];
            let corpo = u32::from_le_bytes([chunk[4], chunk[5], chunk[6], chunk[7]]) as u64;
            match id {
                b"fmt " => {
                    let mut corpo_bytes = vec![0u8; corpo as usize];
                    arquivo
                        .read_exact(&mut corpo_bytes)
                        .map_err(|erro| format!("{caminho:?}: {erro}"))?;
                    if corpo_bytes.len() < 16 {
                        return Err(format!("{caminho:?}: cabeçalho `fmt ` curto"));
                    }
                    let formato = u16::from_le_bytes([corpo_bytes[0], corpo_bytes[1]]);
                    let canais = u16::from_le_bytes([corpo_bytes[2], corpo_bytes[3]]);
                    let taxa = u32::from_le_bytes([
                        corpo_bytes[4],
                        corpo_bytes[5],
                        corpo_bytes[6],
                        corpo_bytes[7],
                    ]);
                    let bits = u16::from_le_bytes([corpo_bytes[14], corpo_bytes[15]]);
                    fmt = Some((formato, taxa, canais, bits));
                }
                b"data" => {
                    dados = Some((pos + 8, corpo.min(tamanho - pos - 8)));
                    break;
                }
                _ => {}
            }
            pos += 8 + corpo + (corpo & 1);
        }
        let (formato, taxa, canais, bits) =
            fmt.ok_or_else(|| format!("{caminho:?}: sem chunk `fmt `"))?;
        if formato != 1 && formato != 0xFFFE {
            return Err(format!("{caminho:?}: formato {formato} não é PCM"));
        }
        if bits != 16 {
            return Err(format!("{caminho:?}: {bits} bits por amostra; esperado 16"));
        }
        let (inicio_dados, bytes_dados) =
            dados.ok_or_else(|| format!("{caminho:?}: sem chunk `data`"))?;
        arquivo
            .seek(SeekFrom::Start(inicio_dados))
            .map_err(|erro| format!("{caminho:?}: {erro}"))?;
        let por_quadro = u64::from(canais) * 2;
        Ok(Self {
            arquivo,
            taxa,
            canais,
            quadros: bytes_dados / por_quadro,
        })
    }

    /// Lê `quadros` quadros; devolve quantos vieram (0 = fim).
    fn ler(&mut self, quadros: usize, destino: &mut Vec<i16>) -> Result<usize, String> {
        destino.clear();
        destino.resize(quadros * usize::from(self.canais), 0);
        let mut bytes = vec![0u8; quadros * usize::from(self.canais) * 2];
        let mut lidos = 0usize;
        while lidos < bytes.len() {
            let n = self
                .arquivo
                .read(&mut bytes[lidos..])
                .map_err(|erro| format!("erro de leitura: {erro}"))?;
            if n == 0 {
                break;
            }
            lidos += n;
        }
        let amostras = lidos / 2;
        for (i, par) in bytes[..lidos].chunks_exact(2).enumerate() {
            destino[i] = i16::from_le_bytes([par[0], par[1]]);
        }
        Ok(amostras / usize::from(self.canais))
    }
}

/// Soma os canais com ganho e grava `saida` (mesma taxa/canais do primeiro).
///
/// Os canais precisam ter **a mesma taxa e o mesmo número de canais** — misturar
/// taxas diferentes exigiria reamostrar, e inventar isso em silêncio mudaria o
/// tom (fail-loud: erro).
///
/// # Errors
///
/// Caminho vazio, WAV inválido, taxa/canais divergentes ou falha de disco.
pub fn mixar(canais: &[CanalMix], saida: &Path) -> Result<(), String> {
    let ativos: Vec<&CanalMix> = canais.iter().filter(|c| c.ganho > 0.0).collect();
    if ativos.is_empty() {
        return Err("nenhum canal ativo para mixar".to_owned());
    }
    let mut leitores = Vec::with_capacity(ativos.len());
    for canal in &ativos {
        leitores.push(LeitorPcm::abrir(&canal.caminho)?);
    }
    let taxa = leitores[0].taxa;
    let n_canais = leitores[0].canais;
    for (leitor, canal) in leitores.iter().zip(&ativos) {
        if leitor.taxa != taxa || leitor.canais != n_canais {
            return Err(format!(
                "{:?}: {} Hz/{} canais difere do primeiro canal ({} Hz/{} canais)",
                canal.caminho, leitor.taxa, leitor.canais, taxa, n_canais
            ));
        }
    }
    let total_quadros = leitores.iter().map(|l| l.quadros).min().unwrap_or(0);
    if total_quadros == 0 {
        return Err("os canais estão vazios".to_owned());
    }

    if let Some(pai) = saida.parent() {
        std::fs::create_dir_all(pai)
            .map_err(|erro| format!("erro ao criar {}: {erro}", pai.display()))?;
    }
    let mut escritor = wav::EscritorWav::novo(saida, taxa, n_canais)?;
    let mut restantes = total_quadros;
    let mut blocos: Vec<Vec<i16>> = vec![Vec::new(); leitores.len()];
    let amostras_por_bloco = QUADROS_POR_BLOCO * usize::from(n_canais);
    while restantes > 0 {
        let quadros = usize::try_from(restantes.min(QUADROS_POR_BLOCO as u64))
            .map_err(|_| "bloco não cabe em usize".to_owned())?;
        let mut mistura = vec![0f32; quadros * usize::from(n_canais)];
        for (i, leitor) in leitores.iter_mut().enumerate() {
            let lidos = leitor.ler(quadros, &mut blocos[i])?;
            if lidos == 0 {
                restantes = 0;
                break;
            }
            let ganho = ativos[i].ganho;
            for (destino, amostra) in mistura.iter_mut().zip(&blocos[i]) {
                *destino += f32::from(*amostra) / 32_768.0 * ganho;
            }
        }
        if restantes == 0 && mistura.iter().all(|v| *v == 0.0) {
            break;
        }
        let amostras = &mut mistura[..quadros * usize::from(n_canais)];
        escritor.escrever(amostras)?;
        restantes -= quadros as u64;
    }
    escritor.finalizar()?;
    let _ = amostras_por_bloco;
    Ok(())
}

/// O caminho do mixdown para uma seleção: determinístico por conteúdo, ganhos e
/// **revisão do pipeline de stems**.
///
/// A revisão entra na chave porque os stems mudam de conteúdo sem mudar o hash
/// do áudio (ex.: correção do estéreo 48 kHz na revisão 3): um mixdown antigo
/// com os mesmos ganhos não pode ser servido para stems novos.
#[must_use]
pub fn chave_do_mixdown(hash_audio: &str, ganhos: &[(String, f32)]) -> String {
    let mut chave = format!("{hash_audio}|rev:{}", crate::stems_onnx::REVISAO_PIPELINE);
    for (caminho, ganho) in ganhos {
        chave.push('|');
        chave.push_str(caminho);
        chave.push(':');
        chave.push_str(&format!("{ganho:.4}"));
    }
    crate::hash::hash_bytes(chave.as_bytes())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::wav::Audio;

    fn audio(taxa: u32, canais: u16, amostras: Vec<f32>) -> Audio {
        Audio {
            taxa,
            canais,
            amostras,
            metadados: std::collections::HashMap::new(),
        }
    }

    fn tmp_dir(nome: &str) -> std::path::PathBuf {
        let dir =
            std::env::temp_dir().join(format!("kentron-mixdown-{}-{nome}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).expect("criar diretório");
        dir
    }

    #[test]
    fn soma_os_canais_com_o_ganho_de_cada_um() {
        let dir = tmp_dir("soma");
        let a = dir.join("a.wav");
        let b = dir.join("b.wav");
        wav::escrever(&audio(44_100, 1, vec![0.5, 0.25, -0.5, 0.0]), &a).expect("escrever a");
        wav::escrever(&audio(44_100, 1, vec![0.25, 0.25, 0.25, 0.25]), &b).expect("escrever b");
        let saida = dir.join("mix.wav");

        mixar(
            &[
                CanalMix {
                    caminho: a,
                    ganho: 1.0,
                },
                CanalMix {
                    caminho: b,
                    ganho: 0.5,
                },
            ],
            &saida,
        )
        .expect("mixar");

        let lido = wav::ler_arquivo(&saida).expect("ler o mix");
        assert_eq!(lido.taxa, 44_100);
        assert_eq!(lido.canais, 1);
        assert_eq!(lido.amostras.len(), 4, "a duração é a do menor canal");
        let esperado = [0.625, 0.375, -0.375, 0.125];
        for (amostra, alvo) in lido.amostras.iter().zip(esperado) {
            assert!(
                (amostra - alvo).abs() < 1.0 / 16_000.0,
                "amostra {amostra} difere de {alvo}"
            );
        }
    }

    #[test]
    fn canal_com_ganho_zero_fica_fora() {
        let dir = tmp_dir("mudo");
        let a = dir.join("a.wav");
        let b = dir.join("b.wav");
        wav::escrever(&audio(44_100, 1, vec![0.5, 0.5]), &a).expect("a");
        wav::escrever(&audio(44_100, 1, vec![0.5, 0.5]), &b).expect("b");
        let saida = dir.join("mix.wav");

        mixar(
            &[
                CanalMix {
                    caminho: a,
                    ganho: 1.0,
                },
                CanalMix {
                    caminho: b,
                    ganho: 0.0,
                },
            ],
            &saida,
        )
        .expect("mixar");

        let lido = wav::ler_arquivo(&saida).expect("ler");
        for amostra in &lido.amostras {
            assert!(
                (amostra - 0.5).abs() < 1.0 / 16_000.0,
                "só o canal ativo soma"
            );
        }
    }

    #[test]
    fn taxa_diferente_e_recusada_em_vez_de_reamostrar_em_silencio() {
        let dir = tmp_dir("taxa");
        let a = dir.join("a.wav");
        let b = dir.join("b.wav");
        wav::escrever(&audio(44_100, 1, vec![0.1, 0.1]), &a).expect("a");
        wav::escrever(&audio(48_000, 1, vec![0.1, 0.1]), &b).expect("b");

        let erro = mixar(
            &[
                CanalMix {
                    caminho: a,
                    ganho: 1.0,
                },
                CanalMix {
                    caminho: b,
                    ganho: 1.0,
                },
            ],
            &dir.join("mix.wav"),
        )
        .expect_err("não mistura taxas diferentes");
        assert!(erro.contains("difere do primeiro canal"), "{erro}");
    }

    #[test]
    fn selecao_vazia_e_erro_explicito() {
        let dir = tmp_dir("vazio");
        let erro = mixar(&[], &dir.join("mix.wav")).expect_err("vazio recusa");
        assert!(erro.contains("nenhum canal ativo"), "{erro}");
    }

    #[test]
    fn a_chave_do_mixdown_carrega_a_revisao_do_pipeline() {
        // Stems da mesma gravação gerados por revisões diferentes não podem
        // dividir o mesmo mixdown cacheado.
        let ganhos = vec![("a.wav".to_owned(), 1.0f32)];
        let esperado = crate::hash::hash_bytes(
            format!(
                "hash|rev:{}|a.wav:1.0000",
                crate::stems_onnx::REVISAO_PIPELINE
            )
            .as_bytes(),
        );
        assert_eq!(chave_do_mixdown("hash", &ganhos), esperado);
    }

    #[test]
    fn a_chave_do_mixdown_muda_com_o_conteudo_e_com_o_ganho() {
        let base = [("a".to_owned(), 1.0f32), ("b".to_owned(), 1.0)];
        let igual = chave_do_mixdown("hash", &base);
        assert_eq!(igual, chave_do_mixdown("hash", &base), "determinística");
        assert_ne!(igual, chave_do_mixdown("outro", &base), "conteúdo muda");
        let com_solo = [("a".to_owned(), 1.0f32), ("b".to_owned(), 0.0)];
        assert_ne!(igual, chave_do_mixdown("hash", &com_solo), "ganho muda");
    }
}
