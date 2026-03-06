import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:hacker/card_scanner_page.dart';
import 'package:hacker/rive_page.dart';
import 'package:hacker/speaking_page.dart';
import 'package:permission_handler/permission_handler.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(backgroundColor: Theme.of(context).colorScheme.inversePrimary, title: const Text('Permission Test')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        FilledButton.icon(
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RivePage()));
          },
          icon: const Icon(Icons.animation_outlined),
          label: const Text('OPEN RIVE PAGE'),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SpeakingPage()));
          },
          icon: const Icon(Icons.record_voice_over_outlined),
          label: const Text('OPEN SPEAKING PAGE'),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CardScannerPage()));
          },
          icon: const Icon(Icons.credit_card_outlined),
          label: const Text('OPEN CARD SCANNER'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await requestSmsPermissions();
          },
          child: const Text('SMS PERMISSIONS'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await requestPhonePermissions();
          },
          child: const Text('PHONE PERMISSIONS'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await requestContactPermissions();
          },
          child: const Text('CONTACT PERMISSIONS'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await requestNotificationPermissions();
          },
          child: const Text('NOTIFICATION PERMISSIONS'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await requestOverlayPermission();
          },
          child: const Text('OVERLAY PERMISSION'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await requestInstallPermission();
          },
          child: const Text('INSTALL UNKNOWN APPS PERMISSION'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await requestIgnoreBatteryOptimization();
          },
          child: const Text('IGNORE BATTERY OPTIMIZATION PERMISSION'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await openNotificationListenerSettings();
          },
          child: const Text('OPEN NOTIFICATION LISTENER SETTINGS'),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await requestAllPermissions();
          },
          child: const Text('REQUEST ALL PERMISSIONS'),
        ),
      ],
    ),
  );

  Future<void> requestSmsPermissions() async {
    final status = await Permission.sms.request();
    debugPrint('sms permission $status');
  }

  Future<void> requestContactPermissions() async {
    final status = await Permission.contacts.request();
    debugPrint('contacts permission $status');
  }

  Future<void> requestPhonePermissions() async {
    final status = await Permission.phone.request();
    debugPrint('phone permission $status');
  }

  Future<void> requestNotificationPermissions() async {
    final status = await Permission.notification.request();
    debugPrint('phone permission $status');
  }

  /// Overlay (SYSTEM_ALERT_WINDOW)
  Future<void> requestOverlayPermission() async {
    if (!await Permission.systemAlertWindow.isGranted) {
      await Permission.systemAlertWindow.request();
    }
  }

  /// Install unknown apps (REQUEST_INSTALL_PACKAGES)
  Future<void> requestInstallPermission() async {
    if (!await Permission.requestInstallPackages.isGranted) {
      await Permission.requestInstallPackages.request();
    }
  }

  /// Battery optimization ignore
  Future<void> requestIgnoreBatteryOptimization() async {
    if (Platform.isAndroid) {
      final status = await Permission.ignoreBatteryOptimizations.status;
      if (!status.isGranted) {
        await Permission.ignoreBatteryOptimizations.request();
      }
    }
  }

  /// Notification Listener (BIND_NOTIFICATION_LISTENER_SERVICE)
  Future<void> openNotificationListenerSettings() async {
    await openAppSettings();
  }

  /// all permissions
  Future<void> requestAllPermissions() async {
    await requestSmsPermissions();
    await requestPhonePermissions();
    await requestOverlayPermission();
    await requestInstallPermission();
    await requestIgnoreBatteryOptimization();
    await openNotificationListenerSettings();
  }
}
