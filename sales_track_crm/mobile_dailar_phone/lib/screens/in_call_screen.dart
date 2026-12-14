import 'dart:async';
import 'package:flutter/material.dart';
import '../services/dialer_service.dart';
import '../theme/oneplus_theme.dart';

class InCallScreen extends StatefulWidget {
  final DialerService service;

  const InCallScreen({super.key, required this.service});

  @override
  State<InCallScreen> createState() => _InCallScreenState();
}

class _InCallScreenState extends State<InCallScreen> {
  Timer? _tick;
  bool _showKeypad = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _formatElapsed(int startMs) {
    if (startMs <= 0) return '00:00';
    final sec = ((DateTime.now().millisecondsSinceEpoch - startMs) / 1000).floor().clamp(0, 86400);
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    final h = sec >= 3600 ? '${sec ~/ 3600}:' : '';
    return '$h$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.service.activeCall;
    final showRecIndicator = call.isRecording && widget.service.showRecordingIndicator;
    final isRinging = call.state == 'ringing';
    final isHolding = call.state == 'holding' || call.isOnHold;
    final avatarColor = OnePlusColors.avatarColorFor(call.displayName);

    String statusLabel;
    switch (call.state) {
      case 'ringing':
        statusLabel = 'Incoming call';
        break;
      case 'dialing':
      case 'connecting':
        statusLabel = 'Calling...';
        break;
      case 'holding':
        statusLabel = 'On hold';
        break;
      case 'active':
        statusLabel = _formatElapsed(call.connectedAtMs);
        break;
      case 'disconnected':
      case 'disconnecting':
        statusLabel = 'Call ended';
        break;
      default:
        statusLabel = call.state;
    }

    return Scaffold(
      backgroundColor: OnePlusColors.bgDark,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF151922),
              Color(0xFF0C0D10),
              Color(0xFF08090C),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                // Top recording indicator pill (controlled by Settings -> Call recording -> Show recording indicator)
                if (showRecIndicator)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: OnePlusColors.onePlusRed.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: OnePlusColors.onePlusRed.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: OnePlusColors.onePlusRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Recording ${_formatElapsed(call.recordingStartedAtMs)} • No announcement',
                          style: const TextStyle(
                            color: Color(0xFFFF6B81),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 30),

                const Spacer(flex: 1),

                // Caller Avatar
                Container(
                  width: 108,
                  height: 108,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: avatarColor.withValues(alpha: 0.18),
                    border: Border.all(color: avatarColor.withValues(alpha: 0.6), width: 2),
                  ),
                  child: Center(
                    child: Text(
                      call.displayName.isNotEmpty ? call.displayName[0].toUpperCase() : '#',
                      style: TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w600,
                        color: avatarColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // Caller Name & Number
                Text(
                  call.displayName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: OnePlusColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                if (call.name.isNotEmpty && call.number.isNotEmpty)
                  Text(
                    call.number,
                    style: const TextStyle(
                      fontSize: 16,
                      color: OnePlusColors.textSecondary,
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isHolding ? OnePlusColors.accentAmber : OnePlusColors.callGreen,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),

                const Spacer(flex: 2),

                // Optional in-call DTMF keypad
                if (_showKeypad && !isRinging) ...[
                  _buildInCallKeypad(),
                  const SizedBox(height: 16),
                ] else if (!isRinging) ...[
                  // OnePlus 11R 2x3 action buttons
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
                    decoration: BoxDecoration(
                      color: OnePlusColors.surfaceDark.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: OnePlusColors.borderDark, width: 0.8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _InCallActionButton(
                              icon: call.isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                              label: 'Mute',
                              active: call.isMuted,
                              onTap: () => widget.service.toggleMute(),
                            ),
                            _InCallActionButton(
                              icon: Icons.dialpad_rounded,
                              label: 'Keypad',
                              active: _showKeypad,
                              onTap: () => setState(() => _showKeypad = !_showKeypad),
                            ),
                            _InCallActionButton(
                              icon: call.isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
                              label: 'Speaker',
                              active: call.isSpeakerOn,
                              onTap: () => widget.service.toggleSpeaker(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _InCallActionButton(
                              icon: isHolding ? Icons.play_arrow_rounded : Icons.pause_rounded,
                              label: isHolding ? 'Resume' : 'Hold',
                              active: isHolding,
                              onTap: () => widget.service.toggleHold(),
                            ),
                            _InCallActionButton(
                              icon: showRecIndicator ? Icons.stop_circle_rounded : Icons.fiber_manual_record_rounded,
                              label: showRecIndicator ? 'Stop Rec' : 'Record',
                              active: showRecIndicator,
                              activeColor: OnePlusColors.onePlusRed,
                              onTap: () => widget.service.toggleRecording(),
                            ),
                            _InCallActionButton(
                              icon: Icons.folder_shared_rounded,
                              label: 'Media',
                              active: false,
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Saved to Music/Recordings/Call Recordings (shared)'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                ],

                // Bottom Answer / Decline or End Call controls
                if (isRinging)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _RoundCallButton(
                        icon: Icons.call_end_rounded,
                        color: OnePlusColors.onePlusRed,
                        label: 'Decline',
                        onTap: () => widget.service.declineOrHangUp(),
                      ),
                      _RoundCallButton(
                        icon: Icons.call_rounded,
                        color: OnePlusColors.callGreen,
                        label: 'Answer',
                        onTap: () => widget.service.answerCall(),
                      ),
                    ],
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_showKeypad) ...[
                        IconButton(
                          icon: const Icon(Icons.keyboard_hide_rounded, color: OnePlusColors.textSecondary, size: 28),
                          onPressed: () => setState(() => _showKeypad = false),
                        ),
                        const SizedBox(width: 24),
                      ],
                      GestureDetector(
                        onTap: () => widget.service.declineOrHangUp(),
                        child: Container(
                          width: 78,
                          height: 78,
                          decoration: const BoxDecoration(
                            color: OnePlusColors.onePlusRed,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 34),
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 16),
                if (widget.service.lastRecordingMessage.isNotEmpty)
                  Text(
                    widget.service.lastRecordingMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11, color: OnePlusColors.textMuted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInCallKeypad() {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['*', '0', '#'],
    ];
    return Column(
      children: keys
          .map(
            (row) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: row
                    .map(
                      (k) => InkWell(
                        borderRadius: BorderRadius.circular(36),
                        onTap: () {
                          widget.service.playDtmf(k);
                          Future.delayed(const Duration(milliseconds: 180), widget.service.stopDtmf);
                        },
                        child: Container(
                          width: 68,
                          height: 54,
                          decoration: BoxDecoration(
                            color: OnePlusColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            k,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: OnePlusColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _InCallActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color? activeColor;
  final VoidCallback onTap;

  const _InCallActionButton({
    required this.icon,
    required this.label,
    required this.active,
    this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? (activeColor ?? OnePlusColors.textPrimary)
        : OnePlusColors.surfaceElevated;
    final fg = active
        ? (activeColor != null ? Colors.white : OnePlusColors.bgDark)
        : OnePlusColors.textPrimary;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 78,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: fg, size: 26),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: active ? (activeColor ?? OnePlusColors.textPrimary) : OnePlusColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundCallButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _RoundCallButton({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 32),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
