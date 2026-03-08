import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/nav_config.dart';
import '../models/invoice_digest.dart';
import '../services/invoice_pdf_builder.dart';
import '../services/nav_api_service.dart';
import '../widgets/invoice_detail_sheet.dart';

class InvoicesListScreen extends StatefulWidget {
  const InvoicesListScreen({
    super.key,
    required this.direction,
    required this.title,
    this.embedded = false,
  });

  final String direction;
  final String title;
  final bool embedded;

  @override
  State<InvoicesListScreen> createState() => _InvoicesListScreenState();
}

class _InvoicesListScreenState extends State<InvoicesListScreen> {
  bool _isTestMode(SharedPreferences prefs) => prefs.getBool(NavConfig.prefTestMode) ?? true;

  List<InvoiceDigest> _digests = [];
  bool _loading = false;
  String? _error;
  int _currentPage = 1;
  int _availablePage = 0;

  late DateTime _dateFrom;
  late DateTime _dateTo;

  bool _selectionMode = false;
  final Set<int> _selectedIndices = {};
  bool _bulkExporting = false;

  @override
  void initState() {
    super.initState();
    _dateFrom = DateTime.now().subtract(const Duration(days: 30));
    _dateTo = DateTime.now();
    _loadInvoices();
  }

  Future<void> _loadInvoices() async {
    final prefs = await SharedPreferences.getInstance();
    final test = _isTestMode(prefs);
    final login = prefs.getString(NavConfig.prefLogin(test));
    final password = prefs.getString(NavConfig.prefPassword(test));
    final taxNumber = prefs.getString(NavConfig.prefTaxNumber(test));
    final signingKey = prefs.getString(NavConfig.prefSigningKey(test));
    final exchangeKey = prefs.getString(NavConfig.prefExchangeKey(test));

    if (login == null ||
        password == null ||
        taxNumber == null ||
        signingKey == null ||
        exchangeKey == null) {
      setState(() {
        _error = 'Töltse ki a Beállításokban a technikai felhasználó adatait.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = NavApiService(
        baseUrl: NavConfig.baseUrl(test),
        login: login.trim(),
        password: password,
        taxNumber: taxNumber.trim(),
        signingKey: signingKey.trim(),
        exchangeKey: exchangeKey.trim(),
      );

      final response = await api.queryInvoiceDigest(
        invoiceDirection: widget.direction,
        page: _currentPage,
        dateFrom: _dateFrom,
        dateTo: _dateTo,
      );

      if (mounted) {
        setState(() {
          _loading = false;
          if (response.success) {
            _digests = response.digests;
            _currentPage = response.currentPage;
            _availablePage = response.availablePage;
            _selectedIndices.clear();
          } else {
            _error = response.errorMessage;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Hiba: $e';
        });
      }
    }
  }

  void _toggleSelection(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
        if (_selectedIndices.isEmpty) _selectionMode = false;
      } else {
        _selectedIndices.add(index);
      }
    });
  }

  void _selectAll() {
    setState(() {
      if (_selectedIndices.length == _digests.length) {
        _selectedIndices.clear();
        _selectionMode = false;
      } else {
        _selectedIndices.addAll(List.generate(_digests.length, (i) => i));
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIndices.clear();
    });
  }

  Future<void> _exportSelected() async {
    if (_selectedIndices.isEmpty) return;

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Számlák mentése (${_selectedIndices.length} db)',
      fileName: 'szamlak_${DateTime.now().millisecondsSinceEpoch}.pdf',
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (path == null) return;

    setState(() => _bulkExporting = true);
    try {
      final selected = _selectedIndices.map((i) => _digests[i]).toList();
      final pdfBytes = await InvoicePdfBuilder.buildBulkInvoices(selected, widget.direction);
      await File(path).writeAsBytes(pdfBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${selected.length} számla mentve: ${path.split('/').last}')),
        );
      }
    } finally {
      if (mounted) setState(() => _bulkExporting = false);
    }
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _dateFrom, end: _dateTo),
      locale: const Locale('hu'),
      helpText: 'Időszak kiválasztása',
      cancelText: 'Mégse',
      confirmText: 'Alkalmaz',
      fieldStartHintText: 'Kezdő dátum',
      fieldEndHintText: 'Záró dátum',
    );
    if (picked != null) {
      setState(() {
        _dateFrom = picked.start;
        _dateTo = picked.end;
        _currentPage = 1;
      });
      _loadInvoices();
    }
  }

  void _goToPage(int page) {
    if (page < 1 || page > _availablePage || page == _currentPage) return;
    setState(() => _currentPage = page);
    _loadInvoices();
  }

  @override
  Widget build(BuildContext context) {
    if (_selectionMode) {
      return _buildSelectionScaffold();
    }

    final content = _buildBody();
    if (widget.embedded) return content;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _loadInvoices,
            tooltip: 'Frissítés',
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildSelectionScaffold() {
    final content = _buildBody();
    final bar = AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        onPressed: _exitSelectionMode,
      ),
      title: Text('${_selectedIndices.length} kiválasztva'),
      actions: [
        IconButton(
          onPressed: _selectAll,
          icon: Icon(
            _selectedIndices.length == _digests.length
                ? Icons.deselect
                : Icons.select_all,
          ),
          tooltip: _selectedIndices.length == _digests.length
              ? 'Kijelölés törlése'
              : 'Összes kijelölése',
        ),
        if (_bulkExporting)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          IconButton(
            onPressed: _selectedIndices.isEmpty ? null : _exportSelected,
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Kijelöltek exportálása PDF-be',
          ),
      ],
    );

    if (widget.embedded) {
      return Column(children: [bar, Expanded(child: content)]);
    }
    return Scaffold(appBar: bar, body: content);
  }

  Widget _buildBody() {
    if (_loading && _digests.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.red.shade700),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _loadInvoices,
                icon: const Icon(Icons.refresh),
                label: const Text('Újrapróbálás'),
              ),
            ],
          ),
        ),
      );
    }

    if (_digests.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Nincs számla a megadott időszakban',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 4),
            Text(
              '${_fmtDate(_dateFrom)} – ${_fmtDate(_dateTo)}',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Text(
              'A megszakított (elutasított) számlák\nnem jelennek meg a listában.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadInvoices,
              icon: const Icon(Icons.refresh),
              label: const Text('Frissítés'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _pickDateRange,
              icon: const Icon(Icons.date_range, size: 18),
              label: const Text('Időszak módosítása'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        _buildToolbar(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => _loadInvoices(),
            child: ListView.builder(
              itemCount: _digests.length,
              itemBuilder: (context, index) => _buildInvoiceCard(index),
            ),
          ),
        ),
        if (_availablePage > 1) _buildPagination(),
      ],
    );
  }

  Widget _buildToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Row(
        children: [
          InkWell(
            onTap: _pickDateRange,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.date_range, size: 16, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    '${_fmtDate(_dateFrom)} – ${_fmtDate(_dateTo)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          if (_digests.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.checklist, size: 20),
              onPressed: () => setState(() => _selectionMode = true),
              tooltip: 'Kijelölés mód',
              visualDensity: VisualDensity.compact,
            ),
          if (widget.embedded)
            IconButton(
              icon: const Icon(Icons.refresh, size: 20),
              onPressed: _loading ? null : _loadInvoices,
              tooltip: 'Frissítés',
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  Widget _buildInvoiceCard(int index) {
    final digest = _digests[index];
    final isOutbound = widget.direction == 'OUTBOUND';
    final otherParty = isOutbound
        ? (digest.customerName ?? digest.customerTaxNumber ?? '–')
        : digest.supplierName;
    final net = digest.invoiceNetAmountHUF ?? digest.invoiceNetAmount ?? 0.0;
    final vat = digest.invoiceVatAmountHUF ?? digest.invoiceVatAmount ?? 0.0;
    final gross = net + vat;
    final isSelected = _selectedIndices.contains(index);

    final opColor = switch (digest.invoiceOperation) {
      'STORNO' => Colors.red,
      'MODIFY' => Colors.orange,
      _ => Theme.of(context).colorScheme.primary,
    };

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      color: isSelected ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _selectionMode
            ? () => _toggleSelection(index)
            : () => InvoiceDetailSheet.show(
                  context,
                  digest: digest,
                  direction: widget.direction,
                ),
        onLongPress: _selectionMode
            ? null
            : () {
                setState(() => _selectionMode = true);
                _toggleSelection(index);
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              if (_selectionMode) ...[
                Checkbox(
                  value: isSelected,
                  onChanged: (_) => _toggleSelection(index),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                const SizedBox(width: 8),
              ],
              Container(
                width: 4,
                height: 40,
                decoration: BoxDecoration(
                  color: opColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      digest.invoiceNumber,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$otherParty  ·  ${_fmtDate(digest.invoiceIssueDate)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${_fmtMoney(gross)} Ft',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Text(
                    'nettó ${_fmtMoney(net)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ],
              ),
              if (!_selectionMode) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPagination() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: _currentPage > 1 && !_loading ? () => _goToPage(1) : null,
            icon: const Icon(Icons.first_page),
            tooltip: 'Első oldal',
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: _currentPage > 1 && !_loading ? () => _goToPage(_currentPage - 1) : null,
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Előző oldal',
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 8),
          ..._buildPageButtons(),
          const SizedBox(width: 8),
          IconButton(
            onPressed: _currentPage < _availablePage && !_loading
                ? () => _goToPage(_currentPage + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Következő oldal',
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: _currentPage < _availablePage && !_loading
                ? () => _goToPage(_availablePage)
                : null,
            icon: const Icon(Icons.last_page),
            tooltip: 'Utolsó oldal',
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPageButtons() {
    if (_availablePage <= 5) {
      return List.generate(
        _availablePage,
        (i) => _pageButton(i + 1),
      );
    }

    final pages = <int>{};
    pages.add(1);
    pages.add(_availablePage);
    for (var i = _currentPage - 1; i <= _currentPage + 1; i++) {
      if (i >= 1 && i <= _availablePage) pages.add(i);
    }
    final sorted = pages.toList()..sort();

    final widgets = <Widget>[];
    for (var i = 0; i < sorted.length; i++) {
      if (i > 0 && sorted[i] - sorted[i - 1] > 1) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text('…', style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ),
        );
      }
      widgets.add(_pageButton(sorted[i]));
    }
    return widgets;
  }

  Widget _pageButton(int page) {
    final isCurrent = page == _currentPage;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: SizedBox(
        width: 32,
        height: 32,
        child: Material(
          color: isCurrent ? cs.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            onTap: isCurrent || _loading ? null : () => _goToPage(page),
            borderRadius: BorderRadius.circular(6),
            child: Center(
              child: Text(
                '$page',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w400,
                  color: isCurrent ? cs.onPrimary : cs.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}.';

  String _fmtMoney(double v) {
    final s = v.toStringAsFixed(0);
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0 && s[i] != '-') buf.write(' ');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}
