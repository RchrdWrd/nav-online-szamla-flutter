import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/invoice_digest.dart';

class InvoicePdfBuilder {
  static pw.Font? _regular;
  static pw.Font? _bold;

  static Future<void> _ensureFonts() async {
    _regular ??= await PdfGoogleFonts.robotoRegular();
    _bold ??= await PdfGoogleFonts.robotoBold();
  }

  static pw.TextStyle _style({
    double fontSize = 10,
    bool bold = false,
    PdfColor? color,
  }) {
    return pw.TextStyle(
      font: bold ? _bold : _regular,
      fontBold: _bold,
      fontSize: fontSize,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      color: color,
    );
  }

  static Future<Uint8List> buildSingleInvoice(
    InvoiceDigest digest,
    String direction,
  ) async {
    await _ensureFonts();
    final pdf = pw.Document();
    pdf.addPage(_buildInvoicePage(digest, direction));
    return pdf.save();
  }

  static Future<Uint8List> buildBulkInvoices(
    List<InvoiceDigest> digests,
    String direction,
  ) async {
    await _ensureFonts();
    final pdf = pw.Document();
    for (final digest in digests) {
      pdf.addPage(_buildInvoicePage(digest, direction));
    }
    return pdf.save();
  }

  static pw.Page _buildInvoicePage(InvoiceDigest d, String direction) {
    final isOutbound = direction == 'OUTBOUND';
    final net = d.invoiceNetAmountHUF ?? d.invoiceNetAmount ?? 0.0;
    final vat = d.invoiceVatAmountHUF ?? d.invoiceVatAmount ?? 0.0;
    final gross = net + vat;
    final curr = d.currency ?? 'HUF';

    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      theme: pw.ThemeData(
        defaultTextStyle: pw.TextStyle(font: _regular, fontBold: _bold),
      ),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _header(d, isOutbound),
          pw.SizedBox(height: 24),
          _parties(d, isOutbound),
          pw.SizedBox(height: 20),
          _invoiceMeta(d),
          pw.SizedBox(height: 24),
          _amountsTable(net, vat, gross, curr),
          pw.SizedBox(height: 24),
          if (d.paymentMethod != null || d.paymentDate != null)
            _paymentInfo(d),
          pw.Spacer(),
          _footer(d),
        ],
      ),
    );
  }

  static pw.Widget _header(InvoiceDigest d, bool isOutbound) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 16),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: 2)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('SZÁMLA', style: _style(fontSize: 28, bold: true)),
              pw.SizedBox(height: 4),
              pw.Text(
                '${_categoryLabel(d.invoiceCategory)} | ${_operationLabel(d.invoiceOperation)}',
                style: _style(fontSize: 10, color: PdfColors.grey700),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(d.invoiceNumber, style: _style(fontSize: 16, bold: true)),
              pw.SizedBox(height: 4),
              pw.Text(
                isOutbound ? 'Kimenő számla' : 'Bejövő számla',
                style: _style(fontSize: 10, color: PdfColors.grey700),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _parties(InvoiceDigest d, bool isOutbound) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: _partyBox(
            'Eladó',
            d.supplierName,
            d.supplierTaxNumber,
          ),
        ),
        pw.SizedBox(width: 24),
        pw.Expanded(
          child: _partyBox(
            'Vevő',
            d.customerName,
            d.customerTaxNumber,
          ),
        ),
      ],
    );
  }

  static pw.Widget _partyBox(String title, String? name, String? taxNumber) {
    final hasName = name != null && name.isNotEmpty;
    final hasTax = taxNumber != null && taxNumber.isNotEmpty;

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title, style: _style(fontSize: 9, bold: true, color: PdfColors.grey600)),
          pw.SizedBox(height: 6),
          if (hasName)
            pw.Text(name, style: _style(fontSize: 13, bold: true))
          else
            pw.Text('Magánszemély / Nincs megadva',
                style: _style(fontSize: 11, color: PdfColors.grey500)),
          if (hasTax) ...[
            pw.SizedBox(height: 4),
            pw.Text('Adószám: $taxNumber', style: _style(fontSize: 10)),
          ],
        ],
      ),
    );
  }

  static pw.Widget _invoiceMeta(InvoiceDigest d) {
    final rows = <List<String>>[
      ['Kiállítás dátuma', _fmtDate(d.invoiceIssueDate)],
      if (d.invoiceDeliveryDate != null)
        ['Teljesítés dátuma', _fmtDate(d.invoiceDeliveryDate!)],
      ['Megjelenés', _appearanceLabel(d.invoiceAppearance)],
    ];

    return pw.Table(
      columnWidths: {
        0: const pw.FixedColumnWidth(160),
        1: const pw.FlexColumnWidth(),
      },
      children: rows.map((row) {
        return pw.TableRow(children: [
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 3),
            child: pw.Text(row[0], style: _style(fontSize: 10, bold: true, color: PdfColors.grey700)),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 3),
            child: pw.Text(row[1], style: _style(fontSize: 10)),
          ),
        ]);
      }).toList(),
    );
  }

  static pw.Widget _amountsTable(
    double net,
    double vat,
    double gross,
    String currency,
  ) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        children: [
          _amountRow('Nettó összeg', net, currency, false),
          pw.Divider(height: 0, borderStyle: pw.BorderStyle.solid, color: PdfColors.grey300),
          _amountRow('ÁFA összeg', vat, currency, false),
          pw.Divider(height: 0, borderStyle: pw.BorderStyle.solid, color: PdfColors.grey400),
          _amountRow('Bruttó összeg', gross, currency, true),
        ],
      ),
    );
  }

  static pw.Widget _amountRow(
    String label,
    double amount,
    String currency,
    bool bold,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: _style(fontSize: bold ? 14 : 11, bold: bold)),
          pw.Text(
            '${_fmtMoney(amount)} $currency',
            style: _style(fontSize: bold ? 14 : 11, bold: bold),
          ),
        ],
      ),
    );
  }

  static pw.Widget _paymentInfo(InvoiceDigest d) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Row(
        children: [
          if (d.paymentMethod != null) ...[
            pw.Text('Fizetési mód: ', style: _style(fontSize: 10, bold: true)),
            pw.Text(_paymentMethodLabel(d.paymentMethod!), style: _style(fontSize: 10)),
            pw.SizedBox(width: 24),
          ],
          if (d.paymentDate != null) ...[
            pw.Text('Fizetési határidő: ', style: _style(fontSize: 10, bold: true)),
            pw.Text(_fmtDate(d.paymentDate!), style: _style(fontSize: 10)),
          ],
        ],
      ),
    );
  }

  static pw.Widget _footer(InvoiceDigest d) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Feldolgozva: ${_fmtDateTime(d.insDate)}',
            style: _style(fontSize: 8, color: PdfColors.grey500),
          ),
          if (d.transactionId != null)
            pw.Text(
              'Tranzakció: ${d.transactionId}',
              style: _style(fontSize: 8, color: PdfColors.grey500),
            ),
        ],
      ),
    );
  }

  static String _fmtDate(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}.';

  static String _fmtDateTime(DateTime d) =>
      '${_fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static String _fmtMoney(double v) {
    final s = v.toStringAsFixed(0);
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0 && s[i] != '-') buf.write(' ');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  static String _operationLabel(String op) => switch (op) {
        'CREATE' => 'Létrehozás',
        'MODIFY' => 'Módosítás',
        'STORNO' => 'Sztornó',
        _ => op,
      };

  static String _categoryLabel(String cat) => switch (cat) {
        'NORMAL' => 'Normál számla',
        'SIMPLIFIED' => 'Egyszerűsített számla',
        'AGGREGATE' => 'Gyűjtőszámla',
        _ => cat,
      };

  static String _appearanceLabel(String? a) => switch (a) {
        'PAPER' => 'Papír',
        'ELECTRONIC' => 'Elektronikus',
        'EDI' => 'EDI',
        'UNKNOWN' => 'Ismeretlen',
        _ => a ?? '–',
      };

  static String _paymentMethodLabel(String m) => switch (m) {
        'TRANSFER' => 'Átutalás',
        'CASH' => 'Készpénz',
        'CARD' => 'Bankkártya',
        'VOUCHER' => 'Utalvány',
        'OTHER' => 'Egyéb',
        _ => m,
      };
}
