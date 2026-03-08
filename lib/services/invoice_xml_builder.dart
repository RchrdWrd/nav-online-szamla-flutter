import '../models/invoice_models.dart';

class InvoiceXmlBuilder {
  static String buildInvoiceDataXml(Invoice invoice) {
    final sb = StringBuffer();
    sb.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    sb.writeln(
        '<InvoiceData xmlns="http://schemas.nav.gov.hu/OSA/3.0/data" '
        'xmlns:base="http://schemas.nav.gov.hu/OSA/3.0/base">');

    sb.writeln('  <invoiceNumber>${_esc(invoice.invoiceNumber)}</invoiceNumber>');
    sb.writeln('  <invoiceIssueDate>${_date(invoice.issueDate)}</invoiceIssueDate>');
    sb.writeln('  <completenessIndicator>false</completenessIndicator>');

    sb.writeln('  <invoiceMain>');
    sb.writeln('    <invoice>');

    _buildInvoiceHead(sb, invoice);
    _buildInvoiceLines(sb, invoice);
    _buildInvoiceSummary(sb, invoice);

    sb.writeln('    </invoice>');
    sb.writeln('  </invoiceMain>');
    sb.writeln('</InvoiceData>');
    return sb.toString();
  }

  static void _buildInvoiceHead(StringBuffer sb, Invoice inv) {
    sb.writeln('      <invoiceHead>');
    _buildSupplierInfo(sb, inv.supplier);
    _buildCustomerInfo(sb, inv.customer);
    _buildInvoiceDetail(sb, inv);
    sb.writeln('      </invoiceHead>');
  }

  static void _buildSupplierInfo(StringBuffer sb, SupplierInfo s) {
    sb.writeln('        <supplierInfo>');
    sb.writeln('          <supplierTaxNumber>');
    sb.writeln('            <base:taxpayerId>${s.taxNumber}</base:taxpayerId>');
    if (s.vatCode.isNotEmpty) {
      sb.writeln('            <base:vatCode>${s.vatCode}</base:vatCode>');
    }
    if (s.countyCode.isNotEmpty) {
      sb.writeln('            <base:countyCode>${s.countyCode}</base:countyCode>');
    }
    sb.writeln('          </supplierTaxNumber>');
    sb.writeln('          <supplierName>${_esc(s.name)}</supplierName>');
    sb.writeln('          <supplierAddress>');
    sb.writeln('            <base:simpleAddress>');
    sb.writeln('              <base:countryCode>${s.countryCode}</base:countryCode>');
    sb.writeln('              <base:postalCode>${_esc(s.postalCode)}</base:postalCode>');
    sb.writeln('              <base:city>${_esc(s.city)}</base:city>');
    sb.writeln('              <base:additionalAddressDetail>${_esc(s.streetName)}</base:additionalAddressDetail>');
    sb.writeln('            </base:simpleAddress>');
    sb.writeln('          </supplierAddress>');
    if (s.bankAccountNumber != null && s.bankAccountNumber!.isNotEmpty) {
      sb.writeln('          <supplierBankAccountNumber>${_esc(s.bankAccountNumber!)}</supplierBankAccountNumber>');
    }
    if (s.individualExemption) {
      sb.writeln('          <individualExemption>true</individualExemption>');
    }
    sb.writeln('        </supplierInfo>');
  }

  static void _buildCustomerInfo(StringBuffer sb, CustomerInfo c) {
    sb.writeln('        <customerInfo>');
    sb.writeln('          <customerVatStatus>${c.vatStatus}</customerVatStatus>');

    if (c.vatStatus == 'DOMESTIC' && c.taxNumber != null) {
      sb.writeln('          <customerVatData>');
      sb.writeln('            <customerTaxNumber>');
      sb.writeln('              <base:taxpayerId>${c.taxNumber}</base:taxpayerId>');
      if (c.vatCode != null && c.vatCode!.isNotEmpty) {
        sb.writeln('              <base:vatCode>${c.vatCode}</base:vatCode>');
      }
      if (c.countyCode != null && c.countyCode!.isNotEmpty) {
        sb.writeln('              <base:countyCode>${c.countyCode}</base:countyCode>');
      }
      sb.writeln('            </customerTaxNumber>');
      sb.writeln('          </customerVatData>');
    } else if (c.vatStatus == 'OTHER' && c.communityVatNumber != null) {
      sb.writeln('          <customerVatData>');
      sb.writeln('            <communityVatNumber>${_esc(c.communityVatNumber!)}</communityVatNumber>');
      sb.writeln('          </customerVatData>');
    } else if (c.vatStatus == 'OTHER' && c.thirdStateTaxId != null) {
      sb.writeln('          <customerVatData>');
      sb.writeln('            <thirdStateTaxId>${_esc(c.thirdStateTaxId!)}</thirdStateTaxId>');
      sb.writeln('          </customerVatData>');
    }

    if (c.name != null && c.name!.isNotEmpty) {
      sb.writeln('          <customerName>${_esc(c.name!)}</customerName>');
    }
    if (c.postalCode != null && c.city != null) {
      sb.writeln('          <customerAddress>');
      sb.writeln('            <base:simpleAddress>');
      sb.writeln('              <base:countryCode>${c.countryCode ?? "HU"}</base:countryCode>');
      sb.writeln('              <base:postalCode>${_esc(c.postalCode!)}</base:postalCode>');
      sb.writeln('              <base:city>${_esc(c.city!)}</base:city>');
      sb.writeln('              <base:additionalAddressDetail>${_esc(c.streetName ?? '')}</base:additionalAddressDetail>');
      sb.writeln('            </base:simpleAddress>');
      sb.writeln('          </customerAddress>');
    }
    sb.writeln('        </customerInfo>');
  }

