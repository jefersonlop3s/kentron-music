//! CLI do motor MIR.
//!
//! Uso:
//!
//! ```text
//! cargo run -p mir_engine -- musica.wav                                 # resumo legível
//! cargo run -p mir_engine -- musica.wav --json                          # relatório completo
//! cargo run -p mir_engine -- musica.wav --frases-vocais                 # onde a voz soa
//! cargo run -p mir_engine -- musica.wav --compasso-janela 24            # compasso local por janelas (solo/tempo variável)
//! cargo run -p mir_engine -- musica.wav --grade-continua                 # pulsos rastreados + compasso (tempo variável)
//! cargo run -p mir_engine -- musica.wav --grade-ritmica                  # grade expressiva popular (batida/tatum/curva/compasso)
//! cargo run -p mir_engine -- musica.wav --notas-polifonicas             # notas polifônicas (Basic Pitch ONNX, spike)
//! cargo run -p mir_engine -- musica.wav --musicxml-polifonico            # partitura de piano: grade contínua + notas (diagnóstico)
//! cargo run -p mir_engine -- musica.wav --musicxml                      # partitura (cifra + grade + linha)
//! cargo run -p mir_engine -- musica.wav --atex                          # tablatura de contrabaixo (GPIF)
//! cargo run -p mir_engine -- musica.wav --chordpro                      # cifra (só acordes)
//! cargo run -p mir_engine -- musica.wav --chordpro --hino Amazing       # cifra com letra
//! cargo run -p mir_engine -- musica.wav --chordpro --letra letra.txt    # letra do usuário
//!   [--licenca "<o que o usuário informar>"] [--gravacao "<descrição>|<ano>|<titular>"]
//! cargo run -p mir_engine -- musica.wav --chordpro --letra l.txt --extraida-por "José"
//!
//! A letra do usuário pode declarar a **ordem cantada**: `{bloco refrao}` …
//! `{fim}` define um bloco (cantado onde é definido), `{canta refrao 3x}` canta
//! o bloco de novo e o sufixo `(2x)` repete a linha. A cifra/letra de qualquer
//! fonte traz as linhas **distintas** e a gravação **repete** — sem isso o
//! refrão é alinhado a um trecho onde ele não é cantado. Repetição malformada
//! **reprova** com a linha do arquivo, em vez de sumir em silêncio.
//! cargo run -p mir_engine -- --listar-hinos                             # fichas do corpus
//! cargo run -p mir_engine -- --auditar-corpus                            # confere as fichas
//! cargo run -p mir_engine -- --listar-fichas                             # fichas do hinário + resposta
//! cargo run -p mir_engine -- --ficha-hino "Cantor Cristão|09"            # ficha por (hinário, número)
//! cargo run -p mir_engine -- --auditar-fichas                            # aritmética morte+71, linha a linha
//! cargo run -p mir_engine -- --ficha "Título|Autor|1822|1868|Adaptador|morte do adaptador|obra original|base"
//! cargo run -p mir_engine -- --relatorio-uso <pasta-do-bundle>   # uso + fichas
//! cargo run -p mir_engine -- --aderencia --letra l.txt --transcricao asr.json  # letra × transcrição
//! ```
//!
//! O arquivo entra direto: WAV PCM pelo leitor próprio, mp3/AAC/FLAC/Vorbis/
//! Opus/ADPCM/WavPack pelo Symphonia (ADR-0016). `ffmpeg` não é necessário.
//!
//! **Procedência em dois eixos (ADR-0012):** a *obra* (letra e música) e o
//! *fonograma* (a gravação analisada) são declarados separadamente. Gravação de
//! ontem de obra de 1822 continua protegida, e a saída nunca afirma domínio
//! público sobre a gravação. Letra extraída **pelo usuário** nasce com escopo
//! privado do grupo: o app é a ferramenta da licença dele, não a fonte de letra.

use std::path::PathBuf;
use std::process::ExitCode;

