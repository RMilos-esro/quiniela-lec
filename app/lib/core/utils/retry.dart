import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/teams/teams_data.dart';

/// Reintento de una carga fallida.
///
/// Casi todo (plantillas, series, rankings, pretemporada...) depende de
/// [currentSplitProvider]. Invalidar solo el proveedor "de arriba" no sirve si
/// el fallo estaba en el split: se releeria el mismo future ya fallido.
/// Invalidar el split recalcula en cascada todo lo que depende de el.
void retryFromSplit(WidgetRef ref) => ref.invalidate(currentSplitProvider);
