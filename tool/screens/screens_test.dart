// Renders the main screens to PNGs for design review (not part of the test suite).
//
//   flutter test tool/screens/screens_test.dart --update-goldens
//
// Output: tool/screens/out/*.png
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cineqo/api/api_client.dart';
import 'package:cineqo/api/app_api.dart';
import 'package:cineqo/api/models.dart';
import 'package:cineqo/main.dart';
import 'package:cineqo/state/auth_controller.dart';
import 'package:cineqo/state/onboarding_controller.dart';
import 'package:cineqo/state/theme_controller.dart';
import 'package:cineqo/wallet/dex_wallet.dart';

Future<void> _loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File(f).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

final _now = DateTime.now().toUtc();
String _ago(Duration d) => _now.subtract(d).toIso8601String();

final _user = {
  'id': 'u1',
  'name': 'Ada Okafor',
  'email': 'ada@example.com',
  'role': 'USER',
  'videoQuotaLimit': 25,
  'videoQuotaUsed': 7,
  'createdAt': _ago(const Duration(days: 40)),
};

final _scripts = [
  {
    'id': 's1',
    'title': 'Lagos Rooftop Dawn Run',
    'ideaInput': 'A runner crossing misty Lagos rooftops at sunrise',
    'targetDurationSec': 30,
    'scenes': [
      {'sceneNumber': 1, 'visualPrompt': 'Wide aerial of Lagos at first light, mist over rooftops', 'narration': 'The city is still asleep.', 'durationSec': 8},
      {'sceneNumber': 2, 'visualPrompt': 'Tracking shot of a runner leaping between rooftops', 'narration': 'But she is already moving.', 'durationSec': 8},
      {'sceneNumber': 3, 'visualPrompt': 'Close-up of her face lit by the rising sun', 'narration': 'Every morning, a new line.', 'durationSec': 7},
    ],
    'createdAt': _ago(const Duration(hours: 3)),
    'updatedAt': _ago(const Duration(hours: 2)),
  },
  {
    'id': 's2',
    'title': 'Midnight Coffee Shop',
    'ideaInput': '15-second ad for a late-night coffee shop',
    'targetDurationSec': 15,
    'scenes': [
      {'sceneNumber': 1, 'visualPrompt': 'Steam rising from a cup under warm tungsten light', 'narration': 'Open late.', 'durationSec': 8},
    ],
    'createdAt': _ago(const Duration(days: 2)),
    'updatedAt': _ago(const Duration(days: 2)),
  },
];

final _videos = [
  {
    'id': 'v1',
    'scriptId': 's1',
    'status': 'COMPLETED',
    'aspectRatio': 'RATIO_9_16',
    'durationSec': 30,
    'progress': 100,
    'completedScenes': 4,
    'totalScenes': 4,
    'fileSizeBytes': 18400000,
    'createdAt': _ago(const Duration(hours: 2)),
    'updatedAt': _ago(const Duration(hours: 2)),
  },
  {
    'id': 'v2',
    'scriptId': 's2',
    'status': 'PROCESSING',
    'aspectRatio': 'RATIO_16_9',
    'durationSec': 15,
    'progress': 62,
    'completedScenes': 1,
    'totalScenes': 2,
    'createdAt': _ago(const Duration(minutes: 4)),
    'updatedAt': _ago(const Duration(minutes: 1)),
  },
];

final _showcase = [
  {'id': 'a', 'title': 'Rain-Soaked Shibuya Relic', 'category': 'Sci-Fi Noir', 'mode': 'VIDEO', 'prompt': 'Anamorphic 35mm night shot of a lone detective in a rain-drenched Tokyo alley.', 'aspectRatio': 'RATIO_16_9', 'cameraMovement': 'SLOW_PUSH_IN', 'stylePreset': 'Cyberpunk Neon', 'durationSec': 6, 'accentHex': '#E8175D'},
  {'id': 'b', 'title': 'Sahara Astronaut', 'category': 'Character', 'mode': 'IMAGE', 'prompt': 'Editorial portrait of a weathered astronaut in desert linen, golden hour.', 'aspectRatio': 'RATIO_9_16', 'cameraMovement': 'STATIC', 'stylePreset': 'Golden Hour', 'durationSec': 5, 'accentHex': '#F59E0B'},
  {'id': 'c', 'title': 'Lagos Skyline Dawn Run', 'category': 'Action', 'mode': 'SCRIPT', 'prompt': 'A 3-scene commercial following a runner across misty rooftops.', 'aspectRatio': 'RATIO_9_16', 'cameraMovement': 'TRACKING', 'stylePreset': '35mm Anamorphic', 'durationSec': 15, 'accentHex': '#38BDF8'},
  {'id': 'd', 'title': 'Midnight Bioluminescent Dive', 'category': 'Nature', 'mode': 'VIDEO', 'prompt': 'Gliding through a bioluminescent coral canyon at midnight.', 'aspectRatio': 'RATIO_16_9', 'cameraMovement': 'DRONE_AERIAL', 'stylePreset': '35mm Anamorphic', 'durationSec': 8, 'accentHex': '#10B981'},
];

