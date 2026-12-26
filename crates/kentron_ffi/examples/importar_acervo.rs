//! Importa uma pasta de áudios para uma biblioteca de prova e lista o resultado.
//! Uso: `importar_acervo <base_dir> <origem> <manter|copiar|mover>`.

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    if a.len() < 3 {
        eprintln!("uso: importar_acervo <base_dir> <origem> <manter|copiar|mover>");
        std::process::exit(2);
    }
    let base = a[0].clone();
    let origem = a[1].clone();
    let modo = match a[2].as_str() {
        "manter" => kentron_ffi::acervo::ModoDeImportacao::Manter,
        "copiar" => kentron_ffi::acervo::ModoDeImportacao::Copiar,
        "mover" => kentron_ffi::acervo::ModoDeImportacao::Mover,
        outro => {
            eprintln!("modo inválido: {outro}");
            std::process::exit(2);
        }
    };
    kentron_ffi::bridge::garantir_biblioteca(base.clone())?;
    let r = kentron_ffi::acervo::importar_pasta_de_audios(base.clone(), origem, modo)?;
    println!(
        "RESUMO\t{}\timportadas={}\trepetidas={}\tcopiadas={}\tmovidas={}\tfalhas={}\terros={}",
        r.pasta_padrao,
        r.importadas,
        r.repetidas,
        r.copiadas,
        r.movidas,
        r.falhas,
        r.erros.len()
    );
    for e in r.erros.iter().take(10) {
        println!("ERRO\t{}: {}", e.nome, e.motivo);
    }
    let obras = kentron_ffi::bridge::listar_biblioteca(a[0].clone())?;
    for o in obras {
        println!(
            "OBRA\t{}\t{}\t{}\t{}\t{}",
            o.id,
            o.title.replace('\t', " "),
            o.artist.unwrap_or_default().replace('\t', " "),
            o.key.unwrap_or_default(),
            o.tem_gravacao
        );
    }
    Ok(())
}
