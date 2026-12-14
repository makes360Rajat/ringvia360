import 'package:flutter/material.dart';
import '../services/dialer_service.dart';
import '../theme/oneplus_theme.dart';
import 'cloud_telephony_screen.dart';

class SettingsScreen extends StatelessWidget {
  final DialerService service;

  const SettingsScreen({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: OnePlusColors.bgDark,
      appBar: AppBar(
        backgroundColor: OnePlusColors.bgDark,
        title: const Text(
          'Settings',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w400, color: OnePlusColors.textPrimary),
        ),
      ),
      body: AnimatedBuilder(
        animation: service,
        builder: (ctx, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
            children: [
              _sectionHeader('Call Assist'),
              _singleCard(
                icon: Icons.report_gmailerrorred_rounded,
                title: 'Caller ID and spam',
                onTap: () => _infoSnack(context, 'Local caller ID lookup enabled'),
              ),
              const SizedBox(height: 18),
              _sectionHeader('General'),
              _groupedCard([
                _item(Icons.accessibility_new_rounded, 'Accessibility',
                    () => _infoSnack(context, 'System accessibility settings apply')),
                _item(Icons.public_rounded, 'Assisted dialling',
                    () => _infoSnack(context, 'Automatic country code formatting ready')),
                _item(Icons.block_rounded, 'Blocked numbers',
                    () => _infoSnack(context, 'Manage blocked numbers in system settings')),
                _item(
                  Icons.cloud_done_outlined,
                  'Cloud Telephony (2-Way Recording)',
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CloudTelephonyScreen(cloudService: service.cloudTelephony),
                    ),
                  ),
                ),
                _item(Icons.perm_phone_msg_outlined, 'Calling accounts',
                    () => service.requestDefaultDialerOnly()),
                _item(
                  Icons.radio_button_checked_rounded,
                  'Call recording',
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CallRecordingSettingsScreen(service: service),
                    ),
                  ),
                ),
                _item(Icons.format_list_bulleted_rounded, 'Display options',
                    () => _infoSnack(context, 'Dark OnePlus 11R theme active')),
                _item(Icons.touch_app_outlined, 'Incoming call gesture',
                    () => _infoSnack(context, 'Tap Answer / Decline buttons on incoming calls')),
                _item(Icons.chat_bubble_outline_rounded, 'Quick responses',
                    () => _infoSnack(context, 'Quick SMS responses')),
                _item(Icons.volume_up_outlined, 'Sounds and vibration',
                    () => _infoSnack(context, 'Uses device ringtone & vibration settings')),
                _item(Icons.voicemail_rounded, 'Voicemail',
                    () => _infoSnack(context, 'Long-press 1 on Keypad to call voicemail')),
                _item(Icons.music_note_outlined, 'Contact ringtones',
                    () => _infoSnack(context, 'Uses per-contact ringtones from Contacts')),
                _item(Icons.badge_outlined, 'Calling card',
                    () => _infoSnack(context, 'Caller avatar shown during calls')),
              ]),
              const SizedBox(height: 18),
              _sectionHeader('Advanced'),
              _groupedCard([
                _item(Icons.campaign_outlined, 'Caller ID announcement',
                    () => _infoSnack(context, 'Recording announcement is disabled (silent)')),
                _item(Icons.screen_rotation_rounded, 'Flip to silence',
                    () => _infoSnack(context, 'Flip phone face-down to silence incoming ring')),
              ]),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Text(
        title,
        style: const TextStyle(
          color: OnePlusColors.sectionLabel,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _singleCard({required IconData icon, required String title, required VoidCallback onTap}) {
    return Container(
      decoration: BoxDecoration(
        color: OnePlusColors.surfaceDark,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        leading: Icon(icon, color: OnePlusColors.textPrimary, size: 22),
        title: Text(title, style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 15.5)),
        onTap: onTap,
      ),
    );
  }

  Widget _groupedCard(List<Widget> items) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 2),
            Container(
              color: OnePlusColors.surfaceDark,
              child: items[i],
            ),
          ],
        ],
      ),
    );
  }

  Widget _item(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: OnePlusColors.textPrimary, size: 22),
      title: Text(title, style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 15.5)),
      onTap: onTap,
    );
  }

  void _infoSnack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }
}

class CallRecordingSettingsScreen extends StatelessWidget {
  final DialerService service;

  const CallRecordingSettingsScreen({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: OnePlusColors.bgDark,
      appBar: AppBar(
        backgroundColor: OnePlusColors.bgDark,
        title: const Text(
          'Call recording',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w400, color: OnePlusColors.textPrimary),
        ),
      ),
      body: AnimatedBuilder(
        animation: service,
        builder: (ctx, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 32),
            children: [
              // Toggle controls card
              Container(
                decoration: BoxDecoration(
                  color: OnePlusColors.surfaceDark,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text(
                        'Always record calls',
                        style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 15.5),
                      ),
                      subtitle: const Text(
                        'Automatically record calls without any announcement',
                        style: TextStyle(color: OnePlusColors.textSecondary, fontSize: 12.5),
                      ),
                      value: service.autoRecord,
                      activeThumbColor: OnePlusColors.callGreen,
                      onChanged: (v) => service.setAutoRecord(v),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      title: const Text(
                        'Show recording indicator',
                        style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 15.5),
                      ),
                      subtitle: Text(
                        service.showRecordingIndicator
                            ? 'Recording badge shown on call screen & notification'
                            : 'In-app recording badge & notification label hidden',
                        style: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 12.5),
                      ),
                      value: service.showRecordingIndicator,
                      activeThumbColor: OnePlusColors.callGreen,
                      onChanged: (v) => service.setShowRecordingIndicator(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Storage folder info
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: OnePlusColors.surfaceDark,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.folder_shared_rounded, color: OnePlusColors.callGreen, size: 22),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Shared Internal Media Storage',
                            style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Music/Recordings/Call Recordings/ (accessible to CallVia360, Files & Share sheet)',
                            style: TextStyle(color: OnePlusColors.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: OnePlusColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Privacy note: Hiding the recording indicator hides the in-app badge and notification text. '
                  'Android 12-15 still shows its system green microphone privacy dot in the status bar while any app uses the mic.',
                  style: TextStyle(color: OnePlusColors.textSecondary, fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Saved Recordings',
                    style: TextStyle(color: OnePlusColors.sectionLabel, fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  TextButton.icon(
                    onPressed: () => service.refreshRecordings(),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              if (service.recordings.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: OnePlusColors.surfaceDark,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Center(
                    child: Text(
                      'No recordings saved yet.',
                      style: TextStyle(color: OnePlusColors.textSecondary),
                    ),
                  ),
                )
              else
                ...service.recordings.map((rec) {
                  final isCurrent = service.playingPath == rec.filePath;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isCurrent ? OnePlusColors.callGreen : OnePlusColors.surfaceElevated,
                        child: Icon(
                          isCurrent && service.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: Colors.white,
                        ),
                      ),
                      title: Text(
                        rec.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        rec.formattedSize,
                        style: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.share_rounded, color: OnePlusColors.accentBlue, size: 20),
                            onPressed: () => service.shareRecording(rec.filePath),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: OnePlusColors.textMuted, size: 20),
                            onPressed: () => service.deleteRecording(rec.filePath),
                          ),
                        ],
                      ),
                      onTap: () => service.togglePlayRecording(rec),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