final _plans = {
  'plans': [
    {'id': 'p1', 'name': 'Creator', 'description': 'For solo creators making daily shorts.', 'priceToken': '0.15', 'billingInterval': 'MONTHLY', 'videoQuota': 25, 'hasPriorityQueue': false, 'isActive': true},
    {'id': 'p2', 'name': 'Pro', 'description': 'High volume with priority rendering.', 'priceToken': '0.45', 'billingInterval': 'MONTHLY', 'videoQuota': 100, 'hasPriorityQueue': true, 'isActive': true},
    {'id': 'p3', 'name': 'Studio', 'description': 'For agencies and production teams.', 'priceToken': '1.20', 'billingInterval': 'MONTHLY', 'videoQuota': 300, 'hasPriorityQueue': true, 'isActive': true},
  ],
  'destinationAddress': '7xKXtg2CW87d97TXJSDpbD5jBkheTqA83TZRuJosgAsU',
  'tokenContractAddress': 'SOL',
};

Object? _route(http.Request req) {
  final p = req.url.path.replaceFirst('/api/v1', '');
  switch ('${req.method} $p') {
    case 'GET /auth/me':
      return _user;
    case 'GET /history':
      return {'scripts': _scripts, 'videos': _videos, 'images': []};
    case 'GET /explore':
      return {'showcase': _showcase};
    case 'GET /plans':
      return _plans;
    case 'GET /usage':
      return {
        'plan': 'FREE',
        'billingEnabled': false,
        'limitsApply': true,
        'maxVideoSeconds': 30,
        'chat': {'used': 6, 'limit': 20, 'remaining': 14},
        'images': {'used': 1, 'limit': 2, 'remaining': 1},
        'videos': {'used': 0, 'limit': 1, 'remaining': 1},
        'resetsAt': _ago(const Duration(hours: -9)),
      };
    case 'GET /plans/my-subscription':
      return {'videoQuotaUsed': 7, 'videoQuotaLimit': 25, 'videoQuotaRemaining': 18, 'activePlan': (_plans['plans'] as List).first, 'subscriptionStatus': 'ACTIVE', 'currentPeriodEnd': _ago(const Duration(days: -21))};
    case 'GET /chat/sessions':
      return {'sessions': []};
    case 'GET /images':
      return {'items': []};
    case 'GET /videos/options':
      return {'allowedAspectRatios': ['RATIO_16_9', 'RATIO_9_16', 'RATIO_1_1'], 'allowedDurations': [6, 8, 15, 30, 60], 'allowedCameraMovements': ['AUTO', 'SLOW_PUSH_IN', 'TRACKING'], 'allowedImageStyles': ['35mm Anamorphic', 'Golden Hour'], 'defaultQuotaLimit': 5};
    case 'GET /user/preferences':
      return {'favoriteGenres': ['Drama'], 'preferredVisualStyles': ['35mm Anamorphic'], 'averageSceneDurationSec': 6, 'scriptsGenerated': 2};
    case 'GET /payments/history':
      return {'items': []};
  }
  return null;
}

Future<void> _pump(WidgetTester tester, {required bool signedIn, ThemeMode mode = ThemeMode.dark}) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (call) async => call.method == 'readAll' ? <String, String>{} : null,
  );
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final client = MockClient((req) async {
    final body = _route(req);
    if (body == null) return http.Response(jsonEncode({'message': 'Not found'}), 404);
    return http.Response(jsonEncode({'success': true, 'data': body}), 200, headers: {'content-type': 'application/json'});
  });
  final api = AppApi(ApiClient(client: client, baseUrl: 'https://api.test'));
  final auth = AuthController(api)..status = signedIn ? AuthStatus.signedIn : AuthStatus.signedOut;
  if (signedIn) {
    api.client.token = 'tok';
    auth.user = User.fromJson(_user);
  }
  final theme = ThemeController()..mode = mode;
  await tester.pumpWidget(
    MainApp(
      api: api,
      auth: auth,
      theme: theme,
      onboarding: OnboardingController()
        ..loaded = true
        ..seen = true,
      wallet: DexWallet(),
    ),
  );
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
}

void main() {
  setUpAll(() async {
    const fonts = 'assets/fonts';
    await _loadFont('DMSans', [
      '$fonts/DMSans-Regular.ttf',
      '$fonts/DMSans-Medium.ttf',
      '$fonts/DMSans-SemiBold.ttf',
      '$fonts/DMSans-Bold.ttf',
    ]);
    final sdk = Platform.environment['FLUTTER_ROOT'] ?? 'C:/flutter';
    await _loadFont('MaterialIcons', ['$sdk/bin/cache/artifacts/material_fonts/materialicons-regular.otf']);
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    final m = mode == ThemeMode.dark ? 'dark' : 'light';

    testWidgets('login $m', (tester) async {
      await _pump(tester, signedIn: false, mode: mode);
      await _shot(tester, '${m}_01_login');
    });

    testWidgets('tabs $m', (tester) async {
      await _pump(tester, signedIn: true, mode: mode);
      await _shot(tester, '${m}_02_explore');
      await _tab(tester, 'Script');
      await _shot(tester, '${m}_03_script');
      await _tab(tester, 'Image');
      await _shot(tester, '${m}_04_image');
      await _tab(tester, 'Video');
      await _shot(tester, '${m}_05_video');
      await _tab(tester, 'Profile');
      await _shot(tester, '${m}_06_profile');
    });
  }
}
