import 'package:chrononote/features/update/application/app_update_service.dart';
import 'package:flutter/material.dart';

Future<void> showUpdatePrompt(
  BuildContext context, {
  required AppUpdateInfo info,
  required Future<void> Function(String url) onOpenUrl,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('发现新版本'),
        content: Text(
          '当前版本 ${info.currentVersion}\n最新版本 ${info.latestVersion}\n\n现在去下载更新吗？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('稍后'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await onOpenUrl(info.downloadUrl);
            },
            child: const Text('立即下载'),
          ),
        ],
      );
    },
  );
}
