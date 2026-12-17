import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

/// Converte um inteiro do Dart para o tipo que a ponte FRB usa em `i64`/`u64`.
///
/// No nativo `PlatformInt64` é `int`; no web é `BigInt` (o JS não tem inteiro
/// de 64 bits). O app raciocina com `int` em milissegundos e gerações; a
/// conversão fica num lugar só, na fronteira com a ponte.
PlatformInt64 int64DaPonte(int valor) => PlatformInt64Util.from(valor);

/// Converte um `i64`/`u64` devolvido pela ponte para `int` (o BigInt do web
/// perde precisão acima de 2^53, que não ocorre em geração nem milissegundo).
int intDaPonte(PlatformInt64 valor) => valor.toInt();
