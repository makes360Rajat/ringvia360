class CallLogEntry {
  final String id;
  final String number;
  final String name;
  final String type; // incoming, outgoing, missed, rejected, blocked
  final int timestamp;
  final int durationSec;
  final String accountId;

  const CallLogEntry({
    required this.id,
    required this.number,
    required this.name,
    required this.type,
    required this.timestamp,
    required this.durationSec,
    required this.accountId,
  });

  factory CallLogEntry.fromMap(Map<dynamic, dynamic> map) => CallLogEntry(
        id: map['id']?.toString() ?? '',
        number: map['number']?.toString() ?? '',
        name: map['name']?.toString() ?? '',
        type: map['type']?.toString() ?? 'unknown',
        timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
        durationSec: (map['durationSec'] as num?)?.toInt() ?? 0,
        accountId: map['accountId']?.toString() ?? '',
      );

  String get displayName => name.trim().isNotEmpty ? name.trim() : (number.isNotEmpty ? number : 'Unknown');
}

class ContactEntry {
  final String id;
  final String name;
  final String number;
  final bool starred;

  const ContactEntry({
    required this.id,
    required this.name,
    required this.number,
    required this.starred,
  });

  factory ContactEntry.fromMap(Map<dynamic, dynamic> map) => ContactEntry(
        id: map['id']?.toString() ?? '',
        name: map['name']?.toString() ?? '',
        number: map['number']?.toString() ?? '',
        starred: map['starred'] == true,
      );

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '#';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }
}

class RecordingEntry {
  final String fileName;
  final String filePath;
  final int sizeBytes;
  final int lastModified;
  final int durationMs;

  const RecordingEntry({
    required this.fileName,
    required this.filePath,
    required this.sizeBytes,
    required this.lastModified,
    required this.durationMs,
  });

  factory RecordingEntry.fromMap(Map<dynamic, dynamic> map) => RecordingEntry(
        fileName: map['fileName']?.toString() ?? 'Recording',
        filePath: map['filePath']?.toString() ?? '',
        sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
        lastModified: (map['lastModified'] as num?)?.toInt() ?? 0,
        durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      );

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class SimAccount {
  final int index;
  final String label;
  final String id;

  const SimAccount({required this.index, required this.label, required this.id});

  factory SimAccount.fromMap(Map<dynamic, dynamic> map) => SimAccount(
        index: (map['index'] as num?)?.toInt() ?? 0,
        label: map['label']?.toString() ?? 'SIM',
        id: map['id']?.toString() ?? '',
      );
}

class ActiveCallState {
  final bool hasCall;
  final String state; // idle, ringing, dialing, connecting, active, holding, disconnected
  final String number;
  final String name;
  final String direction;
  final bool isMuted;
  final bool isSpeakerOn;
  final bool isOnHold;
  final int connectedAtMs;
  final bool isRecording;
  final String recordingAudioSource;
  final int recordingStartedAtMs;
  final String recordingFileName;

  const ActiveCallState({
    required this.hasCall,
    required this.state,
    this.number = '',
    this.name = '',
    this.direction = 'outgoing',
    this.isMuted = false,
    this.isSpeakerOn = false,
    this.isOnHold = false,
    this.connectedAtMs = 0,
    this.isRecording = false,
    this.recordingAudioSource = '',
    this.recordingStartedAtMs = 0,
    this.recordingFileName = '',
  });

  const ActiveCallState.idle() : this(hasCall: false, state: 'idle');

  factory ActiveCallState.fromMap(Map<dynamic, dynamic> map) {
    final rec = map['recording'] as Map<dynamic, dynamic>?;
    return ActiveCallState(
      hasCall: map['hasCall'] == true,
      state: map['state']?.toString() ?? 'idle',
      number: map['number']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      direction: map['direction']?.toString() ?? 'outgoing',
      isMuted: map['isMuted'] == true,
      isSpeakerOn: map['isSpeakerOn'] == true,
      isOnHold: map['isOnHold'] == true,
      connectedAtMs: (map['connectedAtMs'] as num?)?.toInt() ?? 0,
      isRecording: rec?['isRecording'] == true,
      recordingAudioSource: rec?['audioSource']?.toString() ?? '',
      recordingStartedAtMs: (rec?['startedAtMs'] as num?)?.toInt() ?? 0,
      recordingFileName: rec?['fileName']?.toString() ?? '',
    );
  }

  String get displayName => name.trim().isNotEmpty ? name.trim() : (number.isNotEmpty ? number : 'Unknown');
}
