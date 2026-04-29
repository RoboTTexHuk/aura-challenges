import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show Platform, HttpHeaders, HttpClient, HttpClientRequest, HttpClientResponse;

import 'package:appsflyer_sdk/appsflyer_sdk.dart' as appsflyer_core;
import 'package:aurachallenge/pushChallenge.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show
    MethodChannel,
    SystemChrome,
    SystemUiOverlayStyle,
    MethodCall,
    VoidCallback;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;

import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz_zone;

import 'aurapp.dart';
import 'loaderTTloder.dart';

// ============================================================================
// Константы
// ============================================================================

const String sportChallengeLoadedOnceKey = 'loaded_once';
const String sportChallengeStatEndpoint = 'https://data.ncup.team/stat';
const String sportChallengeCachedFcmKey = 'cached_fcm';
const String sportChallengeCachedDeepKey = 'cached_deep_push_uri';

const Set<String> sportChallengeBankSchemes = {
  'td',
  'rbc',
  'cibc',
  'scotiabank',
  'bmo',
  'bmodigitalbanking',
  'desjardins',
  'tangerine',
  'nationalbank',
  'simplii',
  'dominotoronto',
};

const Set<String> sportChallengeBankDomains = {
  'td.com',
  'tdcanadatrust.com',
  'easyweb.td.com',
  'rbc.com',
  'royalbank.com',
  'online.royalbank.com',
  'cibc.com',
  'cibc.ca',
  'online.cibc.com',
  'scotiabank.com',
  'scotiaonline.scotiabank.com',
  'bmo.com',
  'bmo.ca',
  'bmodigitalbanking.com',
  'desjardins.com',
  'tangerine.ca',
  'nbc.ca',
  'nationalbank.ca',
  'simplii.com',
  'simplii.ca',
  'dominotoronto.com',
  'dominobank.com',
};

// ============================================================================
// Лёгкие сервисы
// ============================================================================

class SportChallengeLoggerService {
  static final SportChallengeLoggerService sharedInstance =
  SportChallengeLoggerService._internalConstructor();

  SportChallengeLoggerService._internalConstructor();

  factory SportChallengeLoggerService() => sharedInstance;

  final Connectivity sportChallengeConnectivity = Connectivity();

  void sportChallengeLogInfo(Object message) => print('[I] $message');

  void sportChallengeLogWarn(Object message) => print('[W] $message');

  void sportChallengeLogError(Object message) => print('[E] $message');
}

class SportChallengeNetworkService {
  final SportChallengeLoggerService sportChallengeLogger =
  SportChallengeLoggerService();

  Future<void> sportChallengePostJson(
      String url,
      Map<String, dynamic> data,
      ) async {
    try {
      await http.post(
        Uri.parse(url),
        headers: <String, String>{'Content-Type': 'application/json'},
        body: jsonEncode(data),
      );
    } catch (error) {
      sportChallengeLogger.sportChallengeLogError('postJson error: $error');
    }
  }
}

// ============================================================================
// Профиль устройства
// ============================================================================

class SportChallengeDeviceProfile {
  String? sportChallengeDeviceId;
  String? sportChallengeSessionId = 'retrocar-session';
  String? sportChallengePlatformName;
  String? sportChallengeOsVersion;
  String? sportChallengeAppVersion;
  String? sportChallengeLanguageCode;
  String? sportChallengeTimezoneName;
  bool sportChallengePushEnabled = false;

  bool sportChallengeSafeAreaEnabled = false;
  String? sportChallengeSafeAreaColor;
  bool sportChallengeSafeCashier = true;
  String? sportChallengeBaseUserAgent;

  Map<String, dynamic>? sportChallengeLastPushData;

  Map<String, dynamic>? sportChallengeSavels;

  Future<void> sportChallengeInitialize() async {
    final DeviceInfoPlugin sportChallengeDeviceInfoPlugin = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final AndroidDeviceInfo sportChallengeAndroidInfo =
      await sportChallengeDeviceInfoPlugin.androidInfo;
      sportChallengeDeviceId = sportChallengeAndroidInfo.id;
      sportChallengePlatformName = 'android';
      sportChallengeOsVersion = sportChallengeAndroidInfo.version.release;
    } else if (Platform.isIOS) {
      final IosDeviceInfo sportChallengeIosInfo =
      await sportChallengeDeviceInfoPlugin.iosInfo;
      sportChallengeDeviceId = sportChallengeIosInfo.identifierForVendor;
      sportChallengePlatformName = 'ios';
      sportChallengeOsVersion = sportChallengeIosInfo.systemVersion;
    }

    final PackageInfo sportChallengePackageInfo =
    await PackageInfo.fromPlatform();
    sportChallengeAppVersion = sportChallengePackageInfo.version;
    sportChallengeLanguageCode = Platform.localeName.split('_').first;
    sportChallengeTimezoneName = tz_zone.local.name;
    sportChallengeSessionId = 'test-${DateTime.now().millisecondsSinceEpoch}';
  }

  Map<String, dynamic> sportChallengeToMap({String? fcmToken}) =>
      <String, dynamic>{
        'fcm_token': fcmToken ?? 'missing_token',
        'device_id': sportChallengeDeviceId ?? 'missing_id',
        'app_name': 'aurachallenge',
        'instance_id': sportChallengeSessionId ?? 'missing_session',
        'platform': sportChallengePlatformName ?? 'missing_system',
        'os_version': sportChallengeOsVersion ?? 'missing_build',
        'app_version': '1.4.1' ?? 'missing_app',
        'language': sportChallengeLanguageCode ?? 'en',
        'timezone': sportChallengeTimezoneName ?? 'UTC',
        'push_enabled': sportChallengePushEnabled,
        'safe_area_native': sportChallengeSafeAreaEnabled,
        'useragent': sportChallengeBaseUserAgent ?? 'unknown_useragent',
        'savels': sportChallengeSavels ?? <String, dynamic>{},
        'fpscashier': sportChallengeSafeCashier,
      };
}

// ============================================================================
// AppsFlyer Spy
// ============================================================================

class SportChallengeAnalyticsSpyService {
  appsflyer_core.AppsFlyerOptions? sportChallengeAppsFlyerOptions;
  appsflyer_core.AppsflyerSdk? sportChallengeAppsFlyerSdk;

  String sportChallengeAppsFlyerUid = '';
  String sportChallengeAppsFlyerData = '';

  Map<String, dynamic>? sportChallengeAppsFlyerOneLinkData;

  void sportChallengeStartTracking({VoidCallback? onUpdate}) {
    final appsflyer_core.AppsFlyerOptions sportChallengeConfig =
    appsflyer_core.AppsFlyerOptions(
      afDevKey: 'qsBLmy7dAXDQhowM8V3ca4',
      appId: '6764563065',
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );

    sportChallengeAppsFlyerOptions = sportChallengeConfig;
    sportChallengeAppsFlyerSdk =
        appsflyer_core.AppsflyerSdk(sportChallengeConfig);

    sportChallengeAppsFlyerSdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );

    sportChallengeAppsFlyerSdk?.startSDK(
      onSuccess: () => SportChallengeLoggerService()
          .sportChallengeLogInfo('RetroCarAnalyticsSpy started'),
      onError: (int code, String msg) => SportChallengeLoggerService()
          .sportChallengeLogError('RetroCarAnalyticsSpy error $code: $msg'),
    );

    sportChallengeAppsFlyerSdk?.onInstallConversionData((dynamic value) {
      sportChallengeAppsFlyerData = value.toString();
      onUpdate?.call();
    });

    sportChallengeAppsFlyerSdk?.getAppsFlyerUID().then((dynamic value) {
      sportChallengeAppsFlyerUid = value.toString();
      onUpdate?.call();
    });
  }

  void sportChallengeSetOneLinkData(Map<String, dynamic> data) {
    sportChallengeAppsFlyerOneLinkData = data;
    SportChallengeLoggerService().sportChallengeLogInfo(
      'NcupAnalyticsSpyService: OneLink data updated: $data',
    );
  }
}

// ============================================================================
// FCM фон
// ============================================================================

@pragma('vm:entry-point')
Future<void> sportChallengeFcmBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  SportChallengeLoggerService()
      .sportChallengeLogInfo('bg-fcm: ${message.messageId}');
  SportChallengeLoggerService()
      .sportChallengeLogInfo('bg-data: ${message.data}');

  final dynamic sportChallengeLink = message.data['uri'];
  if (sportChallengeLink != null) {
    try {
      final SharedPreferences sportChallengePrefs =
      await SharedPreferences.getInstance();
      await sportChallengePrefs.setString(
        sportChallengeCachedDeepKey,
        sportChallengeLink.toString(),
      );
    } catch (e) {
      SportChallengeLoggerService()
          .sportChallengeLogError('bg-fcm save deep failed: $e');
    }
  }
}

// ============================================================================
// FCM Bridge — токен
// ============================================================================

class SportChallengeFcmBridge {
  final SportChallengeLoggerService sportChallengeLogger =
  SportChallengeLoggerService();

  static const MethodChannel _tokenChannel =
  MethodChannel('com.example.fcm/token');

  String? sportChallengeToken;
  final List<void Function(String)> sportChallengeTokenWaiters =
  <void Function(String)>[];

  String? get sportChallengeFcmToken => sportChallengeToken;

  Timer? _requestTimer;
  int _requestAttempts = 0;
  final int _maxAttempts = 10;

  SportChallengeFcmBridge() {
    _tokenChannel.setMethodCallHandler((MethodCall sportChallengeCall) async {
      if (sportChallengeCall.method == 'setToken') {
        final String sportChallengeTokenString =
        sportChallengeCall.arguments as String;
        sportChallengeLogger.sportChallengeLogInfo(
          'NcupFcmBridge: got token from native channel = $sportChallengeTokenString',
        );
        if (sportChallengeTokenString.isNotEmpty) {
          sportChallengeSetToken(sportChallengeTokenString);
        }
      }
    });

    sportChallengeRestoreToken();
    _requestNativeToken();
    _startRequestTimer();
  }

  Future<void> _requestNativeToken() async {
    try {
      sportChallengeLogger
          .sportChallengeLogInfo('NcupFcmBridge: request native getToken()');
      final String? token =
      await _tokenChannel.invokeMethod<String>('getToken');
      if (token != null && token.isNotEmpty) {
        sportChallengeLogger.sportChallengeLogInfo(
          'NcupFcmBridge: native getToken() returns $token',
        );
        sportChallengeSetToken(token);
      } else {
        sportChallengeLogger.sportChallengeLogWarn(
          'NcupFcmBridge: native getToken() returned empty',
        );
      }
    } catch (e) {
      sportChallengeLogger
          .sportChallengeLogWarn('NcupFcmBridge: getToken invoke error: $e');
    }
  }

  void _startRequestTimer() {
    _requestTimer?.cancel();
    _requestAttempts = 0;

    _requestTimer = Timer.periodic(const Duration(seconds: 5), (Timer t) async {
      if ((sportChallengeToken ?? '').isNotEmpty) {
        sportChallengeLogger.sportChallengeLogInfo(
          'NcupFcmBridge: token already set, stop request timer',
        );
        t.cancel();
        return;
      }

      if (_requestAttempts >= _maxAttempts) {
        sportChallengeLogger.sportChallengeLogWarn(
          'NcupFcmBridge: max getToken attempts reached, stop timer',
        );
        t.cancel();
        return;
      }

      _requestAttempts++;
      sportChallengeLogger.sportChallengeLogInfo(
        'NcupFcmBridge: retry getToken() attempt #$_requestAttempts',
      );
      await _requestNativeToken();
    });
  }

  Future<void> sportChallengeRestoreToken() async {
    try {
      final SharedPreferences sportChallengePrefs =
      await SharedPreferences.getInstance();
      final String? sportChallengeCachedToken =
      sportChallengePrefs.getString(sportChallengeCachedFcmKey);
      if (sportChallengeCachedToken != null &&
          sportChallengeCachedToken.isNotEmpty) {
        sportChallengeLogger.sportChallengeLogInfo(
          'NcupFcmBridge: restored cached token = $sportChallengeCachedToken',
        );
        sportChallengeSetToken(sportChallengeCachedToken, notify: false);
      }
    } catch (e) {
      sportChallengeLogger.sportChallengeLogError('NcupRestoreToken error: $e');
    }
  }

  Future<void> sportChallengePersistToken(String newToken) async {
    try {
      final SharedPreferences sportChallengePrefs =
      await SharedPreferences.getInstance();
      await sportChallengePrefs.setString(sportChallengeCachedFcmKey, newToken);
    } catch (e) {
      sportChallengeLogger.sportChallengeLogError('NcupPersistToken error: $e');
    }
  }

