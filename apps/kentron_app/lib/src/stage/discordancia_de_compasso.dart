//! O aviso de que o **cartão** do compasso e a **grade rítmica** discordam.
//!
//! Só informa. Não escolhe entre as duas leituras e não muda nenhuma delas: o
//! experimento por compasso (ADR-0059, `docs/insights/2026-12-19-compasso-por-compasso-desenho.md`,
//! seção 11) mediu que nenhuma regra decide melhor que o cartão, e o dono
//! encerrou a frente com "apenas avise da discordância". A regra de família é a
//! mesma que as ferramentas de medição usam (`tools/medir_repertorio_compasso.py`).
import 'package:kentron_app/src/rust/bridge.dart';

/// A família métrica de uma leitura.
enum FamiliaDeCompasso { binario, ternario }

const Set<String> _ternarios = <String>{'3/4', '6/8', '12/8'};
const Set<String> _binarios = <String>{'2/4', '4/4'};

/// A família que o **cartão** lê, ou `null` quando ele não diz nada.
///
/// O nome sugerido e as alternativas (`3/4 · 6/8`) vêm primeiro; sem nenhum dos
/// dois, vale a contagem de batidas. Uma alternativa ternária basta para o
/// cartão ser ternário, como nas medições.
FamiliaDeCompasso? familiaDoCartao(CompassoResumo compasso) {
  final nome = compasso.nomeSugerido;
  if (_ternarios.contains(nome) ||
      compasso.alternativas.any(_ternarios.contains)) {
    return FamiliaDeCompasso.ternario;
  }
  if (_binarios.contains(nome)) return FamiliaDeCompasso.binario;
  if (compasso.batidas == 3) return FamiliaDeCompasso.ternario;
  if (compasso.batidas == 2 || compasso.batidas == 4) {
    return FamiliaDeCompasso.binario;
  }
  return null;
}

/// A família que a **grade** lê (`3` e `6` batidas = ternário; `2` e `4` =
/// binário), ou `null` sem grade ou com outro número de batidas.
FamiliaDeCompasso? familiaDaGrade(GradeRitmicaResumo? grade) {
  switch (grade?.batidasPorCompasso) {
    case 3:
    case 6:
      return FamiliaDeCompasso.ternario;
    case 2:
    case 4:
      return FamiliaDeCompasso.binario;
    default:
      return null;
  }
}

/// `true` só quando as **duas** leituras existem e são de famílias diferentes.
/// Sem uma delas, não há o que comparar e o aviso não aparece.
bool compassoDiscorda(CompassoResumo compasso, GradeRitmicaResumo? grade) {
  final a = familiaDoCartao(compasso);
  final b = familiaDaGrade(grade);
  return a != null && b != null && a != b;
}
