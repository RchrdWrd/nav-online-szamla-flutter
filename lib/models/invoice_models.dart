class InvoiceLine {
  final int lineNumber;
  final bool lineExpressionIndicator;
  final String? lineNatureIndicator;
  final String description;
  final double? quantity;
  final String? unitOfMeasure;
  final String? unitOfMeasureOwn;
  final double? unitPrice;
  final double vatRate;
  final bool vatExempt;
  final String? vatExemptReason;
  final String? vatExemptCase;
  final String? productCode;

  const InvoiceLine({
    required this.lineNumber,
    this.lineExpressionIndicator = true,
    this.lineNatureIndicator,
    required this.description,
    this.quantity,
    this.unitOfMeasure = 'PIECE',
    this.unitOfMeasureOwn,
    this.unitPrice,
    this.vatRate = 27.0,
    this.vatExempt = false,
    this.vatExemptReason,
    this.vatExemptCase,
    this.productCode,
  });

  double get lineNetAmount => (quantity ?? 0) * (unitPrice ?? 0);
  double get lineVatAmount => vatExempt ? 0 : lineNetAmount * (vatRate / 100);
  double get lineGrossAmount => lineNetAmount + lineVatAmount;

  InvoiceLine copyWith({
    int? lineNumber,
    bool? lineExpressionIndicator,
    String? lineNatureIndicator,
    String? description,
    double? quantity,
    String? unitOfMeasure,
    String? unitOfMeasureOwn,
    double? unitPrice,
    double? vatRate,
    bool? vatExempt,
    String? vatExemptReason,
    String? vatExemptCase,
    String? productCode,
  }) {
    return InvoiceLine(
      lineNumber: lineNumber ?? this.lineNumber,
      lineExpressionIndicator: lineExpressionIndicator ?? this.lineExpressionIndicator,
      lineNatureIndicator: lineNatureIndicator ?? this.lineNatureIndicator,
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      unitOfMeasure: unitOfMeasure ?? this.unitOfMeasure,
      unitOfMeasureOwn: unitOfMeasureOwn ?? this.unitOfMeasureOwn,
      unitPrice: unitPrice ?? this.unitPrice,
      vatRate: vatRate ?? this.vatRate,
      vatExempt: vatExempt ?? this.vatExempt,
      vatExemptReason: vatExemptReason ?? this.vatExemptReason,
      vatExemptCase: vatExemptCase ?? this.vatExemptCase,
      productCode: productCode ?? this.productCode,
    );
  }
}

class SupplierInfo {
  final String taxNumber;
  final String vatCode;
  final String countyCode;
  final String name;
  final String countryCode;
  final String postalCode;
  final String city;
  final String streetName;
  final String? bankAccountNumber;
  final bool individualExemption;

  const SupplierInfo({
    required this.taxNumber,
    this.vatCode = '1',
    this.countyCode = '02',
    required this.name,
    this.countryCode = 'HU',
    required this.postalCode,
    required this.city,
    required this.streetName,
    this.bankAccountNumber,
    this.individualExemption = false,
  });
}

class CustomerInfo {
  final String vatStatus;
  final String? taxNumber;
  final String? vatCode;
  final String? countyCode;
  final String? communityVatNumber;
  final String? thirdStateTaxId;
  final String? name;
  final String? countryCode;
  final String? postalCode;
  final String? city;
  final String? streetName;

  const CustomerInfo({
    required this.vatStatus,
    this.taxNumber,
    this.vatCode,
    this.countyCode,
    this.communityVatNumber,
    this.thirdStateTaxId,
    this.name,
    this.countryCode,
    this.postalCode,
    this.city,
    this.streetName,
  });
}

class Invoice {
  final String invoiceNumber;
  final DateTime issueDate;
  final DateTime deliveryDate;
  final DateTime? deliveryPeriodStart;
  final DateTime? deliveryPeriodEnd;
  final String category;
  final String currencyCode;
  final double exchangeRate;
  final String paymentMethod;
  final DateTime? paymentDate;
  final String appearance;
  final bool selfBilling;
  final bool cashAccounting;
  final SupplierInfo supplier;
  final CustomerInfo customer;
  final List<InvoiceLine> lines;

  const Invoice({
    required this.invoiceNumber,
    required this.issueDate,
    required this.deliveryDate,
    this.deliveryPeriodStart,
    this.deliveryPeriodEnd,
    this.category = 'NORMAL',
    this.currencyCode = 'HUF',
    this.exchangeRate = 1.0,
    this.paymentMethod = 'TRANSFER',
    this.paymentDate,
    this.appearance = 'PAPER',
    this.selfBilling = false,
    this.cashAccounting = false,
    required this.supplier,
    required this.customer,
    required this.lines,
  });

  double get totalNetAmount =>
      lines.fold(0, (sum, l) => sum + l.lineNetAmount);
  double get totalVatAmount =>
      lines.fold(0, (sum, l) => sum + l.lineVatAmount);
  double get totalGrossAmount =>
      lines.fold(0, (sum, l) => sum + l.lineGrossAmount);
}

class TaxpayerInfo {
  final bool valid;
  final String? name;
  final String? shortName;
  final String? taxpayerId;
  final String? vatCode;
  final String? countyCode;
  final String? countryCode;
  final String? postalCode;
  final String? city;
  final String? streetName;

  const TaxpayerInfo({
    required this.valid,
    this.name,
    this.shortName,
    this.taxpayerId,
    this.vatCode,
    this.countyCode,
    this.countryCode,
    this.postalCode,
    this.city,
    this.streetName,
  });
}
