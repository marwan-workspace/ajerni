// Chats show who the other person is, and the picture can be removed again.
import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/messages/conversation_screen.dart';
import 'package:ajerni_app/src/features/messages/messages_screen.dart';
import 'package:ajerni_app/src/features/profile/edit_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

http.Response _json(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  final sendKeys = <String>[];
  setUp(() {
    sendKeys.clear();
    SharedPreferences.setMockInitialValues({});
  });

  Future<List<String>> open(
    WidgetTester tester,
    Widget screen, {
    Object? contact = const {'name': 'Rana Khalil', 'avatarUrl': 'v1'},
    Locale locale = const Locale('en'),
  }) async {
    final calls = <String>[];
    String? mine = 'mine-1';
    final client = MockClient((request) async {
      final path = request.url.path.replaceFirst('/api/v1', '');
      calls.add('${request.method} $path');
      final conversation = {
        'id': 'c1', 'propertyId': 'p1', 'inquirerId': 'me', 'ownerId': 'rana', //
        'createdAt': '2026-12-25T10:00:00Z', 'contact': ?contact,
      };
      if (path == '/auth/v1/token') return _json({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600});
      final removing = request.method == 'DELETE' && path == '/profiles/me/picture';
      if (removing) mine = null;
      if (path == '/profiles/me' || removing) {
        return _json({'id': 'me', 'full_name': 'Sami Odeh', 'role': 'tenant', 'is_verified': false, 'avatar_url': mine});
      }
      if (path == '/profiles/me/details') return _json({'fullName': 'Sami Odeh', 'mobile': '', 'city': ''});
      if (path == '/profiles/rana/picture' || path == '/profiles/me/picture') {
        return http.Response.bytes(_png, 200, headers: {'content-type': 'image/webp'});
      }
      if (path == '/conversations') return _json({'items': [conversation], 'nextCursor': null});
      if (path == '/conversations/c1') return _json(conversation);
      if (path == '/conversations/c1/messages' && request.method == 'POST') {
        sendKeys.add(request.headers['idempotency-key']!);
        // The first reply gets lost.
        if (sendKeys.length == 1) throw http.ClientException('lost');
        return _json({
          'id': 'm${sendKeys.length}', 'senderId': 'me', 'createdAt': '2026-12-25T10:00:00Z', //
          'body': (jsonDecode(request.body) as Map<String, dynamic>)['body'] as String,
        }, 201);
      }
      if (path == '/conversations/c1/messages') {
        Map<String, Object> message(String id, String from) =>
            {'id': id, 'senderId': from, 'body': 'Message $id', 'createdAt': '2026-12-25T10:00:00Z'};
        return _json({
          'items': [message('3', 'me'), message('2', 'rana'), message('1', 'rana')],
          'nextCursor': null,
        });
      }
      return _json({'message': 'none'}, 404);
    });
    final container = ProviderContainer(
      overrides: [
        connectedAccountsEnabledProvider.overrideWithValue(true),
        connectedAccountRepositoryProvider.overrideWithValue(
          ConnectedAccountRepository(
            ConnectedApi('https://api.ajerni.test/api/v1', client),
            ConnectedApi('https://auth.ajerni.test', client),
            'sb_publishable_fixture',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.notifier).signIn('me@example.test', 'pw', role: UserRole.tenant);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.build(locale),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return calls;
  }

  int pictures(WidgetTester tester) =>
      tester.widgetList<CircleAvatar>(find.byType(CircleAvatar)).where((a) => a.foregroundImage != null).length;

  testWidgets('the list names the person and shows their picture', (tester) async {
    await open(tester, const ConnectedMessagesScreen());
    expect(find.text('Rana Khalil'), findsOneWidget);
    expect(find.text('Property owner'), findsOneWidget);
    expect(pictures(tester), 1);
  });

  testWidgets('an older backend without contacts still lists chats', (tester) async {
    final calls = await open(tester, const ConnectedMessagesScreen(), contact: null);
    expect(find.text('Property owner'), findsOneWidget);
    expect(calls.where((call) => call.endsWith('/picture')), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a chat shows one picture for each run of messages, downloaded once', (tester) async {
    final calls = await open(tester, const ConversationScreen(conversationId: 'c1'), locale: const Locale('ar'));
    expect(find.text('Rana Khalil'), findsOneWidget);
    // English text keeps its own direction in the Arabic app.
    expect(tester.widget<Text>(find.text('Message 1')).textDirection, TextDirection.ltr);
    // The title, their two messages together, and mine.
    expect(find.byType(CircleAvatar), findsNWidgets(3));
    expect(calls.where((call) => call == 'GET /profiles/rana/picture'), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('trying again after a lost reply cannot send a message twice', (tester) async {
    await open(tester, const ConversationScreen(conversationId: 'c1'));
    Future<void> send(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();
    }

    await send('Is it free?');
    await send('Is it free?');
    expect(sendKeys, hasLength(2));
    expect(sendKeys.toSet(), hasLength(1));
    // The same words sent again on purpose are a new message.
    await send('Is it free?');
    expect(sendKeys.toSet(), hasLength(2));
  });

  testWidgets('the picture can be removed from Edit profile', (tester) async {
    final calls = await open(tester, const EditProfileScreen());
    await tester.tap(find.text('Change profile picture'));
    await tester.pumpAndSettle();
    expect(find.text('Choose from gallery'), findsOneWidget);
    await tester.tap(find.text('Remove picture'));
    await tester.pumpAndSettle();
    expect(calls, contains('DELETE /profiles/me/picture'));
    expect(find.text('Profile picture removed.'), findsOneWidget);
    expect(find.text('Add profile picture'), findsOneWidget);
  });
}
