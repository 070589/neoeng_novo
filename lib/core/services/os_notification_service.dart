import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;

class OSNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _inicializado = false;

  static Future<void> init() async {
    // Notificações locais nativas não são suportadas no Web.
    if (kIsWeb) return;

    if (_inicializado) return;

    tz.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');

    const ios = DarwinInitializationSettings();

    const settings = InitializationSettings(
      android: android,
      iOS: ios,
    );

    await _plugin.initialize(settings);

    _inicializado = true;
  }

  static Future<void> mostrarNotificacaoAtraso({
    required int quantidade,
  }) async {
    if (kIsWeb) return;
    if (quantidade <= 0) return;

    const androidDetails = AndroidNotificationDetails(
      'os_atrasadas_channel',
      'Ordens de Serviço Atrasadas',
      channelDescription: 'Notificações de ordens de serviço atrasadas',
      importance: Importance.max,
      priority: Priority.high,
    );

    const iosDetails = DarwinNotificationDetails();

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.show(
      1001,
      'Ordens de serviço atrasadas',
      quantidade == 1
          ? 'Você possui 1 ordem de serviço atrasada.'
          : 'Você possui $quantidade ordens de serviço atrasadas.',
      details,
    );
  }
}