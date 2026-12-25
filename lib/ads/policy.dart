class AdPolicy {
  AdPolicy(this.now);
  final Duration Function() now;
  Duration? closed;
  int actions = 0;
  bool showing = false, spent = false;
  void action() {
    if (!showing) actions++;
  }

  void newMatch() {
    spent = false;
  }

  bool take({
    required bool localResult,
    required bool foreground,
    required bool ready,
  }) {
    if (!localResult || !foreground || showing || spent) return false;
    spent = true;
    if (!ready ||
        actions < 2 ||
        closed != null && now() - closed! < const Duration(seconds: 15)) {
      return false;
    }
    return showing = true;
  }

  void dismiss() {
    if (!showing) return;
    showing = false;
    closed = now();
    actions = 0;
  }
}
