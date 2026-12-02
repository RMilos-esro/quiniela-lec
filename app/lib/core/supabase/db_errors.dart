import 'package:supabase_flutter/supabase_flutter.dart';

/// Codigos de error (SQLSTATE) que lanzan las funciones y triggers de SQL
/// (13_functions_v2.sql). La app los compara en lugar de buscar texto dentro
/// del mensaje, que se puede reescribir sin avisar.
abstract final class DbError {
  static const predictionsClosed = 'LQ001';
  static const preseasonClosed = 'LQ002';
  static const tooManyAttempts = 'LQ004';
  static const limitReached = 'LQ005';
  static const insufficientPrivilege = '42501';
  static const uniqueViolation = '23505';
}

/// Mensaje para un error al unirse a una liga.
String joinErrorMessage(PostgrestException e) => switch (e.code) {
  DbError.tooManyAttempts => 'Demasiados intentos. Espera unos minutos.',
  _ => e.message,
};
