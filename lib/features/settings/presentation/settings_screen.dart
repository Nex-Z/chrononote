import 'package:chrononote/features/update/application/update_providers.dart';
import 'package:chrononote/features/update/presentation/update_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

const _settingsOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemStatusBarContrastEnforced: false,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusBarHeight = MediaQuery.paddingOf(context).top;
    final versionLabel = ref.watch(packageInfoProvider).maybeWhen(
      data: (value) => 'v${value.version}',
      orElse: () => null,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _settingsOverlayStyle,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF3F3F3), Color(0xFFECECEC)],
            ),
          ),
          child: SafeArea(
            top: false,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: statusBarHeight + 4, bottom: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: IconButton(
                          onPressed: context.pop,
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Color(0xFF8A8F9B),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 40),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate.fixed([
                      _SettingsBlock(
                        rows: [
                          _SettingsRowData(title: '分享此应用给朋友'),
                          _SettingsRowData(
                            title: '检查更新',
                            trailing: versionLabel,
                            onTap: () => _handleCheckUpdate(context, ref),
                          ),
                          const _SettingsRowData(
                            title: '界面语言',
                            trailing: '跟随系统语言 ›',
                          ),
                          const _SettingsRowData(title: '问题反馈', trailing: '›'),
                          const _SettingsRowData(title: '法律信息', trailing: '›'),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const _SettingsBlock(
                        rows: [_SettingsRowData(title: '隐私设置', trailing: '›')],
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleCheckUpdate(BuildContext context, WidgetRef ref) async {
    try {
      final info = await ref.read(appUpdateServiceProvider).checkForUpdate();
      if (!context.mounted) {
        return;
      }
      if (!info.hasUpdate) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('当前已经是最新版本')));
        return;
      }
      await showUpdatePrompt(
        context,
        info: info,
        onOpenUrl: (url) async {
          final uri = Uri.tryParse(url);
          if (uri == null) {
            return;
          }
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        },
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('检查更新失败：$error')));
    }
  }
}

class _SettingsBlock extends StatelessWidget {
  const _SettingsBlock({required this.rows});

  final List<_SettingsRowData> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8E8E8)),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(120, 120, 120, 0.08),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            SizedBox(
              height: 62,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: rows[i].onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          rows[i].title,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(color: const Color(0xFF5B6072)),
                        ),
                      ),
                      if (rows[i].trailing != null)
                        Text(
                          rows[i].trailing!,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: const Color(0xFF9A9A9A)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (i != rows.length - 1)
              const Divider(height: 1, color: Color(0xFFECECEC)),
          ],
        ],
      ),
    );
  }
}

class _SettingsRowData {
  const _SettingsRowData({
    required this.title,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? trailing;
  final VoidCallback? onTap;
}
