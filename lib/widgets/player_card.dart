import 'package:flutter/material.dart';
import '../core/assets/art.dart';
import 'rimba.dart';

class PlayerCard extends StatelessWidget {
  const PlayerCard({
    required this.seat,
    required this.name,
    required this.position,
    required this.face,
    required this.active,
    required this.cpu,
    required this.compact,
    this.short = false,
    required this.busy,
    required this.bonus,
    required this.onRoll,
    required this.origin,
    this.emote,
    this.onEmote,
    this.seconds,
    super.key,
  });
  final int seat, position, face;
  final int? seconds;
  final String name;
  final String? emote;
  final bool active, cpu, compact, short, busy, bonus;
  final VoidCallback? onRoll, onEmote;
  final Key origin;
  @override
  Widget build(BuildContext context) {
    final accent = const [
      Color(0xff80cfff),
      Color(0xffff9170),
      Color(0xffffd24d),
      Color(0xffadf06a),
    ][seat];
    final small = compact && short;
    final head = SizedBox.square(
      dimension: 48,
      child: toolButton(
        'Emote $name',
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xff092d26),
                border: Border.all(color: accent, width: 1.6),
              ),
              child: avatar(seat, 42),
            ),
            if (onEmote != null)
              Positioned(
                right: -1,
                bottom: -1,
                child: CircleAvatar(
                  radius: 8,
                  backgroundColor: accent,
                  child: const Icon(
                    Icons.add_reaction_outlined,
                    size: 12,
                    color: pine,
                  ),
                ),
              ),
          ],
        ),
        onEmote,
      ),
    );
    final details = Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 20,
            child: label(name, style: strong.copyWith(fontSize: 16)),
          ),
          SizedBox(
            height: 16,
            child: label(
              active
                  ? 'Giliran'
                  : cpu
                  ? 'Komputer'
                  : animals[seat],
              style: strong.copyWith(color: accent, fontSize: 12),
            ),
          ),
        ],
      ),
    );
    final score = SizedBox(
      width: 26,
      height: 29,
      child: Semantics(
        label: 'Petak $position',
        excludeSemantics: true,
        child: label('$position', style: numberStyle),
      ),
    );
    final caption = busy && active
        ? 'Melempar'
        : active && (onRoll != null || cpu)
        ? 'Lempar'
        : 'Tunggu';
    final roll = Semantics(
      button: true,
      enabled: onRoll != null,
      excludeSemantics: true,
      onTap: onRoll,
      label:
          'Lempar dadu $name, hasil $face${seconds == null ? "" : ", $seconds detik"}',
      child: Press(
        enabled: onRoll != null,
        child: SizedBox(
          key: origin,
          height: 48,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(48, 48),
            ),
            onPressed: onRoll,
            child: CustomPaint(
              painter: _Speech(active),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(9, 3, 5, 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    art('dice/dadu-$face', width: compact ? 20 : 25),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 19,
                            child: label(
                              caption,
                              style: strong.copyWith(
                                fontFamily: "Lilita",
                                fontWeight: FontWeight.normal,
                                fontSize: 15,
                                color: active ? pine : cream,
                              ),
                            ),
                          ),
                          if (seconds != null)
                            SizedBox(
                              height: 16,
                              child: label(
                                '$seconds dtk',
                                style: strong.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: seconds! <= 5
                                      ? const Color(0xff7e2113)
                                      : pine,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: active ? gold : accent.withValues(alpha: .6),
              width: active ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: frame(
              'kartu-status',
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: compact
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (small)
                            SizedBox(
                              height: 18,
                              child: label('$name  ·  $position'),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                              ),
                              child: Row(children: [details, score]),
                            ),
                          Row(
                            children: [
                              head,
                              Expanded(child: roll),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          head,
                          const SizedBox(width: 5),
                          details,
                          score,
                          const SizedBox(width: 4),
                          SizedBox(width: 110, child: roll),
                        ],
                      ),
              ),
            ),
          ),
        ),
        if (bonus)
          Positioned(
            top: -12,
            left: 6,
            right: 6,
            child: IgnorePointer(
              child: Semantics(
                liveRegion: true,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xffffa841),
                        Color(0xffffed8c),
                        Color(0xffffba4a),
                      ],
                    ),
                    border: Border.all(color: cream),
                  ),
                  height: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.star_rounded, color: pine, size: 16),
                      Flexible(
                        child: label(
                          'Dadu 6 - Main lagi!',
                          style: strong.copyWith(color: pine, fontSize: 14),
                        ),
                      ),
                      const Icon(Icons.star_rounded, color: pine, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (emote != null)
          Positioned(
            left: 0,
            right: 0,
            top: bonus ? -53 : -41,
            child: IgnorePointer(
              child: art(
                'emoji/emote-$emote',
                height: 40,
                label: '$name, $emote',
              ),
            ),
          ),
      ],
    );
  }
}

class _Speech extends CustomPainter {
  const _Speech(this.active);
  final bool active;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(6, 3, size.width - 1, size.height - 3);
    final tail = Path()
      ..moveTo(10, 17)
      ..lineTo(0, 11)
      ..lineTo(7, 29)
      ..close();
    final path = Path.combine(
      PathOperation.union,
      Path()
        ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(17))),
      tail,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: active
              ? const [Color(0xfffff5bc), Color(0xffffb83d)]
              : const [Color(0xff224941), Color(0xff0b302b)],
        ).createShader(rect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = active ? cream : const Color(0xff52756a),
    );
  }

  @override
  bool shouldRepaint(_Speech old) => old.active != active;
}