use mir_engine::aderencia::PalavraAsr;
use mir_engine::lyrics::{self, Fonograma, Jurisdicao, Letra, Obra, Origem};
use mir_engine::sheet::{self, Ficha};
use mir_engine::{Opts, decode};
use std::path::Path;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let ano_corrente: u16 = 2026;

    if args.iter().any(|a| a == "--listar-hinos") {
        for obra in lyrics::fichas_do_corpus() {
            let veredito = lyrics::veredito_pd(&obra, Jurisdicao::Brasil, ano_corrente);
            println!(
                "{} · {} · obra {} · autor falecido em {:?} · BR: {}",
                obra.titulo,
                obra.autor,
                obra.ano,
                obra.autor_morte
                    .map_or_else(|| "?".to_owned(), |m| m.to_string()),
                veredito.resumo()
            );
        }
        return ExitCode::SUCCESS;
    }

    if args.iter().any(|a| a == "--auditar-corpus") {
        return match lyrics::auditar_corpus(ano_corrente) {
            Ok(relatorio) => {
                for linha in relatorio {
                    println!("✅ {linha}");
                }
                ExitCode::SUCCESS
            }
            Err(problemas) => {
                for problema in problemas {
                    eprintln!("❌ {problema}");
                }
                ExitCode::FAILURE
            }
        };
    }

    if args.iter().any(|a| a == "--auditar-fichas") {
        return match mir_engine::fichas::auditar() {
            Ok(linhas) => {
                for linha in linhas {
                    println!("✅ {linha}");
                }
                ExitCode::SUCCESS
            }
            Err(problemas) => {
                for problema in problemas {
                    eprintln!("❌ {problema}");
                }
                ExitCode::FAILURE
            }
        };
    }

    if args.iter().any(|a| a == "--listar-fichas") {
        for ficha in mir_engine::fichas::fichas() {
            println!(
                "{} · {} · {} — {} · {}",
                ficha.hinario,
                ficha.numero,
                ficha.titulo,
                ficha.veredito.nome(),
                mir_engine::fichas::resposta_para_letra(ficha, ano_corrente).resumo()
            );
        }
        return ExitCode::SUCCESS;
    }

    let valor_de = |bandeira: &str| -> Option<String> {
        let posicao = args.iter().position(|a| a == bandeira)?;
        args.get(posicao + 1).cloned()
    };

    // Dicionário de posições (E-005 F5.2): não lê áudio — o acorde e a afinação
    // bastam. Serve à prova de mão (e à CLI) e é o mesmo cálculo da tela.
    if let Some(lista) = valor_de("--posicoes") {
        let abertura: Vec<f32> = valor_de("--posicoes-afinacao").map_or_else(
            || {
                vec![
                    82.406_89, 110.0, 146.832_38, 195.997_72, 246.941_65, 329.627_56,
                ]
            },
            |lista| {
                lista
                    .split(',')
                    .filter_map(|v| v.trim().parse::<f32>().ok())
                    .collect()
            },
        );
        for acorde in lista.split(',') {
            let desenhado = mir_engine::shapes::desenhar(acorde.trim(), &abertura);
            imprime_posicoes(&desenhado);
        }
        return ExitCode::SUCCESS;
    }

    // Aderência: letra × transcrição. **Não usa áudio** — a medida é do que o ASR
    // entregou contra o que o dono tem, e é o instrumento dos aceites de E-001
    // (`docs/epics/`). Sem isto, a métrica dupla (cobertura × fora da letra) só
    // existia em script de medição, não no produto.
    if args.iter().any(|a| a == "--aderencia") {
        let (Some(caminho_letra), Some(caminho_transcricao)) =
            (valor_de("--letra"), valor_de("--transcricao"))
        else {
            eprintln!(
                "uso: mir --aderencia --letra letra.txt --transcricao asr.json [--fonte voz|mix] [--voz voz.wav] [--json]\n\
                 a transcrição é o `.json` do `whisper-cli -ojf`, ou arquivo colunar \
                 `palavra<TAB>início<TAB>fim` (segundos) por linha."
            );
            return ExitCode::FAILURE;
        };
        let letra = match std::fs::read_to_string(&caminho_letra) {
            Ok(texto) => match lyrics::do_usuario(&texto, valor_de("--licenca")) {
                Ok(letra) => letra,
                Err(erro) => {
                    eprintln!("erro na letra {caminho_letra:?}: {erro}");
                    return ExitCode::FAILURE;
                }
            },
            Err(erro) => {
                eprintln!("erro ao ler a letra {caminho_letra:?}: {erro}");
                return ExitCode::FAILURE;
            }
        };
        let palavras = match ler_transcricao(&caminho_transcricao) {
            Ok(palavras) => palavras,
            Err(erro) => {
                eprintln!("erro na transcrição {caminho_transcricao:?}: {erro}");
                return ExitCode::FAILURE;
            }
        };
        let fonte = match valor_de("--fonte").as_deref() {
            Some("voz") | Some("vocal") => mir_engine::aderencia::Fonte::Voz,
            _ => mir_engine::aderencia::Fonte::Mix,
        };
        // F2c (2026-11-29): com o PAR na mão, a fonte se ATRIBUI (a energia grave
        // do mix é maior — medido: 17 de 17 pares acima de 2×). Sem o par, fica
        // declarada: o motor abstém e pergunta, em vez de adivinhar.
        let mut fonte = fonte;
        let mut atribuicao: Option<String> = None;
        if let Some(caminho_voz) = valor_de("--voz") {
            let posicional = args
                .iter()
                .find(|a| !a.starts_with("--") && !eh_valor_de(&args, a));
            match (
                posicional,
                decode::abrir(Path::new(&caminho_voz)),
                posicional.map(|m| decode::abrir(Path::new(m))),
            ) {
                (Some(_), Ok(voz_audio), Some(Ok(mix_audio))) => {
                    let razao = mir_engine::fonte::razao(&mix_audio, &voz_audio);
                    match mir_engine::fonte::atribuir(&mix_audio, &voz_audio) {
                        Some(atribuida) => {
                            fonte = atribuida;
                            atribuicao = Some(format!(
                                "atribuída pelo PAR: energia grave {razao:.1}× (corte {})",
                                mir_engine::fonte::RAZAO_MINIMA
                            ));
                        }
                        None => {
                            atribuicao = Some(format!(
                                "NÃO decidida: energia grave {razao:.1}× abaixo do corte {} — declare com --fonte",
                                mir_engine::fonte::RAZAO_MINIMA
                            ));
                        }
                    }
                }
                (None, _, _) => {
                    atribuicao = Some(
                        "não atribuída: falta o MIX (o áudio posicional) para comparar o par"
                            .to_owned(),
                    );
                }
                _ => {
                    atribuicao =
                        Some("não atribuída: não consegui ler um dos arquivos do par".to_owned());
                }
            }
        }
        let aderencia = mir_engine::aderencia::medir_com_fonte(&letra, &palavras, fonte);
        if args.iter().any(|a| a == "--json") {
            match serde_json::to_string_pretty(&aderencia) {
                Ok(texto) => println!("{texto}"),
                Err(erro) => {
                    eprintln!("erro ao serializar a aderência: {erro}");
                    return ExitCode::FAILURE;
                }
            }
            return ExitCode::SUCCESS;
        }
        // F1 (2026-11-29): as repetições TAMBÉM foram emitidas — o denominador
        // tem de contá-las, senão a fração de "fora da letra" sai inflada depois
        // do F1 (defeito que a própria entrega introduziu, corrigido aqui).
        let emitidas = aderencia.casadas + aderencia.fora_da_letra + aderencia.repetidas_palavras;
        println!(
            "letra: {} linha(s), {} palavra(s) · ordem cantada declarada · fonte: {}",
            aderencia.linhas.len(),
            aderencia.palavras_letra,
            match aderencia.fonte {
                mir_engine::aderencia::Fonte::Voz => "VOZ",
                mir_engine::aderencia::Fonte::Mix => "MIX",
            }
        );
        if let Some(texto) = &atribuicao {
            println!("  atribuição automática da fonte: {texto}");
        }
        println!(
            "cobertura: {:.1}% ({} de {} palavras da letra encontradas)",
            aderencia.cobertura * 100.0,
            aderencia.casadas,
            aderencia.palavras_letra
        );
        println!(
            "fora da letra: {} de {} emitidas ({:.1}%) · em bloco de conteúdo: {}",
            aderencia.fora_da_letra,
            emitidas,
            aderencia.fora_da_letra_fracao * 100.0,
            aderencia.fora_da_letra_em_bloco
        );
        println!(
            "linhas derrubadas: {} de {} (o motor precisa de gente nelas)",
            aderencia.linhas_derrubadas,
            aderencia.linhas.len()
        );
        // F1 (2026-11-29): a mesma letra cantada de novo **não** é sobra.
        if aderencia.repeticoes > 0 {
            let quais: Vec<String> = aderencia
                .linhas_repetidas
                .iter()
                .map(|i| (i + 1).to_string())
                .collect();
            println!(
                "repetição: {} ocorrência(s) · {} palavra(s) · linhas {} (a mesma letra cantada de novo)",
                aderencia.repeticoes,
                aderencia.repetidas_palavras,
                quais.join(", ")
            );
            // F2 (2026-11-29): a repetição medida no MIX pode ser do CONTRA-CANTO
            // INSTRUMENTAL (música, não palavra) — o mix conflaciona os dois.
            match aderencia.fonte {
                mir_engine::aderencia::Fonte::Voz => println!(
                    "  fonte VOZ: são a mesma letra cantada de novo (fonte confiável para a letra)"
                ),
                mir_engine::aderencia::Fonte::Mix => println!(
                    "  ⚠ fonte MIX: pode ser do CONTRA-CANTO INSTRUMENTAL (música, não palavra).\n\
                     \x20   O mix conflaciona voz e instrumental — medido: a MESMA repetição em\n\
                     \x20   58 s no mix, 32 s na voz e 72 s no instrumental.\n\
                     \x20   Confirme com --fonte voz (transcrição do stem vocal)."
                ),
            }
        }
        for linha in aderencia.linhas.iter().filter(|l| l.derrubada) {
            println!(
                "  ⚠ linha {} — nenhuma palavra casada: {:?}",
                linha.indice + 1,
                linha.texto
            );
        }
        if aderencia.aviso_letra_incompleta {
            println!("⚠ aviso: a letra fornecida parece incompleta nesta gravação");
        }
        return ExitCode::SUCCESS;
    }

    if let Some(bruto) = valor_de("--ficha-hino") {
        let (hinario, numero) = bruto.split_once('|').unwrap_or((bruto.as_str(), ""));
        let Some(ficha) = mir_engine::fichas::por_identidade(hinario, numero) else {
            eprintln!(
                "sem ficha para ({hinario}, {numero}) — veja --listar-fichas. \
                 O motor não afirma domínio público nem proteção do que não tem ficha."
            );
            return ExitCode::FAILURE;
        };
        let vazio = "—";
        println!("{}", ficha.rotulo());
        println!("  autoria:  {}", ficha.autoria);
        println!(
            "  tradução: {}",
            if ficha.traducao.is_empty() {
                vazio
            } else {
                &ficha.traducao
            }
        );
        println!(
            "  melodia:  {}",
            if ficha.melodia.is_empty() {
                vazio
            } else {
                &ficha.melodia
            }
        );
        println!(
            "  ficha:    {} · morte relevante {} · domínio público {}",
            ficha.veredito.nome(),
            ficha
                .ano_relevante
                .map_or_else(|| "?".to_owned(), |ano| ano.to_string()),
            ficha
                .ano_dominio_publico
                .map_or_else(|| "?".to_owned(), |ano| ano.to_string())
        );
        for (campo, fonte) in [
            ("autoria", &ficha.fonte_autoria),
            ("tradução", &ficha.fonte_traducao),
            ("melodia", &ficha.fonte_melodia),
        ] {
            if !fonte.trim().is_empty() {
                println!("  fonte {campo}: {fonte}");
            }
        }
        if !ficha.observacao.trim().is_empty() {
            println!("  observação: {}", ficha.observacao);
        }
        if let Some(original) = mir_engine::fichas::obra_original_no_corpus(ficha) {
            println!(
                "  obra original no corpus: {} — {} ({}) [vínculo de referência: a letra do \
                 corpus é a original; esta ficha é a tradução]",
                original.titulo, original.autor, original.ano
            );
        }
        println!(
            "  resposta (letra): {}",
            mir_engine::fichas::resposta_para_letra(ficha, ano_corrente).resumo()
        );
        return ExitCode::SUCCESS;
    }

    if let Some(ficha_bruta) = valor_de("--ficha") {
        let campos: Vec<&str> = ficha_bruta.split('|').collect();
        let campo = |i: usize| campos.get(i).map_or("", |v| v.trim());
        let obra = Obra {
            titulo: campo(0).to_owned(),
            autor: campo(1).to_owned(),
            ano: campo(2).parse().unwrap_or(0),
            autor_morte: campo(3).parse().ok(),
            // Tradução e adaptação com frases novas: obra derivada, autor próprio.
            adaptador: Some(campo(4).to_owned()).filter(|t| !t.is_empty()),
            adaptador_morte: campo(5).parse().ok(),
            obra_original: Some(campo(6).to_owned()).filter(|t| !t.is_empty()),
            base: campo(7).to_owned(),
        };
        println!(
            "obra:  {} — {} ({}), base: {}",
            obra.titulo, obra.autor, obra.ano, obra.base
        );
        if let Some(adaptador) = &obra.adaptador {
            let morte = obra.adaptador_morte.map_or_else(
                || "falecimento não informado".to_owned(),
                |ano| format!("falecido em {ano}"),
            );
            let original = obra
                .obra_original
                .as_deref()
                .unwrap_or("obra original não informada");
            println!("  derivada: adaptação/tradução de {adaptador} ({morte}) sobre {original}");
        }
        for jurisdicao in [Jurisdicao::Brasil, Jurisdicao::Eua] {
            println!(
                "  {}: {}",
                jurisdicao.nome(),
                lyrics::veredito_pd(&obra, jurisdicao, ano_corrente).resumo()
            );
        }
        println!(
            "  (veredito de OBRA; a gravação analisada tem titular próprio — declarada com --gravacao)"
        );
        return ExitCode::SUCCESS;
    }

    if let Some(pasta) = valor_de("--relatorio-uso") {
        return match mir_engine::uso::do_diretorio(std::path::Path::new(&pasta), ano_corrente) {
            Ok(relatorio) => {
                print!("{}", relatorio.texto());
                ExitCode::SUCCESS
            }
            Err(erro) => {
                eprintln!("erro: {erro}");
                ExitCode::FAILURE
            }
        };
    }

    let json = args.iter().any(|a| a == "--json");
    let chordpro = args.iter().any(|a| a == "--chordpro");
    let musicxml = args.iter().any(|a| a == "--musicxml");
    let atex = args.iter().any(|a| a == "--atex");
    if musicxml && atex {
        eprintln!("escolha uma saída: --musicxml ou --atex (não as duas no mesmo stdout)");
        return ExitCode::FAILURE;
    }
    let caminho = match args
        .iter()
        .find(|a| !a.starts_with("--") && !eh_valor_de(&args, a))
    {
        Some(c) => PathBuf::from(c),
        None => {
            // Sem áudio não há cifra, mas `--hino` sozinho ainda tem resposta:
            // a ficha do hinário diz se aquela versão pode ter letra e por quê.
            if let Some(titulo) = valor_de("--hino") {
                return explicar_letra_por_ficha(&titulo, ano_corrente);
            }
            eprintln!(
                "uso: mir <arquivo.wav> [--json|--chordpro|--musicxml|--atex|--musicxml-polifonico [--modelo <caminho>] [--perfil medido|oficial]|--compasso-janela <s> [--passo <s>]|--grade-continua|--notas-polifonicas [--modelo <caminho>] [--perfil medido|oficial]|--frases-vocais|--afinacao [--afinacao-hz hz,hz,...]|--pecas] \
                 [--letra arquivo | --hino titulo] [--licenca texto] [--gravacao \"desc|ano|titular\"] \
                 [--extraida-por nome] [--stems dir] [--manter-cauda] | --listar-hinos | --auditar-corpus | --ficha \"campos\" | \
                 --listar-fichas | --ficha-hino \"hinário|número\" | --auditar-fichas"
            );
            return ExitCode::FAILURE;
        }
    };

    // Fonte da letra: declarada, e o erro é explícito quando não existe.
    let extraida_por = valor_de("--extraida-por");
    let licenca = valor_de("--licenca");
    let letra: Option<Letra> = if let Some(caminho_letra) = valor_de("--letra") {
        match std::fs::read_to_string(&caminho_letra) {
            Ok(texto) => match lyrics::do_usuario(&texto, licenca.clone()) {
                Ok(mut letra) => {
                    if let Some(responsavel) = &extraida_por {
                        // Ato do usuário: a cifra nasce privada no grupo (ADR-0012).
                        letra.origem = Origem::ExtraidaPeloUsuario {
                            responsavel: responsavel.clone(),
                            obra: None,
                        };
                    }
                    // O que o motor entendeu da ordem cantada, dito em voz alta:
                    // sem isto, um marcador que não expande passa por acerto.
                    eprintln!(
                        "letra: {} linha(s) na ordem cantada ({} no texto)",
                        letra.linhas.len(),
                        texto.lines().count()
                    );
                    Some(letra)
                }
                Err(erro) => {
                    eprintln!("erro na letra {caminho_letra:?}: {erro}");
                    return ExitCode::FAILURE;
                }
            },
            Err(erro) => {
                eprintln!("erro ao ler a letra {caminho_letra:?}: {erro}");
                return ExitCode::FAILURE;
            }
        }
    } else if let Some(titulo) = valor_de("--hino") {
        match lyrics::do_corpus(&titulo) {
            Some(letra) => {
                eprintln!("letra: {}", letra.origem.descricao());
                Some(letra)
            }
            None => {
                // Sem letra no corpus, a ficha do hinário ainda responde o que
                // importa: se aquela versão pode ter letra, e por quê.
                return explicar_letra_por_ficha(&titulo, ano_corrente);
            }
        }
    } else {
        None
    };

    // Fonograma: o outro eixo. Gravação não é obra.
    let fonograma = valor_de("--gravacao").map(|bruto| {
        let campos: Vec<&str> = bruto.split('|').collect();
        Fonograma {
            descricao: campos
                .first()
                .map_or("".to_owned(), |v| v.trim().to_owned()),
            ano: campos.get(1).and_then(|v| v.trim().parse().ok()),
            titular: campos
                .get(2)
                .map(|v| v.trim().to_owned())
                .filter(|t| !t.is_empty()),
        }
    });

    let audio = match decode::abrir(&caminho) {
        Ok(audio) => audio,
        Err(erro) => {
            eprintln!("erro ao ler {caminho:?}: {erro}");
            return ExitCode::FAILURE;
        }
    };
    if audio.amostras.is_empty() {
        eprintln!("erro: áudio vazio");
        return ExitCode::FAILURE;
    }

    // Compasso local por janelas: instrumento para solo com tempo variável
    // (diagnóstico; não substitui a grade global de `analisar`).
    if args.iter().any(|a| a == "--compasso-janela") {
        let janela: f32 = match valor_de("--compasso-janela").and_then(|v| v.parse::<f32>().ok()) {
            Some(v) if v.is_finite() && v >= 4.0 => v,
            _ => {
                eprintln!(
                    "uso: mir <audio> --compasso-janela <segundos> [--passo <segundos>]\n\
                     a janela precisa ser um número >= 4"
                );
                return ExitCode::FAILURE;
            }
        };
        let passo = match valor_de("--passo") {
            Some(bruto) => match bruto.parse::<f32>() {
                Ok(v) if v.is_finite() && v > 0.0 => v,
                _ => {
                    eprintln!("erro: --passo precisa ser um número > 0");
                    return ExitCode::FAILURE;
                }
            },
            None => janela / 2.0,
        };
        let opts = Opts {
            manter_cauda: args.iter().any(|a| a == "--manter-cauda"),
            ..Opts::default()
        };
        let spectro = mir_engine::spectrum::Spectrogram::new(&audio, opts.janela, opts.salto);
        let blocos = mir_engine::compasso::medir_por_janela(&spectro, audio.taxa, janela, passo);
        if blocos.is_empty() {
            eprintln!("erro: nenhuma janela medida (áudio curto demais ou sem pulso)");
            return ExitCode::FAILURE;
        }
        if json {
            match serde_json::to_string_pretty(&blocos) {
                Ok(texto) => println!("{texto}"),
                Err(erro) => {
                    eprintln!("erro ao serializar: {erro}");
                    return ExitCode::FAILURE;
                }
            }
            return ExitCode::SUCCESS;
        }
        let mut votos = [0usize; 6];
        let mut votos_razao = [0usize; 6];
        let mut validos_razao = 0usize;
        for b in &blocos {
            if usize::from(b.batidas_por_compasso) < votos.len() {
                votos[usize::from(b.batidas_por_compasso)] += 1;
            }
            if let Some(m) = b.batidas_por_razao {
                if usize::from(m) < votos_razao.len() {
                    votos_razao[usize::from(m)] += 1;
                    validos_razao += 1;
                }
            }
        }
        let vencedor = (2..=5)
            .filter(|&m| votos[m] > 0)
            .max_by_key(|&m| votos[m])
            .unwrap_or(0);
        let vencedor_razao = (2..=5)
            .filter(|&m| votos_razao[m] > 0)
            .max_by_key(|&m| votos_razao[m])
            .unwrap_or(0);
        println!(
            "compasso local: {} janela(s) de {:.1} s (passo {:.1} s) · combos {}/4 ({} de {}) · razão grave {}/4 ({} de {} válidas)",
            blocos.len(),
            janela,
            passo,
            vencedor,
            votos[vencedor.min(5)],
            blocos.len(),
            vencedor_razao,
            votos_razao[vencedor_razao.min(5)],
            validos_razao
        );
        let mut placar: Vec<String> = (2..=5)
            .filter(|&m| votos[m] > 0)
            .map(|m| format!("{m}/4 {}", votos[m]))
            .collect();
        placar.sort();
        println!("votos combos: {}", placar.join(" · "));
        let mut placar_razao: Vec<String> = (2..=5)
            .filter(|&m| votos_razao[m] > 0)
            .map(|m| format!("{m}/4 {}", votos_razao[m]))
            .collect();
        placar_razao.sort();
        println!("votos razão:  {}", placar_razao.join(" · "));
        for b in &blocos {
            let razao = match (b.batidas_por_razao, b.razao_banda) {
                (Some(m), Some(r)) => format!("  razão {m}/4 (r={r:.2})"),
                _ => String::new(),
            };
            println!(
                "  {:6.1}s–{:6.1}s  {:5.1} BPM  {}/4  esc {:.3}  margem {:.3}{}",
                b.inicio_s, b.fim_s, b.bpm, b.batidas_por_compasso, b.escore, b.margem, razao
            );
        }
        return ExitCode::SUCCESS;
    }

    // Grade contínua (beat tracker + acento): diagnóstico para solo com tempo
    // variável; não altera a grade global de `analisar`.
    if args.iter().any(|a| a == "--grade-continua") {
        let Some(grade) = mir_engine::compasso::rastrear_grade(&audio) else {
            eprintln!("erro: sem grade contínua (sem periodicidade grave ou poucas batidas)");
            return ExitCode::FAILURE;
        };
        if json {
            match serde_json::to_string_pretty(&grade) {
                Ok(texto) => println!("{texto}"),
                Err(erro) => {
                    eprintln!("erro ao serializar: {erro}");
                    return ExitCode::FAILURE;
                }
            }
            return ExitCode::SUCCESS;
        }
        let mut votos = [0usize; 8];
        for &k in &grade.votos_dos_blocos {
            if usize::from(k) < votos.len() {
                votos[usize::from(k)] += 1;
            }
        }
        let placar: Vec<String> = (2..=7)
            .filter(|&k| votos[k] > 0)
            .map(|k| format!("{k}/4 {}", votos[k]))
            .collect();
        let escores: Vec<String> = (2..=7)
            .zip(&grade.escores_por_compasso)
            .map(|(k, e)| format!("{k}:{e:+.3}"))
            .collect();
        println!(
            "grade contínua: {} pulso(s) · {:.1} BPM (período mediano {:.3} s; faixa {:.3}–{:.3} s)",
            grade.batidas_s.len(),
            grade.bpm_mediano,
            grade.periodo_mediano_s,
            grade.periodo_min_s,
            grade.periodo_max_s
        );
        println!(
            "compasso: {}/4 (fase {}) · escore {:.3} · margem {:.3} · ~{} compasso(s) completos",
            grade.batidas_por_compasso,
            grade.fase_compasso,
            grade.escore_compasso,
            grade.margem_compasso,
            grade.compassos_estimados
        );
        println!("escores por batidas (2..7): {}", escores.join(" · "));
        println!("votos por bloco (50 pulsos): {}", placar.join(" · "));
        println!(
            "primeira batida {:.3} s · última {:.3} s",
            grade.batidas_s.first().copied().unwrap_or(0.0),
            grade.batidas_s.last().copied().unwrap_or(0.0)
        );
        return ExitCode::SUCCESS;
    }

    // Grade rítmica expressiva (ADR-0042): batida, tatum, curva local de tempo
    // e compasso ancorados na cozinha; diagnóstico direto do relatório.
    if args.iter().any(|a| a == "--grade-ritmica") {
        let Some(grade) = mir_engine::compasso::grade_ritmica(&audio, 0.0, None) else {
            eprintln!("erro: sem grade rítmica (sem pulso percussivo/harmônico suficiente)");
            return ExitCode::FAILURE;
        };
        if json {
            match serde_json::to_string_pretty(&grade) {
                Ok(texto) => println!("{texto}"),
                Err(erro) => {
                    eprintln!("erro ao serializar: {erro}");
                    return ExitCode::FAILURE;
                }
            }
            return ExitCode::SUCCESS;
        }
        println!(
            "grade rítmica: {} · {} batida(s) · {:.1} BPM local ({:.2}–{:.2} s) · {}/4 fase {} · tatum 1/{} · escore {:.3} margem {:.3} · conf {:.2}",
            grade.fonte,
            grade.batidas_s.len(),
            grade.bpm_mediano,
            grade.periodo_min_s,
            grade.periodo_max_s,
            grade.batidas_por_compasso,
            grade.fase_compasso,
            grade.tatum_divisor,
            grade.escore_compasso,
            grade.margem_compasso,
            grade.confianca
        );
        println!(
            "primeira batida {:.3} s · última {:.3} s · ~{} compasso(s)",
            grade.batidas_s.first().copied().unwrap_or(0.0),
            grade.batidas_s.last().copied().unwrap_or(0.0),
            grade.compassos_estimados
        );
        return ExitCode::SUCCESS;
    }

    // Notas polifônicas (Basic Pitch, ONNX) — spike isolado; não altera a
    // análise nem a notação. Requer o peso baixado (script próprio).
    if args.iter().any(|a| a == "--notas-polifonicas") {
        let perfil = valor_de("--perfil").unwrap_or_else(|| "medido".to_owned());
        let limiares = match perfil.as_str() {
            "medido" => mir_engine::pitch_polifonico::Limiares::medido(),
            "oficial" => mir_engine::pitch_polifonico::Limiares::oficial(),
            outro => {
                eprintln!("erro: --perfil desconhecido {outro:?} (use medido ou oficial)");
                return ExitCode::FAILURE;
            }
        };
        let modelo = valor_de("--modelo")
            .map(std::path::PathBuf::from)
            .unwrap_or_else(mir_engine::pitch_polifonico::caminho_padrao);
        let t0 = std::time::Instant::now();
        let notas = match mir_engine::pitch_polifonico::inferir(&audio, &modelo)
            .map(|ativacoes| mir_engine::pitch_polifonico::decodificar_com(&ativacoes, &limiares))
        {
            Ok(notas) => notas,
            Err(erro) => {
                eprintln!("erro: {erro}");
                return ExitCode::FAILURE;
            }
        };
        let decorrido = t0.elapsed();
        if json {
            match serde_json::to_string_pretty(&notas) {
                Ok(texto) => println!("{texto}"),
                Err(erro) => {
                    eprintln!("erro ao serializar: {erro}");
                    return ExitCode::FAILURE;
                }
            }
            return ExitCode::SUCCESS;
        }
        let min = notas.iter().map(|n| n.midi).min();
        let max = notas.iter().map(|n| n.midi).max();
        let nome_nota = |m: u8| -> String {
            let nomes = [
                "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B",
            ];
            format!("{}{}", nomes[usize::from(m % 12)], i32::from(m / 12) - 1)
        };
        println!(
            "notas polifônicas ({perfil}): {} evento(s) em {:.1} s de áudio · {:.2} s de inferência",
            notas.len(),
            audio.duracao(),
            decorrido.as_secs_f32()
        );
        if let (Some(min), Some(max)) = (min, max) {
            println!(
                "faixa MIDI: {} ({min}) … {} ({max})",
                nome_nota(min),
                nome_nota(max)
            );
        }
        for n in notas.iter().take(12) {
            println!(
                "  {:6.2}–{:6.2} s  {:>3} {}  amp {:.2}",
                n.inicio_s,
                n.fim_s,
                nome_nota(n.midi),
                n.midi,
                n.amplitude
            );
        }
        return ExitCode::SUCCESS;
    }

    // Partitura polifônica (piano): grade contínua + Basic Pitch → MusicXML.
    // Diagnóstico; não altera `--musicxml` (cifra + linha do baixo).
    if args.iter().any(|a| a == "--musicxml-polifonico") {
        if args.iter().any(|a| a == "--musicxml" || a == "--atex") {
            eprintln!("escolha uma saída: --musicxml-polifonico, --musicxml ou --atex");
            return ExitCode::FAILURE;
        }
        let perfil = valor_de("--perfil").unwrap_or_else(|| "medido".to_owned());
        let limiares = match perfil.as_str() {
            "medido" => mir_engine::pitch_polifonico::Limiares::medido(),
            "oficial" => mir_engine::pitch_polifonico::Limiares::oficial(),
            outro => {
                eprintln!("erro: --perfil desconhecido {outro:?} (use medido ou oficial)");
                return ExitCode::FAILURE;
            }
        };
        let modelo = valor_de("--modelo")
            .map(std::path::PathBuf::from)
            .unwrap_or_else(mir_engine::pitch_polifonico::caminho_padrao);
        let titulo = audio
            .metadados
            .get("title")
            .or_else(|| audio.metadados.get("Title"))
            .cloned()
            .unwrap_or_else(|| {
                caminho.file_stem().map_or_else(
                    || "sem título".to_owned(),
                    |s| s.to_string_lossy().into_owned(),
                )
            });
        let transcricao = match mir_engine::notacao::transcrever_polifonico(
            &audio, &titulo, &modelo, &limiares,
        ) {
            Ok(t) => t,
            Err(erro) => {
                eprintln!("erro na notação polifônica: {erro}");
                return ExitCode::FAILURE;
            }
        };
        match notation_bundle::musicxml::write(&transcricao.partitura) {
            Ok(texto) => {
                print!("{texto}");
                eprintln!(
                    "notação polifônica ({perfil}): {} compasso(s) de {}/{} · BPM {:.1} · {} nota(s) notada(s) de {} detectada(s) · {} fora da grade · {} cortada(s) no compasso · {} baixa confiança · grade margem {:.3}, {}/{} bloco(s)",
                    transcricao.partitura.compassos.len(),
                    transcricao.partitura.compasso.0,
                    transcricao.partitura.compasso.1,
                    transcricao.partitura.bpm,
                    transcricao.notas_notadas,
                    transcricao.notas_detectadas,
                    transcricao.notas_fora_da_grade,
                    transcricao.notas_cortadas_no_compasso,
                    transcricao.notas_baixa_confianca,
                    transcricao.margem_grade,
                    transcricao.votos_do_compasso,
                    transcricao.total_de_blocos,
                );
            }
            Err(erro) => {
                eprintln!("erro ao escrever a notação polifônica: {erro}");
                return ExitCode::FAILURE;
            }
        }
        return ExitCode::SUCCESS;
    }

    // Esqueleto de letra: onde a voz soa.
    if args.iter().any(|a| a == "--frases-vocais") {
        let opts = Opts {
            manter_cauda: args.iter().any(|a| a == "--manter-cauda"),
            ..Opts::default()
        };
        let spectro = mir_engine::spectrum::Spectrogram::new(&audio, opts.janela, opts.salto);
        let frases = mir_engine::lyrics::frases_vocais(&spectro, audio.taxa);
        let cobertura: f32 = frases.iter().map(|&(inicio, fim)| fim - inicio).sum();
        println!(
            "frases vocais: {} · cobertura {:.1} s de {:.1} s",
            frases.len(),
            cobertura,
            audio.duracao()
        );
        for (i, (inicio, fim)) in frases.iter().enumerate() {
            println!(
                "  {:>3}  {:>7.1}s–{:>7.1}s  ({:.1} s)",
                i + 1,
                inicio,
                fim,
                fim - inicio
            );
        }
        return ExitCode::SUCCESS;
    }

    // Afinador por corda (ADR-0026, E-005 F5.1): mede o desvio ao alvo de cada
    // corda e o global da gravação. Sem `--afinacao-hz`, usa E standard.
    if args.iter().any(|a| a == "--afinacao") {
        let alvos: Vec<f32> = valor_de("--afinacao-hz").map_or_else(
            || {
                vec![
                    82.406_89, 110.0, 146.832_38, 195.997_72, 246.941_65, 329.627_56,
                ]
            },
            |lista| {
                lista
                    .split(',')
                    .filter_map(|v| v.trim().parse::<f32>().ok())
                    .collect()
            },
        );
        let medida = mir_engine::afinacao::medir(&audio, &alvos);
        println!(
            "afinação global: {:+.1} cents (0 = A440) · {} corda(s)",
            medida.global_cents,
            medida.cordas.len()
        );
        for (i, corda) in medida.cordas.iter().enumerate() {
            match (corda.medido_hz, corda.cents) {
                (Some(hz), Some(c)) => println!(
                    "  corda {}: alvo {:.1} Hz · medido {:.1} Hz · {:+.1} cents · conf {:.2}",
                    i + 1,
                    corda.alvo_hz,
                    hz,
                    c,
                    corda.confianca
                ),
                _ => println!(
                    "  corda {}: alvo {:.1} Hz · abstenção (sem evidência)",
                    i + 1,
                    corda.alvo_hz
                ),
            }
        }
        return ExitCode::SUCCESS;
    }

    // Peças de bateria (E-005 F3.4): roda no stem de percussão e diz o que achou
    // — a mesma conta que a grade da tela desenha, para a prova real ser a mesma
    // do app.
    if args.iter().any(|a| a == "--pecas") {
        let opts = Opts::default();
        let espectro = mir_engine::spectrum::Spectrogram::new(&audio, opts.janela, opts.salto);
        let mapa = mir_engine::pecas::identificar(&espectro, audio.taxa);
        println!(
            "golpes: {} · bumbo a cada {:.2} s",
            mapa.hits.len(),
            mapa.kick_periodo_s
        );
        let mut pecas: Vec<(&String, &usize)> = mapa.contagem.iter().collect();
        pecas.sort_by(|a, b| b.1.cmp(a.1));
        for (peca, total) in pecas {
            println!("  {peca:<10} {total:>4}");
        }
        for golpe in mapa.hits.iter().take(24) {
            println!(
                "  {:>7.2}s  {:<10} energia {:>8.1}",
                golpe.tempo_s, golpe.peca, golpe.energia
            );
        }
        return ExitCode::SUCCESS;
    }

    // Diretório opcional com stems de bateria (drums.wav) para análise comparativa.
    // `--stems onnx` ativa a inferência ONNX (Demucs via crate ort).
    // `--stems <dir>` usa stems já separados em disco.
    let stems_dir_raw = valor_de("--stems");
    let stems_dir: Option<std::path::PathBuf> = if let Some(v) = stems_dir_raw {
        if v == "onnx" || v == "auto" {
            // Inferência ONNX: separa os stems, escreve drums.wav em temp
            let model_path = mir_engine::stems_onnx::caminho_padrao();
            if !model_path.exists() {
                eprintln!(
                    "modelo ONNX não encontrado em {:?}",
                    model_path.to_string_lossy()
                );
                eprintln!("baixe com: scripts/baixar-pesos.sh");
                return ExitCode::FAILURE;
            }
            let stem_name = caminho
                .file_stem()
                .map_or("audio".to_owned(), |s| s.to_string_lossy().into_owned());
            let tmp = std::path::Path::new("/tmp")
                .join("kentron-stems")
                .join(stem_name);
            let (audio_est, estereo) = mir_engine::decode::abrir_estereo(&caminho)
                .unwrap_or_else(|_| (audio.clone(), None));
            let stems = match mir_engine::stems_onnx::separar_para_diretorio_estereo(
                &audio_est,
                estereo.as_deref(),
                &model_path,
                &tmp,
            ) {
                Ok(stems) => stems,
                Err(erro) => {
                    eprintln!("erro na separação ONNX: {erro}");
                    return ExitCode::FAILURE;
                }
            };
            // Manifesto **autocontido**: o pacote de stems sai do host com a
            // identidade da entrada e do modelo, para o app poder importá-lo e
            // **verificar** que os stems são daquela gravação e daquele modelo
            // (E-005: o caminho para quem não separa no aparelho).
            let hash_entrada = match mir_engine::hash::hash_arquivo(&caminho) {
                Ok(h) => h,
                Err(erro) => {
                    eprintln!("erro ao calcular o hash da entrada: {erro}");
                    return ExitCode::FAILURE;
                }
            };
            let hash_modelo = match mir_engine::hash::hash_arquivo(&model_path) {
                Ok(h) => h,
                Err(erro) => {
                    eprintln!("erro ao calcular o hash do modelo: {erro}");
                    return ExitCode::FAILURE;
                }
            };
            let manifesto = serde_json::json!({
                "schema_version": 1,
                "revisao": mir_engine::stems_onnx::REVISAO_PIPELINE,
                "hash_entrada": hash_entrada,
                "hash_modelo": hash_modelo,
                "separador": "htdemucs_6s",
            });
            if let Err(erro) = std::fs::write(
                tmp.join("manifest.json"),
                serde_json::to_string_pretty(&manifesto).unwrap_or_default(),
            ) {
                eprintln!("erro ao escrever o manifesto dos stems: {erro}");
                return ExitCode::FAILURE;
            }
            eprintln!(
                "stems ONNX: {} arquivo(s) escrito(s) em {:?}",
                stems.len(),
                tmp.to_string_lossy()
            );
            Some(tmp)
        } else {
            Some(std::path::PathBuf::from(v))
        }
    } else {
        None
    };

    let repertorio = match valor_de("--repertorio").as_deref() {
        None | Some("popular") => mir_engine::PerfilRepertorio::Popular,
        Some("classico") | Some("clássico") => mir_engine::PerfilRepertorio::Classico,
        Some(outro) => {
            eprintln!("erro: --repertorio desconhecido {outro:?} (use popular ou classico)");
            return ExitCode::FAILURE;
        }
    };
    let opts_analise = Opts {
        perfil_repertorio: repertorio,
        ..Opts::default()
    };
    let (relatorio, alinhadas) = mir_engine::analyze_com_letra(
        &audio,
        &opts_analise,
        letra.as_ref(),
        stems_dir.as_deref(),
        Some(&caminho),
    );
    if json {
        match relatorio.para_json() {
            Ok(texto) => println!("{texto}"),
            Err(erro) => {
                eprintln!("erro ao serializar: {erro}");
                return ExitCode::FAILURE;
            }
        }
    } else if chordpro {
        // Título das tags do arquivo, com fallback para nome do arquivo.
        let titulo_src = audio
            .metadados
            .get("title")
            .or_else(|| audio.metadados.get("Title"));
        let titulo = titulo_src.map_or_else(
            || {
                caminho.file_stem().map_or_else(
                    || "sem título".to_owned(),
                    |s| s.to_string_lossy().into_owned(),
                )
            },
            String::clone,
        );
        if alinhadas.is_empty() {
            print!("{}", relatorio.para_chordpro(&titulo));
            return ExitCode::SUCCESS;
        }
        let ficha = Ficha {
            titulo,
            origem: letra
                .as_ref()
                .map_or(Origem::DoUsuario { licenca: None }, |l| l.origem.clone()),
            fonograma,
            ano_corrente,
        };
        let musica = sheet::montar(&relatorio, &alinhadas, &ficha);
        print!("{}", notation_bundle::chordpro::write(&musica));
        eprintln!(
            "obra: {} · {} linha(s), confiança média {:.2}",
            ficha.origem.descricao(),
            alinhadas.len(),
            alinhadas.iter().map(|l| l.confianca).sum::<f32>() / alinhadas.len() as f32
        );
        eprintln!("escopo: {}", ficha.origem.escopo().nome());
        if let Err(motivo) = sheet::pode_publicar(&musica) {
            eprintln!("⚠ publicação bloqueada: {motivo}");
        }
    } else if musicxml || atex {
        let titulo_src = audio
            .metadados
            .get("title")
            .or_else(|| audio.metadados.get("Title"));
        let titulo = titulo_src.map_or_else(
            || {
                caminho.file_stem().map_or_else(
                    || "sem título".to_owned(),
                    |s| s.to_string_lossy().into_owned(),
                )
            },
            String::clone,
        );
        let transcricao = match mir_engine::notacao::transcrever(&relatorio, &titulo) {
            Ok(t) => t,
            Err(erro) => {
                eprintln!("erro na notação: {erro}");
                return ExitCode::FAILURE;
            }
        };
        let saida = if musicxml {
            notation_bundle::musicxml::write(&transcricao.partitura)
        } else {
            notation_bundle::atex::write(&transcricao.partitura)
        };
        match saida {
            Ok(texto) => {
                print!("{texto}");
                let notas: usize = transcricao
                    .partitura
                    .compassos
                    .iter()
                    .flat_map(|c| c.eventos.iter())
                    .map(|e| e.notas.len())
                    .sum();
                eprintln!(
                    "notação: {} compasso(s) de {}/{} · {} nota(s) · {} fora da afinação · {} fora da grade · {} cortada(s) no compasso",
                    transcricao.partitura.compassos.len(),
                    transcricao.partitura.compasso.0,
                    transcricao.partitura.compasso.1,
                    notas,
                    transcricao.notas_fora_da_afinacao,
                    transcricao.notas_fora_da_grade,
                    transcricao.notas_cortadas_no_compasso,
                );
            }
            Err(erro) => {
                eprintln!("erro ao escrever a notação: {erro}");
                return ExitCode::FAILURE;
            }
        }
    } else {
        print!("{}", relatorio.resumo());
        for linha in &alinhadas {
            println!(
                "  {:>6.1}s–{:>6.1}s  {:>3} {:<20} {:<34} {:>6.1} LUFS  conf {:.2}{}",
                linha.inicio_s,
                linha.fim_s,
                linha.trecho,
                linha.papel,
                linha.texto,
                linha.lufs_medio,
                linha.confianca,
                if linha.repetida { "  (repete)" } else { "" }
            );
        }
    }
    ExitCode::SUCCESS
}

