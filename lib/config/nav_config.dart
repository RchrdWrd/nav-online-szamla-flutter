class NavConfig {
  static const String testBaseUrl =
      'https://api-test.onlineszamla.nav.gov.hu/invoiceService/v3';

  static const String prodBaseUrl =
      'https://api.onlineszamla.nav.gov.hu/invoiceService/v3';

  static const String requestVersion = '3.0';

  static const String defaultSoftwareId = 'HU00000000SZAMLZO1';
  static const String defaultSoftwareName = 'Szamlazo Flutter';
  static const String defaultSoftwareVersion = '1.0.0';
  static const String defaultSoftwareDevName = 'Fejlesztő';
  static const String defaultSoftwareDevContact = 'dev@example.com';
  static const String defaultSoftwareDevCountryCode = 'HU';

  static const String prefTestMode = 'nav_test_mode';

  static String _p(bool test) => test ? 'test_' : 'prod_';

  static String prefLogin(bool test) => '${_p(test)}nav_login';
  static String prefPassword(bool test) => '${_p(test)}nav_password';
  static String prefTaxNumber(bool test) => '${_p(test)}nav_tax_number';
  static String prefSigningKey(bool test) => '${_p(test)}nav_signing_key';
  static String prefExchangeKey(bool test) => '${_p(test)}nav_exchange_key';

  static const String prefSupplierName = 'supplier_name';
  static const String prefSupplierAddress = 'supplier_address';
  static const String prefSupplierCity = 'supplier_city';
  static const String prefSupplierPostalCode = 'supplier_postal_code';

  static String baseUrl(bool test) => test ? testBaseUrl : prodBaseUrl;
}