  static void _buildInvoiceDetail(StringBuffer sb, Invoice inv) {
    sb.writeln('        <invoiceDetail>');
    sb.writeln('          <invoiceCategory>${inv.category}</invoiceCategory>');
    sb.writeln('          <invoiceDeliveryDate>${_date(inv.deliveryDate)}</invoiceDeliveryDate>');
    if (inv.deliveryPeriodStart != null) {
      sb.writeln('          <invoiceDeliveryPeriodStart>${_date(inv.deliveryPeriodStart!)}</invoiceDeliveryPeriodStart>');
    }
    if (inv.deliveryPeriodEnd != null) {
      sb.writeln('          <invoiceDeliveryPeriodEnd>${_date(inv.deliveryPeriodEnd!)}</invoiceDeliveryPeriodEnd>');
    }
    sb.writeln('          <currencyCode>${inv.currencyCode}</currencyCode>');
    sb.writeln('          <exchangeRate>${inv.exchangeRate.toStringAsFixed(2)}</exchangeRate>');
    if (inv.selfBilling) {
      sb.writeln('          <selfBillingIndicator>true</selfBillingIndicator>');
    }
    if (inv.paymentMethod.isNotEmpty) {
      sb.writeln('          <paymentMethod>${inv.paymentMethod}</paymentMethod>');
    }
    if (inv.paymentDate != null) {
      sb.writeln('          <paymentDate>${_date(inv.paymentDate!)}</paymentDate>');
    }
    if (inv.cashAccounting) {
      sb.writeln('          <cashAccountingIndicator>true</cashAccountingIndicator>');
    }
    sb.writeln('          <invoiceAppearance>${inv.appearance}</invoiceAppearance>');
    sb.writeln('        </invoiceDetail>');
  }

  static void _buildInvoiceLines(StringBuffer sb, Invoice inv) {
    sb.writeln('      <invoiceLines>');
    sb.writeln('        <mergedItemIndicator>false</mergedItemIndicator>');
    for (final line in inv.lines) {
      _buildInvoiceLine(sb, line, inv.currencyCode);
    }
    sb.writeln('      </invoiceLines>');
  }

  static void _buildInvoiceLine(StringBuffer sb, InvoiceLine line, String currency) {
    sb.writeln('        <line>');
    sb.writeln('          <lineNumber>${line.lineNumber}</lineNumber>');
    sb.writeln('          <lineExpressionIndicator>${line.lineExpressionIndicator}</lineExpressionIndicator>');
    if (line.lineNatureIndicator != null) {
      sb.writeln('          <lineNatureIndicator>${line.lineNatureIndicator}</lineNatureIndicator>');
    }
    if (line.description.isNotEmpty) {
      sb.writeln('          <lineDescription>${_esc(line.description)}</lineDescription>');
    }
    if (line.quantity != null) {
      sb.writeln('          <quantity>${line.quantity}</quantity>');
    }
    if (line.unitOfMeasure != null && line.unitOfMeasure != 'OWN') {
      sb.writeln('          <unitOfMeasure>${line.unitOfMeasure}</unitOfMeasure>');
    }
    if (line.unitOfMeasure == 'OWN' && line.unitOfMeasureOwn != null) {
      sb.writeln('          <unitOfMeasureOwn>${_esc(line.unitOfMeasureOwn!)}</unitOfMeasureOwn>');
    }
    if (line.unitPrice != null) {
      sb.writeln('          <unitPrice>${_money(line.unitPrice!)}</unitPrice>');
      sb.writeln('          <unitPriceHUF>${_money(line.unitPrice!)}</unitPriceHUF>');
    }

    sb.writeln('          <lineAmountsNormal>');
    sb.writeln('            <lineNetAmountData>');
    sb.writeln('              <lineNetAmount>${_money(line.lineNetAmount)}</lineNetAmount>');
    sb.writeln('              <lineNetAmountHUF>${_money(line.lineNetAmount)}</lineNetAmountHUF>');
    sb.writeln('            </lineNetAmountData>');
    sb.writeln('            <lineVatRate>');
    if (line.vatExempt) {
      sb.writeln('              <vatExemption>');
      sb.writeln('                <case>${_esc(line.vatExemptCase ?? 'AAM')}</case>');
      sb.writeln('                <reason>${_esc(line.vatExemptReason ?? 'Adómentes')}</reason>');
      sb.writeln('              </vatExemption>');
    } else {
      sb.writeln('              <vatPercentage>${(line.vatRate / 100).toStringAsFixed(4)}</vatPercentage>');
    }
    sb.writeln('            </lineVatRate>');
    sb.writeln('            <lineVatData>');
    sb.writeln('              <lineVatAmount>${_money(line.lineVatAmount)}</lineVatAmount>');
    sb.writeln('              <lineVatAmountHUF>${_money(line.lineVatAmount)}</lineVatAmountHUF>');
    sb.writeln('            </lineVatData>');
    sb.writeln('            <lineGrossAmountData>');
    sb.writeln('              <lineGrossAmountNormal>${_money(line.lineGrossAmount)}</lineGrossAmountNormal>');
    sb.writeln('              <lineGrossAmountNormalHUF>${_money(line.lineGrossAmount)}</lineGrossAmountNormalHUF>');
    sb.writeln('            </lineGrossAmountData>');
    sb.writeln('          </lineAmountsNormal>');
    sb.writeln('        </line>');
  }

