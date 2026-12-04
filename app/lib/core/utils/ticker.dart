import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Emite cada 15 s. Los widgets que muestran cuentas atras o bloqueos por
/// hora hacen `ref.watch(tickProvider)` para reconstruirse solos; se detiene
/// cuando nadie lo escucha.
final tickProvider = StreamProvider.autoDispose<int>(
  (ref) => Stream<int>.periodic(const Duration(seconds: 15), (n) => n),
);
