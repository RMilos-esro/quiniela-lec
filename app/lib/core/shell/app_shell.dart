import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/username_prompt.dart';

class ShellTab {
  const ShellTab(this.path, this.label, this.icon, this.selectedIcon);

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Navegacion principal: barra inferior en movil, barra lateral en pantallas anchas.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const tabs = [
    ShellTab('/', 'Inicio', Icons.home_outlined, Icons.home),
    ShellTab('/equipos', 'Equipos', Icons.groups_outlined, Icons.groups),
    ShellTab(
      '/quiniela',
      'Quiniela',
      Icons.edit_note_outlined,
      Icons.edit_note,
    ),
    ShellTab(
      '/ligas',
      'Ligas',
      Icons.emoji_events_outlined,
      Icons.emoji_events,
    ),
    ShellTab(
      '/ranking',
      'Ranking',
      Icons.leaderboard_outlined,
      Icons.leaderboard,
    ),
  ];

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) promptUsernameIfDefault(context, ref);
    });
  }

  void _onSelect(int index) {
    widget.shell.goBranch(
      index,
      initialLocation: index == widget.shell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final primary = Theme.of(context).colorScheme.primary;

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _onSelect,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final t in AppShell.tabs)
                  NavigationRailDestination(
                    icon: Icon(
                      t.icon,
                      color: t.path == '/quiniela' ? primary : null,
                    ),
                    selectedIcon: Icon(t.selectedIcon),
                    label: Text(t.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: shell),
          ],
        ),
      );
    }

    return Scaffold(
      body: shell,
      bottomNavigationBar: Stack(
        children: [
          NavigationBar(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: _onSelect,
            destinations: [
              for (final t in AppShell.tabs)
                NavigationDestination(
                  icon: Icon(
                    t.icon,
                    color: t.path == '/quiniela' ? primary : null,
                  ),
                  selectedIcon: Icon(t.selectedIcon),
                  label: t.label,
                ),
            ],
          ),
          // Línea turquesa sobre la pestaña activa (1/n del ancho).
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 3,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment(
                  -1 + 2 * shell.currentIndex / (AppShell.tabs.length - 1),
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / AppShell.tabs.length,
                  child: SizedBox(height: 3, child: ColoredBox(color: primary)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
