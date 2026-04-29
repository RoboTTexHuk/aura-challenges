import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as auraChallengeMath;
import 'dart:ui';

import 'package:appsflyer_sdk/appsflyer_sdk.dart'
    show AppsFlyerOptions, AppsflyerSdk;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show MethodCall, MethodChannel, SystemUiOverlayStyle;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as auraChallengeTimezoneData;
import 'package:timezone/timezone.dart' as auraChallengeTimezone;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

// Если эти классы есть в main.dart – оставь импорт.
import 'main.dart' show MafiaHarbor, CaptainHarbor, BillHarbor;

// ============================================================================
// Aura Challenge инфраструктура
// ============================================================================

class AuraChallengeLogger {
  const AuraChallengeLogger();

  void auraChallengeLogInfo(Object auraChallengeMessage) =>
      debugPrint('[DressRetroLogger] $auraChallengeMessage');

  void auraChallengeLogWarn(Object auraChallengeMessage) =>
      debugPrint('[DressRetroLogger/WARN] $auraChallengeMessage');

  void auraChallengeLogError(Object auraChallengeMessage) =>
      debugPrint('[DressRetroLogger/ERR] $auraChallengeMessage');
}

class AuraChallengeVault {
  static final AuraChallengeVault sharedInstance =
  AuraChallengeVault._internalConstructor();

  AuraChallengeVault._internalConstructor();

  factory AuraChallengeVault() => sharedInstance;

  final AuraChallengeLogger auraChallengeLoggerInstance =
  const AuraChallengeLogger();
}

// ============================================================================
// Константы — строки в кавычках не меняем
// ============================================================================

const String auraChallengeLoadedOnceKey = 'wheel_loaded_once';
const String auraChallengeStatEndpoint = 'https://getgame.portalroullete.bar/stat';
const String auraChallengeCachedFcmKey = 'wheel_cached_fcm';

// ============================================================================
// Утилиты: AuraChallengeKit
// ============================================================================

class AuraChallengeKit {
  static bool auraChallengeLooksLikeBareMail(Uri auraChallengeUri) {
    final String auraChallengeScheme = auraChallengeUri.scheme;
    if (auraChallengeScheme.isNotEmpty) return false;

    final String auraChallengeRaw = auraChallengeUri.toString();
    return auraChallengeRaw.contains('@') && !auraChallengeRaw.contains(' ');
  }

  static Uri auraChallengeToMailto(Uri auraChallengeUri) {
    final String auraChallengeFull = auraChallengeUri.toString();
    final List<String> auraChallengeBits = auraChallengeFull.split('?');
    final String auraChallengeWho = auraChallengeBits.first;

    final Map<String, String> auraChallengeQuery =
    auraChallengeBits.length > 1
        ? Uri.splitQueryString(auraChallengeBits[1])
        : <String, String>{};

    return Uri(
      scheme: 'mailto',
      path: auraChallengeWho,
      queryParameters:
      auraChallengeQuery.isEmpty ? null : auraChallengeQuery,
    );
  }

  static Uri auraChallengeGmailize(Uri auraChallengeMailUri) {
    final Map<String, String> auraChallengeQp =
        auraChallengeMailUri.queryParameters;

    final Map<String, String> auraChallengeParams = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (auraChallengeMailUri.path.isNotEmpty)
        'to': auraChallengeMailUri.path,
      if ((auraChallengeQp['subject'] ?? '').isNotEmpty)
        'su': auraChallengeQp['subject']!,
      if ((auraChallengeQp['body'] ?? '').isNotEmpty)
        'body': auraChallengeQp['body']!,
      if ((auraChallengeQp['cc'] ?? '').isNotEmpty)
        'cc': auraChallengeQp['cc']!,
      if ((auraChallengeQp['bcc'] ?? '').isNotEmpty)
        'bcc': auraChallengeQp['bcc']!,
    };

    return Uri.https('mail.google.com', '/mail/', auraChallengeParams);
  }

  static String auraChallengeDigitsOnly(String auraChallengeSource) =>
      auraChallengeSource.replaceAll(RegExp(r'[^0-9+]'), '');
}

// ============================================================================
// Сервис открытия ссылок: AuraChallengeLinker
// ============================================================================