  void sportChallengeSetToken(
      String newToken, {
        bool notify = true,
      }) {
    sportChallengeToken = newToken;
    sportChallengePersistToken(newToken);

    if (notify) {
      for (final void Function(String) sportChallengeCallback
      in List<void Function(String)>.from(sportChallengeTokenWaiters)) {
        try {
          sportChallengeCallback(newToken);
        } catch (error) {
          sportChallengeLogger
              .sportChallengeLogWarn('fcm waiter error: $error');
        }
      }
      sportChallengeTokenWaiters.clear();
    }
  }

  Future<void> sportChallengeWaitForToken(
      Function(String token) sportChallengeOnToken,
      ) async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if ((sportChallengeToken ?? '').isNotEmpty) {
        sportChallengeOnToken(sportChallengeToken!);
        return;
      }

      sportChallengeTokenWaiters.add(sportChallengeOnToken);
    } catch (error) {
      sportChallengeLogger
          .sportChallengeLogError('NcupWaitForToken error: $error');
    }
  }

  void dispose() {
    _requestTimer?.cancel();
  }
}

// ============================================================================
// Splash / Hall
// ============================================================================

class SportChallengeHall extends StatefulWidget {
  const SportChallengeHall({Key? key}) : super(key: key);

  @override
  State<SportChallengeHall> createState() => _SportChallengeHallState();
}

class _SportChallengeHallState extends State<SportChallengeHall> {
  final SportChallengeFcmBridge sportChallengeFcmBridgeInstance =
  SportChallengeFcmBridge();

  bool sportChallengeNavigatedOnce = false;
  Timer? sportChallengeFallbackTimer;

  double _hallLoaderProgress = 0.0;
  Timer? _hallProgressTimer;

  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.black,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ));

    _startHallLoaderProgress();

    sportChallengeFcmBridgeInstance.sportChallengeWaitForToken(
          (String sportChallengeToken) {
        sportChallengeGoToHarbor(sportChallengeToken);
      },
    );

    sportChallengeFallbackTimer = Timer(
      const Duration(seconds: 8),
          () => sportChallengeGoToHarbor(''),
    );
  }

  void _startHallLoaderProgress() {
    _hallProgressTimer?.cancel();

    const int totalMs = 8000;
    const int tickMs = 80;
    int elapsedMs = 0;

    _hallProgressTimer = Timer.periodic(
      const Duration(milliseconds: tickMs),
          (Timer timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        elapsedMs += tickMs;

        setState(() {
          _hallLoaderProgress = (elapsedMs / totalMs).clamp(0.0, 1.0);
        });

        if (elapsedMs >= totalMs) {
          timer.cancel();
        }
      },
    );
  }

  void sportChallengeGoToHarbor(String sportChallengeSignal) {
    if (sportChallengeNavigatedOnce) return;
    sportChallengeNavigatedOnce = true;
    sportChallengeFallbackTimer?.cancel();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute<Widget>(
        builder: (BuildContext context) =>
            SportChallengeHarbor(sportChallengeSignal: sportChallengeSignal),
      ),
    );
  }

  @override
  void dispose() {
    sportChallengeFallbackTimer?.cancel();
    sportChallengeFcmBridgeInstance.dispose();
    _hallProgressTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: SportChallengeFullscreenLoader(progress: 0.5),
        ),
      ),
    );
  }
}

// ============================================================================
// ViewModel + Courier
// ============================================================================

class SportChallengeBosunViewModel {
  final SportChallengeDeviceProfile sportChallengeDeviceProfileInstance;
  final SportChallengeAnalyticsSpyService sportChallengeAnalyticsSpyInstance;

  SportChallengeBosunViewModel({
    required this.sportChallengeDeviceProfileInstance,
    required this.sportChallengeAnalyticsSpyInstance,
  });

  Map<String, dynamic> sportChallengeDeviceMap(String? fcmToken) =>
      sportChallengeDeviceProfileInstance.sportChallengeToMap(
        fcmToken: fcmToken,
      );

  Map<String, dynamic> sportChallengeAppsFlyerPayload(
      String? token, {
        String? deepLink,
      }) {
    final Map<String, dynamic> onelinkData =
        sportChallengeAnalyticsSpyInstance.sportChallengeAppsFlyerOneLinkData ??
            <String, dynamic>{};

    return <String, dynamic>{
      'content': <String, dynamic>{
        'af_data':
        sportChallengeAnalyticsSpyInstance.sportChallengeAppsFlyerData,
        'af_id': sportChallengeAnalyticsSpyInstance.sportChallengeAppsFlyerUid,
        'fb_app_name': 'aurachallenge',
        'app_name': 'aurachallenge',
        'onelink': onelinkData,
        'bundle_identifier': 'com.eaurachallenge.chall.aurachallenge',
        'app_version': '1.4.1',
        'apple_id': '6764563065',
        'fcm_token': token ?? 'no_token',
        'device_id':
        sportChallengeDeviceProfileInstance.sportChallengeDeviceId ??
            'no_device',
        'instance_id':
        sportChallengeDeviceProfileInstance.sportChallengeSessionId ??
            'no_instance',
        'platform':
        sportChallengeDeviceProfileInstance.sportChallengePlatformName ??
            'no_type',
        'os_version':
        sportChallengeDeviceProfileInstance.sportChallengeOsVersion ??
            'no_os',
        'language':
        sportChallengeDeviceProfileInstance.sportChallengeLanguageCode ??
            'en',
        'timezone':
        sportChallengeDeviceProfileInstance.sportChallengeTimezoneName ??
            'UTC',
        'push_enabled':
        sportChallengeDeviceProfileInstance.sportChallengePushEnabled,
        'useruid':
        sportChallengeAnalyticsSpyInstance.sportChallengeAppsFlyerUid,
        'safearea':
        sportChallengeDeviceProfileInstance.sportChallengeSafeAreaEnabled,
        'safearea_color':
        sportChallengeDeviceProfileInstance.sportChallengeSafeAreaColor ??
            '',
        'useragent':
        sportChallengeDeviceProfileInstance.sportChallengeBaseUserAgent ??
            'unknown_useragent',
        'push':
        sportChallengeDeviceProfileInstance.sportChallengeLastPushData ??
            <String, dynamic>{},
        'deep': deepLink,
      },
    };
  }
}

class SportChallengeCourierService {
  final SportChallengeBosunViewModel sportChallengeBosun;
  final InAppWebViewController? Function() sportChallengeGetWebViewController;

  SportChallengeCourierService({
    required this.sportChallengeBosun,
    required this.sportChallengeGetWebViewController,
  });

  Future<InAppWebViewController?> _waitForController({
    Duration timeout = const Duration(seconds: 10),
    Duration interval = const Duration(milliseconds: 200),
  }) async {
    final SportChallengeLoggerService logger = SportChallengeLoggerService();
    final DateTime start = DateTime.now();

    while (DateTime.now().difference(start) < timeout) {
      final InAppWebViewController? controller =
      sportChallengeGetWebViewController();
      if (controller != null) {
        return controller;
      }
      await Future<void>.delayed(interval);
    }

    logger.sportChallengeLogWarn(
      '_waitForController: timeout, controller is still null',
    );
    return null;
  }

  Future<void> sportChallengePutDeviceToLocalStorage(String? token) async {
    final InAppWebViewController? sportChallengeController =
    await _waitForController();
    if (sportChallengeController == null) return;

    final Map<String, dynamic> sportChallengeMap =
    sportChallengeBosun.sportChallengeDeviceMap(token);
    SportChallengeLoggerService()
        .sportChallengeLogInfo("applocal (${jsonEncode(sportChallengeMap)});");

    try {
      await sportChallengeController.evaluateJavascript(
        source:
        "localStorage.setItem('app_data', JSON.stringify(${jsonEncode(sportChallengeMap)}));",
      );
    } catch (e, st) {
      SportChallengeLoggerService().sportChallengeLogError(
        'NcupPutDeviceToLocalStorage error: $e\n$st',
      );
    }
  }

  Future<void> sportChallengeSendRawToPage(
      String? token, {
        String? deepLink,
      }) async {
    final InAppWebViewController? sportChallengeController =
    await _waitForController();
    if (sportChallengeController == null) return;

    final Map<String, dynamic> sportChallengePayload =
    sportChallengeBosun.sportChallengeAppsFlyerPayload(
      token,
      deepLink: deepLink,
    );

    final String sportChallengeJsonString = jsonEncode(sportChallengePayload);

    SportChallengeLoggerService()
        .sportChallengeLogInfo('SendRawData: $sportChallengeJsonString');

    final String jsSafeJson = jsonEncode(sportChallengeJsonString);
    final String jsCode = 'sendRawData($jsSafeJson);';

    try {
      await sportChallengeController.evaluateJavascript(source: jsCode);
    } catch (e, st) {
      SportChallengeLoggerService().sportChallengeLogError(
        'NcupSendRawToPage evaluateJavascript error: $e\n$st',
      );
    }
  }
}

// ============================================================================
// Статистика
// ============================================================================

Future<String> sportChallengeResolveFinalUrl(
    String startUrl, {
      int maxHops = 10,
    }) async {
  final HttpClient sportChallengeHttpClient = HttpClient();

  try {
    Uri sportChallengeCurrentUri = Uri.parse(startUrl);

    for (int sportChallengeIndex = 0;
    sportChallengeIndex < maxHops;
    sportChallengeIndex++) {
      final HttpClientRequest sportChallengeRequest =
      await sportChallengeHttpClient.getUrl(sportChallengeCurrentUri);
      sportChallengeRequest.followRedirects = false;
      final HttpClientResponse sportChallengeResponse =
      await sportChallengeRequest.close();

      if (sportChallengeResponse.isRedirect) {
        final String? sportChallengeLocationHeader =
        sportChallengeResponse.headers.value(HttpHeaders.locationHeader);

        if (sportChallengeLocationHeader == null ||
            sportChallengeLocationHeader.isEmpty) {
          break;
        }

        final Uri sportChallengeNextUri =
        Uri.parse(sportChallengeLocationHeader);

        sportChallengeCurrentUri = sportChallengeNextUri.hasScheme
            ? sportChallengeNextUri
            : sportChallengeCurrentUri.resolveUri(sportChallengeNextUri);
        continue;
      }

      return sportChallengeCurrentUri.toString();
    }

    return sportChallengeCurrentUri.toString();
  } catch (error) {
    print('goldenLuxuryResolveFinalUrl error: $error');
    return startUrl;
  } finally {
    sportChallengeHttpClient.close(force: true);
  }
}

Future<void> sportChallengePostStat({
  required String event,
  required int timeStart,
  required String url,
  required int timeFinish,
  required String appSid,
  int? firstPageLoadTs,
}) async {
  try {
    final String sportChallengeResolvedUrl =
    await sportChallengeResolveFinalUrl(url);

    final Map<String, dynamic> sportChallengePayload = <String, dynamic>{
      'event': event,
      'timestart': timeStart,
      'timefinsh': timeFinish,
      'url': sportChallengeResolvedUrl,
      'appleID': '6758657360',
      'open_count': '$appSid/$timeStart',
    };

    print('goldenLuxuryStat $sportChallengePayload');

    final http.Response sportChallengeResponse = await http.post(
      Uri.parse('$sportChallengeStatEndpoint/$appSid'),
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(sportChallengePayload),
    );

    print(
      'goldenLuxuryStat resp=${sportChallengeResponse.statusCode} body=${sportChallengeResponse.body}',
    );
  } catch (error) {
    print('goldenLuxuryPostStat error: $error');
  }
}

// ============================================================================
// Банковские утилиты
// ============================================================================

bool sportChallengeIsBankScheme(Uri uri) {
  final String scheme = uri.scheme.toLowerCase();
  return sportChallengeBankSchemes.contains(scheme);
}

bool sportChallengeIsBankDomain(Uri uri) {
  final String host = uri.host.toLowerCase();
  if (host.isEmpty) return false;

  for (final String bank in sportChallengeBankDomains) {
    final String bankHost = bank.toLowerCase();
    if (host == bankHost || host.endsWith('.$bankHost')) {
      return true;
    }
  }
  return false;
}

Future<bool> sportChallengeOpenBank(Uri uri) async {
  try {
    if (sportChallengeIsBankScheme(uri)) {
      final bool ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      return ok;
    }

    if ((uri.scheme == 'http' || uri.scheme == 'https') &&
        sportChallengeIsBankDomain(uri)) {
      final bool ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      return ok;
    }
  } catch (e) {
    print('NcupOpenBank error: $e; url=$uri');
  }
  return false;
}

// ============================================================================
// Главный WebView — Harbor
// ============================================================================

class SportChallengeHarbor extends StatefulWidget {
  final String? sportChallengeSignal;

  const SportChallengeHarbor({
    super.key,
    required this.sportChallengeSignal,
  });

  @override
  State<SportChallengeHarbor> createState() => _SportChallengeHarborState();
}

