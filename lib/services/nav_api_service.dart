import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import '../config/nav_config.dart';
import '../models/invoice_digest.dart';
import '../models/invoice_models.dart';
import 'nav_crypto.dart';
import 'invoice_xml_builder.dart';

class NavApiService {
  NavApiService({
    this.baseUrl = NavConfig.testBaseUrl,
    required this.login,
    required this.password,
    required this.taxNumber,
    required this.signingKey,
    required this.exchangeKey,
    this.softwareId = NavConfig.defaultSoftwareId,
    this.softwareName = NavConfig.defaultSoftwareName,
    this.softwareVersion = NavConfig.defaultSoftwareVersion,
    this.softwareDevName = NavConfig.defaultSoftwareDevName,
    this.softwareDevContact = NavConfig.defaultSoftwareDevContact,
    this.softwareDevCountryCode = NavConfig.defaultSoftwareDevCountryCode,
  });

  final String baseUrl;
  final String login;
  final String password;
  final String taxNumber;
  final String signingKey;
  final String exchangeKey;
  final String softwareId;
  final String softwareName;
  final String softwareVersion;
  final String softwareDevName;
  final String softwareDevContact;
  final String softwareDevCountryCode;

  String _generateRequestId() {
    final now = DateTime.now();
    return 'TST${now.millisecondsSinceEpoch}';
  }

  String _getUtcTimestampFrom(DateTime utc) {
    return '${utc.year}'
        '-${utc.month.toString().padLeft(2, '0')}'
        '-${utc.day.toString().padLeft(2, '0')}'
        'T${utc.hour.toString().padLeft(2, '0')}'
        ':${utc.minute.toString().padLeft(2, '0')}'
        ':${utc.second.toString().padLeft(2, '0')}'
        '.000Z';
  }

  String _getTimestampForSignature(DateTime utc) {
    return '${utc.year}'
        '${utc.month.toString().padLeft(2, '0')}'
        '${utc.day.toString().padLeft(2, '0')}'
        '${utc.hour.toString().padLeft(2, '0')}'
        '${utc.minute.toString().padLeft(2, '0')}'
        '${utc.second.toString().padLeft(2, '0')}';
  }

  Future<String> _computeRequestSignature(
    String requestId,
    DateTime timestampUtc, {
    String? invoiceOperation,
    String? invoiceDataBase64,
  }) async {
    final timestampNav = _getTimestampForSignature(timestampUtc);
    final partial = '$requestId$timestampNav$signingKey';

    if (invoiceOperation != null && invoiceDataBase64 != null) {
      final indexHash = NavCrypto.sha3512Hash('$invoiceOperation$invoiceDataBase64');
      final fullInput = '$partial$indexHash';
      return Future.value(NavCrypto.sha3512Hash(fullInput));
    }
    return Future.value(NavCrypto.sha3512Hash(partial));
  }

  Map<String, String> _getCommonHeaders() => {
        'Content-Type': 'application/xml',
        'Accept': 'application/xml',
      };

  Future<NavTokenResponse> requestToken() async {
    final requestId = _generateRequestId();
    final now = DateTime.now().toUtc();
    final timestamp = _getUtcTimestampFrom(now);
    final requestSignature = await _computeRequestSignature(requestId, now);

    const ns =
        'xmlns="http://schemas.nav.gov.hu/OSA/3.0/api" xmlns:ns2="http://schemas.nav.gov.hu/NTCA/1.0/common"';
    final req = '''
<?xml version="1.0" encoding="UTF-8"?>
<TokenExchangeRequest $ns>
  <ns2:header>
    <ns2:requestId>$requestId</ns2:requestId>
    <ns2:timestamp>$timestamp</ns2:timestamp>
    <ns2:requestVersion>${NavConfig.requestVersion}</ns2:requestVersion>
    <ns2:headerVersion>1.0</ns2:headerVersion>
  </ns2:header>
  <ns2:user>
    <ns2:login>$login</ns2:login>
    <ns2:passwordHash cryptoType="SHA-512">${NavCrypto.sha512Hash(password)}</ns2:passwordHash>
    <ns2:taxNumber>$taxNumber</ns2:taxNumber>
    <ns2:requestSignature cryptoType="SHA3-512">$requestSignature</ns2:requestSignature>
  </ns2:user>
  <software>
    <softwareId>$softwareId</softwareId>
    <softwareName>$softwareName</softwareName>
    <softwareOperation>LOCAL_SOFTWARE</softwareOperation>
    <softwareMainVersion>$softwareVersion</softwareMainVersion>
    <softwareDevName>$softwareDevName</softwareDevName>
    <softwareDevContact>$softwareDevContact</softwareDevContact>
    <softwareDevCountryCode>$softwareDevCountryCode</softwareDevCountryCode>
  </software>
</TokenExchangeRequest>''';

    final url = '$baseUrl/tokenExchange';
    final response = await http.post(
      Uri.parse(url),
      headers: _getCommonHeaders(),
      body: req,
    );

    return _parseTokenResponse(response, url);
  }

