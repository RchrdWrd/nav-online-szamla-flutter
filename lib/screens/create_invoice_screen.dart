import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/nav_config.dart';
import '../models/invoice_models.dart';
import '../services/nav_api_service.dart';

class CreateInvoiceScreen extends StatefulWidget {
  const CreateInvoiceScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<CreateInvoiceScreen> createState() => _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends State<CreateInvoiceScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _invoiceNumberCtrl;
  DateTime _issueDate = DateTime.now();
  DateTime _deliveryDate = DateTime.now();
  DateTime? _deliveryPeriodStart;
  DateTime? _deliveryPeriodEnd;
  DateTime? _paymentDate;
  String _paymentMethod = 'TRANSFER';
  String _appearance = 'ELECTRONIC';
  String _currencyCode = 'HUF';
  bool _selfBilling = false;
  bool _cashAccounting = false;

  String _customerType = 'DOMESTIC';
  final _custTaxCtrl = TextEditingController();
  final _custNameCtrl = TextEditingController();
  final _custPostalCtrl = TextEditingController();
  final _custCityCtrl = TextEditingController();
  final _custStreetCtrl = TextEditingController();
  final _custCountryCtrl = TextEditingController(text: 'HU');
  final _custCommunityVatCtrl = TextEditingController();
  String? _custVatCode;
  String? _custCountyCode;
  bool _taxLookupLoading = false;
  String? _taxLookupResult;

  final List<_LineData> _lines = [_LineData()];

  bool _isLoading = false;
  String? _lastResult;

  bool _isTestMode(SharedPreferences prefs) => prefs.getBool(NavConfig.prefTestMode) ?? true;

  @override
  void initState() {
    super.initState();
    _invoiceNumberCtrl = TextEditingController(
      text: 'INV-${DateTime.now().millisecondsSinceEpoch % 100000}',
    );
    _paymentDate = DateTime.now().add(const Duration(days: 8));
  }

  @override
  void dispose() {
    _invoiceNumberCtrl.dispose();
    _custTaxCtrl.dispose();
    _custNameCtrl.dispose();
    _custPostalCtrl.dispose();
    _custCityCtrl.dispose();
    _custStreetCtrl.dispose();
    _custCountryCtrl.dispose();
    _custCommunityVatCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  NavApiService? _cachedApi;

  Future<NavApiService?> _getApi() async {
    if (_cachedApi != null) return _cachedApi;
    final prefs = await SharedPreferences.getInstance();
    final test = _isTestMode(prefs);
    final login = prefs.getString(NavConfig.prefLogin(test));
    final password = prefs.getString(NavConfig.prefPassword(test));
    final taxNumber = prefs.getString(NavConfig.prefTaxNumber(test));
    final signingKey = prefs.getString(NavConfig.prefSigningKey(test));
    final exchangeKey = prefs.getString(NavConfig.prefExchangeKey(test));
    if (login == null || password == null || taxNumber == null || signingKey == null || exchangeKey == null) {
      return null;
    }
    _cachedApi = NavApiService(
      baseUrl: NavConfig.baseUrl(test),
      login: login.trim(),
      password: password,
      taxNumber: taxNumber.trim(),
      signingKey: signingKey.trim(),
      exchangeKey: exchangeKey.trim(),
    );
    return _cachedApi;
  }

  Future<void> _lookupTaxpayer() async {
    final tax = _custTaxCtrl.text.trim();
    if (tax.length != 8 || int.tryParse(tax) == null) {
      setState(() => _taxLookupResult = 'Adj meg 8 számjegyű adószámot');
      return;
    }

    final api = await _getApi();
    if (api == null) {
      setState(() => _taxLookupResult = 'Nincs API konfiguráció');
      return;
    }

    setState(() {
      _taxLookupLoading = true;
      _taxLookupResult = null;
    });

    try {
      final info = await api.queryTaxpayer(tax);
      if (mounted) {
        setState(() {
          _taxLookupLoading = false;
          if (info.valid) {
            _custNameCtrl.text = info.name ?? '';
            _custPostalCtrl.text = info.postalCode ?? '';
            _custCityCtrl.text = info.city ?? '';
            _custStreetCtrl.text = info.streetName ?? '';
            _custCountryCtrl.text = info.countryCode ?? 'HU';
            _custVatCode = info.vatCode;
            _custCountyCode = info.countyCode;
            _taxLookupResult = '${info.name}';
          } else {
            _taxLookupResult = 'Nem található adózó';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _taxLookupLoading = false;
          _taxLookupResult = 'Hiba: $e';
        });
      }
    }
  }

  Future<void> _pickDate(String label, DateTime initial, ValueChanged<DateTime> onPicked) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: label,
    );
    if (picked != null) onPicked(picked);
  }

