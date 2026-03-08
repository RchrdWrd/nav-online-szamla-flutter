import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/nav_config.dart';
import 'create_invoice_screen.dart';
import 'invoices_list_screen.dart';
import 'settings_screen.dart';

class AppScaffold extends StatefulWidget {
  const AppScaffold({super.key});

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  int _selectedIndex = 0;
  bool _testMode = true;

  @override
  void initState() {
    super.initState();
    _loadTestMode();
  }

  Future<void> _loadTestMode() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _testMode = prefs.getBool(NavConfig.prefTestMode) ?? true);
    }
  }

  static List<_NavItem> get _navItems => [
        _NavItem(Icons.call_made_rounded, 'Kimenő számlák'),
        _NavItem(Icons.call_received_rounded, 'Bejövő számlák'),
        _NavItem(Icons.add_circle_rounded, 'Új számla'),
        _NavItem(Icons.settings_rounded, 'Beállítások'),
      ];

  Widget _buildScreen(int index, bool embedded) {
    switch (index) {
      case 0:
        return OutboundInvoicesScreen(embedded: embedded);
      case 1:
        return IncomingInvoicesScreen(embedded: embedded);
      case 2:
        return CreateInvoiceScreen(embedded: embedded);
      case 3:
        return SettingsScreen(
          embedded: embedded,
          onTestModeChanged: (v) => setState(() => _testMode = v),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final wide = mq.size.width >= 600;
    final extended = mq.size.width > 900;
    final items = _navItems;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: wide
          ? null
          : AppBar(title: Text(items[_selectedIndex].label)),
      body: Row(
        children: [
          if (wide)
            _CustomRail(
              items: items,
              selectedIndex: _selectedIndex,
              extended: extended,
              testMode: _testMode,
              colorScheme: cs,
              onTap: (i) => setState(() => _selectedIndex = i),
            ),
          if (wide) const VerticalDivider(thickness: 1, width: 1),
          Expanded(
            child: _buildScreen(_selectedIndex, !wide),
          ),
        ],
      ),
      drawer: wide
          ? null
          : Drawer(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  DrawerHeader(
                    decoration: BoxDecoration(color: cs.primaryContainer),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('Számlázó', style: theme.textTheme.headlineSmall?.copyWith(color: cs.onPrimaryContainer)),
                        const SizedBox(height: 4),
                        _modeBadge(cs),
                      ],
                    ),
                  ),
                  ...items.asMap().entries.map(
                    (e) => ListTile(
                      leading: Icon(e.value.icon),
                      title: Text(e.value.label),
                      selected: _selectedIndex == e.key,
                      onTap: () {
                        setState(() => _selectedIndex = e.key);
                        Navigator.pop(context);
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _modeBadge(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: _testMode ? Colors.orange.shade100 : Colors.green.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        _testMode ? 'TESZT' : 'ÉLŐ',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: _testMode ? Colors.orange.shade900 : Colors.green.shade900,
        ),
      ),
    );
  }
}

class _CustomRail extends StatelessWidget {
  const _CustomRail({
    required this.items,
    required this.selectedIndex,
    required this.extended,
    required this.testMode,
    required this.colorScheme,
    required this.onTap,
  });

  final List<_NavItem> items;
  final int selectedIndex;
  final bool extended;
  final bool testMode;
  final ColorScheme colorScheme;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final cs = colorScheme;

    return Container(
      width: extended ? 200 : 72,
      color: cs.surfaceContainerLow,
      child: Column(
        children: [
          const SizedBox(height: 16),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(horizontal: extended ? 16 : 8, vertical: 8),
            child: extended
                ? Row(children: [
                    Icon(Icons.receipt_long_rounded, size: 28, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Számlázó',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: cs.onSurface),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ])
                : Icon(Icons.receipt_long_rounded, size: 28, color: cs.primary),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildModeBadge(extended),
          ),
          const Divider(height: 1, indent: 12, endIndent: 12),
          const SizedBox(height: 8),
          ...items.asMap().entries.map((e) => _buildItem(e.key, e.value, extended)),
          const Spacer(),
          const Divider(height: 1, indent: 12, endIndent: 12),
          const SizedBox(height: 12),
          Text('v1.0.0', style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant.withValues(alpha: 0.5))),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildModeBadge(bool ext) {
    final bg = testMode ? Colors.orange.shade100 : Colors.green.shade100;
    final fg = testMode ? Colors.orange.shade800 : Colors.green.shade800;
    final label = testMode ? 'TESZT' : 'ÉLŐ';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: fg)),
    );
  }

  Widget _buildItem(int index, _NavItem item, bool ext) {
    final selected = index == selectedIndex;
    final cs = colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ext ? 12 : 100),
          onTap: () => onTap(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: ext
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
                : const EdgeInsets.all(12),
            decoration: ext
                ? BoxDecoration(
                    color: selected ? cs.primaryContainer : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: ext
                ? Row(children: [
                    _iconCircle(item.icon, selected, cs),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                          color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ])
                : Center(child: _iconCircle(item.icon, selected, cs)),
          ),
        ),
      ),
    );
  }

  Widget _iconCircle(IconData icon, bool selected, ColorScheme cs) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? cs.primary : Colors.transparent,
      ),
      child: Icon(
        icon,
        size: 20,
        color: selected ? cs.onPrimary : cs.onSurfaceVariant,
      ),
    );
  }
}

class _NavItem {
  _NavItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

class OutboundInvoicesScreen extends StatelessWidget {
  const OutboundInvoicesScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return InvoicesListScreen(direction: 'OUTBOUND', title: 'Kimenő számlák', embedded: embedded);
  }
}

class IncomingInvoicesScreen extends StatelessWidget {
  const IncomingInvoicesScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return InvoicesListScreen(direction: 'INBOUND', title: 'Bejövő számlák', embedded: embedded);
  }
}
