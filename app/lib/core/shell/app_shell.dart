import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ShellTab {
  const ShellTab(this.path, this.label, this.icon, this.selectedIcon);

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Navegacion principal: barra inferior en movil, barra lateral en pantallas anchas.
class AppShell extends StatelessWidget {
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

  void _onSelect(int index) {
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _onSelect,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final t in tabs)
                  NavigationRailDestination(
                    icon: Icon(t.icon),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _onSelect,
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: Icon(t.icon),
              selectedIcon: Icon(t.selectedIcon),
              label: t.label,
            ),
        ],
      ),
    );
  }
}