class _SportChallengeHarborState extends State<SportChallengeHarbor>
    with WidgetsBindingObserver {
  InAppWebViewController? sportChallengeWebViewController;
  InAppWebViewController? sportChallengePopupWebViewController;
  Timer? _parentInstallTimer;
  Timer? _popupInstallTimer;

  bool _sportLoaderVisible = true;
  double _sportLoaderProgress = 0.0;
  Timer? _sportLoaderHideTimer;
  Timer? _sportLoaderProgressTimer;

  final String sportChallengeHomeUrl =
      'https://apidata.aurachallenge.cam/';

  int sportChallengeWebViewKeyCounter = 0;
  DateTime? sportChallengeSleepAt;

  SportChallengeCourierService? sportChallengeCourier;
  SportChallengeBosunViewModel? sportChallengeBosunInstance;

  String sportChallengeCurrentUrl = '';
  int sportChallengeStartLoadTimestamp = 0;

  final SportChallengeDeviceProfile sportChallengeDeviceProfileInstance =
  SportChallengeDeviceProfile();

  final SportChallengeAnalyticsSpyService sportChallengeAnalyticsSpyInstance =
  SportChallengeAnalyticsSpyService();

  final Set<String> sportChallengeSpecialSchemes = <String>{
    'tg',
    'telegram',
    'whatsapp',
    'viber',
    'skype',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
    'bnl',
  };

  final Set<String> sportChallengeExternalHosts = <String>{
    't.me',
    'telegram.me',
    'telegram.dog',
    'wa.me',
    'api.whatsapp.com',
    'chat.whatsapp.com',
    'm.me',
    'signal.me',
    'bnl.com',
    'www.bnl.com',
    'facebook.com',
    'www.facebook.com',
    'm.facebook.com',
    'instagram.com',
    'www.instagram.com',
    'twitter.com',
    'www.twitter.com',
    'x.com',
    'www.x.com',
  };

  String? sportChallengeDeepLinkFromPush;

  String? _baseUserAgent;
  String _currentUserAgent = "";
  String? _currentUrl;

  String? _serverUserAgent;

  bool _safeAreaEnabled = false;
  Color _safeAreaBackgroundColor = const Color(0xFF000000);

  bool _startupSendRawDone = false;

  String? _pendingLoadedJs;

  bool _loadedJsExecutedOnce = false;

  bool _isInGoogleAuth = false;

  List<String> _buttonWhitelist = <String>[];
  bool _showBackButton = false;

  bool _isPopupVisible = false;
  String? _popupUrl;
  CreateWindowAction? _popupCreateAction;

  bool _isOpeningExternalNewTab = false;
  final Set<String> _handledNewTabUrls = <String>{};

  static const MethodChannel _appsFlyerDeepLinkChannel =
  MethodChannel('appsflyer_deeplink_channel');

  // ======================= ЛОУДЕР (единственный) =======================

  void _startFullscreenSportLoader() {
    _sportLoaderHideTimer?.cancel();
    _sportLoaderProgressTimer?.cancel();

    if (mounted) {
      setState(() {
        _sportLoaderVisible = true;
        _sportLoaderProgress = 0.0;
      });
    } else {
      _sportLoaderVisible = true;
      _sportLoaderProgress = 0.0;
    }

    const int totalMs = 8000;
    const int tickMs = 80;
    int elapsedMs = 0;

    _sportLoaderProgressTimer = Timer.periodic(
      const Duration(milliseconds: tickMs),
          (Timer timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        elapsedMs += tickMs;

        setState(() {
          _sportLoaderProgress = (elapsedMs / totalMs).clamp(0.0, 1.0);
        });

        if (elapsedMs >= totalMs) {
          timer.cancel();
        }
      },
    );

    _sportLoaderHideTimer = Timer(
      const Duration(seconds: 8),
          () {
        if (!mounted) return;

        setState(() {
          _sportLoaderVisible = false;
          _sportLoaderProgress = 1.0;
        });
      },
    );
  }

  Widget _buildFullscreenSportLoader() {
    return SportChallengeFullscreenLoader(progress: _sportLoaderProgress);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _currentUrl = sportChallengeHomeUrl;

    // Лоадер запускается сразу
    _startFullscreenSportLoader();
    sportChallengeStartLoadTimestamp =
        DateTime.now().millisecondsSinceEpoch;

    _bindPushChannelFromAppDelegate();
    _bindAppsFlyerDeepLinkChannel();
    sportChallengeBootHarbor();
  }

  // ==========================================================================
  // Popup / window.open helpers
  // ==========================================================================

  bool _isAboutBlankUrl(String? value) {
    final String url = (value ?? '').trim().toLowerCase();
    return url.isEmpty || url == 'about:blank' || url.startsWith('about:blank');
  }

  bool _isAboutBlankUri(Uri? uri) => _isAboutBlankUrl(uri?.toString());

  InAppWebViewSettings _mainWebViewSettings() {
    return InAppWebViewSettings(
      javaScriptEnabled: true,
      isInspectable: true,
      disableDefaultErrorPage: true,
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      allowsPictureInPictureMediaPlayback: true,
      useOnDownloadStart: true,
      javaScriptCanOpenWindowsAutomatically: true,
      useShouldOverrideUrlLoading: true,
      supportMultipleWindows: true,
      transparentBackground: true,
      thirdPartyCookiesEnabled: true,
      sharedCookiesEnabled: true,
      domStorageEnabled: true,
      databaseEnabled: true,
      cacheEnabled: true,
      mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
      allowsBackForwardNavigationGestures: true,
    );
  }

  InAppWebViewSettings _popupWebViewSettings() {
    return InAppWebViewSettings(
      javaScriptEnabled: true,
      isInspectable: true,
      disableDefaultErrorPage: true,
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      allowsPictureInPictureMediaPlayback: true,
      useOnDownloadStart: true,
      javaScriptCanOpenWindowsAutomatically: true,
      useShouldOverrideUrlLoading: true,
      supportMultipleWindows: true,
      transparentBackground: false,
      thirdPartyCookiesEnabled: true,
      sharedCookiesEnabled: true,
      domStorageEnabled: true,
      databaseEnabled: true,
      cacheEnabled: true,
      mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
      allowsBackForwardNavigationGestures: true,
    );
  }

  Future<void> _safeEvaluateJavascript(
      InAppWebViewController? controller, {
        required String source,
        String debugName = 'js',
      }) async {
    if (controller == null) return;
    if (!mounted) return;

    try {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (!mounted) return;
      await controller.evaluateJavascript(source: source);
    } catch (e) {
      print('WERLOG: safeEvaluateJavascript error [$debugName]: $e');
    }
  }

  Future<void> _installJsErrorLogger(InAppWebViewController controller) async {
    await _safeEvaluateJavascript(
      controller,
      debugName: 'installJsErrorLogger',
      source: r'''
        (function() {
          if (window.__sportChallengeJsLoggerInstalled) return;
          window.__sportChallengeJsLoggerInstalled = true;

          function serializeError(err) {
            try {
              if (!err) return null;
              var plain = {};
              Object.getOwnPropertyNames(err).forEach(function(key) {
                plain[key] = err[key];
              });
              return plain;
            } catch (_) {
              return { message: String(err) };
            }
          }

          window.onerror = function(message, source, lineno, colno, error) {
            try {
              var payload = {
                type: 'onerror',
                message: String(message || ''),
                source: String(source || ''),
                lineno: lineno || 0,
                colno: colno || 0,
                error: serializeError(error)
              };

              if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
                window.flutter_inappwebview.callHandler('SportChallengeJSLogger', payload);
              }
            } catch (e) {
              console.log('SportChallengeJSLogger onerror inner fail', e);
            }
          };

          window.addEventListener('unhandledrejection', function(event) {
            try {
              var reason = event.reason;

              var payload = {
                type: 'unhandledrejection',
                reason: serializeError(reason) || { message: String(reason || '') }
              };

              if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
                window.flutter_inappwebview.callHandler('SportChallengeJSLogger', payload);
              }
            } catch (e) {
              console.log('SportChallengeJSLogger unhandledrejection inner fail', e);
            }
          });
        })();
      ''',
    );
  }

  Future<void> _installPostMessageBridge(
      InAppWebViewController controller, {
        required String label,
      }) async {
    await _safeEvaluateJavascript(
      controller,
      debugName: 'installPostMessageBridge-$label',
      source: '''
        (function() {
          if (window.__sportChallengePostMessageBridgeInstalled_$label) return;
          window.__sportChallengePostMessageBridgeInstalled_$label = true;

          window.addEventListener('message', function(event) {
            try {
              var dataRaw = event.data;
              var dataString;

              try {
                dataString = JSON.stringify(dataRaw);
              } catch (e) {
                dataString = String(dataRaw);
              }

              var payload = {
                label: '$label',
                origin: String(event.origin || ''),
                data: dataString,
                href: String(window.location.href || '')
              };

              console.log('[SportChallenge postMessage $label]', payload);

              if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
                window.flutter_inappwebview.callHandler('SportChallengePostMessage', payload);
              }

              try {
                var parsed = dataRaw;

                if (typeof parsed === 'string') {
                  parsed = JSON.parse(parsed);
                }

                if (parsed && parsed.type === 'newTab' && parsed.url) {
                  if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
                    window.flutter_inappwebview.callHandler('SportChallengeCheckoutAction', parsed);
                  }
                }
              } catch (_) {}
            } catch (e) {
              console.log('SportChallengePostMessage bridge error', e);
            }
          });
        })();
      ''',
    );
  }

  Future<void> _installCheckoutInterceptor(
      InAppWebViewController controller,
      ) async {
    await _safeEvaluateJavascript(
      controller,
      debugName: 'installCheckoutInterceptor',
      source: r'''
        (function() {
          if (window.__sportChallengeCheckoutInterceptorInstalled) return;
          window.__sportChallengeCheckoutInterceptorInstalled = true;

          function sendToFlutter(data) {
            try {
              if (!data || typeof data !== 'object') return;

              if (data.type === 'newTab' && data.url) {
                console.log('[SportChallenge checkout interceptor] newTab:', data.url);

                if (
                  window.flutter_inappwebview &&
                  window.flutter_inappwebview.callHandler
                ) {
                  window.flutter_inappwebview.callHandler(
                    'SportChallengeCheckoutAction',
                    data
                  );
                }
              }
            } catch (e) {
              console.log('[SportChallenge checkout interceptor] send error', e);
            }
          }

          function tryParseMaybeJson(value) {
            try {
              if (!value) return null;

              if (typeof value === 'object') {
                return value;
              }

              if (typeof value === 'string') {
                return JSON.parse(value);
              }

              return null;
            } catch (e) {
              return null;
            }
          }

          function tryHandlePayload(payload) {
            try {
              var data = tryParseMaybeJson(payload);

              if (!data) return;

              if (Array.isArray(data)) {
                data.forEach(function(item) {
                  if (item && item.type === 'newTab' && item.url) {
                    sendToFlutter(item);
                  }
                });
                return;
              }

              if (data.type === 'newTab' && data.url) {
                sendToFlutter(data);
                return;
              }

              if (data.savedata) {
                var saved = tryParseMaybeJson(data.savedata);

                if (saved && saved.type === 'newTab' && saved.url) {
                  sendToFlutter(saved);
                  return;
                }
              }

              if (data.data) {
                var nested = tryParseMaybeJson(data.data);

                if (nested && nested.type === 'newTab' && nested.url) {
                  sendToFlutter(nested);
                  return;
                }
              }

              if (data.content) {
                var content = tryParseMaybeJson(data.content);

                if (content && content.type === 'newTab' && content.url) {
                  sendToFlutter(content);
                  return;
                }
              }
            } catch (e) {
              console.log('[SportChallenge checkout interceptor] handle error', e);
            }
          }

          var originalFetch = window.fetch;

          if (originalFetch) {
            window.fetch = function() {
              return originalFetch.apply(this, arguments).then(function(response) {
                try {
                  var cloned = response.clone();

                  cloned.text().then(function(text) {
                    tryHandlePayload(text);
                  }).catch(function() {});
                } catch (e) {}

                return response;
              });
            };
          }

          var OriginalXHR = window.XMLHttpRequest;

          if (OriginalXHR) {
            window.XMLHttpRequest = function() {
              var xhr = new OriginalXHR();

              var originalOpen = xhr.open;
              var originalSend = xhr.send;

              xhr.open = function() {
                return originalOpen.apply(xhr, arguments);
              };

              xhr.send = function() {
                xhr.addEventListener('load', function() {
                  try {
                    tryHandlePayload(xhr.responseText);
                  } catch (e) {}
                });

                return originalSend.apply(xhr, arguments);
              };

              return xhr;
            };
          }

          var originalOpen = window.open;

          window.open = function(url, target, features) {
            try {
              console.log('[SportChallenge window.open intercepted]', url, target, features);
            } catch (e) {}

            if (originalOpen) {
              return originalOpen.apply(window, arguments);
            }

            return null;
          };
        })();
      ''',
    );
  }

  Future<void> _safeInstallAll(
      InAppWebViewController? controller, {
        required String label,
      }) async {
    if (controller == null) return;
    if (!mounted) return;

    try {
      await Future<void>.delayed(
        label == 'popup'
            ? const Duration(milliseconds: 550)
            : const Duration(milliseconds: 250),
      );

      if (!mounted) return;

      await _installJsErrorLogger(controller);

      await Future<void>.delayed(const Duration(milliseconds: 100));

      if (!mounted) return;

      await _installPostMessageBridge(controller, label: label);

      await Future<void>.delayed(const Duration(milliseconds: 100));

      if (!mounted) return;

      await _installCheckoutInterceptor(controller);
    } catch (e) {
      print('WERLOG: safeInstallAll error label=$label error=$e');
    }
  }

  void _scheduleSafeInstall(
      InAppWebViewController controller, {
        required String label,
      }) {
    if (label == 'popup') {
      _popupInstallTimer?.cancel();
      _popupInstallTimer = Timer(const Duration(milliseconds: 450), () async {
        if (!mounted) return;
        await _safeInstallAll(controller, label: label);
      });
    } else {
      _parentInstallTimer?.cancel();
      _parentInstallTimer = Timer(const Duration(milliseconds: 250), () async {
        if (!mounted) return;
        await _safeInstallAll(controller, label: label);
      });
    }
  }

  Map<String, dynamic>? _tryDecodeMap(dynamic value) {
    try {
      if (value == null) return null;

      if (value is Map) {
        return Map<String, dynamic>.from(value);
      }

      if (value is String) {
        final String trimmed = value.trim();

        if (trimmed.isEmpty) return null;

        final dynamic decoded = jsonDecode(trimmed);

        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _handleCheckoutAction(dynamic rawPayload) async {
    try {
      Map<String, dynamic>? data = _tryDecodeMap(rawPayload);

      if (data == null) return false;

      if (data.containsKey('savedata')) {
        final Map<String, dynamic>? savedataMap =
        _tryDecodeMap(data['savedata']);
        if (savedataMap != null) {
          data = savedataMap;
        }
      }

      if (data.containsKey('data')) {
        final Map<String, dynamic>? dataMap = _tryDecodeMap(data['data']);
        if (dataMap != null &&
            dataMap['type']?.toString() == 'newTab' &&
            (dataMap['url']?.toString() ?? '').isNotEmpty) {
          data = dataMap;
        }
      }

      if (data.containsKey('content')) {
        final Map<String, dynamic>? contentMap =
        _tryDecodeMap(data['content']);
        if (contentMap != null &&
            contentMap['type']?.toString() == 'newTab' &&
            (contentMap['url']?.toString() ?? '').isNotEmpty) {
          data = contentMap;
        }
      }

      final String type = data['type']?.toString() ?? '';
      final String url = data['url']?.toString() ?? '';

      if (type == 'newTab' && url.isNotEmpty) {
        final Uri? uri = Uri.tryParse(url);

        if (uri == null || _isAboutBlankUri(uri)) {
          print('WERLOG: invalid JSON newTab uri=$url');
          return false;
        }

        print('WERLOG: handle JSON newTab url=$url');

        await _openExternalForJsonNewTab(uri);
        return true;
      }

      return false;
    } catch (e) {
      print('WERLOG: handleCheckoutAction error: $e');
      return false;
    }
  }

  Future<bool> _openExternalForJsonNewTab(Uri uri) async {
    if (_isAboutBlankUri(uri)) return false;

    final String url = uri.toString();

    if (_handledNewTabUrls.contains(url)) {
      print('WERLOG: duplicate JSON newTab ignored url=$url');
      return true;
    }

    _handledNewTabUrls.add(url);

    if (_isOpeningExternalNewTab) {
      print('WERLOG: external newTab already opening, ignored url=$url');
      return false;
    }

    _isOpeningExternalNewTab = true;

    try {
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      print('WERLOG: JSON newTab external launched=$launched url=$url');
      return launched;
    } catch (e) {
      print('WERLOG: JSON newTab external error=$e url=$url');
      return false;
    } finally {
      Future<void>.delayed(const Duration(seconds: 2), () {
        _isOpeningExternalNewTab = false;
      });
    }
  }

  Future<bool> _onCreateWindowHandler(
      InAppWebViewController controller,
      CreateWindowAction request,
      ) async {
    final Uri? uri = request.request.url;
    final String urlString = uri?.toString() ?? '';

    print(
      'WERLOG: MAIN onCreateWindow '
          'windowId=${request.windowId} '
          'url=$urlString '
          'isDialog=${request.isDialog} '
          'hasGesture=${request.hasGesture}',
    );

    if (!mounted) return false;

    setState(() {
      _popupCreateAction = request;
      _popupUrl =
      urlString.isNotEmpty && !_isAboutBlankUrl(urlString) ? urlString : null;
      _isPopupVisible = true;
    });

    return true;
  }

  Future<bool> _onPopupCreateWindowHandler(
      InAppWebViewController controller,
      CreateWindowAction createWindowAction,
      ) async {
    final Uri? uri = createWindowAction.request.url;
    final String urlString = uri?.toString() ?? '';

    print(
      'WERLOG: POPUP onCreateWindow '
          'windowId=${createWindowAction.windowId} '
          'url=$urlString '
          'isDialog=${createWindowAction.isDialog} '
          'hasGesture=${createWindowAction.hasGesture}',
    );

    if (!mounted) return false;

    if (createWindowAction.windowId != null) {
      setState(() {
        _popupCreateAction = createWindowAction;
        _popupUrl = urlString.isNotEmpty && !_isAboutBlankUrl(urlString)
            ? urlString
            : _popupUrl;
        _isPopupVisible = true;
      });

      return true;
    }

    if (urlString.isNotEmpty && !_isAboutBlankUrl(urlString)) {
      try {
        await controller.loadUrl(
          urlRequest: URLRequest(url: WebUri(urlString)),
        );
      } catch (e) {
        print('WERLOG: popup inner window.open load error: $e url=$urlString');
      }
    }

    return false;
  }

  void _closePopup() {
    setState(() {
      _isPopupVisible = false;
      _popupUrl = null;
      _popupCreateAction = null;
      sportChallengePopupWebViewController = null;
    });
  }

  Future<void> _closePopupAndNotifyParent({
    String reason = 'closed_by_user',
  }) async {
    try {
      await sportChallengeWebViewController?.evaluateJavascript(
        source: '''
          try {
            window.dispatchEvent(new MessageEvent('message', {
              data: ${jsonEncode({
          'type': 'sport_challenge_popup_closed',
          'reason': reason,
        })},
              origin: window.location.origin
            }));
          } catch(e) {
            console.log('sport challenge popup close notify failed', e);
          }
        ''',
      );
    } catch (e) {
      print('WERLOG: closePopup notify parent error: $e');
    }

    _closePopup();
  }

  // ======================= AppsFlyer deep link bridge =======================

  void _bindAppsFlyerDeepLinkChannel() {
    _appsFlyerDeepLinkChannel.setMethodCallHandler(
          (MethodCall call) async {
        if (call.method == 'onDeepLink') {
          try {
            final dynamic args = call.arguments;

            Map<String, dynamic> payload;

            print(" Data Deepl link ${args.toString()}");
            if (args is Map) {
              payload = Map<String, dynamic>.from(args as Map);
            } else if (args is String) {
              payload = jsonDecode(args) as Map<String, dynamic>;
            } else {
              payload = <String, dynamic>{'raw': args.toString()};
            }

            SportChallengeLoggerService().sportChallengeLogInfo(
              'AppsFlyer onDeepLink from iOS: $payload',
            );

            final dynamic raw = payload['raw'];
            if (raw is Map) {
              final Map<String, dynamic> normalized =
              Map<String, dynamic>.from(raw as Map);

              print("One Link Data $normalized");
              sportChallengeAnalyticsSpyInstance
                  .sportChallengeSetOneLinkData(normalized);
            } else {
              sportChallengeAnalyticsSpyInstance
                  .sportChallengeSetOneLinkData(payload);
            }
          } catch (e, st) {
            SportChallengeLoggerService().sportChallengeLogError(
              'Error in onDeepLink handler: $e\n$st',
            );
          }
        }
      },
    );
  }

  // ======================= Push Data bridge из AppDelegate ==================

  void _bindPushChannelFromAppDelegate() {
    const MethodChannel pushChannel = MethodChannel('com.example.fcm/push');

    pushChannel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'setPushData') {
        try {
          Map<String, dynamic> pushData;
          if (call.arguments is Map) {
            pushData = Map<String, dynamic>.from(call.arguments);
            print("Get Push Data $pushData");
          } else if (call.arguments is String) {
            pushData =
            jsonDecode(call.arguments as String) as Map<String, dynamic>;
          } else {
            pushData = <String, dynamic>{'raw': call.arguments.toString()};
          }

          SportChallengeLoggerService().sportChallengeLogInfo(
            'Got push data from AppDelegate: $pushData',
          );

          sportChallengeDeviceProfileInstance.sportChallengeLastPushData =
              pushData;

          final dynamic uriRaw = pushData['uri'] ?? pushData['deep_link'];
          if (uriRaw != null && uriRaw.toString().isNotEmpty) {
            final String uriString = uriRaw.toString();
            sportChallengeDeepLinkFromPush = uriString;
            await sportChallengeSaveCachedDeep(uriString);
          }
        } catch (e, st) {
          SportChallengeLoggerService()
              .sportChallengeLogError('setPushData handler error: $e\n$st');
        }
      }
    });
  }

  // ---------------- User-Agent ----------------

  Future<void> _updateUserAgentFromServerPayload(
      Map<dynamic, dynamic> root,
      ) async {
    String? fullua;
    String? uatail;

    final dynamic content = root['content'];
    if (content is Map) {
      if (content['fullua'] != null &&
          content['fullua'].toString().trim().isNotEmpty) {
        fullua = content['fullua'].toString().trim();
      }
      if (content['uatail'] != null &&
          content['uatail'].toString().trim().isNotEmpty) {
        uatail = content['uatail'].toString().trim();
      }
    }

    if (fullua == null &&
        root['fullua'] != null &&
        root['fullua'].toString().trim().isNotEmpty) {
      fullua = root['fullua'].toString().trim();
    }

    if (uatail == null &&
        root['uatail'] != null &&
        root['uatail'].toString().trim().isNotEmpty) {
      uatail = root['uatail'].toString().trim();
    }

    if (uatail == null) {
      final dynamic adata = root['adata'];
      if (adata is Map &&
          adata['uatail'] != null &&
          adata['uatail'].toString().trim().isNotEmpty) {
        uatail = adata['uatail'].toString().trim();
      }
    }

    await _applyUserAgent(fullua: fullua, uatail: uatail);
  }

  Future<void> _applyUserAgent({String? fullua, String? uatail}) async {
    if (sportChallengeWebViewController == null) return;

    if (_baseUserAgent == null || _baseUserAgent!.trim().isEmpty) {
      try {
        final ua =
        await sportChallengeWebViewController!.evaluateJavascript(
          source: "navigator.userAgent",
        );
        if (ua is String && ua.trim().isNotEmpty) {
          _baseUserAgent = ua.trim();
          _currentUserAgent = _baseUserAgent!;
          sportChallengeDeviceProfileInstance.sportChallengeBaseUserAgent =
              _baseUserAgent;
          SportChallengeLoggerService().sportChallengeLogInfo(
            'Base User-Agent detected: $_baseUserAgent',
          );
        }
      } catch (e) {
        SportChallengeLoggerService()
            .sportChallengeLogWarn('Failed to get base userAgent from JS: $e');
      }
    }

    if (_baseUserAgent == null || _baseUserAgent!.trim().isEmpty) {
      SportChallengeLoggerService().sportChallengeLogWarn(
        'Base User-Agent is still null/empty, skip UA update',
      );
      return;
    }

    SportChallengeLoggerService().sportChallengeLogInfo(
      'Server UA payload: fullua="$fullua", uatail="$uatail", base="$_baseUserAgent"',
    );

    String newUa;
    if (fullua != null && fullua.trim().isNotEmpty) {
      newUa = fullua.trim();
    } else if (uatail != null && uatail.trim().isNotEmpty) {
      newUa = "${_baseUserAgent!}/${uatail.trim()}";
    } else {
      newUa = "${_baseUserAgent!}";
    }

    _serverUserAgent = newUa;
    SportChallengeLoggerService().sportChallengeLogInfo(
      'Server UA calculated and stored: $_serverUserAgent',
    );
  }

  Future<void> _applyNormalUserAgentIfNeeded() async {
    if (sportChallengeWebViewController == null) return;

    if (_isInGoogleAuth) {
      SportChallengeLoggerService().sportChallengeLogInfo(
        'Skip normal UA apply because we are in Google auth flow',
      );
      return;
    }

    final String targetUa = _serverUserAgent ?? _baseUserAgent ?? 'random';

    if (targetUa == _currentUserAgent) {
      SportChallengeLoggerService().sportChallengeLogInfo(
        'Normal UA unchanged, keeping: $_currentUserAgent',
      );
      return;
    }

    SportChallengeLoggerService().sportChallengeLogInfo(
      'Applying NORMAL WebView User-Agent: $targetUa',
    );

    try {
      await sportChallengeWebViewController!.setSettings(
        settings: InAppWebViewSettings(userAgent: targetUa),
      );
      _currentUserAgent = targetUa;
      print('[UA] NORMAL WEBVIEW USER AGENT: $_currentUserAgent');
    } catch (e) {
      SportChallengeLoggerService().sportChallengeLogError(
        'Error while setting normal User-Agent "$targetUa": $e',
      );
    }
  }

  Future<void> printJsUserAgent() async {
    if (sportChallengeWebViewController == null) return;

    try {
      final ua =
      await sportChallengeWebViewController!.evaluateJavascript(
        source: "navigator.userAgent",
      );

      if (ua is String) {
        print('[JS UA] navigator.userAgent = $ua');
      } else {
        print('[JS UA] navigator.userAgent (non-string) = $ua');
      }
    } catch (e, st) {
      print('Error reading navigator.userAgent: $e\n$st');
    }
  }

  Future<void> debugPrintCurrentUserAgent() async {
    SportChallengeLoggerService().sportChallengeLogInfo(
      '[STATE UA] _currentUserAgent = $_currentUserAgent',
    );
    await printJsUserAgent();
  }

  bool _isGoogleUrl(Uri uri) {
    final String full = uri.toString().toLowerCase();
    return full.contains('google');
  }

  Future<void> _addRandomToUserAgentForGoogle() async {
    if (sportChallengeWebViewController == null) return;

    const String targetUa = 'random';

    if (_currentUserAgent == targetUa && _isInGoogleAuth) {
      SportChallengeLoggerService().sportChallengeLogInfo(
        'Already in Google flow with random UA, skip reapply',
      );
      return;
    }

    SportChallengeLoggerService().sportChallengeLogInfo(
      'Switching User-Agent to RANDOM for Google URL: $targetUa',
    );

    try {
      await sportChallengeWebViewController!.setSettings(
        settings: InAppWebViewSettings(userAgent: targetUa),
      );
      _currentUserAgent = targetUa;
      _isInGoogleAuth = true;
      print('[UA] GOOGLE RANDOM USER AGENT: $_currentUserAgent');
    } catch (e) {
      SportChallengeLoggerService().sportChallengeLogError(
        'Error while setting RANDOM User-Agent for Google URL: $e',
      );
    }
  }

  Future<void> _restoreUserAgentAfterGoogleIfNeeded() async {
    if (!_isInGoogleAuth) {
      return;
    }

    SportChallengeLoggerService().sportChallengeLogInfo(
      'Restoring normal User-Agent after leaving Google URL',
    );

    _isInGoogleAuth = false;
    await _applyNormalUserAgentIfNeeded();
  }

  Future<void> sportChallengeLoadLoadedFlag() async {
    final SharedPreferences sportChallengePrefs =
    await SharedPreferences.getInstance();
    sportChallengeLoadedOnceSent =
        sportChallengePrefs.getBool(sportChallengeLoadedOnceKey) ?? false;
  }

  Future<void> sportChallengeSaveLoadedFlag() async {
    final SharedPreferences sportChallengePrefs =
    await SharedPreferences.getInstance();
    await sportChallengePrefs.setBool(sportChallengeLoadedOnceKey, true);
    sportChallengeLoadedOnceSent = true;
  }

  bool sportChallengeLoadedOnceSent = false;
  int? sportChallengeFirstPageTimestamp;

  Future<void> sportChallengeLoadCachedDeep() async {
    try {
      final SharedPreferences sportChallengePrefs =
      await SharedPreferences.getInstance();
      final String? sportChallengeCached =
      sportChallengePrefs.getString(sportChallengeCachedDeepKey);
      if ((sportChallengeCached ?? '').isNotEmpty) {
        sportChallengeDeepLinkFromPush = sportChallengeCached;
      }
    } catch (_) {}
  }

  Future<void> sportChallengeSaveCachedDeep(String uri) async {
    try {
      final SharedPreferences sportChallengePrefs =
      await SharedPreferences.getInstance();
      await sportChallengePrefs.setString(sportChallengeCachedDeepKey, uri);
    } catch (_) {}
  }

  Future<void> sportChallengeSendLoadedOnce({
    required String url,
    required int timestart,
  }) async {
    if (sportChallengeLoadedOnceSent) return;

    final int sportChallengeNow = DateTime.now().millisecondsSinceEpoch;

    await sportChallengePostStat(
      event: 'Loaded',
      timeStart: timestart,
      timeFinish: sportChallengeNow,
      url: url,
      appSid: sportChallengeAnalyticsSpyInstance.sportChallengeAppsFlyerUid,
      firstPageLoadTs: sportChallengeFirstPageTimestamp,
    );

    await sportChallengeSaveLoadedFlag();
  }

  void sportChallengeBootHarbor() {
    sportChallengeFirstPageTimestamp =
        DateTime.now().millisecondsSinceEpoch;

    sportChallengeWireFcmHandlers();
    sportChallengeAnalyticsSpyInstance.sportChallengeStartTracking(
      onUpdate: () => setState(() {}),
    );
    sportChallengeBindNotificationTap();
    sportChallengePrepareDeviceProfile();
  }

  // ====================== FCM ========================

  void sportChallengeWireFcmHandlers() {
    FirebaseMessaging.onMessage
        .listen((RemoteMessage sportChallengeMessage) async {
      final dynamic sportChallengeLink = sportChallengeMessage.data['uri'];
      if (sportChallengeLink != null) {
        final String sportChallengeUri = sportChallengeLink.toString();
        sportChallengeDeepLinkFromPush = sportChallengeUri;
        await sportChallengeSaveCachedDeep(sportChallengeUri);
      } else {
        sportChallengeResetHomeAfterDelay();
      }
    });

    FirebaseMessaging.onMessageOpenedApp
        .listen((RemoteMessage sportChallengeMessage) async {
      final dynamic sportChallengeLink = sportChallengeMessage.data['uri'];

      if (sportChallengeLink != null) {
        final String sportChallengeUri = sportChallengeLink.toString();
        sportChallengeDeepLinkFromPush = sportChallengeUri;
        await sportChallengeSaveCachedDeep(sportChallengeUri);

        sportChallengeNavigateToUri(sportChallengeUri);

        await sportChallengePushDeviceInfo();
        await sportChallengePushAppsFlyerData();
      } else {
        sportChallengeResetHomeAfterDelay();
      }
    });
  }

  void sportChallengeBindNotificationTap() {
    MethodChannel('com.example.fcm/notification')
        .setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onNotificationTap') {
        final Map<String, dynamic> sportChallengePayload =
        Map<String, dynamic>.from(call.arguments);
        final String? sportChallengeUriRaw =
        sportChallengePayload['uri']?.toString();

        if (sportChallengeUriRaw != null &&
            sportChallengeUriRaw.isNotEmpty &&
            !sportChallengeUriRaw.contains('Нет URI')) {
          final String sportChallengeUri = sportChallengeUriRaw;
          sportChallengeDeepLinkFromPush = sportChallengeUri;
          await sportChallengeSaveCachedDeep(sportChallengeUri);

          if (!context.mounted) return;

          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute<Widget>(
              builder: (BuildContext context) =>
                  AuraChallengeTableView(sportChallengeUri),
            ),
                (Route<dynamic> route) => false,
          );

          await sportChallengePushDeviceInfo();
          await sportChallengePushAppsFlyerData();
        }
      }
    });
  }

  Future<void> sportChallengePrepareDeviceProfile() async {
    try {
      await sportChallengeDeviceProfileInstance.sportChallengeInitialize();

      final FirebaseMessaging sportChallengeMessaging =
          FirebaseMessaging.instance;
      final NotificationSettings sportChallengeSettings =
      await sportChallengeMessaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      sportChallengeDeviceProfileInstance.sportChallengePushEnabled =
          sportChallengeSettings.authorizationStatus ==
              AuthorizationStatus.authorized ||
              sportChallengeSettings.authorizationStatus ==
                  AuthorizationStatus.provisional;

      await sportChallengeLoadLoadedFlag();
      await sportChallengeLoadCachedDeep();

      sportChallengeBosunInstance = SportChallengeBosunViewModel(
        sportChallengeDeviceProfileInstance:
        sportChallengeDeviceProfileInstance,
        sportChallengeAnalyticsSpyInstance:
        sportChallengeAnalyticsSpyInstance,
      );

      sportChallengeCourier = SportChallengeCourierService(
        sportChallengeBosun: sportChallengeBosunInstance!,
        sportChallengeGetWebViewController: () =>
        sportChallengeWebViewController,
      );
    } catch (error) {
      SportChallengeLoggerService()
          .sportChallengeLogError('prepareDeviceProfile fail: $error');
    }
  }

  void sportChallengeNavigateToUri(String link) async {
    try {
      await sportChallengeWebViewController?.loadUrl(
        urlRequest: URLRequest(url: WebUri(link)),
      );
    } catch (error) {
      SportChallengeLoggerService()
          .sportChallengeLogError('navigate error: $error');
    }
  }

  void sportChallengeResetHomeAfterDelay() {
    Future<void>.delayed(const Duration(seconds: 3), () {
      try {
        sportChallengeWebViewController?.loadUrl(
          urlRequest: URLRequest(url: WebUri(sportChallengeHomeUrl)),
        );
      } catch (_) {}
    });
  }

  String? _resolveTokenForShip() {
    if (widget.sportChallengeSignal != null &&
        widget.sportChallengeSignal!.isNotEmpty) {
      return widget.sportChallengeSignal;
    }
    return null;
  }

  Future<void> _sendAllDataToPageTwice() async {
    // Ускоряем отправку данных на страницу:
    await sportChallengePushDeviceInfo();

    Future<void>.delayed(const Duration(seconds: 2), () async {
      await sportChallengePushDeviceInfo();
      await sportChallengePushAppsFlyerData();
    });
  }

  Future<void> sportChallengePushDeviceInfo() async {
    final String? sportChallengeToken = _resolveTokenForShip();

    try {
      await sportChallengeCourier?.sportChallengePutDeviceToLocalStorage(
        sportChallengeToken,
      );
    } catch (error) {
      SportChallengeLoggerService()
          .sportChallengeLogError('pushDeviceInfo error: $error');
    }
  }

  Future<void> sportChallengePushAppsFlyerData() async {
    final String? sportChallengeToken = _resolveTokenForShip();

    try {
      await sportChallengeCourier?.sportChallengeSendRawToPage(
        sportChallengeToken,
        deepLink: sportChallengeDeepLinkFromPush,
      );
    } catch (error) {
      SportChallengeLoggerService()
          .sportChallengeLogError('pushAppsFlyerData error: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      sportChallengeSleepAt = DateTime.now();
    }

    if (state == AppLifecycleState.resumed) {
      if (Platform.isIOS && sportChallengeSleepAt != null) {
        final DateTime sportChallengeNow = DateTime.now();
        final Duration sportChallengeDrift =
        sportChallengeNow.difference(sportChallengeSleepAt!);

        if (sportChallengeDrift > const Duration(minutes: 25)) {
          sportChallengeReboardHarbor();
        }
      }
      sportChallengeSleepAt = null;
    }
  }

  void sportChallengeReboardHarbor() {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<Widget>(
          builder: (BuildContext context) => SportChallengeHarbor(
            sportChallengeSignal: widget.sportChallengeSignal,
          ),
        ),
            (Route<dynamic> route) => false,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _sportLoaderHideTimer?.cancel();
    _sportLoaderProgressTimer?.cancel();
    _parentInstallTimer?.cancel();
    _popupInstallTimer?.cancel();

    sportChallengeWebViewController = null;
    sportChallengePopupWebViewController = null;

    super.dispose();
  }

  // ===================== Email / mailto =====================

  bool sportChallengeIsBareEmail(Uri uri) {
    final String sportChallengeScheme = uri.scheme;
    if (sportChallengeScheme.isNotEmpty) return false;
    final String sportChallengeRaw = uri.toString();
    return sportChallengeRaw.contains('@') &&
        !sportChallengeRaw.contains(' ');
  }

  Uri sportChallengeToMailto(Uri uri) {
    final String sportChallengeFull = uri.toString();
    final List<String> sportChallengeParts = sportChallengeFull.split('?');
    final String sportChallengeEmail = sportChallengeParts.first;
    final Map<String, String> sportChallengeQueryParams =
    sportChallengeParts.length > 1
        ? Uri.splitQueryString(sportChallengeParts[1])
        : <String, String>{};

    return Uri(
      scheme: 'mailto',
      path: sportChallengeEmail,
      queryParameters: sportChallengeQueryParams.isEmpty
          ? null
          : sportChallengeQueryParams,
    );
  }

  Future<bool> sportChallengeOpenMailExternal(Uri mailto) async {
    try {
      final String scheme = mailto.scheme.toLowerCase();
      final String path = mailto.path.toLowerCase();

      SportChallengeLoggerService().sportChallengeLogInfo(
        'NcupOpenMailExternal: scheme=$scheme path=$path uri=$mailto',
      );

      if (scheme != 'mailto') {
        final bool ok = await launchUrl(
          mailto,
          mode: LaunchMode.externalApplication,
        );
        SportChallengeLoggerService().sportChallengeLogInfo(
          'NcupOpenMailExternal: non-mailto result=$ok',
        );
        return ok;
      }

      final bool can = await canLaunchUrl(mailto);
      SportChallengeLoggerService().sportChallengeLogInfo(
        'NcupOpenMailExternal: canLaunchUrl(mailto) = $can',
      );

      if (can) {
        final bool ok = await launchUrl(
          mailto,
          mode: LaunchMode.externalApplication,
        );
        SportChallengeLoggerService().sportChallengeLogInfo(
          'NcupOpenMailExternal: externalApplication result=$ok',
        );
        if (ok) return true;
      }

      SportChallengeLoggerService().sportChallengeLogWarn(
        'NcupOpenMailExternal: no native handler for mailto, fallback to Gmail Web',
      );
      final Uri gmailUri = sportChallengeGmailizeMailto(mailto);
      final bool webOk = await sportChallengeOpenWeb(gmailUri);
      SportChallengeLoggerService().sportChallengeLogInfo(
        'NcupOpenMailExternal: Gmail Web fallback result=$webOk',
      );
      return webOk;
    } catch (e, st) {
      SportChallengeLoggerService().sportChallengeLogError(
        'NcupOpenMailExternal error: $e\n$st; url=$mailto',
      );
      return false;
    }
  }

  Future<bool> sportChallengeOpenMailWeb(Uri mailto) async {
    final Uri sportChallengeGmailUri = sportChallengeGmailizeMailto(mailto);
    return sportChallengeOpenWeb(sportChallengeGmailUri);
  }

  Uri sportChallengeGmailizeMailto(Uri mailUri) {
    final Map<String, String> sportChallengeQueryParams =
        mailUri.queryParameters;

    final Map<String, String> sportChallengeParams = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (mailUri.path.isNotEmpty) 'to': mailUri.path,
      if ((sportChallengeQueryParams['subject'] ?? '').isNotEmpty)
        'su': sportChallengeQueryParams['subject']!,
      if ((sportChallengeQueryParams['body'] ?? '').isNotEmpty)
        'body': sportChallengeQueryParams['body']!,
      if ((sportChallengeQueryParams['cc'] ?? '').isNotEmpty)
        'cc': sportChallengeQueryParams['cc']!,
      if ((sportChallengeQueryParams['bcc'] ?? '').isNotEmpty)
        'bcc': sportChallengeQueryParams['bcc']!,
    };

    return Uri.https('mail.google.com', '/mail/', sportChallengeParams);
  }

  bool sportChallengeIsPlatformLink(Uri uri) {
    final String sportChallengeScheme = uri.scheme.toLowerCase();
    if (sportChallengeSpecialSchemes.contains(sportChallengeScheme)) {
      return true;
    }

    if (sportChallengeScheme == 'http' ||
        sportChallengeScheme == 'https') {
      final String sportChallengeHost = uri.host.toLowerCase();

      if (sportChallengeExternalHosts.contains(sportChallengeHost)) {
        return true;
      }

      if (sportChallengeHost.endsWith('t.me')) return true;
      if (sportChallengeHost.endsWith('wa.me')) return true;
      if (sportChallengeHost.endsWith('m.me')) return true;
      if (sportChallengeHost.endsWith('signal.me')) return true;
      if (sportChallengeHost.endsWith('facebook.com')) return true;
      if (sportChallengeHost.endsWith('instagram.com')) return true;
      if (sportChallengeHost.endsWith('twitter.com')) return true;
      if (sportChallengeHost.endsWith('x.com')) return true;
    }

    return false;
  }

  String sportChallengeDigitsOnly(String source) =>
      source.replaceAll(RegExp(r'[^0-9+]'), '');

  Uri sportChallengeHttpizePlatformUri(Uri uri) {
    final String sportChallengeScheme = uri.scheme.toLowerCase();

    if (sportChallengeScheme == 'tg' ||
        sportChallengeScheme == 'telegram') {
      final Map<String, String> sportChallengeQueryParams =
          uri.queryParameters;
      final String? sportChallengeDomain = sportChallengeQueryParams['domain'];

      if (sportChallengeDomain != null && sportChallengeDomain.isNotEmpty) {
        return Uri.https(
          't.me',
          '/$sportChallengeDomain',
          <String, String>{
            if (sportChallengeQueryParams['start'] != null)
              'start': sportChallengeQueryParams['start']!,
          },
        );
      }

      final String sportChallengePath = uri.path.isNotEmpty ? uri.path : '';

      return Uri.https(
        't.me',
        '/$sportChallengePath',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    if ((sportChallengeScheme == 'http' ||
        sportChallengeScheme == 'https') &&
        uri.host.toLowerCase().endsWith('t.me')) {
      return uri;
    }

    if (sportChallengeScheme == 'viber') {
      return uri;
    }

    if (sportChallengeScheme == 'whatsapp') {
      final Map<String, String> sportChallengeQueryParams =
          uri.queryParameters;
      final String? sportChallengePhone = sportChallengeQueryParams['phone'];
      final String? sportChallengeText = sportChallengeQueryParams['text'];

      if (sportChallengePhone != null && sportChallengePhone.isNotEmpty) {
        return Uri.https(
          'wa.me',
          '/${sportChallengeDigitsOnly(sportChallengePhone)}',
          <String, String>{
            if (sportChallengeText != null && sportChallengeText.isNotEmpty)
              'text': sportChallengeText,
          },
        );
      }

      return Uri.https(
        'wa.me',
        '/',
        <String, String>{
          if (sportChallengeText != null && sportChallengeText.isNotEmpty)
            'text': sportChallengeText,
        },
      );
    }

    if ((sportChallengeScheme == 'http' ||
        sportChallengeScheme == 'https') &&
        (uri.host.toLowerCase().endsWith('wa.me') ||
            uri.host.toLowerCase().endsWith('whatsapp.com'))) {
      return uri;
    }

    if (sportChallengeScheme == 'skype') {
      return uri;
    }

    if (sportChallengeScheme == 'fb-messenger') {
      final String sportChallengePath = uri.pathSegments.isNotEmpty
          ? uri.pathSegments.join('/')
          : '';
      final Map<String, String> sportChallengeQueryParams =
          uri.queryParameters;

      final String sportChallengeId =
          sportChallengeQueryParams['id'] ??
              sportChallengeQueryParams['user'] ??
              sportChallengePath;

      if (sportChallengeId.isNotEmpty) {
        return Uri.https(
          'm.me',
          '/$sportChallengeId',
          uri.queryParameters.isEmpty ? null : uri.queryParameters,
        );
      }

      return Uri.https(
        'm.me',
        '/',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    if (sportChallengeScheme == 'sgnl') {
      final Map<String, String> sportChallengeQueryParams =
          uri.queryParameters;
      final String? sportChallengePhone = sportChallengeQueryParams['phone'];
      final String? sportChallengeUsername =
      sportChallengeQueryParams['username'];

      if (sportChallengePhone != null && sportChallengePhone.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/#p/${sportChallengeDigitsOnly(sportChallengePhone)}',
        );
      }

      if (sportChallengeUsername != null &&
          sportChallengeUsername.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/#u/$sportChallengeUsername',
        );
      }

      final String sportChallengePath = uri.pathSegments.join('/');
      if (sportChallengePath.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/$sportChallengePath',
          uri.queryParameters.isEmpty ? null : uri.queryParameters,
        );
      }

      return uri;
    }

    if (sportChallengeScheme == 'tel') {
      return Uri.parse('tel:${sportChallengeDigitsOnly(uri.path)}');
    }

    if (sportChallengeScheme == 'mailto') {
      return uri;
    }

    if (sportChallengeScheme == 'bnl') {
      final String sportChallengeNewPath = uri.path.isNotEmpty ? uri.path : '';
      return Uri.https(
        'bnl.com',
        '/$sportChallengeNewPath',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    return uri;
  }

  Future<bool> sportChallengeOpenWeb(Uri uri) async {
    try {
      if (await launchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
      )) {
        return true;
      }

      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      try {
        return await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        return false;
      }
    }
  }

  Future<bool> sportChallengeOpenExternal(Uri uri) async {
    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      return false;
    }
  }

  void sportChallengeHandleServerSavedata(String savedata) {
    print('onServerResponse savedata: $savedata');

    if(savedata=='false'){
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CasinoHelpLite(
          ),
        ),
      );
    }
  }

  Color _parseHexColor(String hex) {
    String value = hex.trim();
    if (value.startsWith('#')) value = value.substring(1);
    if (value.length == 6) {
      value = 'FF$value';
    }
    final intColor = int.tryParse(value, radix: 16) ?? 0xFF000000;
    return Color(intColor);
  }

  Future<void> _updateAppDataInLocalStorageFromProfile() async {
    if (sportChallengeWebViewController == null) return;

    final String? token = _resolveTokenForShip();
    final Map<String, dynamic> map =
    sportChallengeDeviceProfileInstance.sportChallengeToMap(
      fcmToken: token,
    );

    SportChallengeLoggerService()
        .sportChallengeLogInfo('updateAppDataFromProfile: ${jsonEncode(map)}');

    try {
      await sportChallengeWebViewController!.evaluateJavascript(
        source:
        "localStorage.setItem('app_data', JSON.stringify(${jsonEncode(map)}));",
      );
    } catch (e, st) {
      SportChallengeLoggerService().sportChallengeLogError(
        'updateAppDataInLocalStorageFromProfile error: $e\n$st',
      );
    }
  }

  void _updateExtraDataFromServerPayload(Map<dynamic, dynamic> root) {
    try {
      final dynamic adataRaw = root['adata'];
      if (adataRaw is Map) {
        final Map adata = adataRaw;

        final dynamic buttonswlRaw = adata['buttonswl'];
        if (buttonswlRaw is List) {
          final List<String> list = buttonswlRaw
              .where((e) => e != null)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList();

          setState(() {
            _buttonWhitelist = list;
          });

          SportChallengeLoggerService()
              .sportChallengeLogInfo('buttonswl updated: $_buttonWhitelist');

          _updateBackButtonVisibility();
        }

        final dynamic savelsRaw = adata['savels'];
        if (savelsRaw is Map) {
          sportChallengeDeviceProfileInstance.sportChallengeSavels =
          Map<String, dynamic>.from(savelsRaw);

          SportChallengeLoggerService().sportChallengeLogInfo(
            'savels stored in profile: ${sportChallengeDeviceProfileInstance.sportChallengeSavels}',
          );

          _updateAppDataInLocalStorageFromProfile();
        }
      }
    } catch (e, st) {
      SportChallengeLoggerService().sportChallengeLogError(
        'Error in _updateExtraDataFromServerPayload: $e\n$st',
      );
    }
  }

  void _updateSafeAreaFromServerPayload(Map<dynamic, dynamic> root) {
    SportChallengeLoggerService()
        .sportChallengeLogInfo('SAFEAREA RAW PAYLOAD: ${jsonEncode(root)}');

    bool? safearea;
    String? bgLightHex;
    String? bgDarkHex;

    final dynamic content = root['content'];
    if (content is Map) {
      if (content['safearea'] != null) {
        final dynamic raw = content['safearea'];
        if (raw is bool) {
          safearea = raw;
        } else if (raw is String) {
          final String v = raw.toLowerCase().trim();
          if (v == 'true' || v == '1' || v == 'yes') safearea = true;
          if (v == 'false' || v == '0' || v == 'no') safearea = false;
        } else if (raw is num) {
          safearea = raw != 0;
        }
      }

      if (content['safearea_color'] != null &&
          content['safearea_color'].toString().trim().isNotEmpty) {
        bgLightHex = content['safearea_color'].toString().trim();
        bgDarkHex = bgLightHex;
      }
    }

    final dynamic adata = root['adata'];
    if (adata is Map) {
      if (safearea == null && adata['safearea'] != null) {
        final dynamic raw = adata['safearea'];
        if (raw is bool) {
          safearea = raw;
        } else if (raw is String) {
          final String v = raw.toLowerCase().trim();
          if (v == 'true' || v == '1' || v == 'yes') safearea = true;
          if (v == 'false' || v == '0' || v == 'no') safearea = false;
        } else if (raw is num) {
          safearea = raw != 0;
        }
      }

      if (adata['bgsareaw'] != null &&
          adata['bgsareaw'].toString().trim().isNotEmpty) {
        bgLightHex = adata['bgsareaw'].toString().trim();
      }
      if (adata['bgsareab'] != null &&
          adata['bgsareab'].toString().trim().isNotEmpty) {
        bgDarkHex = adata['bgsareab'].toString().trim();
      }
    }

    if (safearea == null && root['safearea'] != null) {
      final dynamic raw = root['safearea'];
      if (raw is bool) {
        safearea = raw;
      } else if (raw is String) {
        final String v = raw.toLowerCase().trim();
        if (v == 'true' || v == '1' || v == 'yes') safearea = true;
        if (v == 'false' || v == '0' || v == 'no') safearea = false;
      } else if (raw is num) {
        safearea = raw != 0;
      }
    }

    SportChallengeLoggerService().sportChallengeLogInfo(
      'SAFEAREA PARSED: enabled=$safearea, light=$bgLightHex, dark=$bgDarkHex',
    );

    if (safearea == null) {
      return;
    }

    final Brightness platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;

    String? chosenHex;
    if (platformBrightness == Brightness.light) {
      chosenHex = bgLightHex ?? bgDarkHex;
    } else {
      chosenHex = bgDarkHex ?? bgLightHex;
    }

    final bool enabled = safearea;
    Color background =
    enabled ? const Color(0xFF1A1A22) : const Color(0xFF000000);

    if (enabled && chosenHex != null && chosenHex.isNotEmpty) {
      background = _parseHexColor(chosenHex);
    }

    setState(() {
      _safeAreaEnabled = enabled;
      _safeAreaBackgroundColor = background;
      sportChallengeDeviceProfileInstance.sportChallengeSafeAreaEnabled =
          enabled;
      sportChallengeDeviceProfileInstance.sportChallengeSafeAreaColor =
      enabled ? (chosenHex ?? '#1A1A22') : '';
    });

    SportChallengeLoggerService().sportChallengeLogInfo(
      'SAFEAREA STATE UPDATED: enabled=$_safeAreaEnabled, color=$_safeAreaBackgroundColor (brightness=$platformBrightness)',
    );
  }

  bool _matchesButtonWhitelist(String url) {
    if (url.isEmpty) return false;

    Uri? uri;
    try {
      uri = Uri.parse(url);
    } catch (_) {
      return false;
    }

    final String host = uri.host.toLowerCase();
    final String full = uri.toString();

    for (final String item in _buttonWhitelist) {
      final String trimmed = item.trim();
      if (trimmed.isEmpty) continue;

      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        if (full.startsWith(trimmed)) return true;
      } else {
        final String domain = trimmed.toLowerCase();
        if (host == domain || host.endsWith('.$domain')) return true;
      }
    }

    return false;
  }

  Future<void> _updateBackButtonVisibility() async {
    final String current = _currentUrl ?? sportChallengeCurrentUrl;
    final bool shouldShow = _matchesButtonWhitelist(current);

    if (shouldShow != _showBackButton) {
      setState(() {
        _showBackButton = shouldShow;
      });
    }
  }

  Future<void> _handleBackButtonPressed() async {
    if (sportChallengeWebViewController == null) return;

    try {
      if (await sportChallengeWebViewController!.canGoBack()) {
        await sportChallengeWebViewController!.goBack();
      } else {
        await sportChallengeWebViewController!.loadUrl(
          urlRequest: URLRequest(url: WebUri(sportChallengeHomeUrl)),
        );
      }
    } catch (e, st) {
      SportChallengeLoggerService().sportChallengeLogError(
        'Error on back button pressed: $e\n$st',
      );
    }
  }

  Future<NavigationActionPolicy> _handleNavigationAction(
      InAppWebViewController controller,
      NavigationAction action, {
        bool isPopup = false,
      }) async {
    final Uri? sportChallengeUri = action.request.url;

    if (sportChallengeUri == null) {
      return NavigationActionPolicy.ALLOW;
    }

    if (_isAboutBlankUri(sportChallengeUri)) {
      return NavigationActionPolicy.ALLOW;
    }

    _currentUrl = sportChallengeUri.toString();
    await _updateBackButtonVisibility();

    if (_isGoogleUrl(sportChallengeUri)) {
      await _addRandomToUserAgentForGoogle();
    } else {
      await _restoreUserAgentAfterGoogleIfNeeded();
      await _applyNormalUserAgentIfNeeded();
    }

    if (sportChallengeIsBareEmail(sportChallengeUri)) {
      final Uri sportChallengeMailto =
      sportChallengeToMailto(sportChallengeUri);
      await sportChallengeOpenMailExternal(sportChallengeMailto);
      return NavigationActionPolicy.CANCEL;
    }

    final String sportChallengeScheme =
    sportChallengeUri.scheme.toLowerCase();

    if (sportChallengeScheme == 'mailto') {
      await sportChallengeOpenMailExternal(sportChallengeUri);
      return NavigationActionPolicy.CANCEL;
    }

    if (sportChallengeIsBankScheme(sportChallengeUri)) {
      await sportChallengeOpenBank(sportChallengeUri);
      return NavigationActionPolicy.CANCEL;
    }

    if ((sportChallengeScheme == 'http' ||
        sportChallengeScheme == 'https') &&
        sportChallengeIsBankDomain(sportChallengeUri)) {
      await sportChallengeOpenBank(sportChallengeUri);

      if (_isAdobeRedirect(sportChallengeUri)) {
        if (context.mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SportChallengeAdobeRedirectScreen(
                uri: sportChallengeUri,
              ),
            ),
          );
        }
        return NavigationActionPolicy.CANCEL;
      }

      return NavigationActionPolicy.CANCEL;
    }

    if (sportChallengeScheme == 'tel') {
      await launchUrl(
        sportChallengeUri,
        mode: LaunchMode.externalApplication,
      );
      return NavigationActionPolicy.CANCEL;
    }

    final String host = sportChallengeUri.host.toLowerCase();

    final bool sportChallengeIsSocial =
        host.endsWith('facebook.com') ||
            host.endsWith('instagram.com') ||
            host.endsWith('twitter.com') ||
            host.endsWith('x.com');

    if (sportChallengeIsSocial) {
      await sportChallengeOpenExternal(sportChallengeUri);
      return NavigationActionPolicy.CANCEL;
    }

    if (sportChallengeIsPlatformLink(sportChallengeUri)) {
      final Uri sportChallengeWebUri =
      sportChallengeHttpizePlatformUri(sportChallengeUri);
      await sportChallengeOpenExternal(sportChallengeWebUri);
      return NavigationActionPolicy.CANCEL;
    }

    if (sportChallengeScheme != 'http' &&
        sportChallengeScheme != 'https') {
      return NavigationActionPolicy.CANCEL;
    }

    return NavigationActionPolicy.ALLOW;
  }

  Widget _buildPopupWebView() {
    final bool hasNativeWindowId = _popupCreateAction?.windowId != null;

    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.96),
        child: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Container(
                color: Colors.black,
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () {
                        _closePopupAndNotifyParent(reason: 'close_button');
                      },
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: Colors.white24),
            Expanded(
              child: InAppWebView(
                windowId: _popupCreateAction?.windowId,
                initialUrlRequest: !hasNativeWindowId && _popupUrl != null
                    ? URLRequest(url: WebUri(_popupUrl!))
                    : null,
                initialSettings: _popupWebViewSettings(),
                onWebViewCreated:
                    (InAppWebViewController popupController) async {
                  sportChallengePopupWebViewController = popupController;

                  print(
                    'WERLOG: popup created '
                        'windowId=${_popupCreateAction?.windowId} '
                        'initialUrl=${_popupUrl ?? _popupCreateAction?.request.url}',
                  );

                  popupController.addJavaScriptHandler(
                    handlerName: 'SportChallengeCheckoutAction',
                    callback: (List<dynamic> args) async {
                      print(
                          'WERLOG: POPUP SportChallengeCheckoutAction args=$args');

                      if (args.isNotEmpty) {
                        await _handleCheckoutAction(args.first);
                      }

                      return null;
                    },
                  );

                  popupController.addJavaScriptHandler(
                    handlerName: 'SportChallengePostMessage',
                    callback: (List<dynamic> args) async {
                      print(
                          'WERLOG: POPUP SportChallengePostMessage args=$args');

                      if (args.isNotEmpty) {
                        final dynamic first = args.first;

                        if (first is Map && first['data'] != null) {
                          await _handleCheckoutAction(first['data']);
                        } else {
                          await _handleCheckoutAction(first);
                        }
                      }

                      return null;
                    },
                  );

                  popupController.addJavaScriptHandler(
                    handlerName: 'SportChallengeJSLogger',
                    callback: (List<dynamic> args) {
                      print('WERLOG: POPUP JS error payload: $args');
                      return null;
                    },
                  );
                },
                onLoadStart: (controller, uri) async {
                  print('WERLOG: popup onLoadStart url=$uri');

                  setState(() {
                    sportChallengeStartLoadTimestamp =
                        DateTime.now().millisecondsSinceEpoch;
                  });

                  // Лоадер на попап можем не трогать, основной уже работает/отработал.
                  if (uri == null || _isAboutBlankUri(uri)) return;

                  if (sportChallengeIsBareEmail(uri)) {
                    try {
                      await controller.stopLoading();
                    } catch (_) {}

                    final Uri mailto = sportChallengeToMailto(uri);
                    await sportChallengeOpenMailExternal(mailto);
                    return;
                  }

                  final String scheme = uri.scheme.toLowerCase();

                  if (scheme != 'http' && scheme != 'https') {
                    try {
                      await controller.stopLoading();
                    } catch (_) {}
                  }
                },
                onLoadStop: (controller, uri) async {
                  print('WERLOG: popup onLoadStop url=$uri');

                  if (!_isAboutBlankUri(uri)) {
                    _scheduleSafeInstall(controller, label: 'popup');
                  }
                },
                onCreateWindow: _onPopupCreateWindowHandler,
                shouldOverrideUrlLoading: (
                    InAppWebViewController controller,
                    NavigationAction action,
                    ) async {
                  print(
                    'WERLOG: popup shouldOverride '
                        'url=${action.request.url?.toString() ?? ''} '
                        'type=${action.navigationType} '
                        'isForMainFrame=${action.isForMainFrame}',
                  );

                  return _handleNavigationAction(
                    controller,
                    action,
                    isPopup: true,
                  );
                },
                onCloseWindow: (controller) {
                  print('WERLOG: popup onCloseWindow');
                  _closePopup();
                },
                onLoadError: (controller, uri, code, message) async {
                  print(
                    'WERLOG: popup onLoadError url=$uri code=$code msg=$message',
                  );
                },
                onReceivedError: (controller, request, error) async {
                  print(
                    'WERLOG: popup onReceivedError '
                        'url=${request.url} '
                        'type=${error.type} '
                        'desc=${error.description}',
                  );
                },
                onReceivedHttpError: (controller, request, errorResponse) async {
                  print(
                    'WERLOG: popup onReceivedHttpError '
                        'url=${request.url} '
                        'status=${errorResponse.statusCode} '
                        'reason=${errorResponse.reasonPhrase}',
                  );
                },
                onConsoleMessage: (controller, consoleMessage) {
                  print(
                    'WERLOG: popup console: '
                        '${consoleMessage.messageLevel} ${consoleMessage.message}',
                  );
                },
                onDownloadStartRequest: (controller, req) async {
                  await sportChallengeOpenExternal(req.url);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    sportChallengeBindNotificationTap();

    final Color bgColor =
    _safeAreaEnabled ? _safeAreaBackgroundColor : Colors.black;

    final Widget webView = Stack(
      children: <Widget>[
        Container(
          color: bgColor,
          child: Stack(
            children: <Widget>[
              InAppWebView(
                key: ValueKey<int>(sportChallengeWebViewKeyCounter),
                initialSettings: _mainWebViewSettings(),
                initialUrlRequest: URLRequest(
                  url: WebUri(sportChallengeHomeUrl),
                ),
                onWebViewCreated:
                    (InAppWebViewController controller) async {
                  sportChallengeWebViewController = controller;
                  _currentUrl = sportChallengeHomeUrl;

                  sportChallengeBosunInstance ??=
                      SportChallengeBosunViewModel(
                        sportChallengeDeviceProfileInstance:
                        sportChallengeDeviceProfileInstance,
                        sportChallengeAnalyticsSpyInstance:
                        sportChallengeAnalyticsSpyInstance,
                      );

                  sportChallengeCourier ??=
                      SportChallengeCourierService(
                        sportChallengeBosun: sportChallengeBosunInstance!,
                        sportChallengeGetWebViewController: () =>
                        sportChallengeWebViewController,
                      );

                  try {
                    final ua = await controller.evaluateJavascript(
                      source: "navigator.userAgent",
                    );

                    if (ua is String && ua.trim().isNotEmpty) {
                      _baseUserAgent = ua.trim();
                      _currentUserAgent = _baseUserAgent!;
                      sportChallengeDeviceProfileInstance
                          .sportChallengeBaseUserAgent = _baseUserAgent;

                      SportChallengeLoggerService()
                          .sportChallengeLogInfo(
                        'Initial WebView User-Agent: $_baseUserAgent',
                      );

                      print(
                        '[UA] INITIAL WEBVIEW USER AGENT: $_baseUserAgent',
                      );
                    }
                  } catch (e) {
                    SportChallengeLoggerService().sportChallengeLogWarn(
                      'Failed to read navigator.userAgent on create: $e',
                    );
                  }

                  await _applyNormalUserAgentIfNeeded();

                  controller.addJavaScriptHandler(
                    handlerName: 'onServerResponse',
                    callback: (List<dynamic> args) async {
                      if (args.isEmpty) return null;

                      print("Get Data server $args");

                      try {
                        dynamic first = args[0];

                        final bool checkoutHandled =
                        await _handleCheckoutAction(first);

                        if (checkoutHandled) {
                          return null;
                        }

                        if (first is List && first.isNotEmpty) {
                          first = first.first;
                        }

                        if (first is Map) {
                          final Map<dynamic, dynamic> root = first;

                          if (root['savedata'] != null) {
                            sportChallengeHandleServerSavedata(
                              root['savedata'].toString(),
                            );

                            await _handleCheckoutAction(root['savedata']);
                          }

                          _updateExtraDataFromServerPayload(root);
                          _updateSafeAreaFromServerPayload(root);
                          await _updateUserAgentFromServerPayload(root);

                          await _applyNormalUserAgentIfNeeded();

                          try {
                            if (!_loadedJsExecutedOnce) {
                              final dynamic adataRaw = root['adata'];
                              if (adataRaw is Map) {
                                final Map adata = adataRaw;
                                final dynamic loadedJsRaw =
                                adata['loadedjs'];
                                if (loadedJsRaw != null) {
                                  final String loadedJs =
                                  loadedJsRaw.toString().trim();
                                  if (loadedJs.isNotEmpty) {
                                    _pendingLoadedJs = loadedJs;

                                    SportChallengeLoggerService()
                                        .sportChallengeLogInfo(
                                      'loadedjs received, will execute ONCE after 6 seconds',
                                    );

                                    Future<void>.delayed(
                                      const Duration(seconds: 6),
                                          () async {
                                        if (!mounted) return;

                                        if (_loadedJsExecutedOnce) {
                                          SportChallengeLoggerService()
                                              .sportChallengeLogInfo(
                                            'Skipping loadedjs: already executed once',
                                          );
                                          return;
                                        }

                                        if (sportChallengeWebViewController ==
                                            null) {
                                          SportChallengeLoggerService()
                                              .sportChallengeLogWarn(
                                            'Skipping loadedjs execution: controller is null',
                                          );
                                          return;
                                        }

                                        final String? jsToRun =
                                            _pendingLoadedJs;

                                        if (jsToRun == null ||
                                            jsToRun.isEmpty) {
                                          return;
                                        }

                                        SportChallengeLoggerService()
                                            .sportChallengeLogInfo(
                                          'Executing loadedjs from server payload (ONCE, delayed 6s)',
                                        );

                                        try {
                                          await sportChallengeWebViewController
                                              ?.evaluateJavascript(
                                            source: jsToRun,
                                          );
                                          _loadedJsExecutedOnce = true;
                                        } catch (e, st) {
                                          SportChallengeLoggerService()
                                              .sportChallengeLogError(
                                            'Error executing delayed loadedjs: $e\n$st',
                                          );
                                        }
                                      },
                                    );
                                  }
                                }
                              }
                            } else {
                              SportChallengeLoggerService()
                                  .sportChallengeLogInfo(
                                'loadedjs ignored: already executed once earlier',
                              );
                            }
                          } catch (e, st) {
                            SportChallengeLoggerService()
                                .sportChallengeLogError(
                              'Error scheduling loadedjs: $e\n$st',
                            );
                          }
                        }
                      } catch (e, st) {
                        print('onServerResponse error: $e\n$st');
                      }

                      return null;
                    },
                  );

                  controller.addJavaScriptHandler(
                    handlerName: 'SportChallengeCheckoutAction',
                    callback: (List<dynamic> args) async {
                      try {
                        print(
                          'WERLOG: MAIN SportChallengeCheckoutAction args=$args',
                        );

                        if (args.isNotEmpty) {
                          await _handleCheckoutAction(args.first);
                        }
                      } catch (e) {
                        print(
                          'WERLOG: MAIN SportChallengeCheckoutAction error: $e',
                        );
                      }

                      return null;
                    },
                  );

                  controller.addJavaScriptHandler(
                    handlerName: 'SportChallengePostMessage',
                    callback: (List<dynamic> args) async {
                      try {
                        print(
                          'WERLOG: MAIN SportChallengePostMessage args=$args',
                        );

                        if (args.isNotEmpty) {
                          final dynamic first = args.first;

                          if (first is Map && first['data'] != null) {
                            await _handleCheckoutAction(first['data']);
                          } else {
                            await _handleCheckoutAction(first);
                          }
                        }
                      } catch (e) {
                        print(
                          'WERLOG: SportChallengePostMessage handler error: $e',
                        );
                      }

                      return null;
                    },
                  );

                  controller.addJavaScriptHandler(
                    handlerName: 'SportChallengeJSLogger',
                    callback: (List<dynamic> args) {
                      try {
                        final dynamic payload =
                        args.isNotEmpty ? args.first : null;

                        print('WERLOG: MAIN JS error payload: $payload');
                      } catch (e) {
                        print('WERLOG: SportChallengeJSLogger handler error: $e');
                      }

                      return null;
                    },
                  );
                },
                onPermissionRequest: (controller, request) async {
                  return PermissionResponse(
                    resources: request.resources,
                    action: PermissionResponseAction.GRANT,
                  );
                },
                onLoadStart:
                    (InAppWebViewController controller, Uri? uri) async {
                  setState(() {
                    sportChallengeStartLoadTimestamp =
                        DateTime.now().millisecondsSinceEpoch;
                  });

                  final Uri? sportChallengeViewUri = uri;

                  if (sportChallengeViewUri != null) {
                    if (_isAboutBlankUri(sportChallengeViewUri)) {
                      return;
                    }

                    _currentUrl = sportChallengeViewUri.toString();

                    if (_isGoogleUrl(sportChallengeViewUri)) {
                      await _addRandomToUserAgentForGoogle();
                    } else {
                      await _restoreUserAgentAfterGoogleIfNeeded();
                      await _applyNormalUserAgentIfNeeded();
                    }

                    await _updateBackButtonVisibility();

                    if (sportChallengeIsBareEmail(sportChallengeViewUri)) {
                      try {
                        await controller.stopLoading();
                      } catch (_) {}

                      final Uri sportChallengeMailto =
                      sportChallengeToMailto(sportChallengeViewUri);
                      await sportChallengeOpenMailExternal(
                        sportChallengeMailto,
                      );
                      return;
                    }

                    final String sportChallengeScheme =
                    sportChallengeViewUri.scheme.toLowerCase();

                    if (sportChallengeScheme == 'mailto') {
                      try {
                        await controller.stopLoading();
                      } catch (_) {}

                      await sportChallengeOpenMailExternal(
                        sportChallengeViewUri,
                      );
                      return;
                    }

                    if (sportChallengeIsBankScheme(sportChallengeViewUri)) {
                      try {
                        await controller.stopLoading();
                      } catch (_) {}

                      await sportChallengeOpenBank(sportChallengeViewUri);
                      return;
                    }

                    if (sportChallengeScheme != 'http' &&
                        sportChallengeScheme != 'https') {
                      try {
                        await controller.stopLoading();
                      } catch (_) {}
                    }
                  }
                },
                onLoadError: (
                    InAppWebViewController controller,
                    Uri? uri,
                    int code,
                    String message,
                    ) async {
                  final int sportChallengeNow =
                      DateTime.now().millisecondsSinceEpoch;
                  final String sportChallengeEvent =
                      'InAppWebViewError(code=$code, message=$message)';

                  await sportChallengePostStat(
                    event: sportChallengeEvent,
                    timeStart: sportChallengeNow,
                    timeFinish: sportChallengeNow,
                    url: uri?.toString() ?? '',
                    appSid: sportChallengeAnalyticsSpyInstance
                        .sportChallengeAppsFlyerUid,
                    firstPageLoadTs: sportChallengeFirstPageTimestamp,
                  );
                },
                onReceivedError: (
                    InAppWebViewController controller,
                    WebResourceRequest request,
                    WebResourceError error,
                    ) async {
                  final int sportChallengeNow =
                      DateTime.now().millisecondsSinceEpoch;
                  final String sportChallengeDescription =
                  (error.description ?? '').toString();
                  final String sportChallengeEvent =
                      'WebResourceError(code=$error, message=$sportChallengeDescription)';

                  await sportChallengePostStat(
                    event: sportChallengeEvent,
                    timeStart: sportChallengeNow,
                    timeFinish: sportChallengeNow,
                    url: request.url?.toString() ?? '',
                    appSid: sportChallengeAnalyticsSpyInstance
                        .sportChallengeAppsFlyerUid,
                    firstPageLoadTs: sportChallengeFirstPageTimestamp,
                  );
                },
                onLoadStop:
                    (InAppWebViewController controller, Uri? uri) async {
                  if (!_isAboutBlankUri(uri)) {
                    _scheduleSafeInstall(controller, label: 'parent');
                  }

                  setState(() {
                    sportChallengeCurrentUrl =
                        uri?.toString() ?? sportChallengeCurrentUrl;
                    _currentUrl = sportChallengeCurrentUrl;
                  });

                  if (uri != null && !_isGoogleUrl(uri)) {
                    await _restoreUserAgentAfterGoogleIfNeeded();
                    await _applyNormalUserAgentIfNeeded();
                  }

                  await debugPrintCurrentUserAgent();

                  await _sendAllDataToPageTwice();
                  await _updateBackButtonVisibility();

                  Future<void>.delayed(
                    const Duration(seconds: 20),
                        () {
                      if (!mounted) return;

                      sportChallengeSendLoadedOnce(
                        url: sportChallengeCurrentUrl.toString(),
                        timestart: sportChallengeStartLoadTimestamp,
                      );
                    },
                  );
                },
                shouldOverrideUrlLoading:
                    (InAppWebViewController controller,
                    NavigationAction action) async {
                  return _handleNavigationAction(controller, action);
                },
                onCreateWindow: _onCreateWindowHandler,
                onCloseWindow: (controller) {
                  print('WERLOG: MAIN onCloseWindow');
                },
                onDownloadStartRequest:
                    (InAppWebViewController controller,
                    DownloadStartRequest req) async {
                  await sportChallengeOpenExternal(req.url);
                },
                onConsoleMessage: (controller, consoleMessage) {
                  print(
                    'WERLOG: MAIN console: '
                        '${consoleMessage.messageLevel} ${consoleMessage.message}',
                  );
                },
              ),

              // Popup поверх основного WebView
              if (_isPopupVisible &&
                  (_popupUrl != null || _popupCreateAction != null))
                _buildPopupWebView(),

              // Единственный фуллскрин-лоадер
              if (_sportLoaderVisible) _buildFullscreenSportLoader(),
            ],
          ),
        ),
      ],
    );

    final Widget topBackBar = (_safeAreaEnabled && _showBackButton)
        ? Container(
      color: _safeAreaBackgroundColor,
      padding: const EdgeInsets.only(left: 4, right: 4),
      height: 48,
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: _handleBackButtonPressed,
          ),
        ],
      ),
    )
        : const SizedBox.shrink();

    final Widget fullScreen = Column(
      children: [
        topBackBar,
        Expanded(child: webView),
      ],
    );

    final Widget body = _safeAreaEnabled
        ? SafeArea(
      child: fullScreen,
    )
        : fullScreen;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SizedBox.expand(
          child: ColoredBox(
            color: bgColor,
            child: body,
          ),
        ),
      ),
    );
  }

  bool _isAdobeRedirect(Uri uri) {
    final String host = uri.host.toLowerCase();
    return host == 'c00.adobe.com';
  }
}

// ---------------------- Экран для c00.adobe.com ----------------------

class SportChallengeAdobeRedirectScreen extends StatelessWidget {
  final Uri uri;

  const SportChallengeAdobeRedirectScreen({
    super.key,
    required this.uri,
  });

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF111111),
      body: Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "Go to the App Store and download the app.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                ),
              ),
              SizedBox(height: 24),
              SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// main()
// ============================================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(sportChallengeFcmBackgroundHandler);

  if (Platform.isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }

  tz_data.initializeTimeZones();

  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SportChallengeHall(),
    ),
  );
}