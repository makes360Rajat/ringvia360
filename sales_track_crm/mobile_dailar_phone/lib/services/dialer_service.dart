import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/dialer_models.dart';
import 'cloud_telephony_service.dart';

class DialerService extends ChangeNotifier {
  static const MethodChannel _methods = MethodChannel('com.callvia360.dialer/methods');
  static const EventChannel _events = EventChannel('com.callvia360.dialer/call_events');

  final CloudTelephonyService cloudTelephony = CloudTelephonyService();

  StreamSubscription<dynamic>? _callSub;
  Timer? _playbackTimer;

  ActiveCallState _activeCall = const ActiveCallState.idle();
  ActiveCallState get activeCall => _activeCall;

  Map<String, bool> _permissions = {};
  Map<String, bool> get permissions => _permissions;

  bool _isDefaultDialer = false;
  bool get isDefaultDialer => _isDefaultDialer;

  bool _autoRecord = true;
  bool get autoRecord => _autoRecord;

  bool _showRecordingIndicator = true;
  bool get showRecordingIndicator => _showRecordingIndicator;

  List<SimAccount> _sims = [];
  List<SimAccount> get sims => _sims;
  int _selectedSimIndex = 0;
  int get selectedSimIndex => _selectedSimIndex;

  List<CallLogEntry> _callLogs = [];
  List<CallLogEntry> get callLogs => _callLogs;

  List<ContactEntry> _contacts = [];
  List<ContactEntry> get contacts => _contacts;

  List<ContactEntry> _favorites = [];
  List<ContactEntry> get favorites => _favorites;

  List<RecordingEntry> _recordings = [];
  List<RecordingEntry> get recordings => _recordings;

  bool _isLoadingData = false;
  bool get isLoadingData => _isLoadingData;

  String _playingPath = '';
  String get playingPath => _playingPath;
  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;
  int _playbackPositionMs = 0;
  int get playbackPositionMs => _playbackPositionMs;
  int _playbackDurationMs = 0;
  int get playbackDurationMs => _playbackDurationMs;

  String _lastRecordingMessage = '';
  String get lastRecordingMessage => _lastRecordingMessage;

  Future<void> init() async {
    _callSub = _events.receiveBroadcastStream().listen((event) {
      if (event is Map) {
        final prevHasCall = _activeCall.hasCall;
        _activeCall = ActiveCallState.fromMap(event);
        notifyListeners();
        if (prevHasCall && !_activeCall.hasCall) {
          // Call ended: refresh call logs and recordings automatically
          Future.delayed(const Duration(milliseconds: 600), () {
            refreshCallLogs();
            refreshRecordings();
          });
        }
      }
    }, onError: (e) {
      debugPrint('Call event stream error: $e');
    });

    await cloudTelephony.loadConfig();
    await refreshStatusAndData();
  }

  @override
  void dispose() {
    _callSub?.cancel();
    _playbackTimer?.cancel();
    super.dispose();
  }

  Future<void> refreshStatusAndData() async {
    try {
      final perms = await _methods.invokeMapMethod<String, dynamic>('checkPermissions');
      if (perms != null) {
        _permissions = perms.map((k, v) => MapEntry(k, v == true));
        _isDefaultDialer = _permissions['defaultDialer'] == true;
      }
      final settings = await _methods.invokeMapMethod<String, dynamic>('getSettings');
      if (settings != null) {
        _autoRecord = settings['autoRecord'] != false;
        _showRecordingIndicator = settings['showRecordingIndicator'] != false;
        _isDefaultDialer = settings['defaultDialer'] == true;
      }
      final active = await _methods.invokeMapMethod<String, dynamic>('getActiveCall');
      if (active != null) {
        _activeCall = ActiveCallState.fromMap(active);
      }
      final simRaw = await _methods.invokeListMethod<dynamic>('getSimAccounts');
      if (simRaw != null) {
        _sims = simRaw.whereType<Map>().map(SimAccount.fromMap).toList();
      }
      notifyListeners();
      await refreshAllData();
    } catch (e) {
      debugPrint('Error initializing dialer: $e');
    }
  }

  Future<void> requestPermissionsAndRole() async {
    try {
      final perms = await _methods.invokeMapMethod<String, dynamic>('requestPermissions');
      if (perms != null) {
        _permissions = perms.map((k, v) => MapEntry(k, v == true));
      }
      if (!_isDefaultDialer) {
        final granted = await _methods.invokeMethod<bool>('requestDefaultDialer');
        _isDefaultDialer = granted == true;
      }
      await cloudTelephony.loadConfig();
    await refreshStatusAndData();
    } catch (e) {
      debugPrint('Permission request failed: $e');
    }
  }