class AuraChallengeLinker {
  static Future<bool> auraChallengeOpen(Uri auraChallengeUri) async {
    try {
      if (await launchUrl(
        auraChallengeUri,
        mode: LaunchMode.inAppBrowserView,
      )) {
        return true;
      }

      return await launchUrl(
        auraChallengeUri,
        mode: LaunchMode.externalApplication,
      );
    } catch (auraChallengeError) {
      debugPrint('DressRetroLinker error: $auraChallengeError; url=$auraChallengeUri');

      try {
        return await launchUrl(
          auraChallengeUri,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        return false;
      }
    }
  }
}

// ============================================================================
// FCM Background Handler
// ============================================================================

@pragma('vm:entry-point')
Future<void> auraChallengeFcmBackgroundHandler(
    RemoteMessage auraChallengeMessage,
    ) async {
  debugPrint("Spin ID: ${auraChallengeMessage.messageId}");
  debugPrint("Spin Data: ${auraChallengeMessage.data}");
}

// ============================================================================
// AuraChallengeDeviceProfile
// ============================================================================

class AuraChallengeDeviceProfile {
  String? auraChallengeDeviceId;
  String? auraChallengeSessionId = 'wheel-one-off';
  String? auraChallengePlatformKind;
  String? auraChallengeOsBuild;
  String? auraChallengeAppVersion;
  String? auraChallengeLocaleCode;
  String? auraChallengeTimezoneName;
  bool auraChallengePushEnabled = true;

  Future<void> auraChallengeInitialize() async {
    final DeviceInfoPlugin auraChallengeInfoPlugin = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final AndroidDeviceInfo auraChallengeAndroidInfo =
      await auraChallengeInfoPlugin.androidInfo;

      auraChallengeDeviceId = auraChallengeAndroidInfo.id;
      auraChallengePlatformKind = 'android';
      auraChallengeOsBuild = auraChallengeAndroidInfo.version.release;
    } else if (Platform.isIOS) {
      final IosDeviceInfo auraChallengeIosInfo =
      await auraChallengeInfoPlugin.iosInfo;

      auraChallengeDeviceId = auraChallengeIosInfo.identifierForVendor;
      auraChallengePlatformKind = 'ios';
      auraChallengeOsBuild = auraChallengeIosInfo.systemVersion;
    }

    final PackageInfo auraChallengePackageInfo =
    await PackageInfo.fromPlatform();

    auraChallengeAppVersion = auraChallengePackageInfo.version;
    auraChallengeLocaleCode = Platform.localeName.split('_').first;
    auraChallengeTimezoneName = auraChallengeTimezone.local.name;
    auraChallengeSessionId =
    'wheel-${DateTime.now().millisecondsSinceEpoch}';
  }

  Map<String, dynamic> auraChallengeAsMap({String? auraChallengeFcmToken}) =>
      <String, dynamic>{
        'fcm_token': auraChallengeFcmToken ?? 'missing_token',
        'device_id': auraChallengeDeviceId ?? 'missing_id',
        'app_name': 'joiler',
        'instance_id': auraChallengeSessionId ?? 'missing_session',
        'platform': auraChallengePlatformKind ?? 'missing_system',
        'os_version': auraChallengeOsBuild ?? 'missing_build',
        'app_version': auraChallengeAppVersion ?? 'missing_app',
        'language': auraChallengeLocaleCode ?? 'en',
        'timezone': auraChallengeTimezoneName ?? 'UTC',
        'push_enabled': auraChallengePushEnabled,
        "fthcashier": "true",
      };
}

// ============================================================================
// AppsFlyer: AuraChallengeSpy
// ============================================================================

class AuraChallengeSpy {
  AppsFlyerOptions? auraChallengeOptions;
  AppsflyerSdk? auraChallengeSdk;

  String auraChallengeAppsFlyerUid = '';
  String auraChallengeAppsFlyerData = '';

  void auraChallengeStart({VoidCallback? auraChallengeOnUpdate}) {
    final AppsFlyerOptions auraChallengeOpts = AppsFlyerOptions(
      afDevKey: 'qsBLmy7dAXDQhowM8V3ca4',
      appId: '6756072063',
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );

    auraChallengeOptions = auraChallengeOpts;
    auraChallengeSdk = AppsflyerSdk(auraChallengeOpts);

    auraChallengeSdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );

    auraChallengeSdk?.startSDK(
      onSuccess: () => AuraChallengeVault()
          .auraChallengeLoggerInstance
          .auraChallengeLogInfo('WheelSpy started'),
      onError: (auraChallengeCode, auraChallengeMsg) =>
          AuraChallengeVault()
              .auraChallengeLoggerInstance
              .auraChallengeLogError(
            'WheelSpy error $auraChallengeCode: $auraChallengeMsg',
          ),
    );

    auraChallengeSdk?.onInstallConversionData((auraChallengeValue) {
      auraChallengeAppsFlyerData = auraChallengeValue.toString();
      auraChallengeOnUpdate?.call();
    });

    auraChallengeSdk?.getAppsFlyerUID().then((auraChallengeValue) {
      auraChallengeAppsFlyerUid = auraChallengeValue.toString();
      auraChallengeOnUpdate?.call();
    });
  }
}

// ============================================================================
// FCM Bridge: AuraChallengeFcmBridge
// ============================================================================

class AuraChallengeFcmBridge {
  final AuraChallengeLogger auraChallengeLog = const AuraChallengeLogger();

  String? auraChallengeToken;

  final List<void Function(String)> auraChallengeWaiters =
  <void Function(String)>[];

  String? get auraChallengeCurrentToken => auraChallengeToken;

  AuraChallengeFcmBridge() {
    const MethodChannel('com.example.fcm/token')
        .setMethodCallHandler((MethodCall auraChallengeCall) async {
      if (auraChallengeCall.method == 'setToken') {
        final String auraChallengeTokenString =
        auraChallengeCall.arguments as String;

        if (auraChallengeTokenString.isNotEmpty) {
          auraChallengeSetToken(auraChallengeTokenString);
        }
      }
    });

    auraChallengeRestoreToken();
  }

  Future<void> auraChallengeRestoreToken() async {
    try {
      final SharedPreferences auraChallengePrefs =
      await SharedPreferences.getInstance();

      final String? auraChallengeCached =
      auraChallengePrefs.getString(auraChallengeCachedFcmKey);

      if (auraChallengeCached != null && auraChallengeCached.isNotEmpty) {
        auraChallengeSetToken(auraChallengeCached, auraChallengeNotify: false);
      }
    } catch (_) {}
  }

  Future<void> auraChallengePersistToken(String auraChallengeNewToken) async {
    try {
      final SharedPreferences auraChallengePrefs =
      await SharedPreferences.getInstance();

      await auraChallengePrefs.setString(
        auraChallengeCachedFcmKey,
        auraChallengeNewToken,
      );
    } catch (_) {}
  }

  void auraChallengeSetToken(
      String auraChallengeNewToken, {
        bool auraChallengeNotify = true,
      }) {
    auraChallengeToken = auraChallengeNewToken;
    auraChallengePersistToken(auraChallengeNewToken);

    if (auraChallengeNotify) {
      for (final void Function(String) auraChallengeCallback
      in List<void Function(String)>.from(auraChallengeWaiters)) {
        try {
          auraChallengeCallback(auraChallengeNewToken);
        } catch (auraChallengeErr) {
          auraChallengeLog.auraChallengeLogWarn(
            'fcm waiter error: $auraChallengeErr',
          );
        }
      }

      auraChallengeWaiters.clear();
    }
  }

  Future<void> auraChallengeWaitForToken(
      Function(String auraChallengeTokenValue) auraChallengeOnToken,
      ) async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if ((auraChallengeToken ?? '').isNotEmpty) {
        auraChallengeOnToken(auraChallengeToken!);
        return;
      }

      auraChallengeWaiters.add(auraChallengeOnToken);
    } catch (auraChallengeErr) {
      auraChallengeLog.auraChallengeLogError(
        'wheelWaitToken error: $auraChallengeErr',
      );
    }
  }
}




// ============================================================================
// Статистика
// ============================================================================

