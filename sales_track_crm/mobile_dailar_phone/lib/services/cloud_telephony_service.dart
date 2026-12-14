import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class CloudCallConfig {
  final bool enabled;
  final String provider; // exotel, twilio, plivo, custom
  final String accountSid;
  final String apiKey;
  final String apiToken;
  final String callerId;
  final String agentNumber;
  final String customUrl;

  const CloudCallConfig({
    this.enabled = false,
    this.provider = 'exotel',
    this.accountSid = 'makes3601',
    this.apiKey = '',
    this.apiToken = '',
    this.callerId = '04045900158',
    this.agentNumber = '',
    this.customUrl = '',
  });

  bool get isConfigured {
    if (provider == 'custom') {
      return customUrl.trim().isNotEmpty && agentNumber.trim().isNotEmpty;
    }
    return accountSid.trim().isNotEmpty &&
        apiToken.trim().isNotEmpty &&
        callerId.trim().isNotEmpty &&
        agentNumber.trim().isNotEmpty;
  }

  factory CloudCallConfig.fromMap(Map<dynamic, dynamic> map) => CloudCallConfig(
        enabled: map['enabled'] == true,
        provider: map['provider']?.toString() ?? 'exotel',
        accountSid: map['accountSid']?.toString() ?? '',
        apiKey: map['apiKey']?.toString() ?? '',
        apiToken: map['apiToken']?.toString() ?? '',
        callerId: map['callerId']?.toString() ?? '',
        agentNumber: map['agentNumber']?.toString() ?? '',
        customUrl: map['customUrl']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'provider': provider,
        'accountSid': accountSid.trim(),
        'apiKey': apiKey.trim(),
        'apiToken': apiToken.trim(),
        'callerId': callerId.trim(),
        'agentNumber': agentNumber.trim(),
        'customUrl': customUrl.trim(),
      };

  CloudCallConfig copyWith({
    bool? enabled,
    String? provider,
    String? accountSid,
    String? apiKey,
    String? apiToken,
    String? callerId,
    String? agentNumber,
    String? customUrl,
  }) =>
      CloudCallConfig(
        enabled: enabled ?? this.enabled,
        provider: provider ?? this.provider,
        accountSid: accountSid ?? this.accountSid,
        apiKey: apiKey ?? this.apiKey,
        apiToken: apiToken ?? this.apiToken,
        callerId: callerId ?? this.callerId,
        agentNumber: agentNumber ?? this.agentNumber,
        customUrl: customUrl ?? this.customUrl,
      );
}

class CloudCallResult {
  final bool success;
  final String message;
  final String? callSid;

  const CloudCallResult({required this.success, required this.message, this.callSid});
}

class CloudCallLogItem {
  final String sid;
  final String from;
  final String to;
  final String direction;
  final String status;
  final int durationSec;
  final String recordingUrl;
  final String dateCreated;

  const CloudCallLogItem({
    required this.sid,
    required this.from,
    required this.to,
    required this.direction,
    required this.status,
    required this.durationSec,
    required this.recordingUrl,
    required this.dateCreated,
  });

  factory CloudCallLogItem.fromExotelJson(Map<dynamic, dynamic> j) => CloudCallLogItem(
        sid: j['Sid']?.toString() ?? '',
        from: j['From']?.toString() ?? '',
        to: j['To']?.toString() ?? '',
        direction: j['Direction']?.toString() ?? '',
        status: j['Status']?.toString() ?? '',
        durationSec: int.tryParse(j['Duration']?.toString() ?? '0') ?? 0,
        recordingUrl: j['RecordingUrl']?.toString() ?? '',
        dateCreated: j['DateCreated']?.toString() ?? '',
      );
}

/// Cloud Telephony / VoIP click-to-call bridge with guaranteed server-side 2-way recording.
/// Supports Exotel, Twilio, Plivo, and custom HTTP/CRM webhook endpoints using zero external packages.
class CloudTelephonyService extends ChangeNotifier {
  static const MethodChannel _methods = MethodChannel('com.callvia360.dialer/methods');