  Future<void> _submitInvoice() async {
    if (!_formKey.currentState!.validate()) return;

    final prefs = await SharedPreferences.getInstance();
    final test = _isTestMode(prefs);
    final login = prefs.getString(NavConfig.prefLogin(test));
    final password = prefs.getString(NavConfig.prefPassword(test));
    final taxNumber = prefs.getString(NavConfig.prefTaxNumber(test));
    final signingKey = prefs.getString(NavConfig.prefSigningKey(test));
    final exchangeKey = prefs.getString(NavConfig.prefExchangeKey(test));
    final supplierName = prefs.getString(NavConfig.prefSupplierName);
    final supplierAddress = prefs.getString(NavConfig.prefSupplierAddress);
    final supplierCity = prefs.getString(NavConfig.prefSupplierCity);
    final supplierPostalCode = prefs.getString(NavConfig.prefSupplierPostalCode);

    if (login == null || password == null || taxNumber == null || signingKey == null || exchangeKey == null) {
      _showSnack('Töltse ki a Beállításokban a technikai felhasználó adatait.', Colors.orange);
      return;
    }
    if (supplierName == null || supplierName.isEmpty || supplierAddress == null || supplierCity == null || supplierPostalCode == null) {
      _showSnack('Töltse ki az eladó adatait a Beállításokban.', Colors.orange);
      return;
    }

    setState(() {
      _isLoading = true;
      _lastResult = null;
    });

    try {
      _cachedApi = null;
      final api = NavApiService(
        baseUrl: NavConfig.baseUrl(test),
        login: login.trim(),
        password: password,
        taxNumber: taxNumber.trim(),
        signingKey: signingKey.trim(),
        exchangeKey: exchangeKey.trim(),
      );

      final invoiceLines = <InvoiceLine>[];
      for (var i = 0; i < _lines.length; i++) {
        final l = _lines[i];
        invoiceLines.add(InvoiceLine(
          lineNumber: i + 1,
          lineExpressionIndicator: true,
          lineNatureIndicator: l.nature,
          description: l.descCtrl.text.trim(),
          quantity: double.tryParse(l.qtyCtrl.text) ?? 1,
          unitOfMeasure: l.unitOfMeasure,
          unitOfMeasureOwn: l.unitOfMeasure == 'OWN' ? l.unitOwnCtrl.text.trim() : null,
          unitPrice: double.tryParse(l.priceCtrl.text) ?? 0,
          vatRate: l.vatRate,
          vatExempt: l.vatExempt,
          vatExemptCase: l.vatExempt ? l.vatExemptCase : null,
          vatExemptReason: l.vatExempt ? l.vatExemptReasonCtrl.text.trim() : null,
        ));
      }

      final customer = CustomerInfo(
        vatStatus: _customerType,
        taxNumber: _customerType == 'DOMESTIC' ? _custTaxCtrl.text.trim() : null,
        vatCode: _custVatCode,
        countyCode: _custCountyCode,
        communityVatNumber: _customerType == 'OTHER' ? _custCommunityVatCtrl.text.trim().nullIfEmpty : null,
        name: _custNameCtrl.text.trim().nullIfEmpty,
        countryCode: _custCountryCtrl.text.trim().nullIfEmpty ?? 'HU',
        postalCode: _custPostalCtrl.text.trim().nullIfEmpty,
        city: _custCityCtrl.text.trim().nullIfEmpty,
        streetName: _custStreetCtrl.text.trim().nullIfEmpty,
      );

      final invoice = Invoice(
        invoiceNumber: _invoiceNumberCtrl.text.trim(),
        issueDate: _issueDate,
        deliveryDate: _deliveryDate,
        deliveryPeriodStart: _deliveryPeriodStart,
        deliveryPeriodEnd: _deliveryPeriodEnd,
        currencyCode: _currencyCode,
        paymentMethod: _paymentMethod,
        paymentDate: _paymentDate,
        appearance: _appearance,
        selfBilling: _selfBilling,
        cashAccounting: _cashAccounting,
        supplier: SupplierInfo(
          taxNumber: taxNumber.trim(),
          name: supplierName,
          postalCode: supplierPostalCode,
          city: supplierCity,
          streetName: supplierAddress,
        ),
        customer: customer,
        lines: invoiceLines,
      );

      final response = await api.sendInvoice(invoice);

      if (!response.success) {
        if (mounted) setState(() { _isLoading = false; _lastResult = 'Hiba: ${response.errorMessage}'; });
        return;
      }

      final transId = response.transactionId ?? '?';
      if (mounted) setState(() => _lastResult = 'Beküldve! Tranzakció: $transId\nFeldolgozás ellenőrzése...');

      if (response.transactionId != null) {
        await Future.delayed(const Duration(seconds: 3));
        final status = await api.queryTransactionStatus(response.transactionId!);
        if (mounted) {
          setState(() {
            _isLoading = false;
            _lastResult = status.success
                ? 'Tranzakció: $transId\n${status.results.join('\n')}'
                : 'Tranzakció: $transId\nStátusz hiba: ${status.errorMessage}';
          });
        }
      } else {
        if (mounted) setState(() { _isLoading = false; _lastResult = 'Beküldve, de nincs tranzakció ID.'; });
      }
    } catch (e) {
      if (mounted) setState(() { _isLoading = false; _lastResult = 'Kivétel: $e'; });
    }
  }

