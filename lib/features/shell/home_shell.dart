import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/quantum_logo.dart';

class _Tab {
  const _Tab({
    required this.id,
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.path,
  });

  final int id;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String path;
}

class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.child});

  final Widget child;

  static const List<_Tab> _tabs = [
    _Tab(
      id: 0,
      label: 'Inicio',
      icon: Icons.space_dashboard_outlined,
      activeIcon: Icons.space_dashboard,
      path: '/',
    ),
    _Tab(
      id: 1,
      label: 'Firmar',
      icon: Icons.draw_outlined,
      activeIcon: Icons.draw,
      path: '/sign',
    ),
    _Tab(
      id: 2,
      label: 'Documentos',
      icon: Icons.folder_outlined,
      activeIcon: Icons.folder,
      path: '/documents',
    ),
    _Tab(
      id: 3,
      label: 'Perfil',
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      path: '/profile',
    ),
  ];

  int _selectedTab(BuildContext context, GoRouterState state) {
    final location = state.matchedLocation;
    if (location.startsWith('/documents')) return 2;
    if (location.startsWith('/sign')) return 1;
    if (location.startsWith('/profile')) return 3;
    return 0;
  }

  void _navigate(BuildContext context, int index) {
    final nav = GoRouter.of(context);
    final current = nav.routerDelegate.currentConfiguration.uri.toString();
    if (_tabs[index].path == '/' && current == '/') return;
    if (_tabs[index].path != '/' && current == _tabs[index].path) return;
    nav.go(_tabs[index].path);
  }

  @override
  Widget build(BuildContext context) {
    final state = GoRouterState.of(context);
    final selected = _selectedTab(context, state);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 860;
        if (isWide) {
          return _WideShell(
            selected: selected,
            onNavigate: (i) => _navigate(context, i),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: child,
              ),
            ),
          );
        }
        return Scaffold(
          body: child,
          bottomNavigationBar: NavigationBar(
            selectedIndex: selected,
            onDestinationSelected: (i) => _navigate(context, i),
            destinations: [
              for (final tab in _tabs)
                NavigationDestination(
                  icon: Icon(tab.icon),
                  selectedIcon: Icon(tab.activeIcon),
                  label: tab.label,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _WideShell extends StatelessWidget {
  const _WideShell({
    required this.selected,
    required this.onNavigate,
    required this.child,
  });

  final int selected;
  final ValueChanged<int> onNavigate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 240,
            decoration: BoxDecoration(
              color: isDark ? AppTheme.surfaceDark : Colors.white,
              border: Border(
                right: BorderSide(
                  color: isDark ? Colors.white10 : const Color(0xFFE4E8F2),
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 20, 20, 24),
                    child: BrandRow(),
                  ),
                  const SizedBox(height: 8),
                  for (final tab in HomeShell._tabs)
                    _RailItem(
                      tab: tab,
                      selected: tab.id == selected,
                      onTap: () => onNavigate(tab.id),
                    ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppTheme.seed,
                            Color(0xFF4361FF),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.science, color: Colors.white),
                          const SizedBox(height: 8),
                          Text(
                            'Criptografía post-cuántica NIST',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'ML-DSA · SLH-DSA · ML-KEM',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: SafeArea(child: child)),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final _Tab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(
                  selected ? tab.activeIcon : tab.icon,
                  size: 21,
                  color: selected
                      ? scheme.primary
                      : scheme.onSurface.withValues(alpha: 0.55),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tab.label,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? scheme.primary
                          : scheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