/// Explica a fonte da letra pela ficha do hinário, quando o corpus não tem o hino.
///
/// É o caminho que evita o pior desfecho: dizer "não está no corpus" e deixar o
/// usuário sem saber se pode trazer a letra. A ficha responde — e quando o título
/// é ambíguo, ela nomeia as candidatas em vez de escolher uma.
fn explicar_letra_por_ficha(titulo: &str, ano_corrente: u16) -> ExitCode {
    let resposta = mir_engine::fichas::resposta_por_titulo(titulo, ano_corrente);
    match &resposta {
        mir_engine::fichas::RespostaLetra::SemFicha => eprintln!(
            "obra {titulo:?} não está no corpus nem nas fichas (veja --listar-hinos, \
             --listar-fichas). Se é domínio público, monte a ficha com --ficha."
        ),
        mir_engine::fichas::RespostaLetra::Livre { .. } => eprintln!(
            "obra {titulo:?} não tem letra no corpus — ficha do hinário: {}.\n\
             A letra desta versão é livre: traga o texto com --letra (a cifra vem do áudio).",
            resposta.resumo()
        ),
        _ => eprintln!(
            "obra {titulo:?} não tem letra no corpus — ficha do hinário: {}.\n\
             A letra é do usuário (--letra); a cifra continua vindo do áudio.",
            resposta.resumo()
        ),
    }
    ExitCode::FAILURE
}

