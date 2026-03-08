import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../models/invoice_digest.dart';
import '../services/invoice_pdf_builder.dart';

class InvoiceDetailSheet extends StatelessWidget {
  const InvoiceDetailSheet({
    super.key,
    required this.digest,
    required this.direction,
  });

  final InvoiceDigest digest;
  final String direction;

  static Future<void> show(
    BuildContext context, {
    required InvoiceDigest digest,
    required String direction,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => InvoiceDetailSheet(digest: digest, direction: direction),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isOutbound = direction == 'OUTBOUND';
    final net = digest.invoiceNetAmountHUF ?? digest.invoiceNetAmount ?? 0.0;
    final vat = digest.invoiceVatAmountHUF ?? digest.invoiceVatAmount ?? 0.0;
    final gross = net + vat;
    final curr = digest.currency ?? 'HUF';

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Column(
        children: [
          _handle(context),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                _headerSection(theme, cs, isOutbound),
                const SizedBox(height: 20),
                _partiesSection(theme, cs, isOutbound),
                const SizedBox(height: 20),
                _datesSection(theme),
                const SizedBox(height: 20),
                _amountsSection(theme, cs, net, vat, gross, curr),
                if (digest.paymentMethod != null || digest.paymentDate != null) ...[
                  const SizedBox(height: 16),
                  _paymentSection(theme, cs),
                ],
                const SizedBox(height: 24),
                _exportButton(context),
                const SizedBox(height: 12),
                _metaSection(theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _handle(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _headerSection(ThemeData theme, ColorScheme cs, bool isOutbound) {
    final opColor = switch (digest.invoiceOperation) {
      'STORNO' => Colors.red,
      'MODIFY' => Colors.orange,
      _ => cs.primary,
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('SZÁMLA', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                digest.invoiceNumber,
                style: theme.textTheme.titleMedium?.copyWith(color: cs.primary),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Chip(
              label: Text(
                isOutbound ? 'Kimenő' : 'Bejövő',
                style: TextStyle(fontSize: 11, color: cs.onSecondaryContainer),
              ),
              backgroundColor: cs.secondaryContainer,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(height: 4),
            Chip(
              label: Text(
                _operationLabel(digest.invoiceOperation),
                style: TextStyle(fontSize: 11, color: opColor),
              ),
              side: BorderSide(color: opColor.withValues(alpha: 0.4)),
              backgroundColor: opColor.withValues(alpha: 0.08),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ],
    );
  }

  Widget _partiesSection(ThemeData theme, ColorScheme cs, bool isOutbound) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _partyCard(
            theme,
            cs,
            icon: Icons.store,
            title: 'Eladó',
            name: digest.supplierName,
            taxNumber: digest.supplierTaxNumber,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _partyCard(
            theme,
            cs,
            icon: Icons.person,
            title: 'Vevő',
            name: digest.customerName ?? '–',
            taxNumber: digest.customerTaxNumber,
          ),
        ),
      ],
    );
  }

  Widget _partyCard(
    ThemeData theme,
    ColorScheme cs, {
    required IconData icon,
    required String title,
    required String name,
    String? taxNumber,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: cs.outline),
              const SizedBox(width: 6),
              Text(title, style: theme.textTheme.labelSmall?.copyWith(color: cs.outline)),
            ],
          ),
          const SizedBox(height: 8),
          Text(name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          if (taxNumber != null && taxNumber.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(taxNumber, style: theme.textTheme.bodySmall?.copyWith(color: cs.outline)),
          ],
        ],
      ),
    );
  }

  Widget _datesSection(ThemeData theme) {
    return Wrap(
      spacing: 24,
      runSpacing: 8,
      children: [
        _dateChip(theme, 'Kiállítva', digest.invoiceIssueDate),
        if (digest.invoiceDeliveryDate != null) _dateChip(theme, 'Teljesítés', digest.invoiceDeliveryDate!),
      ],
    );
  }

  Widget _dateChip(ThemeData theme, String label, DateTime date) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.calendar_today, size: 14, color: theme.colorScheme.outline),
        const SizedBox(width: 6),
        Text(
          '$label: ${_fmtDate(date)}',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _amountsSection(
    ThemeData theme,
    ColorScheme cs,
    double net,
    double vat,
    double gross,
    String currency,
  ) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        children: [
          _amountRow(theme, 'Nettó', net, currency, false),
          Divider(height: 0, color: cs.outlineVariant),
          _amountRow(theme, 'ÁFA', vat, currency, false),
          Divider(height: 0, color: cs.outline),
          Container(
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.3),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(11)),
            ),
            child: _amountRow(theme, 'Bruttó', gross, currency, true),
          ),
        ],
      ),
    );
  }

  Widget _amountRow(ThemeData theme, String label, double amount, String currency, bool bold) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: bold ? theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700) : theme.textTheme.bodyMedium,
          ),
          Text(
            '${_fmtMoney(amount)} $currency',
            style: bold
                ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)
                : theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _paymentSection(ThemeData theme, ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.payment, size: 18, color: cs.outline),
          const SizedBox(width: 10),
          if (digest.paymentMethod != null) ...[
            Text(_paymentMethodLabel(digest.paymentMethod!), style: theme.textTheme.bodySmall),
            const SizedBox(width: 16),
          ],
          if (digest.paymentDate != null)
            Text(
              'Határidő: ${_fmtDate(digest.paymentDate!)}',
              style: theme.textTheme.bodySmall?.copyWith(color: cs.outline),
            ),
        ],
      ),
    );
  }

  Widget _exportButton(BuildContext context) {
    return FilledButton.icon(
      onPressed: () => _exportPdf(context),
      icon: const Icon(Icons.picture_as_pdf),
      label: const Text('Letöltés PDF-ben'),
    );
  }

  Future<void> _exportPdf(BuildContext context) async {
    final safeName = digest.invoiceNumber.replaceAll(RegExp(r'[^\w]'), '_');
    final defaultName = 'szamla_$safeName.pdf';

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Számla mentése',
      fileName: defaultName,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (path == null) return;

    final pdfBytes = await InvoicePdfBuilder.buildSingleInvoice(digest, direction);
    await File(path).writeAsBytes(pdfBytes);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Mentve: ${path.split('/').last}')),
    );
  }

  Widget _metaSection(ThemeData theme) {
    final cs = theme.colorScheme;
    return Column(
      children: [
        if (digest.transactionId != null)
          _metaLine(theme, cs, 'Tranzakció', digest.transactionId!),
        _metaLine(theme, cs, 'Feldolgozva', _fmtDateTime(digest.insDate)),
        _metaLine(theme, cs, 'Típus', _categoryLabel(digest.invoiceCategory)),
        _metaLine(theme, cs, 'Megjelenés', _appearanceLabel(digest.invoiceAppearance)),
      ],
    );
  }

  Widget _metaLine(ThemeData theme, ColorScheme cs, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: cs.outline)),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}.';

  String _fmtDateTime(DateTime d) =>
      '${_fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _fmtMoney(double v) {
    final s = v.toStringAsFixed(0);
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0 && s[i] != '-') buf.write(' ');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String _operationLabel(String op) => switch (op) {
        'CREATE' => 'Létrehozás',
        'MODIFY' => 'Módosítás',
        'STORNO' => 'Sztornó',
        _ => op,
      };

  String _categoryLabel(String cat) => switch (cat) {
        'NORMAL' => 'Normál',
        'SIMPLIFIED' => 'Egyszerűsített',
        'AGGREGATE' => 'Gyűjtő',
        _ => cat,
      };

  String _appearanceLabel(String? a) => switch (a) {
        'PAPER' => 'Papír',
        'ELECTRONIC' => 'Elektronikus',
        'EDI' => 'EDI',
        'UNKNOWN' => 'Ismeretlen',
        _ => a ?? '–',
      };

  String _paymentMethodLabel(String m) => switch (m) {
        'TRANSFER' => 'Átutalás',
        'CASH' => 'Készpénz',
        'CARD' => 'Bankkártya',
        'VOUCHER' => 'Utalvány',
        'OTHER' => 'Egyéb',
        _ => m,
      };
}
