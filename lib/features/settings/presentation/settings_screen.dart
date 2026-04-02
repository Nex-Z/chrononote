import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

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

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final statusBarHeight = MediaQuery.paddingOf(context).top;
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
                  child: Stack(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          0,
                          statusBarHeight + 16,
                          0,
                          16,
                        ),
                        child: Center(
                          child: Text(
                            '设置',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(color: const Color(0xFF5B6072)),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        top: statusBarHeight + 4,
                        child: IconButton(
                          onPressed: context.pop,
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Color(0xFF8A8F9B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 40),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate.fixed([
                      const _SettingsBlock(rows: [('同步云端便签', null)]),
                      const SizedBox(height: 18),
                      const _SettingsBlock(
                        rows: [
                          ('分享此应用给朋友', null),
                          ('检查更新', 'v4.2.7'),
                          ('界面语言', '跟随系统语言 ›'),
                          ('问题反馈', '›'),
                          ('法律信息', '›'),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const _SettingsBlock(rows: [('隐私设置', '›')]),
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 10),
                        child: Text(
                          '关注我们',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: const Color(0xFFA4A7AC)),
                        ),
                      ),
                      const _SettingsBlock(
                        rows: [
                          ('微信公众号', 'SmartisanTeam'),
                          ('新浪微博', '@SmartisanOS'),
                          ('锤子便签官方网站', 'www.snote.ink'),
                        ],
                        linkStyle: true,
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
}

class _SettingsBlock extends StatelessWidget {
  const _SettingsBlock({required this.rows, this.linkStyle = false});

  final List<(String, String?)> rows;
  final bool linkStyle;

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
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        rows[i].$1,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: const Color(0xFF5B6072),
                        ),
                      ),
                    ),
                    if (rows[i].$2 != null)
                      Text(
                        rows[i].$2!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: linkStyle
                              ? AppColors.linkSoft
                              : const Color(0xFF9A9A9A),
                        ),
                      ),
                  ],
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
