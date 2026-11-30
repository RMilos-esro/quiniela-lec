import 'package:flutter/material.dart';

/// Aviso de proyecto de aficionados. El primer parrafo es el texto que pide
/// la politica "Legal Jibber Jabber" de Riot Games (se deja en ingles tal cual).
class LegalNotice extends StatelessWidget {
  const LegalNotice({super.key});

  static const _riotNotice =
      'Quiniela LEC was created under Riot Games\' "Legal Jibber Jabber" '
      'policy using assets owned by Riot Games. Riot Games does not endorse '
      'or sponsor this project.';

  static const _es =
      'Proyecto de aficionados, gratuito y sin ánimo de lucro. No está '
      'respaldado ni patrocinado por Riot Games. Los logotipos y fotos de '
      'equipos y jugadores pertenecen a sus respectivos propietarios.';

  static const _privacy =
      'Guardamos tu correo y tu nombre de usuario (este último se ve en los '
      'rankings).';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      children: [
        Text(_riotNotice, textAlign: TextAlign.center, style: style),
        const SizedBox(height: 8),
        Text(_es, textAlign: TextAlign.center, style: style),
        const SizedBox(height: 8),
        Text(_privacy, textAlign: TextAlign.center, style: style),
      ],
    );
  }
}