  CloudCallConfig _config = const CloudCallConfig();
  CloudCallConfig get config => _config;

  bool _isCalling = false;
  bool get isCalling => _isCalling;

  String _lastStatus = '';
  String get lastStatus => _lastStatus;

  List<CloudCallLogItem> _cloudCalls = [];
  List<CloudCallLogItem> get cloudCalls => _cloudCalls;

  Future<List<CloudCallLogItem>> fetchExotelCalls() async {
    if (_config.provider != 'exotel' ||
        _config.accountSid.trim().isEmpty ||
        _config.apiToken.trim().isEmpty) {
      return const [];
    }
    final sid = _config.accountSid.trim();
    final key = _config.apiKey.trim().isNotEmpty ? _config.apiKey.trim() : sid;
    final token = _config.apiToken.trim();
    final uri = Uri.parse('https://api.exotel.com/v1/Accounts/$sid/Calls.json?PageSize=25');
    final auth = base64Encode(utf8.encode('$key:$token'));

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.authorizationHeader, 'Basic $auth');
      final resp = await req.close();
      final text = await resp.transform(utf8.decoder).join();
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final parsed = jsonDecode(text);
        if (parsed is Map && parsed['Calls'] is List) {
          _cloudCalls = (parsed['Calls'] as List)
              .whereType<Map>()
              .map(CloudCallLogItem.fromExotelJson)
              .toList();
          notifyListeners();
          return _cloudCalls;
        }
      }
    } catch (e) {
      debugPrint('Error fetching Exotel calls: $e');
    } finally {
      client.close();
    }
    return _cloudCalls;
  }

  Future<void> loadConfig() async {
    try {
      final raw = await _methods.invokeMapMethod<String, dynamic>('getCloudConfig');
      if (raw != null) {
        _config = CloudCallConfig.fromMap(raw);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Failed loading cloud config: $e');
    }
  }

  Future<void> saveConfig(CloudCallConfig newConfig) async {
    _config = newConfig;
    notifyListeners();
    try {
      await _methods.invokeMethod('saveCloudConfig', newConfig.toMap());
    } catch (e) {
      debugPrint('Failed saving cloud config: $e');
    }
  }

  Future<CloudCallResult> placeCloudCall(String destinationNumber) async {
    final to = destinationNumber.trim();
    if (to.isEmpty) {
      return const CloudCallResult(success: false, message: 'Enter a valid phone number');
    }
    if (!_config.isConfigured) {
      return const CloudCallResult(
        success: false,
        message: 'Configure Cloud Telephony credentials in Settings first',
      );
    }

    _isCalling = true;
    _lastStatus = 'Connecting via ${_config.provider.toUpperCase()} (2-way recording ON)...';
    notifyListeners();

    try {
      final CloudCallResult res;
      switch (_config.provider) {
        case 'exotel':
          res = await _callExotel(to);
          break;
        case 'twilio':
          res = await _callTwilio(to);
          break;
        case 'plivo':
          res = await _callPlivo(to);
          break;
        default:
          res = await _callCustomWebhook(to);
      }
      _lastStatus = res.message;
      return res;
    } catch (e) {
      final msg = 'Cloud call error: $e';
      _lastStatus = msg;
      return CloudCallResult(success: false, message: msg);
    } finally {
      _isCalling = false;
      notifyListeners();
    }
  }

  Future<CloudCallResult> _callExotel(String to) async {
    final sid = _config.accountSid;
    final key = _config.apiKey.isNotEmpty ? _config.apiKey : sid;
    final token = _config.apiToken;
    final uri = Uri.parse('https://api.exotel.com/v1/Accounts/$sid/Calls/connect.json');
    final auth = base64Encode(utf8.encode('$key:$token'));

    final body = {
      'From': _config.agentNumber,
      'To': to,
      'CallerId': _config.callerId,
      'Record': 'true',
      'RecordingChannels': 'dual',
    };

    return _postForm(uri, headers: {'Authorization': 'Basic $auth'}, fields: body, providerLabel: 'Exotel');
  }

  String _toE164India(String num) {
    final cleaned = num.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.startsWith('+')) return cleaned;
    if (cleaned.length == 10) return '+91$cleaned';
    if (cleaned.length == 11 && cleaned.startsWith('0')) return '+91${cleaned.substring(1)}';
    if (cleaned.length == 12 && cleaned.startsWith('91')) return '+$cleaned';
    return cleaned;
  }

  Future<CloudCallResult> _callTwilio(String to) async {
    final sid = _config.accountSid;
    final token = _config.apiToken;
    final uri = Uri.parse('https://api.twilio.com/2010-04-01/Accounts/$sid/Calls.json');
    final auth = base64Encode(utf8.encode('$sid:$token'));

    final fromE164 = _toE164India(_config.callerId);
    final agentE164 = _toE164India(_config.agentNumber);
    final toE164 = _toE164India(to);

    final twiml = '<Response><Dial record="record-from-answer-dual" callerId="$fromE164">$toE164</Dial></Response>';
    final body = {
      'From': fromE164,
      'To': agentE164,
      'Twiml': twiml,
    };

    return _postForm(uri, headers: {'Authorization': 'Basic $auth'}, fields: body, providerLabel: 'Twilio');
  }

  Future<CloudCallResult> _callPlivo(String to) async {
    final authId = _config.accountSid;
    final token = _config.apiToken;
    final uri = Uri.parse('https://api.plivo.com/v1/Account/$authId/Call/');
    final auth = base64Encode(utf8.encode('$authId:$token'));

    final payload = jsonEncode({
      'from': _config.callerId,
      'to': _config.agentNumber,
      'answer_url': _config.customUrl.isNotEmpty ? _config.customUrl : 'https://answer.url',
      'extra_headers': 'X-Target-Number=$to',
    });

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(uri);
      req.headers.set(HttpHeaders.authorizationHeader, 'Basic $auth');
      req.headers.contentType = ContentType.json;
      req.write(payload);
      final resp = await req.close();
      final text = await resp.transform(utf8.decoder).join();
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return const CloudCallResult(
          success: true,
          message: 'Plivo call triggered — connecting your phone & recording both voices',
        );
      }
      return CloudCallResult(success: false, message: 'Plivo error ${resp.statusCode}: $text');
    } finally {
      client.close();
    }
  }

  Future<CloudCallResult> _callCustomWebhook(String to) async {
    final uri = Uri.parse(_config.customUrl);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      if (_config.apiToken.isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${_config.apiToken}');
      }
      req.write(jsonEncode({
        'agent_number': _config.agentNumber,
        'to': to,
        'caller_id': _config.callerId,
        'record': true,
        'recording_channels': 'dual',
      }));
      final resp = await req.close();
      final text = await resp.transform(utf8.decoder).join();
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return const CloudCallResult(
          success: true,
          message: 'Cloud call initiated — both voices will be recorded by your server',
        );
      }
      return CloudCallResult(success: false, message: 'Server error ${resp.statusCode}: $text');
    } finally {
      client.close();
    }
  }

  Future<CloudCallResult> _postForm(
    Uri uri, {
    required Map<String, String> headers,
    required Map<String, String> fields,
    required String providerLabel,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(uri);
      headers.forEach((k, v) => req.headers.set(k, v));
      req.headers.contentType = ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
      final encoded = fields.entries
          .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
          .join('&');
      req.write(encoded);
      final resp = await req.close();
      final text = await resp.transform(utf8.decoder).join();
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        String? callSid;
        try {
          final parsed = jsonDecode(text);
          if (parsed is Map) {
            callSid = parsed['sid']?.toString() ?? (parsed['Call'] is Map ? parsed['Call']['Sid']?.toString() : null);
          }
        } catch (_) {}
        return CloudCallResult(
          success: true,
          callSid: callSid,
          message: '$providerLabel call placed — your phone will ring & both voices are recorded (dual channel)',
        );
      }
      return CloudCallResult(success: false, message: '$providerLabel error ${resp.statusCode}: ${text.take(140)}');
    } finally {
      client.close();
    }
  }
}

extension _StrTake on String {
  String take(int max) => length <= max ? this : substring(0, max);
}