  static void _buildInvoiceSummary(StringBuffer sb, Invoice inv) {
    sb.writeln('      <invoiceSummary>');
    sb.writeln('        <summaryNormal>');

    final vatGroups = <String, List<InvoiceLine>>{};
    for (final l in inv.lines) {
      final key = l.vatExempt ? 'EXEMPT' : l.vatRate.toString();
      vatGroups.putIfAbsent(key, () => []).add(l);
    }

    for (final entry in vatGroups.entries) {
      final lines = entry.value;
      final net = lines.fold(0.0, (s, l) => s + l.lineNetAmount);
      final vat = lines.fold(0.0, (s, l) => s + l.lineVatAmount);
      final gross = net + vat;
      final sample = lines.first;

      sb.writeln('          <summaryByVatRate>');
      sb.writeln('            <vatRate>');
      if (sample.vatExempt) {
        sb.writeln('              <vatExemption>');
        sb.writeln('                <case>${_esc(sample.vatExemptCase ?? 'AAM')}</case>');
        sb.writeln('                <reason>${_esc(sample.vatExemptReason ?? 'Adómentes')}</reason>');
        sb.writeln('              </vatExemption>');
      } else {
        sb.writeln('              <vatPercentage>${(sample.vatRate / 100).toStringAsFixed(4)}</vatPercentage>');
      }
      sb.writeln('            </vatRate>');
      sb.writeln('            <vatRateNetData>');
      sb.writeln('              <vatRateNetAmount>${_money(net)}</vatRateNetAmount>');
      sb.writeln('              <vatRateNetAmountHUF>${_money(net)}</vatRateNetAmountHUF>');
      sb.writeln('            </vatRateNetData>');
      sb.writeln('            <vatRateVatData>');
      sb.writeln('              <vatRateVatAmount>${_money(vat)}</vatRateVatAmount>');
      sb.writeln('              <vatRateVatAmountHUF>${_money(vat)}</vatRateVatAmountHUF>');
      sb.writeln('            </vatRateVatData>');
      sb.writeln('            <vatRateGrossData>');
      sb.writeln('              <vatRateGrossAmount>${_money(gross)}</vatRateGrossAmount>');
      sb.writeln('              <vatRateGrossAmountHUF>${_money(gross)}</vatRateGrossAmountHUF>');
      sb.writeln('            </vatRateGrossData>');
      sb.writeln('          </summaryByVatRate>');
    }

    sb.writeln('          <invoiceNetAmount>${_money(inv.totalNetAmount)}</invoiceNetAmount>');
    sb.writeln('          <invoiceNetAmountHUF>${_money(inv.totalNetAmount)}</invoiceNetAmountHUF>');
    sb.writeln('          <invoiceVatAmount>${_money(inv.totalVatAmount)}</invoiceVatAmount>');
    sb.writeln('          <invoiceVatAmountHUF>${_money(inv.totalVatAmount)}</invoiceVatAmountHUF>');
    sb.writeln('        </summaryNormal>');
    sb.writeln('        <summaryGrossData>');
    sb.writeln('          <invoiceGrossAmount>${_money(inv.totalGrossAmount)}</invoiceGrossAmount>');
    sb.writeln('          <invoiceGrossAmountHUF>${_money(inv.totalGrossAmount)}</invoiceGrossAmountHUF>');
    sb.writeln('        </summaryGrossData>');
    sb.writeln('      </invoiceSummary>');
  }

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _money(double v) => v.toStringAsFixed(2);
}
