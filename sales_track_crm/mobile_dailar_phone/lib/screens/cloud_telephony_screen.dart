import 'package:flutter/material.dart';
import '../services/cloud_telephony_service.dart';
import '../theme/oneplus_theme.dart';

class CloudTelephonyScreen extends StatefulWidget {
  final CloudTelephonyService cloudService;

  const CloudTelephonyScreen({super.key, required this.cloudService});

  @override
  State<CloudTelephonyScreen> createState() => _CloudTelephonyScreenState();
}

class _CloudTelephonyScreenState extends State<CloudTelephonyScreen> {
  late bool _enabled;
  late String _provider;
  late TextEditingController _sidCtrl;
  late TextEditingController _keyCtrl;
  late TextEditingController _tokenCtrl;
  late TextEditingController _callerIdCtrl;
  late TextEditingController _agentCtrl;
  late TextEditingController _customUrlCtrl;

  static const _providers = [
    ('exotel', 'Exotel'),
    ('twilio', 'Twilio'),
    ('plivo', 'Plivo'),
    ('custom', 'Custom API'),
  ];

  @override
  void initState() {
    super.initState();
    final cfg = widget.cloudService.config;
    _enabled = cfg.enabled;
    _provider = cfg.provider;
    _sidCtrl = TextEditingController(text: cfg.accountSid);
    _keyCtrl = TextEditingController(text: cfg.apiKey);
    _tokenCtrl = TextEditingController(text: cfg.apiToken);
    _callerIdCtrl = TextEditingController(text: cfg.callerId);
    _agentCtrl = TextEditingController(text: cfg.agentNumber);
    _customUrlCtrl = TextEditingController(text: cfg.customUrl);
  }

  @override
  void dispose() {
    _sidCtrl.dispose();
    _keyCtrl.dispose();
    _tokenCtrl.dispose();
    _callerIdCtrl.dispose();
    _agentCtrl.dispose();
    _customUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cfg = CloudCallConfig(
      enabled: _enabled,
      provider: _provider,
      accountSid: _sidCtrl.text,
      apiKey: _keyCtrl.text,
      apiToken: _tokenCtrl.text,
      callerId: _callerIdCtrl.text,
      agentNumber: _agentCtrl.text,
      customUrl: _customUrlCtrl.text,
    );
    await widget.cloudService.saveConfig(cfg);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cfg.enabled
                ? 'Cloud Telephony enabled (${cfg.provider.toUpperCase()}) — 2-way recording ON'
                : 'Cloud Telephony settings saved (currently OFF)',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCustom = _provider == 'custom';

    return Scaffold(
      backgroundColor: OnePlusColors.bgDark,
      appBar: AppBar(
        backgroundColor: OnePlusColors.bgDark,
        title: const Text(
          'Cloud Telephony (VoIP)',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: OnePlusColors.textPrimary),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: OnePlusColors.callGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: OnePlusColors.callGreen.withValues(alpha: 0.35)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_rounded, color: OnePlusColors.callGreen, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Records BOTH voices crystal-clear (dual channel) on your cloud provider — '
                    'zero Android OS silence, zero root required, works on OnePlus 11R & Samsung.',
                    style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 12.5, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Enable switch
          Container(
            decoration: BoxDecoration(
              color: OnePlusColors.surfaceDark,
              borderRadius: BorderRadius.circular(20),
            ),
            child: SwitchListTile(
              title: const Text(
                'Use Cloud Telephony for calls',
                style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w500),
              ),
              subtitle: const Text(
                'Route outgoing calls through your provider with 2-way recording',
                style: TextStyle(color: OnePlusColors.textSecondary, fontSize: 12),
              ),
              value: _enabled,
              activeThumbColor: OnePlusColors.callGreen,
              onChanged: (v) => setState(() => _enabled = v),
            ),
          ),
          const SizedBox(height: 18),

          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Provider',
              style: TextStyle(color: OnePlusColors.sectionLabel, fontSize: 13.5, fontWeight: FontWeight.w500),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _providers.map((p) {
              final selected = _provider == p.$1;
              return ChoiceChip(
                label: Text(p.$2),
                selected: selected,
                selectedColor: OnePlusColors.navPillActive,
                backgroundColor: OnePlusColors.surfaceDark,
                labelStyle: TextStyle(
                  color: selected ? OnePlusColors.textPrimary : OnePlusColors.textSecondary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
                onSelected: (_) => setState(() => _provider = p.$1),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),

          // Credentials card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: OnePlusColors.surfaceDark,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                _field(_agentCtrl, 'Your Phone Number (Agent)', '+91XXXXXXXXXX', TextInputType.phone),
                const SizedBox(height: 12),
                _field(_callerIdCtrl, 'Virtual Number / Caller ID', '+91XXXXXXXXXX', TextInputType.phone),
                if (!isCustom) ...[
                  const SizedBox(height: 12),
                  _field(
                    _sidCtrl,
                    _provider == 'plivo' ? 'Auth ID' : 'Account SID',
                    'e.g. ACxxxx...',
                    TextInputType.text,
                  ),
                  if (_provider == 'exotel') ...[
                    const SizedBox(height: 12),
                    _field(_keyCtrl, 'API Key (optional for legacy)', 'API Key', TextInputType.text),
                  ],
                  const SizedBox(height: 12),
                  _field(_tokenCtrl, 'API / Auth Token', 'Secret token', TextInputType.text, obscure: true),
                ],
                if (isCustom || _provider == 'plivo') ...[
                  const SizedBox(height: 12),
                  _field(
                    _customUrlCtrl,
                    isCustom ? 'Click-to-Call Webhook URL' : 'Plivo Answer XML URL',
                    'https://crm.make360.in/api/voip/call',
                    TextInputType.url,
                  ),
                ],
                if (isCustom) ...[
                  const SizedBox(height: 12),
                  _field(_tokenCtrl, 'Bearer Token (optional)', 'Optional API secret', TextInputType.text, obscure: true),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: OnePlusColors.callGreen,
                foregroundColor: OnePlusColors.callGreenText,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
              ),
              icon: const Icon(Icons.save_rounded),
              label: const Text(
                'Save Cloud Telephony Settings',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label,
    String hint,
    TextInputType type, {
    bool obscure = false,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      obscureText: obscure,
      style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 14.5),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 13),
        hintStyle: const TextStyle(color: OnePlusColors.textMuted, fontSize: 13),
        filled: true,
        fillColor: OnePlusColors.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}
