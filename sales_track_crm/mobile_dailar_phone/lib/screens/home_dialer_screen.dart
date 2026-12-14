import 'package:flutter/material.dart';
import '../models/dialer_models.dart';
import '../services/dialer_service.dart';
import '../theme/oneplus_theme.dart';
import 'cloud_telephony_screen.dart';
import 'settings_screen.dart';

class HomeDialerScreen extends StatefulWidget {
  final DialerService service;

  const HomeDialerScreen({super.key, required this.service});

  @override
  State<HomeDialerScreen> createState() => _HomeDialerScreenState();
}

class _HomeDialerScreenState extends State<HomeDialerScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  int _tabIndex = 0; // 0: Home, 1: Contacts, 2: Keypad (matches reference screenshot!)
  String _searchQuery = '';
  String _homeFilter = 'All'; // All, Missed, Contacts, Non-spam, Recordings
  bool _favoritesExpanded = true;
  String _dialNumber = '';

  static const List<String> _filterChips = ['All', 'Missed', 'Contacts', 'Non-spam', 'Recordings'];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: OnePlusColors.bgDark,
      drawer: _buildNavigationDrawer(context, s),
      body: SafeArea(
        child: Column(
          children: [
            if (_tabIndex != 2) _buildSearchBar(),
            if (!s.isDefaultDialer && _tabIndex != 2) _buildDefaultDialerBanner(s),
            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: [
                  _buildHomeTab(s),
                  _buildContactsTab(s),
                  _buildKeypadTab(s),
                ],
              ),
            ),
            if (s.playingPath.isNotEmpty) _buildMiniPlayer(s),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ---------------------------------------------------------------------------
  // LEFT NAVIGATION DRAWER (matches Screenshot 1)
  // ---------------------------------------------------------------------------
  Widget _buildNavigationDrawer(BuildContext context, DialerService s) {
    return Drawer(
      backgroundColor: OnePlusColors.drawerBg,
      width: MediaQuery.of(context).size.width * 0.82,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 18, 22, 20),
              child: Text(
                'Phone',
                style: TextStyle(
                  color: OnePlusColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined, color: OnePlusColors.textPrimary),
              title: const Text('Settings', style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 16)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(service: s)));
              },
            ),
            ListTile(
              leading: const Icon(Icons.cloud_outlined, color: OnePlusColors.callGreen),
              title: const Text('Cloud Telephony (VoIP)', style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 16)),
              subtitle: const Text('2-way call recording', style: TextStyle(color: OnePlusColors.textSecondary, fontSize: 12)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CloudTelephonyScreen(cloudService: s.cloudTelephony),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.radio_button_checked_rounded, color: OnePlusColors.textPrimary),
              title: const Text('Call recordings', style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 16)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => CallRecordingSettingsScreen(service: s)));
              },
            ),
            ListTile(
              leading: const Icon(Icons.history_toggle_off_rounded, color: OnePlusColors.textPrimary),
              title: const Text('Clear call history', style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 16)),
              onTap: () async {
                Navigator.pop(context);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: OnePlusColors.surfaceElevated,
                    title: const Text('Clear call history?'),
                    content: const Text('This removes all recent call logs from your device.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Clear', style: TextStyle(color: OnePlusColors.onePlusRed)),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await s.clearCallHistory();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.help_outline_rounded, color: OnePlusColors.textPrimary),
              title: const Text('Help and feedback', style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 16)),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Phone 11R • Recordings saved to Music/Recordings/Call Recordings/'),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOP PILL SEARCH BAR (matches Screenshot 4)
  // ---------------------------------------------------------------------------
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: OnePlusColors.surfaceElevated,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.menu_rounded, color: OnePlusColors.textPrimary, size: 24),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 16),
                decoration: const InputDecoration(
                  hintText: 'Search contacts',
                  hintStyle: TextStyle(color: OnePlusColors.textSecondary, fontSize: 16, fontWeight: FontWeight.w400),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close_rounded, color: OnePlusColors.textSecondary, size: 20),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            else
              IconButton(
                icon: const Icon(Icons.mic_none_rounded, color: OnePlusColors.textPrimary, size: 24),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => CallRecordingSettingsScreen(service: widget.service)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultDialerBanner(DialerService s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: OnePlusColors.navPillActive.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.phone_in_talk_rounded, color: OnePlusColors.accentBlue, size: 19),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Set as default Phone app & grant permissions',
                style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 12.5),
              ),
            ),
            TextButton(
              onPressed: () => s.requestPermissionsAndRole(),
              style: TextButton.styleFrom(
                backgroundColor: OnePlusColors.accentBlue,
                foregroundColor: OnePlusColors.bgDark,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Set Up', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // HOME TAB (Favourites + Filter Chips + Grouped Recents — matches Screenshot 4)
  // ---------------------------------------------------------------------------
  Widget _buildHomeTab(DialerService s) {
    return RefreshIndicator(
      onRefresh: s.refreshAllData,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Filter chips row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Row(
              children: _filterChips.map((chip) {
                final selected = _homeFilter == chip;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _homeFilter = chip),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? OnePlusColors.navPillActive : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected ? Colors.transparent : OnePlusColors.borderDark,
                        ),
                      ),
                      child: Text(
                        chip,
                        style: TextStyle(
                          color: selected ? OnePlusColors.textPrimary : OnePlusColors.textSecondary,
                          fontSize: 13.5,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          if (_homeFilter == 'Recordings')
            ..._buildRecordingsSection(s)
          else ...[
            // Collapsible Favourites row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: GestureDetector(
                onTap: () => setState(() => _favoritesExpanded = !_favoritesExpanded),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Favourites',
                      style: TextStyle(
                        color: OnePlusColors.sectionLabel,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _favoritesExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      color: OnePlusColors.sectionLabel,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
            if (_favoritesExpanded) _buildFavoritesRow(s),

            // Grouped Call Logs (Today / Yesterday / Older)
            ..._buildGroupedRecents(s),
          ],
        ],
      ),
    );
  }

  Widget _buildFavoritesRow(DialerService s) {
    final favs = s.favorites.take(8).toList();
    return SizedBox(
      height: 108,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        children: [
          ...favs.map((c) {
            final color = OnePlusColors.avatarColorFor(c.name);
            return GestureDetector(
              onTap: () => s.placeCall(c.number),
              child: Container(
                width: 76,
                margin: const EdgeInsets.only(right: 10),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 29,
                      backgroundColor: color,
                      child: Text(
                        c.name.isNotEmpty ? c.name[0].toUpperCase() : '#',
                        style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w400),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            );
          }),
          GestureDetector(
            onTap: () => setState(() => _tabIndex = 1),
            child: const SizedBox(
              width: 72,
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 29,
                    backgroundColor: OnePlusColors.surfaceElevated,
                    child: Icon(Icons.person_add_alt_1_outlined, color: OnePlusColors.textPrimary, size: 24),
                  ),
                  SizedBox(height: 6),
                  Text('Add', style: TextStyle(color: OnePlusColors.textPrimary, fontSize: 12)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGroupedRecents(DialerService s) {
    final filtered = s.callLogs.where((log) {
      if (_homeFilter == 'Missed' && log.type != 'missed' && log.type != 'rejected') return false;
      if (_homeFilter == 'Contacts' && log.name.trim().isEmpty) return false;
      if (_searchQuery.isEmpty) return true;
      return log.displayName.toLowerCase().contains(_searchQuery) ||
          log.number.toLowerCase().contains(_searchQuery);
    }).toList();

    if (filtered.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(36),
          child: Center(
            child: Text(
              s.permissions['callLog'] == true ? 'No recent calls' : 'Tap "Set Up" above to load call history',
              style: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 14),
            ),
          ),
        ),
      ];
    }

    final Map<String, List<CallLogEntry>> groups = {'Today': [], 'Yesterday': [], 'Older': []};
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    for (final log in filtered) {
      final dt = DateTime.fromMillisecondsSinceEpoch(log.timestamp);
      if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
        groups['Today']!.add(log);
      } else if (dt.year == yesterday.year && dt.month == yesterday.month && dt.day == yesterday.day) {
        groups['Yesterday']!.add(log);
      } else {
        groups['Older']!.add(log);
      }
    }

    final widgets = <Widget>[];
    for (final entry in groups.entries) {
      if (entry.value.isEmpty) continue;
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Text(
            entry.key,
            style: const TextStyle(color: OnePlusColors.sectionLabel, fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
      );
      final items = entry.value;
      for (int i = 0; i < items.length; i++) {
        final log = items[i];
        final isFirst = i == 0;
        final isLast = i == items.length - 1;
        final radius = BorderRadius.vertical(
          top: isFirst ? const Radius.circular(20) : const Radius.circular(4),
          bottom: isLast ? const Radius.circular(20) : const Radius.circular(4),
        );
        final color = OnePlusColors.avatarColorFor(log.displayName);
        final isMissed = log.type == 'missed' || log.type == 'rejected';
        IconData dirIcon;
        Color dirColor;
        if (log.type == 'incoming') {
          dirIcon = Icons.call_received_rounded;
          dirColor = OnePlusColors.textSecondary;
        } else if (log.type == 'outgoing') {
          dirIcon = Icons.call_made_rounded;
          dirColor = OnePlusColors.textSecondary;
        } else {
          dirIcon = Icons.call_missed_rounded;
          dirColor = const Color(0xFFE08B87);
        }

        widgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
            child: Material(
              color: OnePlusColors.surfaceDark,
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                onTap: () => s.placeCall(log.number),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      // Rounded square avatar matching screenshot 4
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          log.displayName.isNotEmpty ? log.displayName[0].toUpperCase() : '#',
                          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    log.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isMissed ? const Color(0xFFF2B8B5) : OnePlusColors.textPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(3),
                                    border: Border.all(color: OnePlusColors.textSecondary, width: 0.9),
                                  ),
                                  child: const Text(
                                    'HD',
                                    style: TextStyle(
                                      color: OnePlusColors.textSecondary,
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(dirIcon, size: 14, color: dirColor),
                                const SizedBox(width: 5),
                                Text(
                                  'Mobile • ${_formatShortTime(log.timestamp)}',
                                  style: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 13),
                                ),
                              ],
                            ),
                            const SizedBox(height: 1),
                            Text(
                              _resolveSimLabel(s, log.accountId),
                              style: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.call_outlined, color: OnePlusColors.textPrimary, size: 22),
                        onPressed: () => s.placeCall(log.number),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  List<Widget> _buildRecordingsSection(DialerService s) {
    final recs = s.recordings
        .where((r) => _searchQuery.isEmpty || r.fileName.toLowerCase().contains(_searchQuery))
        .toList();

    if (recs.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.all(36),
          child: Center(
            child: Text(
              'No recordings in Music/Recordings/Call Recordings/ yet',
              textAlign: TextAlign.center,
              style: TextStyle(color: OnePlusColors.textSecondary),
            ),
          ),
        ),
      ];
    }

    return recs.map((rec) {
      final isCurrent = s.playingPath == rec.filePath;
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isCurrent ? OnePlusColors.callGreen : OnePlusColors.surfaceElevated,
              child: Icon(
                isCurrent && s.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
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
              '${_formatShortTime(rec.lastModified)} • ${rec.formattedSize}',
              style: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.share_rounded, color: OnePlusColors.accentBlue, size: 20),
                  onPressed: () => s.shareRecording(rec.filePath),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: OnePlusColors.textMuted, size: 20),
                  onPressed: () => s.deleteRecording(rec.filePath),
                ),
              ],
            ),
            onTap: () => s.togglePlayRecording(rec),
          ),
        ),
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // CONTACTS TAB
  // ---------------------------------------------------------------------------
  Widget _buildContactsTab(DialerService s) {
    final filtered = s.contacts
        .where((c) =>
            _searchQuery.isEmpty ||
            c.name.toLowerCase().contains(_searchQuery) ||
            c.number.toLowerCase().contains(_searchQuery))
        .toList();

    if (filtered.isEmpty) {
      return Center(
        child: Text(
          s.permissions['contacts'] == true ? 'No contacts found' : 'Contacts permission needed',
          style: const TextStyle(color: OnePlusColors.textSecondary),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: s.refreshContacts,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        cacheExtent: 500,
        itemCount: filtered.length,
        itemBuilder: (ctx, i) {
          final c = filtered[i];
          final color = OnePlusColors.avatarColorFor(c.name);
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: color,
              child: Text(c.initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
            ),
            title: Text(c.name, style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 15.5)),
            subtitle: Text(c.number, style: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 12.5)),
            trailing: IconButton(
              icon: const Icon(Icons.call_outlined, color: OnePlusColors.textPrimary),
              onPressed: () => s.placeCall(c.number),
            ),
            onTap: () => s.placeCall(c.number),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // KEYPAD TAB (matches Screenshot 5 pixel-for-pixel!)
  // ---------------------------------------------------------------------------
  Widget _buildKeypadTab(DialerService s) {
    final digits = _dialNumber.replaceAll(RegExp(r'\D'), '');
    final suggested = digits.isEmpty
        ? s.contacts.take(4).toList()
        : s.contacts
            .where((c) => c.number.replaceAll(RegExp(r'\D'), '').contains(digits))
            .take(4)
            .toList();

    const keys = [
      [('1', 'voicemail'), ('2', 'ABC'), ('3', 'DEF')],
      [('4', 'GHI'), ('5', 'JKL'), ('6', 'MNO')],
      [('7', 'PQRS'), ('8', 'TUV'), ('9', 'WXYZ')],
      [('*', ''), ('0', '+'), ('#', '')],
    ];

    return Column(
      children: [
        // Suggested contacts top section
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(6, 4, 6, 8),
                child: Text(
                  'Suggested',
                  style: TextStyle(color: OnePlusColors.sectionLabel, fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ),
              ...suggested.asMap().entries.map((entry) {
                final i = entry.key;
                final c = entry.value;
                final color = OnePlusColors.avatarColorFor(c.name);
                final radius = BorderRadius.vertical(
                  top: i == 0 ? const Radius.circular(20) : const Radius.circular(4),
                  bottom: i == suggested.length - 1 ? const Radius.circular(20) : const Radius.circular(4),
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Material(
                    color: OnePlusColors.surfaceDark,
                    borderRadius: radius,
                    child: InkWell(
                      borderRadius: radius,
                      onTap: () => s.placeCall(c.number),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                c.initials,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OnePlusColors.textPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    'Mobile · ${c.number}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: OnePlusColors.textSecondary, fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.call_outlined, color: OnePlusColors.textPrimary, size: 22),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),

        // Bottom Keypad Surface
        Container(
          decoration: const BoxDecoration(
            color: OnePlusColors.surfaceDark,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // SIM pill selector dropdown
              GestureDetector(
                onTap: () {
                  if (s.sims.length > 1) {
                    s.selectSim((s.selectedSimIndex + 1) % s.sims.length);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: OnePlusColors.borderDark),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F9D8B),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          '${s.selectedSimIndex + 1}',
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        s.sims.isNotEmpty
                            ? s.sims[s.selectedSimIndex.clamp(0, s.sims.length - 1)].label
                            : 'SIM${s.selectedSimIndex + 1}',
                        style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 13.5),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_drop_down_rounded, color: OnePlusColors.textSecondary, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Dialed number row + backspace
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    const SizedBox(width: 48),
                    Expanded(
                      child: Text(
                        _dialNumber,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w400,
                          color: OnePlusColors.textPrimary,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: GestureDetector(
                        onLongPress: () => setState(() => _dialNumber = ''),
                        child: IconButton(
                          icon: const Icon(Icons.backspace_outlined, color: OnePlusColors.textSecondary, size: 22),
                          onPressed: _dialNumber.isEmpty
                              ? null
                              : () => setState(() => _dialNumber = _dialNumber.substring(0, _dialNumber.length - 1)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Rounded pill digit buttons
              ...keys.map(
                (row) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: row
                        .map(
                          (k) => Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              child: Material(
                                color: OnePlusColors.bgDark,
                                borderRadius: BorderRadius.circular(32),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(32),
                                  onTap: () => setState(() => _dialNumber += k.$1),
                                  onLongPress: k.$1 == '0' ? () => setState(() => _dialNumber += '+') : null,
                                  child: SizedBox(
                                    height: 60,
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          k.$1,
                                          style: const TextStyle(
                                            fontSize: 27,
                                            fontWeight: FontWeight.w400,
                                            color: OnePlusColors.textPrimary,
                                          ),
                                        ),
                                        if (k.$2 == 'voicemail')
                                          const Icon(Icons.voicemail_rounded,
                                              size: 13, color: OnePlusColors.textSecondary)
                                        else if (k.$2.isNotEmpty)
                                          Text(
                                            k.$2,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w500,
                                              color: OnePlusColors.textSecondary,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Green pill Call button (matches Screenshot 5!)
              GestureDetector(
                onTap: () async {
                  final target = _dialNumber.trim();
                  if (target.isEmpty) return;
                  await s.placeCall(target);
                  if (s.cloudTelephony.config.enabled && mounted && s.lastRecordingMessage.isNotEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(s.lastRecordingMessage),
                        duration: const Duration(seconds: 4),
                      ),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  decoration: BoxDecoration(
                    color: OnePlusColors.callGreen,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.call_rounded, color: OnePlusColors.callGreenText, size: 22),
                      SizedBox(width: 10),
                      Text(
                        'Call',
                        style: TextStyle(
                          color: OnePlusColors.callGreenText,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3-TAB BOTTOM NAV BAR (Home | Contacts | Keypad — matches Screenshots 4 & 5)
  // ---------------------------------------------------------------------------
  Widget _buildBottomNav() {
    return NavigationBar(
      backgroundColor: OnePlusColors.surfaceDark,
      indicatorColor: OnePlusColors.navPillActive,
      selectedIndex: _tabIndex,
      onDestinationSelected: (i) => setState(() => _tabIndex = i),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined, color: OnePlusColors.textSecondary),
          selectedIcon: Icon(Icons.home_rounded, color: OnePlusColors.textPrimary),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.people_outline_rounded, color: OnePlusColors.textSecondary),
          selectedIcon: Icon(Icons.people_rounded, color: OnePlusColors.textPrimary),
          label: 'Contacts',
        ),
        NavigationDestination(
          icon: Icon(Icons.dialpad_rounded, color: OnePlusColors.textSecondary),
          selectedIcon: Icon(Icons.dialpad_rounded, color: OnePlusColors.textPrimary),
          label: 'Keypad',
        ),
      ],
    );
  }

  Widget _buildMiniPlayer(DialerService s) {
    final maxMs = s.playbackDurationMs > 0 ? s.playbackDurationMs.toDouble() : 1.0;
    final posMs = s.playbackPositionMs.toDouble().clamp(0.0, maxMs);
    final name = s.playingPath.split('/').last;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: OnePlusColors.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(
              s.isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
              color: OnePlusColors.callGreen,
              size: 32,
            ),
            onPressed: () {
              final rec = s.recordings.where((r) => r.filePath == s.playingPath).firstOrNull;
              if (rec != null) s.togglePlayRecording(rec);
            },
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: OnePlusColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 2.5,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                  ),
                  child: Slider(
                    value: posMs,
                    max: maxMs,
                    activeColor: OnePlusColors.callGreen,
                    inactiveColor: OnePlusColors.borderDark,
                    onChanged: (v) => s.seekPlayback(v.toInt()),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded, color: OnePlusColors.accentBlue, size: 20),
            onPressed: () => s.shareRecording(s.playingPath),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: OnePlusColors.textSecondary, size: 20),
            onPressed: () => s.stopPlayback(),
          ),
        ],
      ),
    );
  }

  String _resolveSimLabel(DialerService s, String accountId) {
    if (s.sims.isNotEmpty) {
      if (accountId.isNotEmpty) {
        final idx = s.sims.indexWhere((sim) => sim.id == accountId);
        if (idx >= 0) return 'SIM${idx + 1}';
      }
      return 'SIM1';
    }
    return 'SIM1';
  }

  String _formatShortTime(int timestampMs) {
    if (timestampMs <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final day = days[(dt.weekday - 1).clamp(0, 6)];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$day, $hh:$mm';
  }
}
