import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cineqo/api/api_client.dart';
import 'package:cineqo/api/models.dart';
import 'package:cineqo/api/app_api.dart';

void main() {
  late List<http.Request> requests;

  AppApi apiWith(Map<String, Object? Function(http.Request)> routes) {
    requests = [];
    final client = MockClient((req) async {
      requests.add(req);
      final key = '${req.method} ${req.url.path}';
      final handler = routes[key];
      if (handler == null) {
        return http.Response(jsonEncode({'message': 'Not found'}), 404);
      }
      final body = handler(req);
      if (body is http.Response) return body;
      return http.Response(
        jsonEncode({'success': true, 'data': body}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    return AppApi(ApiClient(client: client, baseUrl: 'https://api.test'));
  }

  test(
    'login unwraps the success envelope and sends the token afterwards',
    () async {
      final api = apiWith({
        'POST /api/v1/auth/login': (_) => {
          'accessToken': 'abc',
          'tokenType': 'Bearer',
          'expiresIn': '7d',
          'user': {
            'id': 'u1',
            'name': null,
            'email': 'ada.lovelace@example.com',
            'role': 'USER',
            'videoQuotaLimit': 5,
            'videoQuotaUsed': 2,
            'createdAt': '2026-10-01T10:00:00Z',
          },
        },
        'GET /api/v1/auth/me': (_) => {
          'id': 'u1',
          'email': 'a@b.co',
          'role': 'ADMIN',
          'videoQuotaLimit': 1,
          'videoQuotaUsed': 0,
          'createdAt': '2026-10-01T10:00:00Z',
        },
      });
      final res = await api.login('ada.lovelace@example.com', 'pw');
      expect(res.token, 'abc');
      expect(res.user.name, 'Ada Lovelace');
      expect(res.user.quotaLeft, 3);

      api.client.token = res.token;
      final me = await api.me();
      expect(me.isAdmin, isTrue);
      expect(requests.last.headers['Authorization'], 'Bearer abc');
      expect(requests.first.headers.containsKey('Authorization'), isFalse);
    },
  );

  test('errors carry the server message and flag quota limits', () async {
    var expired = false;
    final api = apiWith({
      'POST /api/v1/videos': (_) => http.Response(
        jsonEncode({'statusCode': 403, 'message': 'Video quota exceeded'}),
        403,
      ),
      'GET /api/v1/history': (_) =>
          http.Response(jsonEncode({'message': 'Unauthorized'}), 401),
    });
    api.client.onUnauthorized = () => expired = true;

    await expectLater(
      api.createVideo(
        scriptId: 's',
        aspectRatio: VideoShape.portrait,
        durationSec: 8,
        idempotencyKey: 'k',
      ),
      throwsA(
        isA<ApiException>()
            .having((e) => e.isLimitReached, 'limit', isTrue)
            .having((e) => e.message, 'message', 'Video quota exceeded'),
      ),
    );
    final sent = jsonDecode(requests.last.body);
    expect(sent['aspectRatio'], 'RATIO_9_16');
    expect(requests.last.headers['X-Idempotency-Key'], 'k');

    await expectLater(api.history(), throwsA(isA<ApiException>()));
    expect(expired, isTrue);
  });

  test('saving a script keeps scene fields the app does not edit', () async {
    final api = apiWith({
      'PUT /api/v1/scripts/s1': (req) => {
        'id': 's1',
        'title': 'T',
        'ideaInput': 'idea',
        'scenes': (jsonDecode(req.body) as Map)['scenes'],
        'isEdited': true,
        'targetDurationSec': 8,
        'createdAt': '2026-10-01T10:00:00Z',
        'updatedAt': '2026-10-01T10:00:00Z',
      },
    });
    final script = Script.fromJson({
      'id': 's1',
      'title': 'T',
      'ideaInput': 'idea',
      'scenes': [
        {
          'sceneNumber': 1,
          'visualPrompt': 'v',
          'narration': 'n',
          'durationSec': 4,
          'shotType': 'wide',
          'transition': 'cut',
        },
      ],
      'createdAt': '2026-10-01T10:00:00Z',
      'updatedAt': '2026-10-01T10:00:00Z',
    });
    script.scenes.first.visual = 'edited';
    final saved = await api.updateScript(script);
    final sentScene = (jsonDecode(requests.last.body)['scenes'] as List).first;
    expect(sentScene['visualPrompt'], 'edited');
    expect(sentScene['shotType'], 'wide');
    expect(sentScene['transition'], 'cut');
    expect(saved.scenes.first.shotType, 'wide');
  });

  test('video jobs map status and scene progress', () {
    final job = VideoJob.fromJson({
      'id': 'v1',
      'scriptId': 's1',
      'scriptTitle': 'T',
      'status': 'PROCESSING',
      'aspectRatio': 'RATIO_1_1',
      'durationSec': 8,
      'totalScenes': 4,
      'completedScenes': 1,
      'createdAt': '2026-10-01T10:00:00Z',
      'updatedAt': '2026-10-01T10:00:00Z',
    });
    expect(job.inFlight, isTrue);
    expect(job.aspectRatio, VideoShape.square);
    expect(job.progress, 0.25);
    expect(job.progressLabel, 'Scene 1 of 4');

    final rejected = VideoJob.fromJson({
      'id': 'v2',
      'status': 'REJECTED_BY_PROVIDER',
    });
    expect(rejected.status, VideoStatus.failed);
    expect(rejected.rejected, isTrue);
    expect(rejected.failureReason, contains('content policy'));
  });

  test('history groups videos under their scripts, newest first', () async {
    final api = apiWith({
      'GET /api/v1/history': (_) => {
        'scripts': [
          {
            'id': 'a',
            'title': 'Old',
            'ideaInput': '',
            'scenes': [],
            'createdAt': '2026-10-01T10:00:00Z',
            'updatedAt': '2026-10-01T10:00:00Z',
          },
          {
            'id': 'b',
            'title': 'New',
            'ideaInput': '',
            'scenes': [],
            'createdAt': '2026-10-02T10:00:00Z',
            'updatedAt': '2026-10-03T10:00:00Z',
          },
        ],
        'videos': [
          {
            'id': 'v1',
            'scriptId': 'b',
            'status': 'FAILED',
            'createdAt': '2026-10-03T09:00:00Z',
          },
          {
            'id': 'v2',
            'scriptId': 'b',
            'status': 'COMPLETED',
            'createdAt': '2026-10-03T11:00:00Z',
          },
        ],
      },
      'GET /api/v1/chat/sessions/x': (_) => [
        {
          'id': 'm1',
          'role': 'system',
          'content': 'sys',
          'createdAt': '2026-10-01T10:00:00Z',
        },
        {
          'id': 'm2',
          'role': 'user',
          'content': 'hi',
          'createdAt': '2026-10-01T10:00:00Z',
        },
      ],
    });
    final entries = await api.history();
    expect(entries.map((e) => e.script.title), ['New', 'Old']);
    expect(entries.first.latestVideo!.id, 'v2');
    expect(entries.last.videos, isEmpty);

    final messages = await api.chatMessages('x');
    expect(messages.map((m) => m.content), ['hi']);
  });

  test('plans, payment verification and payment history', () async {
    final api = apiWith({
      'GET /api/v1/plans': (_) => {
        'tokenContractAddress': 'So11111111111111111111111111111111111111112',
        'destinationAddress': 'DestWallet123',
        'plans': [
          {
            'id': 'p1',
            'code': 'starter',
            'name': 'Starter',
            'description': 'd',
            'priceToken': '0.5',
            'billingInterval': 'MONTHLY',
            'videoQuota': 10,
            'hasPriorityQueue': false,
          },
        ],
      },
      'POST /api/v1/payments/verify-hash': (req) => {
        'transactionId': 't1',
        'planName': 'Starter',
        'planCode': 'starter',
        'amountToken': '0.5',
        'newVideoQuotaLimit': 15,
        'txHash': (jsonDecode(req.body) as Map)['txHash'],
        'destinationAddress': 'DestWallet123',
        'confirmedAt': '2026-10-14T10:00:00Z',
      },
      'GET /api/v1/payments/history': (_) => {
        'items': [
          {
            'id': 'a',
            'planName': 'Starter',
            'amountToken': '0.5',
            'status': 'CONFIRMED',
            'txHash': 'h1',
            'fromAddress': 'x',
            'toAddress': 'y',
            'createdAt': '2026-10-01T10:00:00Z',
          },
          {
            'id': 'b',
            'planName': 'Pro',
            'amountToken': '2',
            'status': 'FAILED',
            'txHash': 'h2',
            'fromAddress': 'x',
            'toAddress': 'y',
            'createdAt': '2026-10-05T10:00:00Z',
          },
        ],
        'total': 2,
      },
    });
    final catalog = await api.plans();
    expect(catalog.canPay, isTrue);
    expect(catalog.plans.single.intervalLabel, 'per month');

    final paid = await api.verifyPayment('p1', 'abc123');
    expect(jsonDecode(requests.last.body), {
      'planId': 'p1',
      'txHash': 'abc123',
    });
    expect(paid.newLimit, 15);

    final history = await api.paymentHistory();
    expect(history.map((p) => p.planName), ['Pro', 'Starter']);
    expect(history.first.confirmed, isFalse);
  });

  test('matches the web app on envelopes, video options and progress', () {
    expect(
      ApiClient.unwrap({
        'success': true,
        'statusCode': 200,
        'data': 1,
        'timestamp': 't',
      }),
      1,
    );
    final withMeta = {
      'success': true,
      'data': [1],
      'meta': {'total': 1},
    };
    expect(ApiClient.unwrap(withMeta), withMeta);

    final o = VideoOptions.fromJson({
      'allowedAspectRatios': ['RATIO_1_1', 'RATIO_9_16', 'RATIO_16_9'],
      'allowedDurations': [
        [4, '8'],
        10,
        0,
      ],
      'defaultQuotaLimit': 5,
    }, null);
    expect(o.aspectRatios, [VideoShape.landscape, VideoShape.portrait]);
    expect(o.durations, [4, 8, 10]);
    expect(o.limit, 5);
    expect(
      VideoOptions.fromJson({
        'allowedDurations': [12, 15],
      }, null).durations,
      [12, 15],
    );
    expect(VideoOptions.fromJson({'allowedDurations': []}, null).durations, [
      5,
      8,
    ]);

    expect(
      VideoJob.fromJson({'status': 'COMPLETED', 'totalScenes': 0}).progress,
      1,
    );
    expect(
      VideoJob.fromJson({
        'status': 'PROCESSING',
        'totalScenes': 0,
        'completedScenes': 0,
      }).progress,
      isNull,
    );
  });

  test('error messages given as a list are joined', () {
    final e = ApiException.fromResponse(400, {
      'message': ['name must be longer', 'password too short'],
      'code': 'HTTP_ERROR',
    });
    expect(e.message, 'name must be longer. password too short');
    expect(e.code, 'VALIDATION_FAILED');
  });

  test(
    'explore sends the signed-in token (the endpoint requires auth)',
    () async {
      final api = apiWith({
        'GET /api/v1/explore': (_) => {'showcase': []},
      });
      api.client.token = 'tok';

      await api.explore();

      expect(requests.single.headers['Authorization'], 'Bearer tok');
    },
  );

  test(
    'reportContent posts the report with an optional id and details',
    () async {
      final api = apiWith({
        'POST /api/v1/reports': (_) => {
          'report': {'id': 'r1', 'status': 'OPEN'},
        },
      });
      api.client.token = 'tok';

      await api.reportContent(
        targetType: 'IMAGE',
        targetId: 'img-1',
        reason: 'HATE',
        details: '  offensive  ',
      );
      await api.reportContent(targetType: 'CHAT_MESSAGE', reason: 'OTHER');

      expect(requests, hasLength(2));
      expect(requests[0].headers['Authorization'], 'Bearer tok');
      expect(jsonDecode(requests[0].body), {
        'targetType': 'IMAGE',
        'targetId': 'img-1',
        'reason': 'HATE',
        'details': 'offensive',
      });
      expect(jsonDecode(requests[1].body), {
        'targetType': 'CHAT_MESSAGE',
        'reason': 'OTHER',
      });
    },
  );

  test('free plan usage maps allowances and unlimited accounts', () async {
    final api = apiWith({
      'GET /api/v1/usage': (_) => {
        'plan': 'FREE',
        'billingEnabled': false,
        'limitsApply': true,
        'maxVideoSeconds': 30,
        'chat': {'used': 5, 'limit': 20, 'remaining': 15},
        'images': {'used': 2, 'limit': 2, 'remaining': 0},
        'videos': {'used': 0, 'limit': 1, 'remaining': 1},
        'resetsAt': '2026-12-12T00:00:00Z',
      },
    });
    final u = await api.usage();
    expect(u.limitsApply, isTrue);
    expect(u.maxVideoSeconds, 30);
    expect(u.chat.remaining, 15);
    expect(u.images.exhausted, isTrue);
    expect(u.videos.exhausted, isFalse);
    expect(u.resetsAt, isNotNull);

    final admin = FreeTierUsage.fromJson({
      'limitsApply': false,
      'chat': {'used': 40, 'limit': null, 'remaining': null},
    });
    expect(admin.chat.limited, isFalse);
    expect(admin.chat.exhausted, isFalse);
  });
}
