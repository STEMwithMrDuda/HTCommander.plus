import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Compact bottom navigation that keeps every tab available through horizontal
/// scrolling instead of hiding overflow tabs behind a menu.
class CompactTabBar extends StatefulWidget {
  const CompactTabBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.moreLabel,
    required this.showNames,
    required this.onContextMenu,
    required this.keyboardVisible,
    required this.sizeScale,
    required this.onSettings,
  });

  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  // Retained for call-site compatibility; overflow is now handled by scrolling.
  final String moreLabel;
  final bool showNames;
  final void Function(int index, Offset position) onContextMenu;
  final bool keyboardVisible;
  final double sizeScale;
  final VoidCallback onSettings;

  @override
  State<CompactTabBar> createState() => _CompactTabBarState();
}

class _CompactTabBarState extends State<CompactTabBar> {
  final ScrollController _scrollController = ScrollController();
  late List<GlobalKey> _itemKeys;

  double get _itemWidth => (widget.showNames ? 72.0 : 56.0) * widget.sizeScale;

  @override
  void initState() {
    super.initState();
    _itemKeys = List.generate(widget.destinations.length, (_) => GlobalKey());
    _scheduleSelectedTabIntoView();
  }

  @override
  void didUpdateWidget(covariant CompactTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinations.length != widget.destinations.length) {
      _itemKeys = List.generate(widget.destinations.length, (_) => GlobalKey());
    }
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.destinations.length != widget.destinations.length) {
      _scheduleSelectedTabIntoView();
    }
  }

  void _scheduleSelectedTabIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          widget.selectedIndex < 0 ||
          widget.selectedIndex >= _itemKeys.length) {
        return;
      }
      final context = _itemKeys[widget.selectedIndex].currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
          alignment: 0.5,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.keyboardVisible) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final systemIconBrightness = Theme.of(context).brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: scheme.surface,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness: systemIconBrightness,
      ),
      child: Material(
        color: scheme.surface,
        child: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: SizedBox(
            height: (widget.showNames ? 64.0 : 48.0) * widget.sizeScale,
            child: Row(
              children: [
                Expanded(
                  child: ListView.builder(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              itemCount: widget.destinations.length,
              itemExtent: _itemWidth,
              itemBuilder: (context, index) {
                final destination = widget.destinations[index];
                final selected = widget.selectedIndex == index;
                return KeyedSubtree(
                  key: _itemKeys[index],
                  child: Semantics(
                    selected: selected,
                    button: true,
                    label: destination.label,
                    child: Tooltip(
                      message: destination.label,
                      excludeFromSemantics: true,
                      child: GestureDetector(
                        onSecondaryTapUp: (details) => widget.onContextMenu(
                          index,
                          details.globalPosition,
                        ),
                        onLongPressStart: (details) => widget.onContextMenu(
                          index,
                          details.globalPosition,
                        ),
                        child: InkWell(
                          onTap: () => widget.onSelected(index),
                          child: Ink(
                            color: selected ? scheme.secondaryContainer : null,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: 4 * widget.sizeScale,
                                horizontal: 3 * widget.sizeScale,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 32 * widget.sizeScale,
                                    height: 32 * widget.sizeScale,
                                    child: FittedBox(
                                      fit: BoxFit.contain,
                                      child: selected
                                          ? destination.selectedIcon ??
                                              destination.icon
                                          : destination.icon,
                                    ),
                                  ),
                                  if (widget.showNames) ...[
                                    SizedBox(height: 2 * widget.sizeScale),
                                    Text(
                                      destination.label,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10 * widget.sizeScale,
                                        color: selected
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
                  },
                  ),
                ),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: widget.onSettings,
                  icon: const Icon(Icons.settings_outlined),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(width: 44),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}