/// Lê a transcrição da aderência.
///
/// Dois formatos, e os dois são declarados em voz alta no erro:
/// - o `.json` do `whisper-cli -ojf` — **tokens** com deslocamento; a palavra é
///   remontada pela convenção do espaço inicial (token que abre com espaço inicia
///   palavra nova), com o tempo da palavra indo do primeiro ao último token;
/// - arquivo colunar `palavra<TAB>início<TAB>fim` (segundos), uma palavra por
///   linha — é o formato que qualquer ASR consegue emitir, sem acoplar o motor ao
///   JSON de um decodificador específico.
fn ler_transcricao(caminho: &str) -> Result<Vec<PalavraAsr>, String> {
    let bruto = std::fs::read_to_string(caminho).map_err(|erro| erro.to_string())?;
    if !caminho.ends_with(".json") {
        let mut palavras = Vec::new();
        for (numero, linha) in bruto.lines().enumerate() {
            let linha = linha.trim();
            if linha.is_empty() || linha.starts_with('#') {
                continue;
            }
            let campos: Vec<&str> = linha.split('\t').collect();
            if campos.len() < 3 {
                return Err(format!(
                    "linha {}: use palavra<TAB>início<TAB>fim",
                    numero + 1
                ));
            }
            let inicio = campos[1]
                .parse::<f32>()
                .map_err(|_| format!("linha {}: início inválido {:?}", numero + 1, campos[1]))?;
            let fim = campos[2]
                .parse::<f32>()
                .map_err(|_| format!("linha {}: fim inválido {:?}", numero + 1, campos[2]))?;
            palavras.push(PalavraAsr {
                texto: campos[0].to_owned(),
                inicio_s: inicio,
                fim_s: fim,
            });
        }
        return Ok(palavras);
    }
    let json: serde_json::Value =
        serde_json::from_str(&bruto).map_err(|erro| format!("json inválido: {erro}"))?;
    let segmentos = json
        .get("transcription")
        .and_then(|t| t.as_array())
        .ok_or_else(|| "json sem `transcription` — é a saída do `whisper-cli -ojf`?".to_owned())?;
    let mut palavras: Vec<PalavraAsr> = Vec::new();
    for segmento in segmentos {
        let Some(tokens) = segmento.get("tokens").and_then(|t| t.as_array()) else {
            continue;
        };
        for token in tokens {
            let Some(texto) = token.get("text").and_then(|t| t.as_str()) else {
                continue;
            };
            if texto.is_empty() || texto.starts_with("<|") || texto.starts_with('[') {
                continue;
            }
            let (Some(inicio), Some(fim)) = (
                token
                    .pointer("/offsets/from")
                    .and_then(serde_json::Value::as_f64),
                token
                    .pointer("/offsets/to")
                    .and_then(serde_json::Value::as_f64),
            ) else {
                continue;
            };
            let (inicio, fim) = ((inicio / 1000.0) as f32, (fim / 1000.0) as f32);
            if texto.starts_with(' ') || palavras.is_empty() {
                palavras.push(PalavraAsr {
                    texto: texto.trim().to_owned(),
                    inicio_s: inicio,
                    fim_s: fim,
                });
            } else if let Some(ultima) = palavras.last_mut() {
                ultima.texto.push_str(texto);
                ultima.fim_s = fim;
            }
        }
    }
    Ok(palavras)
}

