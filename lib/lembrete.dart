import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdados;
import 'package:timezone/timezone.dart' as tz;

import 'dados/registro.dart';

/// Quantos dias à frente ficam agendados. Cada vez que o app abre ou um dia é
/// registrado, a lista é refeita, então o lembrete só para se o app ficar
/// esse tempo todo sem ser aberto.
const diasAgendados = 30;

/// Os próximos momentos de lembrete, pulando os dias já registrados e o
/// horário de hoje se ele já passou.
List<DateTime> proximosLembretes(
  DateTime agora,
  int minutos,
  Set<String> registrados, {
  int dias = diasAgendados,
}) {
  final hoje = DateTime(agora.year, agora.month, agora.day);
  return [
    for (var i = 0; i < dias; i++)
      if (DateTime(
            hoje.year,
            hoje.month,
            hoje.day + i,
            minutos ~/ 60,
            minutos % 60,
          )
          case final quando
          when quando.isAfter(agora) &&
              !registrados.contains(chaveDoDia(quando)))
        quando,
  ];
}

/// Configuração do lembrete, guardada só neste aparelho.
class ConfigLembrete {
  const ConfigLembrete({required this.ligado, required this.minutos});

  final bool ligado;

  /// Horário em minutos desde a meia-noite.
  final int minutos;

  String get horario =>
      '${(minutos ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutos % 60).toString().padLeft(2, '0')}';
}

/// Lembrete diário por notificação, só no Android.
class Lembrete {
  static const _chaveLigado = 'lembrete_ligado';
  static const _chaveMinutos = 'lembrete_minutos';
  static const _padrao = 21 * 60;

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _iniciado = false;
  static Set<String> _registrados = {};

  static bool get disponivel =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<ConfigLembrete> ler() async {
    final p = await SharedPreferences.getInstance();
    return ConfigLembrete(
      ligado: p.getBool(_chaveLigado) ?? false,
      minutos: p.getInt(_chaveMinutos) ?? _padrao,
    );
  }

  /// Liga o lembrete no horário dado. Pede a permissão de notificação ao
  /// Android; devolve false se ela foi negada.
  static Future<bool> ligar(int minutos) async {
    if (!disponivel) return false;
    await _iniciar();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final permitido = await android?.requestNotificationsPermission() ?? true;
    final p = await SharedPreferences.getInstance();
    await p.setInt(_chaveMinutos, minutos);
    await p.setBool(_chaveLigado, permitido);
    await _agendar();
    return permitido;
  }

  static Future<void> desligar() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_chaveLigado, false);
    if (!disponivel) return;
    await _iniciar();
    await _plugin.cancelAllPendingNotifications();
  }

  /// Refaz a agenda conforme os dias já registrados. Chamado ao abrir o app e
  /// sempre que um dia passa a ter registro.
  static Future<void> reprogramar(Set<String> registrados) async {
    _registrados = registrados;
    if (!disponivel) return;
    await _agendar();
  }

  static Future<void> _iniciar() async {
    if (_iniciado) return;
    tzdados.initializeTimeZones();
    try {
      final fuso = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(fuso.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _iniciado = true;
  }

  static Future<void> _agendar() async {
    await _iniciar();
    await _plugin.cancelAllPendingNotifications();
    final config = await ler();
    if (!config.ligado) return;
    final momentos = proximosLembretes(
      DateTime.now(),
      config.minutos,
      _registrados,
    );
    for (final (i, m) in momentos.indexed) {
      await _plugin.zonedSchedule(
        id: i + 1,
        title: 'Diário de Dor',
        body: 'Como foi a dor hoje? Leva menos de um minuto.',
        scheduledDate: tz.TZDateTime(
          tz.local,
          m.year,
          m.month,
          m.day,
          m.hour,
          m.minute,
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'lembrete_diario',
            'Lembrete diário',
            channelDescription: 'Lembra de registrar o dia',
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
