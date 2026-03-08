import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/nav_config.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.embedded = false,
    this.onTestModeChanged,
  });

  final bool embedded;
  final ValueChanged<bool>? onTestModeChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _testMode = true;

  final _loginCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _taxNumberCtrl = TextEditingController();
  final _signingKeyCtrl = TextEditingController();
  final _exchangeKeyCtrl = TextEditingController();
  final _supplierNameCtrl = TextEditingController();
  final _supplierAddressCtrl = TextEditingController();
  final _supplierCityCtrl = TextEditingController();
  final _supplierPostalCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final test = prefs.getBool(NavConfig.prefTestMode) ?? true;
    if (mounted) {
      setState(() {
        _testMode = test;
        _loadCredentials(prefs, test);
        _supplierNameCtrl.text = prefs.getString(NavConfig.prefSupplierName) ?? '';
        _supplierAddressCtrl.text = prefs.getString(NavConfig.prefSupplierAddress) ?? '';
        _supplierCityCtrl.text = prefs.getString(NavConfig.prefSupplierCity) ?? '';
        _supplierPostalCtrl.text = prefs.getString(NavConfig.prefSupplierPostalCode) ?? '';
      });
    }
  }

  void _loadCredentials(SharedPreferences prefs, bool test) {
    _loginCtrl.text = prefs.getString(NavConfig.prefLogin(test)) ?? '';
    _passwordCtrl.text = prefs.getString(NavConfig.prefPassword(test)) ?? '';
    _taxNumberCtrl.text = prefs.getString(NavConfig.prefTaxNumber(test)) ?? '';
    _signingKeyCtrl.text = prefs.getString(NavConfig.prefSigningKey(test)) ?? '';
    _exchangeKeyCtrl.text = prefs.getString(NavConfig.prefExchangeKey(test)) ?? '';
  }

  Future<void> _switchMode(bool test) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(NavConfig.prefTestMode, test);
    if (mounted) {
      setState(() {
        _testMode = test;
        _loadCredentials(prefs, test);
      });
      widget.onTestModeChanged?.call(test);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(NavConfig.prefTestMode, _testMode);
    await prefs.setString(NavConfig.prefLogin(_testMode), _loginCtrl.text.trim());
    await prefs.setString(NavConfig.prefPassword(_testMode), _passwordCtrl.text);
    await prefs.setString(NavConfig.prefTaxNumber(_testMode), _taxNumberCtrl.text.trim());
    await prefs.setString(NavConfig.prefSigningKey(_testMode), _signingKeyCtrl.text.trim());
    await prefs.setString(NavConfig.prefExchangeKey(_testMode), _exchangeKeyCtrl.text.trim());

    await prefs.setString(NavConfig.prefSupplierName, _supplierNameCtrl.text.trim());
    await prefs.setString(NavConfig.prefSupplierAddress, _supplierAddressCtrl.text.trim());
    await prefs.setString(NavConfig.prefSupplierCity, _supplierCityCtrl.text.trim());
    await prefs.setString(NavConfig.prefSupplierPostalCode, _supplierPostalCtrl.text.trim());

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Beállítások mentve'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  @override
  void dispose() {
    _loginCtrl.dispose();
    _passwordCtrl.dispose();
    _taxNumberCtrl.dispose();
    _signingKeyCtrl.dispose();
    _exchangeKeyCtrl.dispose();
    _supplierNameCtrl.dispose();
    _supplierAddressCtrl.dispose();
    _supplierCityCtrl.dispose();
    _supplierPostalCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final body = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: _testMode ? Colors.orange.shade50 : Colors.green.shade50,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    _testMode ? Icons.science_rounded : Icons.verified_rounded,
                    color: _testMode ? Colors.orange.shade700 : Colors.green.shade700,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _testMode ? 'Teszt mód' : 'Éles mód',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _testMode ? Colors.orange.shade900 : Colors.green.shade900,
                          ),
                        ),
                        Text(
                          _testMode
                              ? 'api-test.onlineszamla.nav.gov.hu'
                              : 'api.onlineszamla.nav.gov.hu',
                          style: TextStyle(
                            fontSize: 11,
                            color: _testMode ? Colors.orange.shade700 : Colors.green.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _testMode,
                    onChanged: _switchMode,
                    activeThumbColor: Colors.orange.shade700,
                    inactiveThumbColor: Colors.green.shade700,
                    trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          _sectionHeader(
            theme,
            'Technikai felhasználó${_testMode ? ' (TESZT)' : ' (ÉLŐ)'}',
            Icons.vpn_key_rounded,
          ),
          const SizedBox(height: 4),
          Text(
            _testMode
                ? 'Regisztráció: onlineszamla-test.nav.gov.hu'
                : 'Regisztráció: onlineszamla.nav.gov.hu',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _loginCtrl,
            decoration: const InputDecoration(labelText: 'Login', border: OutlineInputBorder(), prefixIcon: Icon(Icons.person_outline)),
            validator: (v) => (v == null || v.length < 6) ? 'Min. 6 karakter' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Jelszó', border: OutlineInputBorder(), prefixIcon: Icon(Icons.lock_outline)),
            validator: (v) => (v == null || v.isEmpty) ? 'Kötelező' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _taxNumberCtrl,
            decoration: const InputDecoration(labelText: 'Adószám (8 számjegy)', border: OutlineInputBorder(), prefixIcon: Icon(Icons.numbers)),
            keyboardType: TextInputType.number,
            validator: (v) => (v == null || v.length != 8 || int.tryParse(v) == null) ? '8 számjegy' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _signingKeyCtrl,
            decoration: const InputDecoration(labelText: 'Aláírókulcs (XML signing key)', border: OutlineInputBorder(), prefixIcon: Icon(Icons.key)),
            validator: (v) => (v == null || v.isEmpty) ? 'Kötelező' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _exchangeKeyCtrl,
            decoration: const InputDecoration(labelText: 'Cserekulcs (Exchange key)', border: OutlineInputBorder(), prefixIcon: Icon(Icons.swap_horiz)),
            validator: (v) => (v == null || v.isEmpty) ? 'Kötelező' : null,
          ),

          const SizedBox(height: 32),

          _sectionHeader(theme, 'Eladó adatok', Icons.business_rounded),
          const SizedBox(height: 16),
          TextFormField(
            controller: _supplierNameCtrl,
            decoration: const InputDecoration(labelText: 'Cégnév', border: OutlineInputBorder(), prefixIcon: Icon(Icons.badge_outlined)),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _supplierAddressCtrl,
            decoration: const InputDecoration(labelText: 'Utca, házszám', border: OutlineInputBorder(), prefixIcon: Icon(Icons.location_on_outlined)),
          ),
          const SizedBox(height: 12),
          Row(children: [
            SizedBox(
              width: 140,
              child: TextFormField(
                controller: _supplierPostalCtrl,
                decoration: const InputDecoration(labelText: 'Irányítószám', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _supplierCityCtrl,
                decoration: const InputDecoration(labelText: 'Város', border: OutlineInputBorder()),
              ),
            ),
          ]),

          const SizedBox(height: 32),

          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('Mentés'),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Beállítások')),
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
}
