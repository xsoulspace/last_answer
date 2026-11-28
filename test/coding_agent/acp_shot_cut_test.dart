import 'package:flutter_test/flutter_test.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';
import 'package:lastanswer/data_agents/acp/acp_shot_session.dart';

AcpShotBeat _beat(
  final int number,
  final String author,
  final String text, {
  final int? replyTo,
}) => AcpShotBeat(number: number, author: author, text: text, replyTo: replyTo);

List<AcpShotBeat> _chain(final int length) => <AcpShotBeat>[
  for (var i = 1; i <= length; i++)
    _beat(i, 'h', 't$i', replyTo: i == 1 ? null : i - 1),
];

void main() {
  test('the spine excludes a sibling that continues the same parent', () {
    final thread = <AcpShotBeat>[
      _beat(1, 'human', 'root'),
      _beat(2, 'actor', 'from-root', replyTo: 1),
      _beat(3, 'human', 'down', replyTo: 2),
      _beat(4, 'human', 'sibling', replyTo: 2),
    ];
    expect(acpReplySpine(thread, 3).map((final beat) => beat.number), <int>[
      1,
      2,
      3,
    ]);
    expect(acpReplySpine(thread, 4).map((final beat) => beat.number), <int>[
      1,
      2,
      4,
    ]);
  });

  test('a second child does not extend the shot of the first', () {
    final thread = <AcpShotBeat>[
      _beat(1, 'human', 'root'),
      _beat(2, 'actor', 'from-root', replyTo: 1),
      _beat(3, 'human', 'down', replyTo: 2),
      _beat(4, 'human', 'sibling', replyTo: 2),
    ];
    final first = projectAcpShot(acpReplySpine(thread, 3));
    final second = projectAcpShot(acpReplySpine(thread, 4));
    expect(acpShotExtends(first.numbers, second.numbers), isFalse);
    expect(
      longestExtendingShot(<AcpShotSession>[
        AcpShotSession(
          threadId: 't',
          actorId: 'a',
          sessionId: 's',
          shown: first.numbers,
          tip: first.numbers.last,
        ),
      ], second.numbers),
      isNull,
    );
  });

  test('the first child of the tip extends, and the delta is the suffix', () {
    final thread = <AcpShotBeat>[
      _beat(1, 'human', 'root'),
      _beat(2, 'actor', 'from-root', replyTo: 1),
      _beat(3, 'human', 'down', replyTo: 2),
    ];
    final shown = <int>[1, 2];
    final cut = projectAcpShot(acpReplySpine(thread, 3));
    expect(acpShotExtends(shown, cut.numbers), isTrue);
    expect(renderAcpShot(cut, prefix: shown.length), 'human: down');
    expect(renderAcpShot(cut), isNot(contains('Off this path')));
  });

  test('a long spine slides by a quantum and the next beat extends', () {
    final cut = projectAcpShot(acpReplySpine(_chain(25), 25));
    expect(cut.dropped, <int>[for (var i = 1; i <= 12; i++) i]);
    expect(cut.numbers.first, 13);
    expect(cut.numbers.last, 25);
    final prompt = renderAcpShot(cut);
    expect(
      prompt,
      startsWith(
        'Off this path, still in the journal: 1, 2, 3, 4, 5, 6, 7, '
        '8, 9, 10, 11, 12.',
      ),
    );
    expect(prompt, contains('h: t13'));
    expect(prompt, endsWith('h: t25'));
    expect(prompt, isNot(contains('h: t12')));

    final extended = projectAcpShot(acpReplySpine(_chain(26), 26));
    expect(acpShotExtends(cut.numbers, extended.numbers), isTrue);
    expect(renderAcpShot(extended, prefix: cut.numbers.length), 'h: t26');
    expect(
      renderAcpShot(extended, prefix: cut.numbers.length),
      isNot(contains('Off this path')),
    );

    final beforeSlide = projectAcpShot(acpReplySpine(_chain(36), 36));
    final afterSlide = projectAcpShot(acpReplySpine(_chain(37), 37));
    expect(beforeSlide.numbers.first, 13);
    expect(beforeSlide.numbers.last, 36);
    expect(afterSlide.numbers.first, 25);
    expect(afterSlide.numbers.last, 37);
    expect(acpShotExtends(beforeSlide.numbers, afterSlide.numbers), isFalse);
    final omitted = [for (var i = 1; i <= 24; i++) i].join(', ');
    expect(
      renderAcpShot(afterSlide),
      startsWith('Off this path, still in the journal: $omitted.'),
    );
  });

  test('a cycle and a missing parent stop the walk', () {
    final cycle = <AcpShotBeat>[
      _beat(1, 'h', 'a', replyTo: 2),
      _beat(2, 'h', 'b', replyTo: 1),
    ];
    expect(acpReplySpine(cycle, 1).map((final beat) => beat.number), <int>[
      2,
      1,
    ]);

    final missing = <AcpShotBeat>[_beat(2, 'h', 'child', replyTo: 99)];
    expect(acpReplySpine(missing, 2).map((final beat) => beat.number), <int>[
      2,
    ]);
  });
}
