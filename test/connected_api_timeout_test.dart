import 'dart:async';

import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _Transport extends http.BaseClient {
  _Transport(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

void main() {
  for (final slowBody in [false, true]) {
    testWidgets(
      'deadline aborts delayed ${slowBody ? "body" : "headers"} without closing the client',
      (tester) async {
        var calls = 0;
        var aborted = false;
        final headers = Completer<http.StreamedResponse>();
        final body = StreamController<List<int>>();
        final client = _Transport((request) async {
          calls++;
          expect(request.followRedirects, isFalse);
          if (calls > 1) {
            return http.StreamedResponse(Stream.value([123, 125]), 200);
          }
          final signal = (request as http.Abortable).abortTrigger!;
          unawaited(
            signal.then((_) {
              aborted = true;
              if (slowBody) {
                body.addError(http.RequestAbortedException(request.url));
                unawaited(body.close());
              } else {
                headers.completeError(
                  http.RequestAbortedException(request.url),
                );
              }
            }),
          );
          if (slowBody) return http.StreamedResponse(body.stream, 200);
          return headers.future;
        });
        final api = ConnectedApi('https://example.test/api/v1', client);
        final first = expectLater(
          api.send('GET', ['profiles', 'me']),
          throwsA(isA<TimeoutException>()),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 9));
        expect(aborted, isFalse);
        await tester.pump(const Duration(seconds: 1));
        await first;
        expect(aborted, isTrue);
        expect(calls, 1);
        final retry = api.send('GET', ['profiles', 'me']);
        await tester.pump();
        expect(readApiObject(await retry), isEmpty);
        expect(calls, 2);
        if (!slowBody) unawaited(body.close());
      },
    );
  }
}