Future<String> auraChallengeFinalUrl(
    String auraChallengeStartUrl, {
      int auraChallengeMaxHops = 10,
    }) async {
  final HttpClient auraChallengeClient = HttpClient();

  try {
    Uri auraChallengeCurrentUri = Uri.parse(auraChallengeStartUrl);

    for (int auraChallengeI = 0;
    auraChallengeI < auraChallengeMaxHops;
    auraChallengeI++) {
      final HttpClientRequest auraChallengeRequest =
      await auraChallengeClient.getUrl(auraChallengeCurrentUri);

      auraChallengeRequest.followRedirects = false;

      final HttpClientResponse auraChallengeResponse =
      await auraChallengeRequest.close();

      if (auraChallengeResponse.isRedirect) {
        final String? auraChallengeLoc =
        auraChallengeResponse.headers.value(HttpHeaders.locationHeader);

        if (auraChallengeLoc == null || auraChallengeLoc.isEmpty) break;

        final Uri auraChallengeNextUri = Uri.parse(auraChallengeLoc);

        auraChallengeCurrentUri = auraChallengeNextUri.hasScheme
            ? auraChallengeNextUri
            : auraChallengeCurrentUri.resolveUri(auraChallengeNextUri);

        continue;
      }

      return auraChallengeCurrentUri.toString();
    }

    return auraChallengeCurrentUri.toString();
  } catch (auraChallengeError) {
    debugPrint('wheelFinalUrl error: $auraChallengeError');
    return auraChallengeStartUrl;
  } finally {
    auraChallengeClient.close(force: true);
  }
}

Future<void> auraChallengePostStat({
  required String auraChallengeEvent,
  required int auraChallengeTimeStart,
  required String auraChallengeUrl,
  required int auraChallengeTimeFinish,
  required String auraChallengeAppSid,
  int? auraChallengeFirstPageTs,
}) async {
  try {
    final String auraChallengeResolvedUrl =
    await auraChallengeFinalUrl(auraChallengeUrl);

    final Map<String, dynamic> auraChallengePayload = <String, dynamic>{
      'event': auraChallengeEvent,
      'timestart': auraChallengeTimeStart,
      'timefinsh': auraChallengeTimeFinish,
      'url': auraChallengeResolvedUrl,
      'appleID': '6755681349',
      'open_count': '$auraChallengeAppSid/$auraChallengeTimeStart',
    };

    debugPrint('wheelStat $auraChallengePayload');

    final http.Response auraChallengeResp = await http.post(
      Uri.parse('$auraChallengeStatEndpoint/$auraChallengeAppSid'),
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(auraChallengePayload),
    );

    debugPrint(
      'wheelStat resp=${auraChallengeResp.statusCode} body=${auraChallengeResp.body}',
    );
  } catch (auraChallengeError) {
    debugPrint('wheelPostStat error: $auraChallengeError');
  }
}

// ============================================================================
// WebView-экран: AuraChallengeTableView
// ============================================================================

class AuraChallengeTableView extends StatefulWidget with WidgetsBindingObserver {
  String auraChallengeStartingUrl;

  AuraChallengeTableView(
      this.auraChallengeStartingUrl, {
        super.key,
      });

  @override
  State<AuraChallengeTableView> createState() =>
      _AuraChallengeTableViewState(auraChallengeStartingUrl);
}