  Future<void> requestDefaultDialerOnly() async {
    try {
      final granted = await _methods.invokeMethod<bool>('requestDefaultDialer');
      _isDefaultDialer = granted == true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setAutoRecord(bool enabled) async {
    _autoRecord = enabled;
    notifyListeners();
    try {
      await _methods.invokeMethod('saveSettings', {'autoRecord': enabled});
    } catch (_) {}
  }

  Future<void> setShowRecordingIndicator(bool enabled) async {
    _showRecordingIndicator = enabled;
    notifyListeners();
    try {
      await _methods.invokeMethod('saveSettings', {'showRecordingIndicator': enabled});
    } catch (_) {}
  }

  Future<bool> clearCallHistory() async {
    try {
      final ok = await _methods.invokeMethod<bool>('clearCallHistory');
      if (ok == true) {
        _callLogs = [];
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  void selectSim(int index) {
    _selectedSimIndex = index;
    notifyListeners();
  }

  Future<void> refreshAllData() async {
    _isLoadingData = true;
    notifyListeners();
    await Future.wait([
      refreshCallLogs(),
      refreshContacts(),
      refreshRecordings(),
    ]);
    _isLoadingData = false;
    notifyListeners();
  }

  Future<void> refreshCallLogs() async {
    try {
      final raw = await _methods.invokeListMethod<dynamic>('getCallLogs', {'limit': 400});
      if (raw != null) {
        _callLogs = raw.whereType<Map>().map(CallLogEntry.fromMap).toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Call log error: $e');
    }
  }

  Future<void> refreshContacts() async {
    try {
      final raw = await _methods.invokeListMethod<dynamic>('getContacts', {'favoritesOnly': false});
      if (raw != null) {
        _contacts = raw.whereType<Map>().map(ContactEntry.fromMap).toList();
        _favorites = _contacts.where((c) => c.starred).toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Contacts error: $e');
    }
  }

  Future<void> refreshRecordings() async {
    try {
      final raw = await _methods.invokeListMethod<dynamic>('getRecordings');
      if (raw != null) {
        _recordings = raw.whereType<Map>().map(RecordingEntry.fromMap).toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Recordings error: $e');
    }
  }

  Future<void> placeCall(String number) async {
    if (number.trim().isEmpty) return;
    if (cloudTelephony.config.enabled && cloudTelephony.config.isConfigured) {
      final res = await cloudTelephony.placeCloudCall(number.trim());
      _lastRecordingMessage = res.message;
      notifyListeners();
      return;
    }
    try {
      await _methods.invokeMethod('placeCall', {
        'number': number.trim(),
        'simSlot': _sims.isNotEmpty ? _selectedSimIndex : null,
      });
    } catch (e) {
      debugPrint('placeCall error: $e');
    }
  }

  Future<void> answerCall() => _methods.invokeMethod('answerCall');
  Future<void> declineOrHangUp() => _methods.invokeMethod('hangUpCall');
  Future<void> toggleMute() => _methods.invokeMethod('toggleMute');
  Future<void> toggleSpeaker() => _methods.invokeMethod('toggleSpeaker');
  Future<void> toggleHold() => _methods.invokeMethod('toggleHold');
  Future<void> playDtmf(String digit) => _methods.invokeMethod('playDtmf', {'digit': digit});
  Future<void> stopDtmf() => _methods.invokeMethod('stopDtmf');

  Future<void> toggleRecording() async {
    try {
      if (_activeCall.isRecording) {
        final res = await _methods.invokeMapMethod<String, dynamic>('stopRecording');
        _lastRecordingMessage = res?['fileName'] != null && (res!['fileName'] as String).isNotEmpty
            ? 'Saved to shared media: ${res['fileName']}'
            : 'Recording stopped';
        await refreshRecordings();
      } else {
        final res = await _methods.invokeMapMethod<String, dynamic>('startRecording', {
          'number': _activeCall.number,
          'name': _activeCall.name,
        });
        if (res?['success'] == true) {
          _lastRecordingMessage = 'Recording (${res?['audioSource'] ?? 'MIC'}) — no announcement';
        } else {
          _lastRecordingMessage = 'Recording error: ${res?['error'] ?? 'Unknown'}';
        }
      }
      notifyListeners();
    } catch (e) {
      _lastRecordingMessage = 'Recording failed: $e';
      notifyListeners();
    }
  }

  Future<void> togglePlayRecording(RecordingEntry rec) async {
    try {
      if (_playingPath == rec.filePath && _isPlaying) {
        await _methods.invokeMethod('pauseRecording');
        _isPlaying = false;
        _playbackTimer?.cancel();
        notifyListeners();
        return;
      }
      final res = await _methods.invokeMapMethod<String, dynamic>('playRecording', {'path': rec.filePath});
      if (res?['success'] == true) {
        _playingPath = rec.filePath;
        _isPlaying = true;
        _playbackDurationMs = (res?['durationMs'] as num?)?.toInt() ?? 0;
        _startPlaybackPoll();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Playback error: $e');
    }
  }

  Future<void> seekPlayback(int positionMs) async {
    await _methods.invokeMethod('seekPlayback', {'positionMs': positionMs});
    _playbackPositionMs = positionMs;
    notifyListeners();
  }

  Future<void> stopPlayback() async {
    _playbackTimer?.cancel();
    await _methods.invokeMethod('stopPlayback');
    _isPlaying = false;
    _playingPath = '';
    _playbackPositionMs = 0;
    _playbackDurationMs = 0;
    notifyListeners();
  }

  Future<void> shareRecording(String path) async {
    await _methods.invokeMethod('shareRecording', {'path': path});
  }

  Future<void> deleteRecording(String path) async {
    if (_playingPath == path) await stopPlayback();
    final ok = await _methods.invokeMethod<bool>('deleteRecording', {'path': path});
    if (ok == true) {
      await refreshRecordings();
    }
  }

  void _startPlaybackPoll() {
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 300), (_) async {
      try {
        final state = await _methods.invokeMapMethod<String, dynamic>('getPlaybackState');
        if (state != null) {
          _isPlaying = state['isPlaying'] == true;
          _playbackPositionMs = (state['positionMs'] as num?)?.toInt() ?? 0;
          _playbackDurationMs = (state['durationMs'] as num?)?.toInt() ?? 0;
          if (!_isPlaying && _playbackPositionMs == 0) {
            _playingPath = '';
            _playbackTimer?.cancel();
          }
          notifyListeners();
        }
      } catch (_) {}
    });
  }
}
