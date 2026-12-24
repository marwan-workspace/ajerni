import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_api.dart';

final agreementVerifierProvider = Provider<AgreementVerifier>(
  (ref) => AgreementVerifier(ref.watch(connectedApiProvider)),
);

enum AgreementVerification { matches, modified, notFound }

/// Checks a simulated issued agreement without sending its contents or
/// credentials. The QR text is never used as a network destination.
class AgreementVerifier {
  const AgreementVerifier(this._api);
  final ConnectedApi _api;

  static const maxBytes = 1048576;
  static const _route = 'agreement-verification';
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );
  static final _form = RegExp(r'<form data-digest="([0-9a-f]{64})">');

  String? documentId(String input) {
    final value = input.trim();
    final id = value.split('/').last;
    if (!_uuid.hasMatch(id)) return null;
    if (value == id) return id;
    // Earlier issued PDFs are immutable. Accept their exact trusted URL too.
    for (final route in const [_route, 'demo-agreement-verification']) {
      final url = _api.resolve([route, id]);
      if (value == url.toString()) return id;
      if (url.scheme == 'http' &&
          url.host == '10.0.2.2' &&
          value == url.replace(host: '127.0.0.1').toString()) {
        return id;
      }
    }
    return null;
  }

  static String _digest(List<int> pdf) {
    if (pdf.isEmpty || pdf.length > maxBytes) {
      throw const FormatException('Invalid agreement file size');
    }
    return sha256.convert(pdf).toString();
  }

  static bool matchesDigest(List<int> pdf, String digest) =>
      _digest(pdf) == digest;

  Future<AgreementVerification> verify(String input, List<int> pdf) async {
    final digest = _digest(pdf);
    final issued = await issuedDigest(input);
    if (issued == null) return AgreementVerification.notFound;
    return issued == digest
        ? AgreementVerification.matches
        : AgreementVerification.modified;
  }

  /// An issued reference alone says nothing about the user's copy of the PDF.
  Future<String?> issuedDigest(String input) async {
    final id = documentId(input);
    if (id == null) throw const FormatException('Invalid agreement reference');
    final response = await _api.send('GET', [_route, id], accept: 'text/html');
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw ConnectedApiException(response.statusCode);
    }
    // Same public digest used by the browser verifier. Never execute HTML.
    final type = response.headers['content-type']
        ?.split(';')
        .first
        .trim()
        .toLowerCase();
    if (type != 'text/html' || response.bodyBytes.length > 65536) {
      throw const ConnectedApiException(502);
    }
    final forms = _form.allMatches(response.body);
    if (forms.length != 1) throw const ConnectedApiException(502);
    return forms.single.group(1)!;
  }
}
