import 'package:flutter/material.dart';
import '../app/navigation.dart';
import '../widgets/connection_dialog.dart';

/// Punto único para pedir la API key desde cualquier lado — incluido el
/// interceptor de Dio, que no tiene BuildContext propio (usa el navigator
/// raíz). Evita apilar diálogos si varias requests fallan con 401 a la vez.
class ConnectionGate {
  ConnectionGate._();

  static bool _showing = false;

  static Future<void> promptIfNeeded() async {
    if (_showing) return;
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;
    _showing = true;
    try {
      await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => const ConnectionDialog());
    } finally {
      _showing = false;
    }
  }
}
