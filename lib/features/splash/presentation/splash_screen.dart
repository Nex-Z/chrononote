import 'dart:async';

import 'package:chrononote/app/app_router.dart';
import 'package:chrononote/features/update/application/update_providers.dart';
import 'package:chrononote/features/update/presentation/update_prompt.dart';
import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) {
        return;
      }
      context.go('/notes');
      unawaited(_checkUpdateAfterEnter());
    });
  }

  Future<void> _checkUpdateAfterEnter() async {
    try {
      final info = await ref.read(appUpdateServiceProvider).checkForUpdate();
      if (!mounted || !info.hasUpdate) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 220));
      final dialogContext = rootNavigatorKey.currentContext;
      if (dialogContext == null || !dialogContext.mounted) {
        return;
      }
      await showUpdatePrompt(
        dialogContext,
        info: info,
        onOpenUrl: _openUrl,
      );
    } catch (_) {
      // Silent on startup. Manual check in settings will surface errors.
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.headlineMedium?.copyWith(
      color: const Color(0xFF6C4E43),
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
    );
    final sloganStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: const Color(0xFF978C7D),
      fontSize: 15,
      letterSpacing: 0.5,
    );

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.brown900.withValues(alpha: 0.08),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'docs/assets/app_icon_1024.png',
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 28),
                Text('时光便签', style: titleStyle),
                const SizedBox(height: 10),
                Text('记下此刻，留住时光', style: sloganStyle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