  void _showSnack(String msg, Color bg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  String _fmtDate(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final body = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionHeader(theme, 'Számla alapadatok', Icons.receipt),
          const SizedBox(height: 8),
          TextFormField(
            controller: _invoiceNumberCtrl,
            decoration: const InputDecoration(labelText: 'Számla sorszáma *', border: OutlineInputBorder()),
            validator: (v) => (v == null || v.isEmpty) ? 'Kötelező' : null,
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _dateField('Kiállítás *', _issueDate, (d) => setState(() => _issueDate = d))),
            const SizedBox(width: 12),
            Expanded(child: _dateField('Teljesítés *', _deliveryDate, (d) => setState(() => _deliveryDate = d))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _dateField('Időszak kezdete', _deliveryPeriodStart, (d) => setState(() => _deliveryPeriodStart = d), optional: true)),
            const SizedBox(width: 12),
            Expanded(child: _dateField('Időszak vége', _deliveryPeriodEnd, (d) => setState(() => _deliveryPeriodEnd = d), optional: true)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _paymentMethod,
                decoration: const InputDecoration(labelText: 'Fizetési mód', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'TRANSFER', child: Text('Átutalás')),
                  DropdownMenuItem(value: 'CASH', child: Text('Készpénz')),
                  DropdownMenuItem(value: 'CARD', child: Text('Bankkártya')),
                  DropdownMenuItem(value: 'VOUCHER', child: Text('Utalvány')),
                  DropdownMenuItem(value: 'OTHER', child: Text('Egyéb')),
                ],
                onChanged: (v) => setState(() => _paymentMethod = v!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _dateField('Fizetési határidő', _paymentDate, (d) => setState(() => _paymentDate = d), optional: true)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _appearance,
                decoration: const InputDecoration(labelText: 'Megjelenés', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'PAPER', child: Text('Papír')),
                  DropdownMenuItem(value: 'ELECTRONIC', child: Text('Elektronikus')),
                  DropdownMenuItem(value: 'EDI', child: Text('EDI')),
                  DropdownMenuItem(value: 'UNKNOWN', child: Text('Ismeretlen')),
                ],
                onChanged: (v) => setState(() => _appearance = v!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _currencyCode,
                decoration: const InputDecoration(labelText: 'Pénznem', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'HUF', child: Text('HUF')),
                  DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                  DropdownMenuItem(value: 'USD', child: Text('USD')),
                  DropdownMenuItem(value: 'GBP', child: Text('GBP')),
                ],
                onChanged: (v) => setState(() => _currencyCode = v!),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 16, children: [
            _checkboxTile('Önszámlázás', _selfBilling, (v) => setState(() => _selfBilling = v!)),
            _checkboxTile('Pénzforgalmi elszámolás', _cashAccounting, (v) => setState(() => _cashAccounting = v!)),
          ]),

          const SizedBox(height: 24),

          _sectionHeader(theme, 'Vevő adatok', Icons.person),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'DOMESTIC', label: Text('Belföldi cég')),
              ButtonSegment(value: 'OTHER', label: Text('Külföldi')),
              ButtonSegment(value: 'PRIVATE_PERSON', label: Text('Magánszemély')),
            ],
            selected: {_customerType},
            onSelectionChanged: (v) => setState(() => _customerType = v.first),
          ),
          const SizedBox(height: 12),

          if (_customerType == 'DOMESTIC') ...[
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _custTaxCtrl,
                  decoration: const InputDecoration(labelText: 'Adószám (8 számjegy) *', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (_customerType != 'DOMESTIC') return null;
                    if (v == null || v.length != 8 || int.tryParse(v) == null) return '8 számjegy';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 56,
                child: FilledButton.tonalIcon(
                  onPressed: _taxLookupLoading ? null : _lookupTaxpayer,
                  icon: _taxLookupLoading
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.search, size: 20),
                  label: const Text('Keresés'),
                ),
              ),
            ]),
            if (_taxLookupResult != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _taxLookupResult!,
                  style: TextStyle(fontSize: 12, color: _taxLookupResult!.contains('Nem') ? cs.error : cs.primary),
                ),
              ),
            const SizedBox(height: 12),
          ],

          if (_customerType == 'OTHER') ...[
            TextFormField(
              controller: _custCommunityVatCtrl,
              decoration: const InputDecoration(labelText: 'Közösségi adószám (EU)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _custCountryCtrl,
              decoration: const InputDecoration(labelText: 'Országkód (ISO 3166)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
          ],

          if (_customerType != 'PRIVATE_PERSON') ...[
            TextFormField(
              controller: _custNameCtrl,
              decoration: InputDecoration(
                labelText: 'Vevő neve${_customerType == 'DOMESTIC' ? '' : ''}',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              SizedBox(
                width: 100,
                child: TextFormField(
                  controller: _custPostalCtrl,
                  decoration: const InputDecoration(labelText: 'Irsz.', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: _custCityCtrl,
                  decoration: const InputDecoration(labelText: 'Város', border: OutlineInputBorder()),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _custStreetCtrl,
              decoration: const InputDecoration(labelText: 'Cím (utca, házszám)', border: OutlineInputBorder()),
            ),
          ],

          const SizedBox(height: 24),

          _sectionHeader(theme, 'Tételek', Icons.list_alt),
          const SizedBox(height: 8),
          ..._lines.asMap().entries.map((e) => _buildLineCard(e.key, e.value, cs)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => setState(() => _lines.add(_LineData())),
            icon: const Icon(Icons.add),
            label: const Text('Új tétel hozzáadása'),
          ),

          const SizedBox(height: 16),
          _buildSummary(theme, cs),

          const SizedBox(height: 24),
          if (_lastResult != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: _lastResult!.startsWith('Hiba') || _lastResult!.startsWith('Kivétel')
                    ? cs.errorContainer
                    : cs.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                _lastResult!,
                style: TextStyle(
                  color: _lastResult!.startsWith('Hiba') || _lastResult!.startsWith('Kivétel')
                      ? cs.onErrorContainer
                      : cs.onPrimaryContainer,
                ),
              ),
            ),

          FilledButton.icon(
            onPressed: _isLoading ? null : _submitInvoice,
            icon: _isLoading
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send),
            label: const Text('Beküldés a NAV-nak (teszt)'),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Új számla')),
      body: body,
    );
  }

  Widget _sectionHeader(ThemeData theme, String title, IconData icon) {
    return Row(children: [
      Icon(icon, size: 20, color: theme.colorScheme.primary),
      const SizedBox(width: 8),
      Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
    ]);
  }

  Widget _dateField(String label, DateTime? value, ValueChanged<DateTime> onPicked, {bool optional = false}) {
    return InkWell(
      onTap: () => _pickDate(label, value ?? DateTime.now(), onPicked),
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (optional && value != null)
                IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () {
                    if (label.contains('kezdete')) setState(() => _deliveryPeriodStart = null);
                    if (label.contains('vége')) setState(() => _deliveryPeriodEnd = null);
                    if (label.contains('határidő')) setState(() => _paymentDate = null);
                  },
                  visualDensity: VisualDensity.compact,
                ),
              const Icon(Icons.calendar_today, size: 18),
              const SizedBox(width: 12),
            ],
          ),
        ),
        child: Text(value != null ? _fmtDate(value) : '–'),
      ),
    );
  }

  Widget _checkboxTile(String label, bool value, ValueChanged<bool?> onChanged) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Checkbox(value: value, onChanged: onChanged, visualDensity: VisualDensity.compact),
      Text(label, style: const TextStyle(fontSize: 13)),
    ]);
  }

  Widget _buildLineCard(int index, _LineData line, ColorScheme cs) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text('${index + 1}. tétel', style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary)),
              const Spacer(),
              if (_lines.length > 1)
                IconButton(
                  icon: Icon(Icons.delete_outline, size: 20, color: cs.error),
                  onPressed: () => setState(() { _lines[index].dispose(); _lines.removeAt(index); }),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Tétel törlése',
                ),
            ]),
            const SizedBox(height: 8),
            TextFormField(
              controller: line.descCtrl,
              decoration: const InputDecoration(labelText: 'Megnevezés *', border: OutlineInputBorder(), isDense: true),
              validator: (v) => (v == null || v.isEmpty) ? 'Kötelező' : null,
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: line.qtyCtrl,
                  decoration: const InputDecoration(labelText: 'Menny.', border: OutlineInputBorder(), isDense: true),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    return (n == null || n <= 0) ? '!' : null;
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  initialValue: line.unitOfMeasure,
                  decoration: const InputDecoration(labelText: 'Egység', border: OutlineInputBorder(), isDense: true),
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: 'PIECE', child: Text('Darab')),
                    DropdownMenuItem(value: 'KILOGRAM', child: Text('Kilogramm')),
                    DropdownMenuItem(value: 'LITER', child: Text('Liter')),
                    DropdownMenuItem(value: 'METER', child: Text('Méter')),
                    DropdownMenuItem(value: 'KILOMETER', child: Text('Kilométer')),
                    DropdownMenuItem(value: 'HOUR', child: Text('Óra')),
                    DropdownMenuItem(value: 'DAY', child: Text('Nap')),
                    DropdownMenuItem(value: 'MONTH', child: Text('Hónap')),
                    DropdownMenuItem(value: 'KWH', child: Text('kWh')),
                    DropdownMenuItem(value: 'TON', child: Text('Tonna')),
                    DropdownMenuItem(value: 'CUBIC_METER', child: Text('m³')),
                    DropdownMenuItem(value: 'OWN', child: Text('Egyéb...')),
                  ],
                  onChanged: (v) => setState(() => line.unitOfMeasure = v!),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: line.priceCtrl,
                  decoration: const InputDecoration(labelText: 'Egységár *', border: OutlineInputBorder(), isDense: true),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    return (n == null) ? '!' : null;
                  },
                ),
              ),
            ]),
            if (line.unitOfMeasure == 'OWN') ...[
              const SizedBox(height: 10),
              TextFormField(
                controller: line.unitOwnCtrl,
                decoration: const InputDecoration(labelText: 'Egyéni mértékegység', border: OutlineInputBorder(), isDense: true),
              ),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  initialValue: line.nature,
                  decoration: const InputDecoration(labelText: 'Jelleg', border: OutlineInputBorder(), isDense: true),
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: null, child: Text('–')),
                    DropdownMenuItem(value: 'PRODUCT', child: Text('Termék')),
                    DropdownMenuItem(value: 'SERVICE', child: Text('Szolgáltatás')),
                    DropdownMenuItem(value: 'OTHER', child: Text('Egyéb')),
                  ],
                  onChanged: (v) => setState(() => line.nature = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: line.vatExempt
                    ? TextFormField(
                        controller: line.vatExemptReasonCtrl,
                        decoration: const InputDecoration(labelText: 'Mentesség oka', border: OutlineInputBorder(), isDense: true),
                      )
                    : DropdownButtonFormField<double>(
                        initialValue: line.vatRate,
                        decoration: const InputDecoration(labelText: 'ÁFA kulcs', border: OutlineInputBorder(), isDense: true),
                        isExpanded: true,
                        items: const [
                          DropdownMenuItem(value: 27.0, child: Text('27%')),
                          DropdownMenuItem(value: 18.0, child: Text('18%')),
                          DropdownMenuItem(value: 5.0, child: Text('5%')),
                          DropdownMenuItem(value: 0.0, child: Text('0%')),
                        ],
                        onChanged: (v) => setState(() => line.vatRate = v!),
                      ),
              ),
              const SizedBox(width: 8),
              Flexible(child: _checkboxTile('Mentes', line.vatExempt, (v) => setState(() => line.vatExempt = v!))),
            ]),

            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _lineTotal('Nettó', line.netAmount),
                  const SizedBox(width: 16),
                  _lineTotal('ÁFA', line.vatAmount),
                  const SizedBox(width: 16),
                  _lineTotal('Bruttó', line.grossAmount, bold: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lineTotal(String label, double value, {bool bold = false}) {
    return Text(
      '$label: ${_fmtMoney(value)} Ft',
      style: TextStyle(fontSize: 12, fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
    );
  }

  Widget _buildSummary(ThemeData theme, ColorScheme cs) {
    double totalNet = 0, totalVat = 0, totalGross = 0;
    for (final l in _lines) {
      totalNet += l.netAmount;
      totalVat += l.vatAmount;
      totalGross += l.grossAmount;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(children: [
        _summaryRow(theme, 'Nettó összesen', totalNet),
        _summaryRow(theme, 'ÁFA összesen', totalVat),
        const Divider(),
        _summaryRow(theme, 'Bruttó összesen', totalGross, bold: true),
      ]),
    );
  }

  Widget _summaryRow(ThemeData theme, String label, double value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: bold ? theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700) : theme.textTheme.bodyMedium),
          Text(
            '${_fmtMoney(value)} Ft',
            style: bold ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800) : theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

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

class _LineData {
  final descCtrl = TextEditingController(text: 'Szolgáltatás');
  final qtyCtrl = TextEditingController(text: '1');
  final priceCtrl = TextEditingController(text: '10000');
  final unitOwnCtrl = TextEditingController();
  final vatExemptReasonCtrl = TextEditingController();
  String unitOfMeasure = 'PIECE';
  String? nature;
  double vatRate = 27.0;
  bool vatExempt = false;
  String vatExemptCase = 'AAM';

  double get netAmount => (double.tryParse(qtyCtrl.text) ?? 0) * (double.tryParse(priceCtrl.text) ?? 0);
  double get vatAmount => vatExempt ? 0 : netAmount * (vatRate / 100);
  double get grossAmount => netAmount + vatAmount;

  void dispose() {
    descCtrl.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
    unitOwnCtrl.dispose();
    vatExemptReasonCtrl.dispose();
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
