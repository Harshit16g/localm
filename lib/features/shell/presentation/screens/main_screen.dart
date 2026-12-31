import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../ai/presentation/screens/ai_hub_screen.dart';
import '../../../../core/services/local_auth_service.dart';
import '../../../home/presentation/screens/home_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../search/presentation/screens/search_screen.dart';
import '../../../rooms/presentation/screens/rooms_screen.dart';

/// Main 5-tab navigation shell using a lazy-built [IndexedStack].
/// Tabs are instantiated only when first opened and kept alive across switches
/// for 0ms navigation without re-running Supabase/SQLite loads.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final LocalAuthService _localAuthService = LocalAuthService();
  int _selectedIndex = 0;

  // Lazy-populated slots so cold start only builds tab 0.
  final List<Widget?> _pages = List<Widget?>.filled(5, null);

  Widget _buildPage(int index) {
    return _pages[index] ??= switch (index) {
      0 => const HomeScreen(),
      1 => const RoomsScreen(),
      2 => const AiHubScreen(),
      3 => const SearchScreen(),
      4 => const ProfileScreen(),
      _ => const HomeScreen(),
    };
  }

  @override
  void initState() {
    super.initState();
    _pages[0] = const HomeScreen();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndPromptForBiometrics();
    });
  }

  Future<void> _checkAndPromptForBiometrics() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSeenPrompt = prefs.getBool('hasSeenBiometricPrompt') ?? false;
    if (!mounted) return;

    if (!hasSeenPrompt) {
      await prefs.setBool('hasSeenBiometricPrompt', true);
      final canCheckBiometrics = await _localAuthService.canCheckBiometrics;
      if (canCheckBiometrics && mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Enable Biometric Unlock'),
            content: const Text(
              'Would you like to use your fingerprint or face to unlock the app and protect your data?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Maybe Later'),
              ),
              TextButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final navigator = Navigator.of(context);
                  final didAuthenticate = await _localAuthService
                      .authenticate('Please authenticate to enable biometrics');
                  if (!mounted) return;
                  if (didAuthenticate) {
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Biometrics enabled!')),
                    );
                  }
                  navigator.pop();
                },
                child: const Text('Enable'),
              ),
            ],
          ),
        );
      }
    }
  }

  void _onItemTapped(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _buildPage(index);
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: List<Widget>.generate(
          5,
          (i) => _pages[i] ?? const SizedBox.shrink(),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.bgSurface,
          border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: SafeArea(
          top: false,
          child: BottomNavigationBar(
            items: const <BottomNavigationBarItem>[
              BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.chat_bubble_outline_rounded),
                activeIcon: Icon(Icons.chat_bubble_rounded),
                label: 'Rooms',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.auto_awesome_outlined),
                activeIcon: Icon(Icons.auto_awesome_rounded),
                label: 'AI Hub',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.search_rounded),
                activeIcon: Icon(Icons.search_rounded),
                label: 'Discover',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_outline_rounded),
                activeIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
            currentIndex: _selectedIndex,
            onTap: _onItemTapped,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedItemColor: AppColors.emerald,
            unselectedItemColor: AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}
