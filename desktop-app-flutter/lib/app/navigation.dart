import 'package:flutter/material.dart';

/// Navigator raíz compartido — permite mostrar el diálogo de Conexión desde
/// lugares sin BuildContext propio, como el interceptor de Dio ante un 401.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
