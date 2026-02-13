import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:zabi/data/api/api_client.dart';
import 'package:zabi/util/app_constants.dart';
import 'package:url_launcher/url_launcher.dart';

class VersionController extends GetxController {
  final ApiClient apiClient;

  VersionController({required this.apiClient});

  RxBool isCheckingVersion = false.obs;
  RxBool hasUpdate = false.obs;
  RxString latestVersion = ''.obs;
  RxString downloadUrl = ''.obs;
  RxString updateMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    checkForUpdate();
  }

  Future<void> checkForUpdate() async {
    try {
      isCheckingVersion(true);

      // Get current app version
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      String currentVersion = packageInfo.version;

      // Call version check API
      final response = await apiClient.getData(AppConstants.VERSION_CHECK);

      if (response.statusCode == 200) {
        final data = response.body['data'];
        latestVersion.value = data['latest_version'] ?? '';
        downloadUrl.value = data['download_url'] ?? '';
        updateMessage.value = data['update_message'] ?? 'A new version is available';

        // Compare versions
        if (_isNewerVersion(currentVersion, latestVersion.value)) {
          hasUpdate(true);
          _showUpdateDialog();
        }
      }
    } catch (e) {
      debugPrint('Version check error: $e');
    } finally {
      isCheckingVersion(false);
    }
  }

  bool _isNewerVersion(String current, String latest) {
    if (latest.isEmpty) return false;

    List<String> currentParts = current.split('.');
    List<String> latestParts = latest.split('.');

    for (int i = 0; i < latestParts.length; i++) {
      int currentPart = i < currentParts.length ? int.tryParse(currentParts[i]) ?? 0 : 0;
      int latestPart = int.tryParse(latestParts[i]) ?? 0;

      if (latestPart > currentPart) return true;
      if (latestPart < currentPart) return false;
    }

    return false;
  }

  void _showUpdateDialog() {
    Get.dialog(
      AlertDialog(
        title: Row(
          children: [
            Icon(Icons.system_update, color: Theme.of(Get.context!).primaryColor),
            const SizedBox(width: 10),
            const Text('Update Available'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              updateMessage.value,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 10),
            Text(
              'Latest Version: ${latestVersion.value}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Theme.of(Get.context!).primaryColor,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Later'),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              _downloadUpdate();
            },
            child: const Text('Download'),
          ),
        ],
      ),
      barrierDismissible: false,
    );
  }

  Future<void> _downloadUpdate() async {
    if (downloadUrl.value.isNotEmpty) {
      try {
        final Uri url = Uri.parse(downloadUrl.value);
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        } else {
          Get.snackbar(
            'Error',
            'Could not open download link',
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      } catch (e) {
        Get.snackbar(
          'Error',
          'Failed to download update: $e',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    }
  }

  void manualCheckForUpdate() {
    Get.snackbar(
      'Checking for updates',
      'Please wait...',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 2),
    );
    checkForUpdate();
  }
}
