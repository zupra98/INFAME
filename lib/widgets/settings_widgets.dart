part of '../main.dart';

extension _SettingsWidgetsExtension on _MainScreenState {
  void _openSettingsSheetFromPart() {
    final colors = _safeColors(_currentDynamicColors);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.70),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            _settingsSheetSetState = setSheetState;
            final accent = _appAccent;
            final accountName = (_user?.displayName ?? '').trim();
            final accountEmail = (_user?.email ?? '').trim();
            final driveAccountLabel = accountName.isNotEmpty
                ? accountName
                : (accountEmail.isNotEmpty ? accountEmail : 'Not connected');
            final driveFolderLabel =
                _exploreFolder?.name?.trim().isNotEmpty == true
                    ? _exploreFolder!.name!.trim()
                    : (_albums.isNotEmpty
                        ? (_albums.first['name'] ?? 'Not selected')
                        : 'Not selected');
            final driveStatusLabel = _loadingExplore
                ? 'Loading folders...'
                : (_driveExplorerLoadError?.trim().isNotEmpty == true
                    ? 'Error loading folders'
                    : '${_exploreItems.length} items loaded');
            final progress = _metadataTotal > 0
                ? (_metadataDone / _metadataTotal).clamp(0.0, 1.0)
                : null;
            final performanceOn = _glassMode == glassModePerformance;

            void closeSheet() => Navigator.pop(sheetContext);

