/// Injects a [GameController] into the widget tree without pulling in a
/// state-management package.
///
/// One line in main.dart and screens just call `GameScope.of(context)`.
library;

import 'package:flutter/widgets.dart';

import '../services/game_controller.dart';

class GameScope extends InheritedNotifier<GameController> {
  const GameScope({
    super.key,
    required GameController controller,
    required super.child,
  }) : super(notifier: controller);

  static GameController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GameScope>();
    assert(scope != null, 'GameScope is missing from the widget tree');
    return scope!.notifier!;
  }

  /// Read the controller without subscribing to rebuilds.
  static GameController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<GameScope>();
    assert(scope != null, 'GameScope is missing from the widget tree');
    return scope!.notifier!;
  }
}