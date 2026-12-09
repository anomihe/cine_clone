import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cineqo/api/api_client.dart';
import 'package:cineqo/api/models.dart';
import 'package:cineqo/api/app_api.dart';
import 'package:cineqo/utils/pow_solver.dart';

/// One test per API call the app makes: the request it sends (method, path, token, body)
/// and what it reads back from a reply shaped like the live API's.
void main() {
  late List<http.Request> sent;

  const user = {
    'id': 'u1',
    'name': 'Ada Okafor',
    'email': 'ada@example.com',
    'role': 'USER',
    'videoQuotaLimit': 10,
    'videoQuotaUsed': 3,
    'createdAt': '2026-10-01T10:00:00Z',
  };
  const script = {
    'id': 's1',
    'title': 'Fire at Dawn',
    'ideaInput': 'A street food vendor at sunrise',
    'sessionId': 'c1',
    'scenes': [
      {
        'sceneNumber': 1,
        'visualPrompt': 'Wide shot of a market',
        'narration': 'Lagos wakes up.',
        'durationSec': 4,
        'shotType': 'wide',
      },
    ],
    'createdAt': '2026-10-02T10:00:00Z',
    'updatedAt': '2026-10-02T11:00:00Z',
  };
  const job = {
    'id': 'v1',
    'scriptId': 's1',
    'status': 'PROCESSING',
    'aspectRatio': 'RATIO_9_16',
    'durationSec': 8,
    'completedScenes': 1,
    'totalScenes': 2,
    'createdAt': '2026-10-02T12:00:00Z',
  };

  AppApi apiWith(Object? Function(http.Request) reply) {
    sent = [];
    final client = MockClient((req) async {
      sent.add(req);
      final body = reply(req);
      if (body is http.Response) return body;
      return http.Response(
        jsonEncode({
          'success': true,
          'statusCode': 200,
          'data': body,
          'timestamp': '2026-10-18T10:00:00Z',
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    return AppApi(ApiClient(client: client, baseUrl: 'https://api.test'))
      ..client.token = 'tok';
  }

  http.Request only() {
    expect(sent, hasLength(1));
    return sent.single;
  }

  void expectCall(String method, String path, {bool auth = true}) {
    final r = only();
    expect('${r.method} ${r.url.path}', '$method /api/v1$path');
    expect(r.url.host, 'api.test');
    expect(
      r.headers['Authorization'],
      auth ? 'Bearer tok' : isNull,
      reason: auth ? 'needs the token' : 'must not send the token',
    );
  }

  Map<String, dynamic> body() => jsonDecode(only().body);

  group('auth', () {
    test('login', () async {
      final api = apiWith(
        (_) => {'accessToken': 'new', 'tokenType': 'Bearer', 'user': user},
      );
      final res = await api.login('ada@example.com', 'pw');
      expectCall('POST', '/auth/login', auth: false);
      expect(body(), {'email': 'ada@example.com', 'password': 'pw'});
      expect(res.token, 'new');
      expect(res.user.email, 'ada@example.com');
    });

    test('register sends the joined name', () async {
      final api = apiWith((_) => {'accessToken': 'new', 'user': user});
      final res = await api.register('Ada Okafor', 'ada@example.com', 'pw');
      expectCall('POST', '/auth/register', auth: false);
      expect(body(), {
        'name': 'Ada Okafor',
        'email': 'ada@example.com',
        'password': 'pw',
      });
      expect(res.user.id, 'u1');
    });

    test('2-step challenge + PoW + OTP registration endpoints', () async {
      final challengeSolution = await PowSolver.solve(
        challengeId: 'cid-123',
        nonce: 'abcd1234',
        difficulty: 8,
      );
      final digest = sha256.convert(
        utf8.encode('cid-123:abcd1234:$challengeSolution'),
      );
      expect(digest.bytes.first, 0);

      final api1 = apiWith(
        (_) => {
          'challengeId': 'cid-123',
          'nonce': 'abcd1234',
          'difficulty': 8,
          'minSolveTimeMs': 800,
          'expiresInSeconds': 300,
          'turnstileRequired': false,
          'appCheckRequired': false,
        },
      );
      final ch = await api1.authChallenge();
      expectCall('GET', '/auth/challenge', auth: false);
      expect(ch.challengeId, 'cid-123');
      expect(ch.difficulty, 8);

      final api2 = apiWith(
        (_) => {
          'verificationRequired': true,
          'email': 'ada@example.com',
          'message': 'We sent a 6-digit verification code to your email.',
          'expiresInSeconds': 600,
          'resendCooldownSeconds': 60,
        },
      );
      final pending = await api2.initiateRegistration(
        name: 'Ada Okafor',
        email: 'ada@example.com',
        password: 'StrongPass123',
        challengeId: 'cid-123',
        powSolution: challengeSolution,
      );
      expectCall('POST', '/auth/register/initiate', auth: false);
      expect(body(), {
        'name': 'Ada Okafor',
        'email': 'ada@example.com',
        'password': 'StrongPass123',
        'challengeId': 'cid-123',
        'powSolution': challengeSolution,
        'website': '',
      });
      expect(pending.verificationRequired, isTrue);

      final api3 = apiWith((_) => {'accessToken': 'verified-tok', 'user': user});
      final verified = await api3.verifyRegistration(
        email: 'ada@example.com',
        code: '482910',
      );
      expectCall('POST', '/auth/register/verify', auth: false);
      expect(body(), {'email': 'ada@example.com', 'code': '482910'});
      expect(verified.token, 'verified-tok');
    });

    test('forgot password', () async {
      final api = apiWith((_) => {'message': 'sent'});
      await api.forgotPassword('ada@example.com');
      expectCall('POST', '/auth/forgot-password', auth: false);
      expect(body(), {'email': 'ada@example.com'});
    });

    test('reset password', () async {
      final api = apiWith((_) => {'message': 'ok'});
      await api.resetPassword('code123', 'newpw');
      expectCall('POST', '/auth/reset-password', auth: false);
      expect(body(), {'token': 'code123', 'newPassword': 'newpw'});
    });

    test('delete account sends the password with the token', () async {
      final api = apiWith((_) => null);
      await api.deleteAccount(password: 'pw');
      expectCall('DELETE', '/auth/me');
      expect(body(), {'password': 'pw'});
    });

    test('me', () async {
      final api = apiWith((_) => user);
      final me = await api.me();
      expectCall('GET', '/auth/me');
      expect(me.quotaLimit, 10);
      expect(me.quotaUsed, 3);
    });
  });

  group('chat', () {
    test('send a message, first and follow-up', () async {
      final api = apiWith(
        (_) => {
          'sessionId': 'c1',
          'reply': 'Love it. Morning or night?',
          'sessionTitle': 'Street food',
          'recentMessages': [],
        },
      );
      final r = await api.chat('A street food vendor');
      expectCall('POST', '/chat');
      expect(body(), {'message': 'A street food vendor'});
      expect(r.sessionId, 'c1');
      expect(r.reply.content, 'Love it. Morning or night?');

      sent.clear();
      await api.chat('Morning', sessionId: 'c1');
      expect(body(), {'message': 'Morning', 'sessionId': 'c1'});
    });

    test('past chats, newest first', () async {
      final api = apiWith(
        (_) => [
          {'id': 'old', 'title': 'Old', 'updatedAt': '2026-10-01T10:00:00Z'},
          {'id': 'new', 'title': '', 'updatedAt': '2026-10-03T10:00:00Z'},
        ],
      );
      final list = await api.chatSessions();
      expectCall('GET', '/chat/sessions');
      expect(list.map((s) => s.id), ['new', 'old']);
      expect(list.first.title, 'Untitled chat');
    });

    test('one chat\'s messages, without system messages', () async {
      final api = apiWith(
        (_) => {
          'id': 'c1',
          'messages': [
            {'id': 'm0', 'role': 'system', 'content': 'x'},
            {'id': 'm1', 'role': 'user', 'content': 'Hi'},
            {'id': 'm2', 'role': 'assistant', 'content': 'Hello'},
          ],
        },
      );
      final msgs = await api.chatMessages('c1');
      expectCall('GET', '/chat/sessions/c1');
      expect(msgs.map((m) => m.id), ['m1', 'm2']);
    });
  });

  group('scripts', () {
    test('generate', () async {
      final api = apiWith((_) => script);
      final s = await api.generateScript('A vendor', sessionId: 'c1');
      expectCall('POST', '/scripts/generate');
      expect(body(), {'idea': 'A vendor', 'sessionId': 'c1'});
      expect(s.title, 'Fire at Dawn');
      expect(s.scenes.single.visual, 'Wide shot of a market');
    });

    test('get', () async {
      final api = apiWith((_) => script);
      final s = await api.getScript('s1');
      expectCall('GET', '/scripts/s1');
      expect(s.idea, 'A street food vendor at sunrise');
    });

    test('save edits', () async {
      final api = apiWith((_) => script);
      final s = Script.fromJson(script)..title = 'New title';
      s.scenes.single.narration = 'Edited.';
      await api.updateScript(s);
      expectCall('PUT', '/scripts/s1');
      final b = body();
      expect(b['title'], 'New title');
      final scene = (b['scenes'] as List).single as Map;
      expect(scene['narration'], 'Edited.');
      expect(scene['sceneNumber'], 1);
      expect(scene['shotType'], 'wide', reason: 'keeps fields the app hides');
    });
  });

  group('videos', () {
    test('options use the backend list of lengths', () async {
      final api = apiWith(
        (r) => r.url.path.endsWith('/auth/me')
            ? user
            : {
                'allowedAspectRatios': ['RATIO_16_9', 'RATIO_9_16'],
                'allowedDurations': [4, 6, 8, 12],
              },
      );
      final o = await api.videoOptions();
      expect(
        sent.map((r) => '${r.method} ${r.url.path}'),
        unorderedEquals(['GET /api/v1/videos/options', 'GET /api/v1/auth/me']),
      );
      expect(o.durations, [4, 6, 8, 12]);
    });

    test('create, with an idempotency key', () async {
      final api = apiWith((_) => {...job, 'status': 'QUEUED'});
      final v = await api.createVideo(
        scriptId: 's1',
        aspectRatio: VideoShape.portrait,
        durationSec: 8,
        idempotencyKey: 'key-1',
      );
      expectCall('POST', '/videos');
      expect(only().headers['X-Idempotency-Key'], 'key-1');
      expect(body(), {
        'scriptId': 's1',
        'aspectRatio': 'RATIO_9_16',
        'durationSec': 8,
      });
      expect(v.status, VideoStatus.queued);
    });

    test('poll status with scene progress', () async {
      final api = apiWith((_) => job);
      final v = await api.video('v1');
      expectCall('GET', '/videos/v1');
      expect(v.status, VideoStatus.processing);
      expect(v.progress, 0.5);
    });

    test('download the file', () async {
      final api = apiWith((_) => http.Response.bytes([1, 2, 3], 200));
      final bytes = await api.videoFile('v1');
      expectCall('GET', '/videos/v1/file');
      expect(bytes, [1, 2, 3]);
      expect(
        api.videoFileUrl('v1').toString(),
        'https://api.test/api/v1/videos/v1/file',
      );
    });
  });

  group('plans and payments', () {
    test('plans', () async {
      final api = apiWith(
        (_) => {
          'destinationAddress': 'Wallet123',
          'plans': [
            {'id': 'p1', 'name': 'Starter', 'isActive': true, 'videoQuota': 20},
            {'id': 'p2', 'name': 'Old', 'isActive': false},
          ],
        },
      );
      final c = await api.plans();
      expectCall('GET', '/plans');
      expect(c.plans.map((p) => p.id), ['p1'], reason: 'active plans only');
    });

    test('my subscription', () async {
      final api = apiWith(
        (_) => {
          'videoQuotaUsed': 3,
          'videoQuotaLimit': 10,
          'videoQuotaRemaining': 7,
          'subscriptionStatus': 'ACTIVE',
        },
      );
      final s = await api.mySubscription();
      expectCall('GET', '/plans/my-subscription');
      expect(s!.remaining, 7);
    });

    test('verify a payment', () async {
      final api = apiWith(
        (_) => {'transactionId': 't1', 'status': 'CONFIRMED'},
      );
      await api.verifyPayment('p1', '0xabc');
      expectCall('POST', '/payments/verify-hash');
      expect(body(), {'planId': 'p1', 'txHash': '0xabc'});
    });

    test('payment history', () async {
      final api = apiWith((_) => {'items': []});
      expect(await api.paymentHistory(), isEmpty);
      expectCall('GET', '/payments/history');
    });
  });

  group('preferences and history', () {
    test('read preferences', () async {
      final api = apiWith(
        (_) => {
          'favoriteGenres': ['Drama'],
          'preferredVisualStyles': ['Noir'],
          'preferredPacing': 'Fast',
          'averageSceneDurationSec': 6,
        },
      );
      final p = await api.preferences();
      expectCall('GET', '/user/preferences');
      expect(p.favoriteGenres, ['Drama']);
      expect(p.sceneDurationSec, 6);
    });

    test('save preferences', () async {
      final api = apiWith((_) => {});
      await api.updatePreferences(
        Preferences(favoriteGenres: ['Drama'], tone: 'Calm'),
      );
      expectCall('PUT', '/user/preferences');
      expect(body(), {
        'favoriteGenres': ['Drama'],
        'preferredVisualStyles': [],
        'preferredNarrativeTone': 'Calm',
        'averageSceneDurationSec': 5,
      });
    });

    test('history', () async {
      final api = apiWith(
        (_) => {
          'scripts': [script],
          'videos': [job],
        },
      );
      final h = await api.history();
      expectCall('GET', '/history');
      expect(h.single.videos.single.id, 'v1');
    });
  });

  group('failures', () {
    test('an expired token signs the person out', () async {
      var expired = false;
      final api = apiWith(
        (_) => http.Response(jsonEncode({'message': 'Unauthorized'}), 401),
      );
      api.client.onUnauthorized = () => expired = true;
      await expectLater(api.me(), throwsA(isA<ApiException>()));
      expect(expired, isTrue);
    });

    test('no connection gives the "could not reach" message', () async {
      final api = apiWith(
        (_) => throw http.ClientException('Failed host lookup'),
      );
      await expectLater(
        api.me(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isNetwork, 'isNetwork', isTrue)
              .having((e) => e.message, 'message', contains('could not reach')),
        ),
      );
    });
  });
}
