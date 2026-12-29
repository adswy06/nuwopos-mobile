import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'app_toast.dart';

class AppUpdater {
  static Future<void> downloadAndInstall(BuildContext context, String downloadUrl) async {
    double progress = 0;
    bool cancelled = false;
    final cancelToken = CancelToken();
    StateSetter? setDialogState;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          setDialogState = setState;
          final pct = (progress * 100).clamp(0, 100).toStringAsFixed(0);
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Mengunduh Update', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(value: progress > 0 ? progress : null),
                const SizedBox(height: 10),
                Text('Progres unduhan: $pct%', style: const TextStyle(fontSize: 13)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  cancelled = true;
                  cancelToken.cancel();
                  Navigator.pop(ctx);
                },
                child: const Text('Batal'),
              ),
            ],
          );
        },
      ),
    );

    try {
      final dir = await getTemporaryDirectory();
      final savePath = '${dir.path}/nuwopos_update.apk';
      final dio = Dio();
      await dio.download(
        downloadUrl,
        savePath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0 && setDialogState != null) {
            setDialogState!(() => progress = received / total);
          }
        },
      );

      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
      final result = await OpenFilex.open(savePath, type: 'application/vnd.android.package-archive');
      if (result.type != ResultType.done && context.mounted) {
        AppToast.error(context, 'Gagal membuka installer APK: ${result.message}');
      }
    } catch (e) {
      if (!cancelled && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        AppToast.error(context, 'Gagal mengunduh update APK.');
      }
    }
  }
}
