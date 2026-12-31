//! O **ambiente do ONNX Runtime**: um só por processo.
//!
//! O ONNX Runtime recusa criar um segundo `OrtEnv` no mesmo processo
//! (`only one environment is allowed per process`). O descritor de material,
//! a separação de stems e o rastreador polifônico tinham cada um o seu
//! `OnceLock` e chamavam `ort::init().build()` de novo — quando um deles já
//! tinha inicializado (ex.: "Identificar instrumento"), o próximo falhava e a
//! separação respondia "não foi possível inicializar o runtime do ONNX".
//!
//! Este módulo é a fonte única: quem precisa de sessão chama [`ambiente`], que
//! devolve o mesmo ambiente já criado e preserva a mensagem real do erro.

#[cfg(not(target_arch = "wasm32"))]
use std::sync::OnceLock;

/// O ambiente único do `ort`; o erro real do runtime viaja na mensagem.
///
/// `Err` fica guardado no `OnceLock` como o `Ok`: uma falha de criação não se
/// transforma em nova tentativa a cada chamada (e o motivo não é engolido por
/// `.ok()`).
///
/// # Errors
///
/// Devolve a mensagem do `ort` quando o runtime não inicializa.
#[cfg(not(target_arch = "wasm32"))]
pub(crate) fn ambiente() -> Result<&'static ort::environment::Environment, String> {
    static AMBIENTE: OnceLock<Result<ort::environment::Environment, String>> = OnceLock::new();
    AMBIENTE
        .get_or_init(|| {
            ort::init()
                .build()
                .map_err(|erro| format!("não foi possível inicializar o runtime do ONNX: {erro}"))
        })
        .as_ref()
        .map_err(Clone::clone)
}

/// Threads por sessão do detector de batidas e do leitor de notas: até 4, sem
/// passar dos núcleos. Medido no celular do dono (2026-12-31): de 2 para 4, a
/// análise caiu de 65 para 58 s, com o mesmo resultado; 6 e 8 não ganham mais.
#[cfg(not(target_arch = "wasm32"))]
pub(crate) fn threads() -> usize {
    std::thread::available_parallelism().map_or(2, |v| v.get().min(4))
}

#[cfg(all(test, not(target_arch = "wasm32")))]
mod tests {
    #[test]
    fn o_ambiente_do_ort_e_um_so_por_processo() {
        let a = crate::onnx::ambiente().expect("o runtime ONNX deve inicializar no host");
        let b = crate::onnx::ambiente().expect("a segunda chamada reusa o mesmo ambiente");
        assert!(
            std::ptr::eq(a, b),
            "o ONNX Runtime só aceita um ambiente por processo"
        );
    }
}