  NavTokenResponse _parseTokenResponse(http.Response response, String url) {
    if (response.statusCode != 200) {
      return NavTokenResponse(
        success: false,
        errorMessage: 'HTTP ${response.statusCode}: ${response.body}',
      );
    }

    try {
      final doc = XmlDocument.parse(response.body);
      final funcCode = doc.findAllElements('funcCode', namespace: '*').map((e) => e.innerText).firstOrNull;
      if (funcCode == 'ERROR') {
        final err = doc.findAllElements('errorCode', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final msg = doc.findAllElements('message', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        return NavTokenResponse(
          success: false,
          errorMessage: '$err: $msg',
        );
      }

      final token = doc.findAllElements('encodedExchangeToken', namespace: '*').map((e) => e.innerText).firstOrNull;
      final validFrom = doc.findAllElements('tokenValidityFrom', namespace: '*').map((e) => e.innerText).firstOrNull;
      final validTo = doc.findAllElements('tokenValidityTo', namespace: '*').map((e) => e.innerText).firstOrNull;

      if (token == null || token.isEmpty) {
        return NavTokenResponse(
          success: false,
          errorMessage: 'Nincs token a válaszban',
        );
      }

      final decryptedToken = NavCrypto.aes128EcbDecrypt(token.trim(), exchangeKey);

      return NavTokenResponse(
        success: true,
        token: decryptedToken,
        validFrom: validFrom,
        validTo: validTo,
      );
    } catch (e) {
      return NavTokenResponse(
        success: false,
        errorMessage: 'Válasz feldolgozási hiba: $e',
      );
    }
  }

  Future<NavManageInvoiceResponse> sendInvoice(Invoice invoice) async {
    final tokenResponse = await requestToken();
    if (!tokenResponse.success) {
      return NavManageInvoiceResponse(
        success: false,
        errorMessage: 'Token hiba: ${tokenResponse.errorMessage}',
      );
    }

    final invoiceXml = InvoiceXmlBuilder.buildInvoiceDataXml(invoice);
    final invoiceDataBase64 =
        base64Encode(utf8.encode(invoiceXml)).replaceAll(RegExp(r'\s'), '');

    final requestId = _generateRequestId();
    final now = DateTime.now().toUtc();
    final timestamp = _getUtcTimestampFrom(now);
    final requestSignature = await _computeRequestSignature(
      requestId,
      now,
      invoiceOperation: 'CREATE',
      invoiceDataBase64: invoiceDataBase64,
    );

    const ns =
        'xmlns="http://schemas.nav.gov.hu/OSA/3.0/api" xmlns:ns2="http://schemas.nav.gov.hu/NTCA/1.0/common"';
    final req = '''
<?xml version="1.0" encoding="UTF-8"?>
<ManageInvoiceRequest $ns>
  <ns2:header>
    <ns2:requestId>$requestId</ns2:requestId>
    <ns2:timestamp>$timestamp</ns2:timestamp>
    <ns2:requestVersion>${NavConfig.requestVersion}</ns2:requestVersion>
    <ns2:headerVersion>1.0</ns2:headerVersion>
  </ns2:header>
  <ns2:user>
    <ns2:login>$login</ns2:login>
    <ns2:passwordHash cryptoType="SHA-512">${NavCrypto.sha512Hash(password)}</ns2:passwordHash>
    <ns2:taxNumber>$taxNumber</ns2:taxNumber>
    <ns2:requestSignature cryptoType="SHA3-512">$requestSignature</ns2:requestSignature>
  </ns2:user>
  <software>
    <softwareId>$softwareId</softwareId>
    <softwareName>$softwareName</softwareName>
    <softwareOperation>LOCAL_SOFTWARE</softwareOperation>
    <softwareMainVersion>$softwareVersion</softwareMainVersion>
    <softwareDevName>$softwareDevName</softwareDevName>
    <softwareDevContact>$softwareDevContact</softwareDevContact>
    <softwareDevCountryCode>$softwareDevCountryCode</softwareDevCountryCode>
  </software>
  <exchangeToken>${tokenResponse.token}</exchangeToken>
  <invoiceOperations>
    <compressedContent>false</compressedContent>
    <invoiceOperation>
      <index>1</index>
      <invoiceOperation>CREATE</invoiceOperation>
      <invoiceData>$invoiceDataBase64</invoiceData>
    </invoiceOperation>
  </invoiceOperations>
</ManageInvoiceRequest>''';

    final url = '$baseUrl/manageInvoice';
    final response = await http.post(
      Uri.parse(url),
      headers: _getCommonHeaders(),
      body: req,
    );

    return _parseManageInvoiceResponse(response);
  }

  Future<TaxpayerInfo> queryTaxpayer(String taxpayerId) async {
    final requestId = _generateRequestId();
    final now = DateTime.now().toUtc();
    final timestamp = _getUtcTimestampFrom(now);
    final requestSignature = await _computeRequestSignature(requestId, now);

    const ns =
        'xmlns="http://schemas.nav.gov.hu/OSA/3.0/api" xmlns:ns2="http://schemas.nav.gov.hu/NTCA/1.0/common"';
    final req = '''
<?xml version="1.0" encoding="UTF-8"?>
<QueryTaxpayerRequest $ns>
  <ns2:header>
    <ns2:requestId>$requestId</ns2:requestId>
    <ns2:timestamp>$timestamp</ns2:timestamp>
    <ns2:requestVersion>${NavConfig.requestVersion}</ns2:requestVersion>
    <ns2:headerVersion>1.0</ns2:headerVersion>
  </ns2:header>
  <ns2:user>
    <ns2:login>$login</ns2:login>
    <ns2:passwordHash cryptoType="SHA-512">${NavCrypto.sha512Hash(password)}</ns2:passwordHash>
    <ns2:taxNumber>$taxNumber</ns2:taxNumber>
    <ns2:requestSignature cryptoType="SHA3-512">$requestSignature</ns2:requestSignature>
  </ns2:user>
  <software>
    <softwareId>$softwareId</softwareId>
    <softwareName>$softwareName</softwareName>
    <softwareOperation>LOCAL_SOFTWARE</softwareOperation>
    <softwareMainVersion>$softwareVersion</softwareMainVersion>
    <softwareDevName>$softwareDevName</softwareDevName>
    <softwareDevContact>$softwareDevContact</softwareDevContact>
    <softwareDevCountryCode>$softwareDevCountryCode</softwareDevCountryCode>
  </software>
  <taxNumber>$taxpayerId</taxNumber>
</QueryTaxpayerRequest>''';

    final url = '$baseUrl/queryTaxpayer';
    final response = await http.post(
      Uri.parse(url),
      headers: _getCommonHeaders(),
      body: req,
    );

    return _parseQueryTaxpayerResponse(response);
  }

  TaxpayerInfo _parseQueryTaxpayerResponse(http.Response response) {
    if (response.statusCode != 200) {
      return const TaxpayerInfo(valid: false);
    }

    try {
      final doc = XmlDocument.parse(response.body);
      final funcCode = doc.findAllElements('funcCode', namespace: '*').map((e) => e.innerText).firstOrNull;
      if (funcCode == 'ERROR') return const TaxpayerInfo(valid: false);

      final validity = doc.findAllElements('taxpayerValidity', namespace: '*').map((e) => e.innerText).firstOrNull;
      if (validity != 'true') return const TaxpayerInfo(valid: false);

      final name = doc.findAllElements('taxpayerName', namespace: '*').map((e) => e.innerText).firstOrNull;
      final shortName = doc.findAllElements('taxpayerShortName', namespace: '*').map((e) => e.innerText).firstOrNull;

      final taxDetail = doc.findAllElements('taxNumberDetail', namespace: '*').firstOrNull;
      final taxpayerId = taxDetail?.findAllElements('taxpayerId', namespace: '*').map((e) => e.innerText).firstOrNull;
      final vatCode = taxDetail?.findAllElements('vatCode', namespace: '*').map((e) => e.innerText).firstOrNull;
      final countyCode = taxDetail?.findAllElements('countyCode', namespace: '*').map((e) => e.innerText).firstOrNull;

      String? countryCode, postalCode, city, streetName;
      for (final item in doc.findAllElements('taxpayerAddressItem', namespace: '*')) {
        final addr = item.findAllElements('taxpayerAddress', namespace: '*').firstOrNull;
        if (addr != null) {
          countryCode = addr.findAllElements('countryCode', namespace: '*').map((e) => e.innerText).firstOrNull;
          postalCode = addr.findAllElements('postalCode', namespace: '*').map((e) => e.innerText).firstOrNull;
          city = addr.findAllElements('city', namespace: '*').map((e) => e.innerText).firstOrNull;
          final street = addr.findAllElements('streetName', namespace: '*').map((e) => e.innerText).firstOrNull;
          final ppc = addr.findAllElements('publicPlaceCategory', namespace: '*').map((e) => e.innerText).firstOrNull;
          final num = addr.findAllElements('number', namespace: '*').map((e) => e.innerText).firstOrNull;
          final additionalDetail = addr.findAllElements('additionalAddressDetail', namespace: '*').map((e) => e.innerText).firstOrNull;
          streetName = additionalDetail ?? [street, ppc, num].where((e) => e != null && e.isNotEmpty).join(' ');
          break;
        }
      }

      return TaxpayerInfo(
        valid: true,
        name: name,
        shortName: shortName,
        taxpayerId: taxpayerId,
        vatCode: vatCode,
        countyCode: countyCode,
        countryCode: countryCode,
        postalCode: postalCode,
        city: city,
        streetName: streetName,
      );
    } catch (_) {
      return const TaxpayerInfo(valid: false);
    }
  }

  Future<NavQueryInvoiceDigestResponse> queryInvoiceDigest({
    required String invoiceDirection,
    int page = 1,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final from = dateFrom ?? DateTime.now().subtract(const Duration(days: 30));
    final to = dateTo ?? DateTime.now();
    final fromStr = '${from.year}-${from.month.toString().padLeft(2, '0')}-${from.day.toString().padLeft(2, '0')}';
    final toStr = '${to.year}-${to.month.toString().padLeft(2, '0')}-${to.day.toString().padLeft(2, '0')}';

    final requestId = _generateRequestId();
    final now = DateTime.now().toUtc();
    final timestamp = _getUtcTimestampFrom(now);
    final requestSignature = await _computeRequestSignature(requestId, now);

    const ns =
        'xmlns="http://schemas.nav.gov.hu/OSA/3.0/api" xmlns:ns2="http://schemas.nav.gov.hu/NTCA/1.0/common"';
    final req = '''
<?xml version="1.0" encoding="UTF-8"?>
<QueryInvoiceDigestRequest $ns>
  <ns2:header>
    <ns2:requestId>$requestId</ns2:requestId>
    <ns2:timestamp>$timestamp</ns2:timestamp>
    <ns2:requestVersion>${NavConfig.requestVersion}</ns2:requestVersion>
    <ns2:headerVersion>1.0</ns2:headerVersion>
  </ns2:header>
  <ns2:user>
    <ns2:login>$login</ns2:login>
    <ns2:passwordHash cryptoType="SHA-512">${NavCrypto.sha512Hash(password)}</ns2:passwordHash>
    <ns2:taxNumber>$taxNumber</ns2:taxNumber>
    <ns2:requestSignature cryptoType="SHA3-512">$requestSignature</ns2:requestSignature>
  </ns2:user>
  <software>
    <softwareId>$softwareId</softwareId>
    <softwareName>$softwareName</softwareName>
    <softwareOperation>LOCAL_SOFTWARE</softwareOperation>
    <softwareMainVersion>$softwareVersion</softwareMainVersion>
    <softwareDevName>$softwareDevName</softwareDevName>
    <softwareDevContact>$softwareDevContact</softwareDevContact>
    <softwareDevCountryCode>$softwareDevCountryCode</softwareDevCountryCode>
  </software>
  <page>$page</page>
  <invoiceDirection>$invoiceDirection</invoiceDirection>
  <invoiceQueryParams>
    <mandatoryQueryParams>
      <invoiceIssueDate>
        <dateFrom>$fromStr</dateFrom>
        <dateTo>$toStr</dateTo>
      </invoiceIssueDate>
    </mandatoryQueryParams>
  </invoiceQueryParams>
</QueryInvoiceDigestRequest>''';

    final url = '$baseUrl/queryInvoiceDigest';
    final response = await http.post(
      Uri.parse(url),
      headers: _getCommonHeaders(),
      body: req,
    );

    return _parseQueryInvoiceDigestResponse(response);
  }

  NavQueryInvoiceDigestResponse _parseQueryInvoiceDigestResponse(http.Response response) {
    if (response.statusCode != 200) {
      return NavQueryInvoiceDigestResponse(
        success: false,
        errorMessage: 'HTTP ${response.statusCode}: ${response.body}',
      );
    }

    try {
      final doc = XmlDocument.parse(response.body);
      print('[NAV queryInvoiceDigest] response: ${response.body}');

      final funcCode = doc.findAllElements('funcCode', namespace: '*').map((e) => e.innerText).firstOrNull;
      if (funcCode == 'ERROR') {
        final err = doc.findAllElements('errorCode', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final msg = doc.findAllElements('message', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        return NavQueryInvoiceDigestResponse(
          success: false,
          errorMessage: '$err: $msg',
        );
      }

      final currentPage = int.tryParse(
            doc.findAllElements('currentPage', namespace: '*').map((e) => e.innerText).firstOrNull ?? '0') ?? 0;
      final availablePage = int.tryParse(
            doc.findAllElements('availablePage', namespace: '*').map((e) => e.innerText).firstOrNull ?? '0') ?? 0;

      final digests = <InvoiceDigest>[];
      for (final elem in doc.findAllElements('invoiceDigest', namespace: '*')) {
        final invNum = elem.findAllElements('invoiceNumber', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final op = elem.findAllElements('invoiceOperation', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final cat = elem.findAllElements('invoiceCategory', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final issueStr = elem.findAllElements('invoiceIssueDate', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final suppTax = elem.findAllElements('supplierTaxNumber', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final suppName = elem.findAllElements('supplierName', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final insStr = elem.findAllElements('insDate', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';

        DateTime? issueDate;
        if (issueStr.isNotEmpty) {
          try {
            issueDate = DateTime.parse(issueStr.split('T').first);
          } catch (_) {}
        }
        DateTime? insDate;
        if (insStr.isNotEmpty) {
          try {
            insDate = DateTime.parse(insStr);
          } catch (_) {}
        }

        final custTax = elem.findAllElements('customerTaxNumber', namespace: '*').map((e) => e.innerText).firstOrNull;
        final custName = elem.findAllElements('customerName', namespace: '*').map((e) => e.innerText).firstOrNull;
        final payMethod = elem.findAllElements('paymentMethod', namespace: '*').map((e) => e.innerText).firstOrNull;
        final payStr = elem.findAllElements('paymentDate', namespace: '*').map((e) => e.innerText).firstOrNull;
        final currency = elem.findAllElements('currency', namespace: '*').map((e) => e.innerText).firstOrNull;
        final netStr = elem.findAllElements('invoiceNetAmount', namespace: '*').map((e) => e.innerText).firstOrNull;
        final netHufStr = elem.findAllElements('invoiceNetAmountHUF', namespace: '*').map((e) => e.innerText).firstOrNull;
        final vatStr = elem.findAllElements('invoiceVatAmount', namespace: '*').map((e) => e.innerText).firstOrNull;
        final vatHufStr = elem.findAllElements('invoiceVatAmountHUF', namespace: '*').map((e) => e.innerText).firstOrNull;
        final transId = elem.findAllElements('transactionId', namespace: '*').map((e) => e.innerText).firstOrNull;
        final idxStr = elem.findAllElements('index', namespace: '*').map((e) => e.innerText).firstOrNull;
        final origNum = elem.findAllElements('originalInvoiceNumber', namespace: '*').map((e) => e.innerText).firstOrNull;
        final modIdxStr = elem.findAllElements('modificationIndex', namespace: '*').map((e) => e.innerText).firstOrNull;
        final appearance = elem.findAllElements('invoiceAppearance', namespace: '*').map((e) => e.innerText).firstOrNull;
        final delivStr = elem.findAllElements('invoiceDeliveryDate', namespace: '*').map((e) => e.innerText).firstOrNull;

        DateTime? paymentDate;
        if (payStr != null && payStr.isNotEmpty) {
          try {
            paymentDate = DateTime.parse(payStr.split('T').first);
          } catch (_) {}
        }
        DateTime? deliveryDate;
        if (delivStr != null && delivStr.isNotEmpty) {
          try {
            deliveryDate = DateTime.parse(delivStr.split('T').first);
          } catch (_) {}
        }

        digests.add(InvoiceDigest(
          invoiceNumber: invNum,
          invoiceOperation: op,
          invoiceCategory: cat,
          invoiceIssueDate: issueDate ?? DateTime.now(),
          supplierTaxNumber: suppTax,
          supplierName: suppName,
          customerTaxNumber: custTax?.isEmpty == true ? null : custTax,
          customerName: custName?.isEmpty == true ? null : custName,
          paymentMethod: payMethod?.isEmpty == true ? null : payMethod,
          paymentDate: paymentDate,
          invoiceAppearance: appearance?.isEmpty == true ? null : appearance,
          invoiceDeliveryDate: deliveryDate,
          currency: currency?.isEmpty == true ? null : currency,
          invoiceNetAmount: double.tryParse(netStr ?? ''),
          invoiceNetAmountHUF: double.tryParse(netHufStr ?? ''),
          invoiceVatAmount: double.tryParse(vatStr ?? ''),
          invoiceVatAmountHUF: double.tryParse(vatHufStr ?? ''),
          transactionId: transId?.isEmpty == true ? null : transId,
          index: int.tryParse(idxStr ?? ''),
          originalInvoiceNumber: origNum?.isEmpty == true ? null : origNum,
          modificationIndex: int.tryParse(modIdxStr ?? ''),
          insDate: insDate ?? DateTime.now(),
        ));
      }

      print('[NAV queryInvoiceDigest] funcCode=$funcCode, currentPage=$currentPage, availablePage=$availablePage, digests=${digests.length}');

      return NavQueryInvoiceDigestResponse(
        success: true,
        digests: digests,
        currentPage: currentPage,
        availablePage: availablePage,
      );
    } catch (e) {
      return NavQueryInvoiceDigestResponse(
        success: false,
        errorMessage: 'Válasz feldolgozási hiba: $e',
      );
    }
  }

  Future<NavTransactionStatusResponse> queryTransactionStatus(String transactionId) async {
    final requestId = _generateRequestId();
    final now = DateTime.now().toUtc();
    final timestamp = _getUtcTimestampFrom(now);
    final requestSignature = await _computeRequestSignature(requestId, now);

    const ns =
        'xmlns="http://schemas.nav.gov.hu/OSA/3.0/api" xmlns:ns2="http://schemas.nav.gov.hu/NTCA/1.0/common"';
    final req = '''
<?xml version="1.0" encoding="UTF-8"?>
<QueryTransactionStatusRequest $ns>
  <ns2:header>
    <ns2:requestId>$requestId</ns2:requestId>
    <ns2:timestamp>$timestamp</ns2:timestamp>
    <ns2:requestVersion>${NavConfig.requestVersion}</ns2:requestVersion>
    <ns2:headerVersion>1.0</ns2:headerVersion>
  </ns2:header>
  <ns2:user>
    <ns2:login>$login</ns2:login>
    <ns2:passwordHash cryptoType="SHA-512">${NavCrypto.sha512Hash(password)}</ns2:passwordHash>
    <ns2:taxNumber>$taxNumber</ns2:taxNumber>
    <ns2:requestSignature cryptoType="SHA3-512">$requestSignature</ns2:requestSignature>
  </ns2:user>
  <software>
    <softwareId>$softwareId</softwareId>
    <softwareName>$softwareName</softwareName>
    <softwareOperation>LOCAL_SOFTWARE</softwareOperation>
    <softwareMainVersion>$softwareVersion</softwareMainVersion>
    <softwareDevName>$softwareDevName</softwareDevName>
    <softwareDevContact>$softwareDevContact</softwareDevContact>
    <softwareDevCountryCode>$softwareDevCountryCode</softwareDevCountryCode>
  </software>
  <transactionId>$transactionId</transactionId>
  <returnOriginalRequest>false</returnOriginalRequest>
</QueryTransactionStatusRequest>''';

    final url = '$baseUrl/queryTransactionStatus';
    final response = await http.post(
      Uri.parse(url),
      headers: _getCommonHeaders(),
      body: req,
    );

    return _parseTransactionStatusResponse(response);
  }

  NavTransactionStatusResponse _parseTransactionStatusResponse(http.Response response) {
    if (response.statusCode != 200) {
      return NavTransactionStatusResponse(
        success: false,
        errorMessage: 'HTTP ${response.statusCode}: ${response.body}',
      );
    }

    try {
      final doc = XmlDocument.parse(response.body);
      final funcCode = doc.findAllElements('funcCode', namespace: '*').map((e) => e.innerText).firstOrNull;
      if (funcCode == 'ERROR') {
        final err = doc.findAllElements('errorCode', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final msg = doc.findAllElements('message', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        return NavTransactionStatusResponse(
          success: false,
          errorMessage: '$err: $msg',
        );
      }

      final processingResults = <String>[];
      for (final pr in doc.findAllElements('processingResult', namespace: '*')) {
        final index = pr.findAllElements('index', namespace: '*').map((e) => e.innerText).firstOrNull ?? '?';
        final status = pr.findAllElements('invoiceStatus', namespace: '*').map((e) => e.innerText).firstOrNull ?? '?';

        final messages = <String>[];
        for (final tm in pr.findAllElements('technicalValidationMessages', namespace: '*')) {
          final code = tm.findAllElements('validationResultCode', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
          final valMsg = tm.findAllElements('message', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
          messages.add('[$code] $valMsg');
        }
        for (final bm in pr.findAllElements('businessValidationMessages', namespace: '*')) {
          final code = bm.findAllElements('validationResultCode', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
          final valMsg = bm.findAllElements('message', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
          messages.add('[$code] $valMsg');
        }

        final msgStr = messages.isNotEmpty ? '\n  ${messages.join('\n  ')}' : '';
        processingResults.add('Index $index: $status$msgStr');
      }

      return NavTransactionStatusResponse(
        success: true,
        results: processingResults,
      );
    } catch (e) {
      return NavTransactionStatusResponse(
        success: false,
        errorMessage: 'Válasz feldolgozási hiba: $e',
      );
    }
  }

  NavManageInvoiceResponse _parseManageInvoiceResponse(http.Response response) {
    if (response.statusCode != 200) {
      return NavManageInvoiceResponse(
        success: false,
        errorMessage: 'HTTP ${response.statusCode}: ${response.body}',
      );
    }

    try {
      final doc = XmlDocument.parse(response.body);
      final funcCode = doc.findAllElements('funcCode', namespace: '*').map((e) => e.innerText).firstOrNull;
      if (funcCode == 'ERROR') {
        final err = doc.findAllElements('errorCode', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        final msg = doc.findAllElements('message', namespace: '*').map((e) => e.innerText).firstOrNull ?? '';
        return NavManageInvoiceResponse(
          success: false,
          errorMessage: '$err: $msg',
        );
      }

      final transId = doc.findAllElements('transactionId', namespace: '*').map((e) => e.innerText).firstOrNull;

      return NavManageInvoiceResponse(
        success: true,
        transactionId: transId,
      );
    } catch (e) {
      return NavManageInvoiceResponse(
        success: false,
        errorMessage: 'Válasz feldolgozási hiba: $e',
      );
    }
  }
}

class NavTokenResponse {
  final bool success;
  final String? token;
  final String? validFrom;
  final String? validTo;
  final String? errorMessage;

  NavTokenResponse({
    required this.success,
    this.token,
    this.validFrom,
    this.validTo,
    this.errorMessage,
  });
}

class NavManageInvoiceResponse {
  final bool success;
  final String? transactionId;
  final String? errorMessage;

  NavManageInvoiceResponse({
    required this.success,
    this.transactionId,
    this.errorMessage,
  });
}

class NavTransactionStatusResponse {
  final bool success;
  final List<String> results;
  final String? errorMessage;

  NavTransactionStatusResponse({
    required this.success,
    this.results = const [],
    this.errorMessage,
  });
}

class NavQueryInvoiceDigestResponse {
  final bool success;
  final List<InvoiceDigest> digests;
  final int currentPage;
  final int availablePage;
  final String? errorMessage;

  NavQueryInvoiceDigestResponse({
    required this.success,
    this.digests = const [],
    this.currentPage = 0,
    this.availablePage = 0,
    this.errorMessage,
  });
}
