import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/widgets/hud.dart';
import '../../core/widgets/legal_notice.dart';
import 'auth_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.next});

  /// Ruta a la que volver tras el login (por ejemplo, una invitacion a liga).
  final String? next;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const _genericError =
      'No se pudo abrir el inicio de sesión con Google.';

  bool _loading = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final launched = await signInWithGoogle(next: widget.next);
      if (!launched && mounted) {
        setState(() => _error = _genericError);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? _genericError);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.primary.withValues(alpha: 0.28),
              scheme.surface,
              const Color(0xFF7B3FE4).withValues(alpha: 0.22),
            ],
            stops: const [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const ScreenHeadline(
                            kicker: 'LEC · $kSeasonLabel',
                            title: 'Quiniela',
                          ),
                          Text(
                            'Predice. Compite. Presume.',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (widget.next != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              'Inicia sesión para unirte a la liga a la que '
                              'te han invitado.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                          const SizedBox(height: 32),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _loading ? null : _signIn,
                              icon: _loading
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.login),
                              label: Text(
                                _loading
                                    ? 'Conectando...'
                                    : 'Continuar con Google',
                              ),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: TextStyle(color: scheme.error),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: LegalNotice(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