/// Imprime o dicionário de um acorde no formato que o músico lê: `x 3 2 0 1 0`,
/// a pestana e a nota de cada corda.
fn imprime_posicoes(desenhado: &mir_engine::shapes::AcordeDesenhado) {
    let notas: Vec<String> = desenhado
        .notas
        .iter()
        .map(|nota| format!("{}{}", nota.nota, nota.grau))
        .collect();
    println!("{} · {}", desenhado.acorde, notas.join(" "));
    if let Some(motivo) = &desenhado.motivo {
        println!("  abstenção: {motivo}");
        return;
    }
    for (i, posicao) in desenhado.posicoes.iter().enumerate() {
        let casas: Vec<String> = posicao
            .casas
            .iter()
            .map(|casa| casa.map_or_else(|| "x".to_owned(), |c| c.to_string()))
            .collect();
        let pestana = posicao.pestana.as_ref().map_or_else(String::new, |p| {
            format!(" · pestana {}/{}ª", p.da_corda + 1, p.casa)
        });
        println!(
            "  {}: {}{} · {} dedo(s)",
            i + 1,
            casas.join(" "),
            pestana,
            posicao.dedos
        );
    }
}

/// Diz se o argumento é o valor de uma bandeira (`--letra x`), não o arquivo.
fn eh_valor_de(args: &[String], valor: &str) -> bool {
    const VALORADAS: [&str; 16] = [
        "--letra",
        "--hino",
        "--licenca",
        "--gravacao",
        "--extraida-por",
        "--ficha",
        "--ficha-hino",
        "--relatorio-uso",
        "--stems",
        "--transcricao",
        "--posicoes",
        "--posicoes-afinacao",
        "--compasso-janela",
        "--passo",
        "--modelo",
        "--perfil",
    ];
    args.iter().enumerate().any(|(i, argumento)| {
        VALORADAS.contains(&argumento.as_str()) && i + 1 < args.len() && args[i + 1] == valor
    })
}