            void runAfterClose(VoidCallback action) {
              closeSheet();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) action();
              });
            }

            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),
              child: Container(
                height: MediaQuery.of(sheetContext).size.height * 0.90,
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: _isDarkMode
                          ? _appAccent.withOpacity(0.26)
                          : _appAccent.withOpacity(0.14),
                    ),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: _isDarkMode
                        ? [
                            colors[0].withOpacity(0.22),
                            _bg.withOpacity(0.98),
                            Colors.black,
                          ]
                        : [
                            _lightGlassBase.withOpacity(0.92),
                            _lightBg.withOpacity(0.98),
                            _lightBg,
                          ],
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: closeSheet,
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 32,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Settings',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: _isDarkMode ? _textPri : _lightText,
                              ),
                            ),
                            const Spacer(),
                            const SizedBox(width: 44),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                          children: [
                            Text(
                              'Everything grouped by what it touches. '
                              'Start with Account, then Library.',
                              style: GoogleFonts.inter(
                                color: _isDarkMode ? _textSub : _lightSubtext,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // ── Account & source ──────────────────────────────
                            _SettingsGroup(
                              title: 'Account & source',
                              icon: Icons.account_circle_rounded,
                              accent: accent,
                              isDarkMode: _isDarkMode,
                              subtitle: driveAccountLabel,
                              initiallyOpen: true,
                              children: [
                                _SettingsInfoCard(
                                  icon: Icons.cloud_rounded,
                                  title: driveAccountLabel,
                                  subtitle:
                                      'Folder: $driveFolderLabel • $driveStatusLabel',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                ),
                                _SettingsActionRow(
                                  icon: Icons.storage_rounded,
                                  title: 'Change Drive folder',
                                  subtitle:
                                      'Pick the folder Infame reads your albums from.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: () =>
                                      runAfterClose(_openDriveSourcePage),
                                ),
                                _SettingsActionRow(
                                  icon: Icons.refresh_rounded,
                                  title: 'Rescan library',
                                  subtitle: _exploreFolder == null
                                      ? 'Choose a Drive folder first.'
                                      : 'Read "$driveFolderLabel" into your library.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _exploreFolder == null || _isScanning
                                      ? null
                                      : () => _scanFolderToLibrary(
                                          _exploreFolder!),
                                ),
                              ],
                            ),

                            // ── Metadata & artwork ────────────────────────────
                            _SettingsGroup(
                              title: 'Metadata & artwork',
                              icon: Icons.image_search_rounded,
                              accent: accent,
                              isDarkMode: _isDarkMode,
                              subtitle: _metadataStatusLabel(),
                              initiallyOpen: true,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(2, 2, 2, 4),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _metadataStatusLabel(),
                                        style: GoogleFonts.inter(
                                          color:
                                              _metadataPhase == 'Failed'
                                                  ? Colors.redAccent
                                                  : _isDarkMode
                                                      ? _textPri
                                                      : _lightText,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          height: 1.35,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(10),
                                        child: LinearProgressIndicator(
                                          value: progress,
                                          minHeight: 5,
                                          backgroundColor: _isDarkMode
                                              ? Colors.white.withOpacity(0.14)
                                              : Colors.black.withOpacity(0.08),
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                  accent),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          _MetadataStat(
                                              label: 'Fast',
                                              value: _metadataFast),
                                          _MetadataStat(
                                              label: 'Deep',
                                              value: _metadataDeep,
                                              isDarkMode: _isDarkMode),
                                          _MetadataStat(
                                              label: 'Failed',
                                              value: _metadataFailed,
                                              isDarkMode: _isDarkMode),
                                        ],
                                      ),
                                      if (_metadataRate.isNotEmpty ||
                                          _metadataCollectMs > 0)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 8),
                                          child: Text(
                                            [
                                              if (_metadataRate.isNotEmpty)
                                                '$_metadataRate tracks/min',
                                              if (_metadataCoverMs > 0)
                                                'covers $_metadataCoverMs ms/album',
                                              if (_metadataListingsCached > 0 ||
                                                  _metadataListingsFetched > 0)
                                                '$_metadataListingsCached cached / $_metadataListingsFetched fetched',
                                              if (_metadataCollectMs > 0)
                                                'collect $_metadataCollectMs ms',
                                            ].join(' • '),
                                            style: GoogleFonts.inter(
                                              color: _isDarkMode
                                                  ? _textSub
                                                  : _lightText.withValues(
                                                      alpha: 0.75),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                _SettingsPrimaryButton(
                                  label: _loadingMetadata
                                      ? 'Cancel metadata scan'
                                      : 'Scan whole library',
                                  icon: _loadingMetadata
                                      ? Icons.stop_rounded
                                      : Icons.sync_rounded,
                                  accent: accent,
                                  destructive: _loadingMetadata,
                                  isDarkMode: _isDarkMode,
                                  onTap: () {
                                    if (_loadingMetadata) {
                                      _cancelForegroundMetadataScan();
                                    } else {
                                      _startForegroundLibraryMetadataScan();
                                    }
                                    setSheetState(() {});
                                  },
                                ),
                                _SettingsActionRow(
                                  icon: Icons.album_rounded,
                                  title: 'Find covers for all albums',
                                  subtitle:
                                      'Embedded art first, then an online lookup for albums still blank.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _findCoversForAllAlbums,
                                ),
                                _SettingsActionRow(
                                  icon: Icons.tag_rounded,
                                  title: 'Clear metadata cache',
                                  subtitle:
                                      'Forces titles, artists and albums to be read again.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _clearMetadataCacheSafely,
                                ),
                                _SettingsActionRow(
                                  icon: Icons.image_not_supported_rounded,
                                  title: 'Clear cached covers',
                                  subtitle:
                                      'Removes cover files written by metadata scans.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _clearCoverCacheSafely,
                                ),
                              ],
                            ),

                            // ── Local files ───────────────────────────────────
                            _SettingsGroup(
                              title: 'Local files',
                              icon: Icons.folder_open_rounded,
                              accent: accent,
                              isDarkMode: _isDarkMode,
                              subtitle: _selectedLocalFolders.isEmpty
                                  ? 'No local folders added'
                                  : '${_selectedLocalFolders.length} folder${_selectedLocalFolders.length == 1 ? '' : 's'} added',
                              children: [
                                _SettingsActionRow(
                                  icon: Icons.audio_file_rounded,
                                  title: 'Import audio files',
                                  subtitle:
                                      'Pick individual FLAC, MP3, WAV, OPUS, OGG or M4A files.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _isScanning || _loadingMetadata
                                      ? null
                                      : () => runAfterClose(
                                          _importLocalAudioFiles),
                                ),
                                _SettingsActionRow(
                                  icon: Icons.create_new_folder_rounded,
                                  title: 'Add music folder',
                                  subtitle: _selectedLocalFolders.isEmpty
                                      ? 'Choose a folder and Infame scans it for audio.'
                                      : '${_selectedLocalFolders.length} folder${_selectedLocalFolders.length == 1 ? '' : 's'} selected.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _isScanning || _loadingMetadata
                                      ? null
                                      : () => runAfterClose(
                                          _pickLocalMusicFolder),
                                ),
                                _SettingsActionRow(
                                  icon: Icons.sync_rounded,
                                  title: 'Rescan local folders',
                                  subtitle: _selectedLocalFolders.isEmpty
                                      ? 'Add a local music folder first.'
                                      : 'Find new or changed songs in your folders.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _selectedLocalFolders.isEmpty ||
                                          _isScanning ||
                                          _loadingMetadata
                                      ? null
                                      : () => runAfterClose(
                                          _rescanLocalMusicFolders),
                                ),
                                _SettingsActionRow(
                                  icon: Icons.cleaning_services_rounded,
                                  title: 'Remove missing files',
                                  subtitle:
                                      'Clean songs whose local files were moved or deleted.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _isScanning || _loadingMetadata
                                      ? null
                                      : () => runAfterClose(
                                          _removeMissingLocalFiles),
                                ),
                              ],
                            ),

                            // ── Home ──────────────────────────────────────────
                            _SettingsGroup(
                              title: 'Home',
                              icon: Icons.home_rounded,
                              accent: accent,
                              isDarkMode: _isDarkMode,
                              subtitle: 'What shows on the Home tab',
                              children: [
                                _SettingsSwitchRow(
                                  icon: Icons.history_rounded,
                                  title: 'Continue listening',
                                  subtitle:
                                      'Recent albums and recent tracks on Home.',
                                  value: _homeShowContinue,
                                  accent: colors[1],
                                  isDarkMode: _isDarkMode,
                                  onChanged: (value) {
                                    _settingsSetState(
                                      () => _homeShowContinue = value,
                                    );
                                    setSheetState(() {});
                                    _saveUiPreferences();
                                  },
                                ),
                                _SettingsSwitchRow(
                                  icon: Icons.person_rounded,
                                  title: 'Your Library',
                                  subtitle: 'Show your library albums on Home.',
                                  value: _homeShowArtists,
                                  accent: colors[1],
                                  isDarkMode: _isDarkMode,
                                  onChanged: (value) {
                                    _settingsSetState(
                                      () => _homeShowArtists = value,
                                    );
                                    setSheetState(() {});
                                    _saveUiPreferences();
                                  },
                                ),
                                _SettingsSwitchRow(
                                  icon: Icons.casino_rounded,
                                  title: 'Discovery card',
                                  subtitle: 'Show the random-library pick card.',
                                  value: _homeShowDiscovery,
                                  accent: colors[1],
                                  isDarkMode: _isDarkMode,
                                  onChanged: (value) {
                                    _settingsSetState(
                                      () => _homeShowDiscovery = value,
                                    );
                                    setSheetState(() {});
                                    _saveUiPreferences();
                                  },
                                ),
                                _SettingsActionRow(
                                  icon: Icons.auto_awesome_rounded,
                                  title: 'Rebuild Home index',
                                  subtitle:
                                      'Refreshes Home sections from cached metadata.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _rebuildSmartHomeIndex,
                                ),
                              ],
                            ),

                            // ── Appearance ────────────────────────────────────
                            _SettingsGroup(
                              title: 'Appearance',
                              icon: Icons.palette_rounded,
                              accent: accent,
                              isDarkMode: _isDarkMode,
                              subtitle:
                                  '${_isDarkMode ? 'Dark' : 'Light'} • ${_accentModeLabelForMode(_accentMode)}',
                              children: [
                                _SettingsSwitchRow(
                                  icon: _isDarkMode
                                      ? Icons.dark_mode_rounded
                                      : Icons.light_mode_rounded,
                                  title: 'Dark mode',
                                  subtitle: _isDarkMode
                                      ? 'Using the dark theme.'
                                      : 'Using the light theme.',
                                  value: _isDarkMode,
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onChanged: (value) {
                                    _settingsSetState(
                                      () => _isDarkMode = value,
                                    );
                                    setSheetState(() {});
                                    _saveUiPreferences();
                                  },
                                ),
                                _SettingsActionRow(
                                  icon: Icons.color_lens_rounded,
                                  title:
                                      'Accent: ${_accentModeLabelForMode(_accentMode)}',
                                  subtitle:
                                      'Cycles White, Champagne, Soft Blue and Pink.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: () => _cycleAccentMode(setSheetState),
                                ),
                              ],
                            ),

                            // ── Performance ───────────────────────────────────
                            _SettingsGroup(
                              title: 'Performance',
                              icon: Icons.speed_rounded,
                              accent: accent,
                              isDarkMode: _isDarkMode,
                              subtitle: performanceOn
                                  ? 'Performance mode on'
                                  : 'Full glass',
                              children: [
                                _SettingsSwitchRow(
                                  icon: Icons.bolt_rounded,
                                  title: 'Performance mode',
                                  subtitle: performanceOn
                                      ? 'On: fake glass, no blur, lighter shadows. Scrolling and playback are cheapest in this mode.'
                                      : 'Off: real blur on the fixed bars and player, fake glass in lists. Nicer, but heavier.',
                                  value: performanceOn,
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onChanged: (value) {
                                    _setPerformanceMode(value, setSheetState);
                                  },
                                ),
                                _SettingsSwitchRow(
                                  icon: Icons.gradient_rounded,
                                  title: 'Background glow',
                                  subtitle:
                                      'Soft colour wash behind the UI. Turn off if swiping still feels heavy.',
                                  value: _showBackgroundGlow,
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onChanged: (value) {
                                    _settingsSetState(
                                      () => _showBackgroundGlow = value,
                                    );
                                    setSheetState(() {});
                                    _saveUiPreferences();
                                  },
                                ),
                              ],
                            ),

                            // ── About ─────────────────────────────────────────
                            _SettingsGroup(
                              title: 'About & cleanup',
                              icon: Icons.info_outline_rounded,
                              accent: accent,
                              isDarkMode: _isDarkMode,
                              subtitle: 'Infame 1.0.0',
                              children: [
                                _SettingsInfoCard(
                                  icon: Icons.library_music_rounded,
                                  title:
                                      '${_albums.length} albums • ${_metaStore.count} tagged tracks',
                                  subtitle:
                                      'Scan so far — fast: $_metadataFast, deep: $_metadataDeep, failed: $_metadataFailed.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                ),
                                _SettingsActionRow(
                                  icon: Icons.restore_rounded,
                                  title: 'Restore previous library',
                                  subtitle:
                                      'Recover the backup saved before clearing the library.',
                                  accent: accent,
                                  isDarkMode: _isDarkMode,
                                  onTap: _restoreLibraryBackup,
                                ),
                                _SettingsActionRow(
                                  icon: Icons.delete_outline_rounded,
                                  title: 'Clear app library cache',
                                  subtitle:
                                      'Does not touch Google Drive files. Requires typing CLEAR.',
                                  accent: Colors.redAccent,
                                  destructive: true,
                                  isDarkMode: _isDarkMode,
                                  onTap: _clearLibraryCacheSafely,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      _settingsSheetSetState = null;
    });
  }
}

/// A titled, collapsible settings section. Collapsing is what keeps the sheet
/// readable: only the two sections you actually use are open by default.
class _SettingsGroup extends StatefulWidget {
  final String title;
  final IconData icon;
  final String? subtitle;
  final Color accent;
  final bool isDarkMode;
  final bool initiallyOpen;
  final List<Widget> children;

  const _SettingsGroup({
    required this.title,
    required this.icon,
    required this.accent,
    required this.isDarkMode,
    required this.children,
    this.subtitle,
    this.initiallyOpen = false,
  });

  @override
  State<_SettingsGroup> createState() => _SettingsGroupState();
}

class _SettingsGroupState extends State<_SettingsGroup> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final textColor = widget.isDarkMode ? _textPri : _lightText;
    final subColor = widget.isDarkMode ? _textSub : _lightSubtext;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassyContainer(
        radius: 24,
        padding: const EdgeInsets.all(14),
        customColor: widget.isDarkMode
            ? widget.accent.withOpacity(0.10)
            : _lightGlassBase.withOpacity(0.86),
        customBorder: widget.isDarkMode
            ? widget.accent.withOpacity(0.30)
            : widget.accent.withOpacity(0.16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(widget.icon, color: widget.accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: GoogleFonts.inter(
                              color: textColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              height: 1.3,
                            ),
                          ),
                          if ((widget.subtitle ?? '').trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                widget.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  color: subColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: subColor,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _open
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: widget.children,
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}
