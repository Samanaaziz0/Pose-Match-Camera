import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_state.dart';
import '../shared/widgets.dart';
import 'gallery_screen.dart';
import 'photo_screens.dart';
import 'settings_screens.dart';
import 'upload_screen.dart';

// ==========================================
// THEME CONSTANTS (Add these to your theme)
// ==========================================
class AppColors {
  static const primary = Color(0xFF7B61FF);
  static const accent = Color(0xFFFF6B6B);
  static const bg = Color(0xFFF8F9FB);
  static const textPrimary = Color(0xFF1E1E2D);
  static const textSecondary = Color(0xFF8A8A9E);
  static const orange = Color(0xFFFF9F43);
  static const blue = Color(0xFF4A90E2);
  static const green = Color(0xFF2ED573);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _tabKey = 'last_tab';
  int _tab = 0;
  DateTime? _lastBack;

  @override
  void initState() {
    super.initState();
    _restoreTab();
  }

  Future<void> _restoreTab() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_tabKey) ?? 0;
      if (mounted && saved >= 0 && saved < 4) setState(() => _tab = saved);
    } catch (_) {}
  }

  Future<void> _setTab(int i) async {
    setState(() => _tab = i);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_tabKey, i);
    } catch (_) {}
  }

  void _onBack() {
    if (_tab != 0) {
      _setTab(0);
      return;
    }
    final now = DateTime.now();
    final last = _lastBack;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    showMessage(context, 'Press back again to exit');
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _Dashboard(openTab: _setTab),
      const GalleryScreen(),
      const SavedPhotosScreen(),
      const ProfileScreen(),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: IndexedStack(index: _tab, children: pages),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: _setTab,
            backgroundColor: Colors.white,
            elevation: 0,
            indicatorColor: AppColors.primary.withOpacity(0.12),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded, color: AppColors.primary),
                  label: 'Home'),
              NavigationDestination(
                  icon: Icon(Icons.collections_outlined),
                  selectedIcon: Icon(Icons.collections_rounded, color: AppColors.primary),
                  label: 'Inspiration'),
              NavigationDestination(
                  icon: Icon(Icons.photo_library_outlined),
                  selectedIcon: Icon(Icons.photo_library_rounded, color: AppColors.primary),
                  label: 'Photos'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person_rounded, color: AppColors.primary),
                  label: 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.openTab});
  final ValueChanged<int> openTab;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final name = app.settings.displayName.isNotEmpty
        ? app.settings.displayName
        : (app.cloud.user?.displayName ?? '');
    final recent = app.photos.take(10).toList();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ---------- CUSTOM APP BAR ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 20),
                        ),
                        const Gap(10),
                        Text(
                          'PoseMatch',
                          style: GoogleFonts.outfit(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        _IconBtn(
                          icon: Icons.help_outline_rounded,
                          onTap: () => push(context, const HelpScreen()),
                        ),
                        const Gap(8),
                        _IconBtn(
                          icon: Icons.settings_outlined,
                          onTap: () => push(context, const SettingsScreen()),
                        ),
                      ],
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 400.ms),
            ),

            // ---------- GREETING ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Hello there 👋' : 'Hello, $name 👋',
                      style: GoogleFonts.outfit(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Gap(6),
                    Text(
                      'What pose shall we recreate today?',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1),
            ),

            // ---------- HERO CARD ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: _HeroCard(
                  onTap: () => push(context, const UploadScreen()),
                ),
              ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
            ),

            // ---------- CAPTURE MODES ----------
            SliverToBoxAdapter(
              child: _SectionHeader('Capture modes').animate().fadeIn(delay: 250.ms),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    _ModeCard(
                      icon: Icons.timer_rounded,
                      iconColor: AppColors.orange,
                      title: 'AI Smart Capture',
                      subtitle: '40 seconds: 3 quick photos, then 1 AI photo',
                    ),
                    const Gap(10),
                    _ModeCard(
                      icon: Icons.all_inclusive_rounded,
                      iconColor: AppColors.primary,
                      title: 'Normal Guided Capture',
                      subtitle: 'No time limit, no photo limit',
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1),
            ),

            // ---------- QUICK SETTINGS ----------
            SliverToBoxAdapter(
              child: _SectionHeader('Quick settings').animate().fadeIn(delay: 350.ms),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    _SettingCard(
                      icon: Icons.record_voice_over_rounded,
                      iconColor: AppColors.green,
                      title: 'Voice guidance',
                      trailing: Switch(
                        value: app.settings.voiceEnabled,
                        activeColor: AppColors.primary,
                        onChanged: (v) => app.update((s) => s.voiceEnabled = v),
                      ),
                    ),
                    const Gap(10),
                    _SettingCard(
                      icon: Icons.collections_rounded,
                      iconColor: AppColors.blue,
                      title: 'Inspiration Gallery',
                      subtitle: '${app.inspirations.length} saved poses',
                      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                      onTap: () => openTab(1),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.1),
            ),

            // ---------- RECENT PHOTOS ----------
            SliverToBoxAdapter(
              child: _SectionHeader('Recent photographs').animate().fadeIn(delay: 450.ms),
            ),
            SliverToBoxAdapter(
              child: recent.isEmpty
                  ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _EmptyState(),
              )
                  : SizedBox(
                height: 180,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: recent.length,
                  separatorBuilder: (_, __) => const Gap(12),
                  itemBuilder: (context, i) => GestureDetector(
                    onTap: () => push(context, PhotoPreviewScreen(photo: recent[i])),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.file(
                        app.fileOf(recent[i].file),
                        width: 140,
                        height: 180,
                        fit: BoxFit.cover,
                        cacheWidth: 420,
                      ),
                    ),
                  ),
                ),
              ).animate().fadeIn(delay: 500.ms),
            ),

            const SliverToBoxAdapter(child: Gap(32)),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// REUSABLE UI COMPONENTS
// ==========================================

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black.withOpacity(0.05)),
        ),
        child: Icon(icon, size: 20, color: AppColors.textPrimary),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primary, AppColors.accent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.35),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Start Pose Matching',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const Gap(8),
                  Text(
                    'Upload an inspiration photo, then choose your capture mode.',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      color: Colors.white.withOpacity(0.9),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const Gap(16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 30),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 14),
      child: Text(
        title,
        style: GoogleFonts.outfit(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withOpacity(0.04)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const Gap(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: GoogleFonts.outfit(
                        fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                const Gap(3),
                Text(subtitle,
                    style: GoogleFonts.outfit(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary, size: 20),
        ],
      ),
    );
  }
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.trailing,
    this.onTap,
  });
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.black.withOpacity(0.04)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const Gap(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: GoogleFonts.outfit(
                          fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
                  if (subtitle != null) ...[
                    const Gap(2),
                    Text(subtitle!,
                        style: GoogleFonts.outfit(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withOpacity(0.04)),
      ),
      child: Column(
        children: [
          Icon(Icons.photo_camera_back_outlined, size: 40, color: AppColors.textSecondary),
          const Gap(10),
          Text(
            'Your captured photos will appear here.',
            style: GoogleFonts.outfit(fontSize: 13, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}