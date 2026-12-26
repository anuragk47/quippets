import 'package:flutter/widgets.dart';

/// Enter and Space both press. On the web Flutter sends Enter as
/// [ButtonActivateIntent] and Space as [ActivateIntent]; everywhere else both
/// arrive as [ActivateIntent].
Map<Type, Action<Intent>> pressActions(VoidCallback press) => {
      ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
        press();
        return null;
      }),
      ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) {
        press();
        return null;
      }),
    };
