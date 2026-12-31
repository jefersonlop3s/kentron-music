//! No Windows, dá ao `kentron_ffi.dll` o nome e a versão do produto. A assinatura de código cobra
//! os dois em cada binário do projeto, com o mesmo valor do app e do instalador (ADR-0065).

use std::{env, fs, path::Path};

fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    if env::var("CARGO_CFG_TARGET_OS").as_deref() != Ok("windows") {
        return;
    }
    let versao = env::var("CARGO_PKG_VERSION").expect("o cargo sempre define a versão");
    let saida = env::var("OUT_DIR").expect("o cargo sempre define OUT_DIR");
    let rc = Path::new(&saida).join("versao.rc");
    fs::write(&rc, recurso_de_versao(&versao)).expect("escrever o recurso de versão");
    embed_resource::compile_for_everything(&rc, embed_resource::NONE)
        .manifest_required()
        .expect("compilar o recurso de versão com o rc.exe do Windows SDK");
}

/// `0.1.0-alpha.5` vira os quatro números `0,1,0,5`, a mesma conta do `build.ps1`.
fn recurso_de_versao(versao: &str) -> String {
    let (base, pre) = versao.split_once('-').unwrap_or((versao, ""));
    let mut numeros: Vec<u16> = base.split('.').map(|n| n.parse().unwrap_or(0)).collect();
    numeros.resize(3, 0);
    let quarto = pre
        .rsplit('.')
        .next()
        .and_then(|n| n.parse().ok())
        .unwrap_or(0u16);
    let fixa = format!("{},{},{},{}", numeros[0], numeros[1], numeros[2], quarto);
    format!(
        r#"1 VERSIONINFO
FILEVERSION {fixa}
PRODUCTVERSION {fixa}
FILEOS 0x40004L
FILETYPE 0x2L
BEGIN
  BLOCK "StringFileInfo"
  BEGIN
    BLOCK "040904e4"
    BEGIN
      VALUE "CompanyName", "Kentron Music Hub"
      VALUE "FileDescription", "Kentron Music Hub core"
      VALUE "FileVersion", "{versao}"
      VALUE "LegalCopyright", "Copyright (C) 2026 Jeferson Lopes. Apache-2.0."
      VALUE "OriginalFilename", "kentron_ffi.dll"
      VALUE "ProductName", "Kentron Music Hub"
      VALUE "ProductVersion", "{versao}"
    END
  END
  BLOCK "VarFileInfo"
  BEGIN
    VALUE "Translation", 0x409, 1252
  END
END
"#
    )
}
