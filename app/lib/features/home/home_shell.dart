import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';
import '../common/gild.dart';
import '../flashcards/flashcards_home_screen.dart';
import '../library/library_screen.dart';

/// The home screens.
enum HomeTab { stories, flashcards }

/// The home tab being shown. Screens pushed over the shell set it to go back to a tab: the end of a
/// flashcard session's "Back to reading" pops to the shell and sets [HomeTab.stories].
final homeTab = ValueNotifier<HomeTab>(HomeTab.stories);

/// Reading and Flashcards, switched by a tab bar at the bottom. The bar shows only here: reading, a
/// quiz and a card session are pushed over the shell, so they cover it.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    this.stories = const LibraryScreen(),
    this.flashcards = const FlashcardsHomeScreen(),
  });

  /// The tabs' screens. Tests pass stand-ins.
  final Widget stories, flashcards;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  /// Flashcards is built the first time it's opened, then kept, so the library starts no card work.
  bool _cardsBuilt = false;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<HomeTab>(
        valueListenable: homeTab,
        builder: (context, tab, _) {
          if (tab == HomeTab.flashcards) _cardsBuilt = true;
          return Scaffold(
            body: IndexedStack(index: tab.index, children: [
              widget.stories,
              _cardsBuilt ? widget.flashcards : const SizedBox.shrink(),
            ]),
            bottomNavigationBar: DongpoTabBar(
              current: tab,
              onSelect: (t) => homeTab.value = t,
            ),
          );
        },
      );
}

/// The bottom bar: two tabs, a short gold-leaf bar over the current one. Square, flat, on [DongpoColors.bar].
class DongpoTabBar extends StatelessWidget {
  const DongpoTabBar({super.key, required this.current, required this.onSelect});
  final HomeTab current;
  final ValueChanged<HomeTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final label = Theme.of(context).textTheme.labelMedium;
    Widget item(HomeTab tab, IconData icon, String text) {
      final on = tab == current;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          label: '$text tab',
          excludeSemantics: true,
          onTap: () => onSelect(tab),
          child: InkWell(
            key: ValueKey('tab-${tab.name}'),
            onTap: () => onSelect(tab),
            child: Stack(children: [
              if (on)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: FractionallySizedBox(
                      widthFactor: .4, child: GoldLeaf(key: ValueKey('tab-marker'), height: Sizes.gildTop)),
                ),
              Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, color: on ? c.ink : c.inkMuted),
                  const SizedBox(height: Space.x0_5),
                  Text(text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: label?.copyWith(
                          color: on ? c.ink : c.inkMuted, fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return Material(
      color: c.bar,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: Sizes.tabBar,
          child: Row(children: [
            item(HomeTab.stories, Icons.menu_book_outlined, 'Reading'),
            item(HomeTab.flashcards, Icons.style_outlined, 'Flashcards'),
          ]),
        ),
      ),
    );
  }
}
