import 'package:flutter/material.dart';

import 'screens/glossary_screen.dart';
import 'screens/live_studio_screen.dart';
import 'screens/records_screen.dart';
import 'screens/settings_screen.dart';
import 'state/app_controller.dart';
import 'theme/thongam_tokens.dart';
import 'widgets/thongam_logo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ThongAmApp());
}

class ThongAmApp extends StatefulWidget {
  const ThongAmApp({super.key, this.controller});

  final ThongAmController? controller;

  @override
  State<ThongAmApp> createState() => _ThongAmAppState();
}

class _ThongAmAppState extends State<ThongAmApp> {
  late final ThongAmController _controller;
  late final bool _ownsController;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? ThongAmController();
    if (!_controller.isInitialized) {
      _controller.initialize();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Thông Âm — Phiên dịch Cuộc gọi & Livestream',
      debugShowCheckedModeBanner: false,
      theme: ThongAmTokens.lightTheme(),
      home: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (!_controller.isInitialized) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          final isDesktop = MediaQuery.of(context).size.width >= 760;
          final pages = [
            LiveStudioScreen(
              controller: _controller,
              onOpenSettings: () => setState(() => _tabIndex = 3),
            ),
            RecordsScreen(controller: _controller),
            GlossaryScreen(controller: _controller),
            SettingsScreen(controller: _controller),
          ];

          return Scaffold(
            appBar: _controller.isOverlayCompact
                ? null
                : AppBar(
                    titleSpacing: 16,
                    title: Row(
                      children: [
                        const ThongAmLogoMark(size: 32),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Thông Âm',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Nói Tiếng Việt · 24 ngôn ngữ (${_controller.capabilities.platformName})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: ThongAmTokens.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    bottom: const PreferredSize(
                      preferredSize: Size.fromHeight(1),
                      child: Divider(height: 1),
                    ),
                  ),
            body: isDesktop && !_controller.isOverlayCompact
                ? Row(
                    children: [
                      NavigationRail(
                        selectedIndex: _tabIndex,
                        extended: MediaQuery.of(context).size.width >= 1120,
                        backgroundColor: ThongAmTokens.surface,
                        onDestinationSelected: (i) => setState(() => _tabIndex = i),
                        destinations: const [
                          NavigationRailDestination(
                            icon: Icon(Icons.hearing_outlined),
                            selectedIcon: Icon(Icons.hearing_rounded),
                            label: Text('Phiên dịch'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.folder_copy_outlined),
                            selectedIcon: Icon(Icons.folder_copy_rounded),
                            label: Text('Biên bản'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.menu_book_outlined),
                            selectedIcon: Icon(Icons.menu_book_rounded),
                            label: Text('Từ điển'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.tune_outlined),
                            selectedIcon: Icon(Icons.tune_rounded),
                            label: Text('Cài đặt AI'),
                          ),
                        ],
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: pages[_tabIndex]),
                    ],
                  )
                : pages[_tabIndex],
            bottomNavigationBar: isDesktop || _controller.isOverlayCompact
                ? null
                : NavigationBar(
                    selectedIndex: _tabIndex,
                    backgroundColor: ThongAmTokens.surface,
                    onDestinationSelected: (i) => setState(() => _tabIndex = i),
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.hearing_outlined),
                        selectedIcon: Icon(Icons.hearing_rounded),
                        label: 'Phiên dịch',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.folder_copy_outlined),
                        selectedIcon: Icon(Icons.folder_copy_rounded),
                        label: 'Biên bản',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.menu_book_outlined),
                        selectedIcon: Icon(Icons.menu_book_rounded),
                        label: 'Từ điển',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.tune_outlined),
                        selectedIcon: Icon(Icons.tune_rounded),
                        label: 'Cài đặt AI',
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}
