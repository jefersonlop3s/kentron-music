//! Despeja o que o motor usou para escrever a cifra de uma música já separada,
//! para comparar versões (skill `harmonia-tom-e-terca`). Não é produto.
//!
//! Uso, na raiz do repositório:
//! `medir_cifra <audio> <pasta_dos_stems> <pesos_basic_pitch.onnx>`
//!
//! Saída, uma linha por item: `K tônica nome` (tom), `G início compasso_s
//! batidas duração` (grade), `T s` (tempos), `C início fim acorde` (cifra) e
//! `S|V|B início fim midi força` (notas dos instrumentos, da voz e do baixo).

use std::path::Path;

use mir_engine::cifra_harmonica as cifra;
use mir_engine::{Opts, batidas, decode};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args().skip(1);
    let musica = args.next().ok_or("faltou o áudio")?;
    let pasta = args.next().ok_or("faltou a pasta dos stems")?;
    let pesos = args.next().ok_or("faltou o caminho dos pesos")?;
    let pasta = Path::new(&pasta);
    // Sem o manifesto o motor ouve a bateria, e a medida sai diferente do app.
    if !pasta.join("manifest.json").is_file() {
        return Err("falta manifest.json na pasta dos stems (echo '{}' > manifest.json)".into());
    }
    let audio = decode::abrir(Path::new(&musica))?;
    let modelo = Path::new("apps/kentron_app/assets/models").join(batidas::PESOS_ARQUIVO);
    let opts = Opts {
        batidas: Some(batidas::PesoDeBatidas::novo(std::fs::read(modelo)?)?),
        stems: Some(pasta.to_path_buf()),
        ..Opts::default()
    };
    let notas = cifra::notas_dos_stems(pasta, Path::new(&pesos))?.ok_or("sem stems")?;
    let mut resumo = mir_engine::analyze(&audio, &opts);
    cifra::revisar(&mut resumo, &notas, Default::default());
    let tom = resumo.fundida.as_ref().ok_or("sem tom")?;
    println!("K {} {}", tom.tonica, tom.nome);
    let c = &resumo.compasso;
    println!(
        "G {} {} {} {}",
        c.inicio_s,
        c.compasso_s,
        c.batidas_por_compasso,
        audio.duracao()
    );
    for t in &c.tempos_s {
        println!("T {t}");
    }
    for x in &resumo.chords {
        println!("C {} {} {}", x.inicio_s, x.fim_s, x.acorde);
    }
    for (tipo, lista) in [("S", &notas.soltas), ("V", &notas.voz), ("B", &notas.baixo)] {
        for n in lista {
            println!("{tipo} {} {} {} {}", n.inicio_s, n.fim_s, n.midi, n.forca);
        }
    }
    Ok(())
}