class _AuraChallengeTableViewState extends State<AuraChallengeTableView>
    with WidgetsBindingObserver {
  _AuraChallengeTableViewState(this.auraChallengeCurrentUrl);

  final AuraChallengeVault auraChallengeVaultInstance = AuraChallengeVault();

  late InAppWebViewController auraChallengeWebViewController;

  String? auraChallengePushToken;

  final AuraChallengeDeviceProfile auraChallengeDeviceProfileInstance =
  AuraChallengeDeviceProfile();

  final AuraChallengeSpy auraChallengeSpyInstance = AuraChallengeSpy();

  bool auraChallengeOverlayBusy = false;
  String auraChallengeCurrentUrl;
  DateTime? auraChallengeLastPausedAt;

  bool auraChallengeLoadedOnceSent = false;
  int? auraChallengeFirstPageTimestamp;
  int auraChallengeStartLoadTimestamp = 0;

  final Set<String> auraChallengeExternalHosts = <String>{
    't.me',
    'telegram.me',
    'telegram.dog',
    'wa.me',
    'api.whatsapp.com',
    'chat.whatsapp.com',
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

  final Set<String> auraChallengeExternalSchemes = <String>{
    'tg',
    'telegram',
    'whatsapp',
    'bnl',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
  };

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    FirebaseMessaging.onBackgroundMessage(auraChallengeFcmBackgroundHandler);

    auraChallengeFirstPageTimestamp =
        DateTime.now().millisecondsSinceEpoch;

    auraChallengeInitPushAndGetToken();
    auraChallengeDeviceProfileInstance.auraChallengeInitialize();

    auraChallengeWireForegroundPushHandlers();
    auraChallengeBindPlatformNotificationTap();

    auraChallengeSpyInstance.auraChallengeStart(
      auraChallengeOnUpdate: () {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState auraChallengeState) {
    if (auraChallengeState == AppLifecycleState.paused) {
      auraChallengeLastPausedAt = DateTime.now();
    }

    if (auraChallengeState == AppLifecycleState.resumed) {
      if (Platform.isIOS && auraChallengeLastPausedAt != null) {
        final DateTime auraChallengeNow = DateTime.now();

        final Duration auraChallengeDrift =
        auraChallengeNow.difference(auraChallengeLastPausedAt!);

        if (auraChallengeDrift > const Duration(minutes: 25)) {
          auraChallengeForceReloadToLobby();
        }
      }

      auraChallengeLastPausedAt = null;
    }
  }

  void auraChallengeForceReloadToLobby() {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback(
          (Duration auraChallengeDuration) {
        if (!mounted) return;
      },
    );
  }

  // --------------------------------------------------------------------------
  // Push / FCM
  // --------------------------------------------------------------------------

  void auraChallengeWireForegroundPushHandlers() {
    FirebaseMessaging.onMessage.listen((RemoteMessage auraChallengeMsg) {
      if (auraChallengeMsg.data['uri'] != null) {
        auraChallengeNavigateTo(
          auraChallengeMsg.data['uri'].toString(),
        );
      } else {
        auraChallengeReturnToCurrentUrl();
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen(
          (RemoteMessage auraChallengeMsg) {
        if (auraChallengeMsg.data['uri'] != null) {
          auraChallengeNavigateTo(
            auraChallengeMsg.data['uri'].toString(),
          );
        } else {
          auraChallengeReturnToCurrentUrl();
        }
      },
    );
  }

  void auraChallengeNavigateTo(String auraChallengeNewUrl) async {
    await auraChallengeWebViewController.loadUrl(
      urlRequest: URLRequest(url: WebUri(auraChallengeNewUrl)),
    );
  }

  void auraChallengeReturnToCurrentUrl() async {
    Future<void>.delayed(const Duration(seconds: 3), () {
      auraChallengeWebViewController.loadUrl(
        urlRequest: URLRequest(url: WebUri(auraChallengeCurrentUrl)),
      );
    });
  }

  Future<void> auraChallengeInitPushAndGetToken() async {
    final FirebaseMessaging auraChallengeFm = FirebaseMessaging.instance;

    await auraChallengeFm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    auraChallengePushToken = await auraChallengeFm.getToken();
  }

  // --------------------------------------------------------------------------
  // Привязка канала: тап по уведомлению из native
  // --------------------------------------------------------------------------

  void auraChallengeBindPlatformNotificationTap() {
    MethodChannel('com.example.fcm/notification').setMethodCallHandler(
          (MethodCall auraChallengeCall) async {
        if (auraChallengeCall.method == "onNotificationTap") {
          final Map<String, dynamic> auraChallengePayload =
          Map<String, dynamic>.from(auraChallengeCall.arguments);

          debugPrint("URI from platform tap: ${auraChallengePayload['uri']}");

          final String? auraChallengeUriString =
          auraChallengePayload["uri"]?.toString();

          if (auraChallengeUriString != null &&
              !auraChallengeUriString.contains("Нет URI")) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute<Widget>(
                builder: (BuildContext auraChallengeContext) =>
                    AuraChallengeTableView(auraChallengeUriString),
              ),
                  (Route<dynamic> auraChallengeRoute) => false,
            );
          }
        }
      },
    );
  }

  // --------------------------------------------------------------------------
  // UI
  // --------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    auraChallengeBindPlatformNotificationTap();

    final bool auraChallengeIsDark =
        MediaQuery.of(context).platformBrightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: auraChallengeIsDark
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: <Widget>[
            InAppWebView(
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                disableDefaultErrorPage: true,
                mediaPlaybackRequiresUserGesture: false,
                allowsInlineMediaPlayback: true,
                allowsPictureInPictureMediaPlayback: true,
                useOnDownloadStart: true,
                javaScriptCanOpenWindowsAutomatically: true,
                useShouldOverrideUrlLoading: true,
                supportMultipleWindows: true,
              ),
              initialUrlRequest: URLRequest(
                url: WebUri(auraChallengeCurrentUrl),
              ),
              onWebViewCreated:
                  (InAppWebViewController auraChallengeController) {
                auraChallengeWebViewController = auraChallengeController;

                auraChallengeWebViewController.addJavaScriptHandler(
                  handlerName: 'onServerResponse',
                  callback: (List<dynamic> auraChallengeArgs) {
                    auraChallengeVaultInstance
                        .auraChallengeLoggerInstance
                        .auraChallengeLogInfo("JS Args: $auraChallengeArgs");

                    try {
                      return auraChallengeArgs.reduce(
                            (dynamic auraChallengeV, dynamic auraChallengeE) =>
                        auraChallengeV + auraChallengeE,
                      );
                    } catch (_) {
                      return auraChallengeArgs.toString();
                    }
                  },
                );
              },
              onLoadStart: (
                  InAppWebViewController auraChallengeController,
                  Uri? auraChallengeUri,
                  ) async {
                auraChallengeStartLoadTimestamp =
                    DateTime.now().millisecondsSinceEpoch;

                if (auraChallengeUri != null) {
                  if (AuraChallengeKit.auraChallengeLooksLikeBareMail(
                    auraChallengeUri,
                  )) {
                    try {
                      await auraChallengeController.stopLoading();
                    } catch (_) {}

                    final Uri auraChallengeMailto =
                    AuraChallengeKit.auraChallengeToMailto(
                      auraChallengeUri,
                    );

                    await AuraChallengeLinker.auraChallengeOpen(
                      AuraChallengeKit.auraChallengeGmailize(
                        auraChallengeMailto,
                      ),
                    );

                    return;
                  }

                  final String auraChallengeScheme =
                  auraChallengeUri.scheme.toLowerCase();

                  if (auraChallengeScheme != 'http' &&
                      auraChallengeScheme != 'https') {
                    try {
                      await auraChallengeController.stopLoading();
                    } catch (_) {}
                  }
                }
              },
              onLoadStop: (
                  InAppWebViewController auraChallengeController,
                  Uri? auraChallengeUri,
                  ) async {
                await auraChallengeController.evaluateJavascript(
                  source: "console.log('Hello from Roulette JS!');",
                );

                setState(() {
                  auraChallengeCurrentUrl =
                      auraChallengeUri?.toString() ?? auraChallengeCurrentUrl;
                });

                Future<void>.delayed(const Duration(seconds: 20), () {
                  auraChallengeSendLoadedOnce();
                });
              },
              shouldOverrideUrlLoading: (
                  InAppWebViewController auraChallengeController,
                  NavigationAction auraChallengeNav,
                  ) async {
                final Uri? auraChallengeUri = auraChallengeNav.request.url;

                if (auraChallengeUri == null) {
                  return NavigationActionPolicy.ALLOW;
                }

                if (AuraChallengeKit.auraChallengeLooksLikeBareMail(
                  auraChallengeUri,
                )) {
                  final Uri auraChallengeMailto =
                  AuraChallengeKit.auraChallengeToMailto(
                    auraChallengeUri,
                  );

                  await AuraChallengeLinker.auraChallengeOpen(
                    AuraChallengeKit.auraChallengeGmailize(
                      auraChallengeMailto,
                    ),
                  );

                  return NavigationActionPolicy.CANCEL;
                }

                final String auraChallengeScheme =
                auraChallengeUri.scheme.toLowerCase();

                if (auraChallengeScheme == 'mailto') {
                  await AuraChallengeLinker.auraChallengeOpen(
                    AuraChallengeKit.auraChallengeGmailize(
                      auraChallengeUri,
                    ),
                  );

                  return NavigationActionPolicy.CANCEL;
                }

                if (auraChallengeScheme == 'tel') {
                  await launchUrl(
                    auraChallengeUri,
                    mode: LaunchMode.externalApplication,
                  );

                  return NavigationActionPolicy.CANCEL;
                }

                final String auraChallengeHost =
                auraChallengeUri.host.toLowerCase();

                final bool auraChallengeIsSocial =
                    auraChallengeHost.endsWith('facebook.com') ||
                        auraChallengeHost.endsWith('instagram.com') ||
                        auraChallengeHost.endsWith('twitter.com') ||
                        auraChallengeHost.endsWith('x.com');

                if (auraChallengeIsSocial) {
                  await AuraChallengeLinker.auraChallengeOpen(
                    auraChallengeUri,
                  );

                  return NavigationActionPolicy.CANCEL;
                }

                if (auraChallengeIsExternalDestination(auraChallengeUri)) {
                  final Uri auraChallengeMapped =
                  auraChallengeMapExternalToHttp(auraChallengeUri);

                  await AuraChallengeLinker.auraChallengeOpen(
                    auraChallengeMapped,
                  );

                  return NavigationActionPolicy.CANCEL;
                }

                if (auraChallengeScheme != 'http' &&
                    auraChallengeScheme != 'https') {
                  return NavigationActionPolicy.CANCEL;
                }

                return NavigationActionPolicy.ALLOW;
              },
              onCreateWindow: (
                  InAppWebViewController auraChallengeController,
                  CreateWindowAction auraChallengeReq,
                  ) async {
                final Uri? auraChallengeUrl =
                    auraChallengeReq.request.url;

                if (auraChallengeUrl == null) return false;

                if (AuraChallengeKit.auraChallengeLooksLikeBareMail(
                  auraChallengeUrl,
                )) {
                  final Uri auraChallengeMail =
                  AuraChallengeKit.auraChallengeToMailto(
                    auraChallengeUrl,
                  );

                  await AuraChallengeLinker.auraChallengeOpen(
                    AuraChallengeKit.auraChallengeGmailize(
                      auraChallengeMail,
                    ),
                  );

                  return false;
                }

                final String auraChallengeScheme =
                auraChallengeUrl.scheme.toLowerCase();

                if (auraChallengeScheme == 'mailto') {
                  await AuraChallengeLinker.auraChallengeOpen(
                    AuraChallengeKit.auraChallengeGmailize(
                      auraChallengeUrl,
                    ),
                  );

                  return false;
                }

                if (auraChallengeScheme == 'tel') {
                  await launchUrl(
                    auraChallengeUrl,
                    mode: LaunchMode.externalApplication,
                  );

                  return false;
                }

                final String auraChallengeHost =
                auraChallengeUrl.host.toLowerCase();

                final bool auraChallengeIsSocial =
                    auraChallengeHost.endsWith('facebook.com') ||
                        auraChallengeHost.endsWith('instagram.com') ||
                        auraChallengeHost.endsWith('twitter.com') ||
                        auraChallengeHost.endsWith('x.com');

                if (auraChallengeIsSocial) {
                  await AuraChallengeLinker.auraChallengeOpen(
                    auraChallengeUrl,
                  );

                  return false;
                }

                if (auraChallengeIsExternalDestination(auraChallengeUrl)) {
                  final Uri auraChallengeMapped =
                  auraChallengeMapExternalToHttp(auraChallengeUrl);

                  await AuraChallengeLinker.auraChallengeOpen(
                    auraChallengeMapped,
                  );

                  return false;
                }

                if (auraChallengeScheme == 'http' ||
                    auraChallengeScheme == 'https') {
                  auraChallengeController.loadUrl(
                    urlRequest: URLRequest(
                      url: WebUri(auraChallengeUrl.toString()),
                    ),
                  );
                }

                return false;
              },
            ),
            if (auraChallengeOverlayBusy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Colors.black87,
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ========================================================================
  // Внешние протоколы/мессенджеры/соцсети
  // ========================================================================

  bool auraChallengeIsExternalDestination(Uri auraChallengeUri) {
    final String auraChallengeScheme = auraChallengeUri.scheme.toLowerCase();

    if (auraChallengeExternalSchemes.contains(auraChallengeScheme)) {
      return true;
    }

    if (auraChallengeScheme == 'http' ||
        auraChallengeScheme == 'https') {
      final String auraChallengeHost =
      auraChallengeUri.host.toLowerCase();

      if (auraChallengeExternalHosts.contains(auraChallengeHost)) {
        return true;
      }

      if (auraChallengeHost.endsWith('t.me')) return true;
      if (auraChallengeHost.endsWith('wa.me')) return true;
      if (auraChallengeHost.endsWith('m.me')) return true;
      if (auraChallengeHost.endsWith('signal.me')) return true;
      if (auraChallengeHost.endsWith('facebook.com')) return true;
      if (auraChallengeHost.endsWith('instagram.com')) return true;
      if (auraChallengeHost.endsWith('twitter.com')) return true;
      if (auraChallengeHost.endsWith('x.com')) return true;
    }

    return false;
  }

  Uri auraChallengeMapExternalToHttp(Uri auraChallengeUri) {
    final String auraChallengeScheme =
    auraChallengeUri.scheme.toLowerCase();

    if (auraChallengeScheme == 'tg' ||
        auraChallengeScheme == 'telegram') {
      final Map<String, String> auraChallengeQp =
          auraChallengeUri.queryParameters;

      final String? auraChallengeDomain = auraChallengeQp['domain'];

      if (auraChallengeDomain != null && auraChallengeDomain.isNotEmpty) {
        return Uri.https(
          't.me',
          '/$auraChallengeDomain',
          <String, String>{
            if (auraChallengeQp['start'] != null)
              'start': auraChallengeQp['start']!,
          },
        );
      }

      final String auraChallengePath =
      auraChallengeUri.path.isNotEmpty ? auraChallengeUri.path : '';

      return Uri.https(
        't.me',
        '/$auraChallengePath',
        auraChallengeUri.queryParameters.isEmpty
            ? null
            : auraChallengeUri.queryParameters,
      );
    }

    if (auraChallengeScheme == 'whatsapp') {
      final Map<String, String> auraChallengeQp =
          auraChallengeUri.queryParameters;

      final String? auraChallengePhone = auraChallengeQp['phone'];
      final String? auraChallengeText = auraChallengeQp['text'];

      if (auraChallengePhone != null && auraChallengePhone.isNotEmpty) {
        return Uri.https(
          'wa.me',
          '/${AuraChallengeKit.auraChallengeDigitsOnly(auraChallengePhone)}',
          <String, String>{
            if (auraChallengeText != null && auraChallengeText.isNotEmpty)
              'text': auraChallengeText,
          },
        );
      }

      return Uri.https(
        'wa.me',
        '/',
        <String, String>{
          if (auraChallengeText != null && auraChallengeText.isNotEmpty)
            'text': auraChallengeText,
        },
      );
    }

    if (auraChallengeScheme == 'bnl') {
      final String auraChallengeNewPath =
      auraChallengeUri.path.isNotEmpty ? auraChallengeUri.path : '';

      return Uri.https(
        'bnl.com',
        '/$auraChallengeNewPath',
        auraChallengeUri.queryParameters.isEmpty
            ? null
            : auraChallengeUri.queryParameters,
      );
    }

    return auraChallengeUri;
  }

  Future<void> auraChallengeSendLoadedOnce() async {
    if (auraChallengeLoadedOnceSent) {
      debugPrint('Wheel Loaded already sent, skip');
      return;
    }

    final int auraChallengeNow = DateTime.now().millisecondsSinceEpoch;

    await auraChallengePostStat(
      auraChallengeEvent: 'Loaded',
      auraChallengeTimeStart: auraChallengeStartLoadTimestamp,
      auraChallengeTimeFinish: auraChallengeNow,
      auraChallengeUrl: auraChallengeCurrentUrl,
      auraChallengeAppSid:
      auraChallengeSpyInstance.auraChallengeAppsFlyerUid,
      auraChallengeFirstPageTs: auraChallengeFirstPageTimestamp,
    );

    auraChallengeLoadedOnceSent = true;
  }
}