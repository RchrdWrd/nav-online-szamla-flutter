class InvoiceDigest {
  final String invoiceNumber;
  final String invoiceOperation;
  final String invoiceCategory;
  final DateTime invoiceIssueDate;
  final String supplierTaxNumber;
  final String? supplierGroupMemberTaxNumber;
  final String supplierName;
  final String? customerTaxNumber;
  final String? customerName;
  final String? paymentMethod;
  final DateTime? paymentDate;
  final String? invoiceAppearance;
  final DateTime? invoiceDeliveryDate;
  final String? currency;
  final double? invoiceNetAmount;
  final double? invoiceNetAmountHUF;
  final double? invoiceVatAmount;
  final double? invoiceVatAmountHUF;
  final String? transactionId;
  final int? index;
  final String? originalInvoiceNumber;
  final int? modificationIndex;
  final DateTime insDate;

  const InvoiceDigest({
    required this.invoiceNumber,
    required this.invoiceOperation,
    required this.invoiceCategory,
    required this.invoiceIssueDate,
    required this.supplierTaxNumber,
    this.supplierGroupMemberTaxNumber,
    required this.supplierName,
    this.customerTaxNumber,
    this.customerName,
    this.paymentMethod,
    this.paymentDate,
    this.invoiceAppearance,
    this.invoiceDeliveryDate,
    this.currency,
    this.invoiceNetAmount,
    this.invoiceNetAmountHUF,
    this.invoiceVatAmount,
    this.invoiceVatAmountHUF,
    this.transactionId,
    this.index,
    this.originalInvoiceNumber,
    this.modificationIndex,
    required this.insDate,
  });
}
