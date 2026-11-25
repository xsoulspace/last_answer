import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/data_agents/acp/acp_live_turn.dart';

void main() {
  test('null message ids stay in arrival order around a tool', () {
    final folder = AcpTurnFolder()
      ..apply(const AcpMessageSignal("I'll look"))
      ..apply(
        const AcpToolSignal(
          toolCallId: 'c1',
          title: 'shell',
          status: 'pending',
        ),
      )
      ..apply(
        const AcpToolSignal(
          toolCallId: 'c1',
          status: 'completed',
          contentLines: ['listed'],
        ),
      )
      ..apply(const AcpMessageSignal('The screenshot shows the dialog.'));

    final snap = folder.snapshot();
    expect(snap.segments, hasLength(3));
    expect(snap.segments[0], isA<AcpMessageSegment>());
    expect((snap.segments[0] as AcpMessageSegment).text, "I'll look");
    final tool = snap.segments[1] as AcpToolSegment;
    expect(tool.id, 'c1');
    expect(tool.title, 'shell');
    expect(tool.status, 'completed');
    expect(tool.preview, 'listed');
    expect(
      (snap.segments[2] as AcpMessageSegment).text,
      'The screenshot shows the dialog.',
    );
    expect(snap.prose, "I'll look\n\nThe screenshot shows the dialog.");
  });

  test('the same message id grows in place', () {
    final folder = AcpTurnFolder()
      ..apply(const AcpMessageSignal('A', messageId: 'm'))
      ..apply(
        const AcpToolSignal(
          toolCallId: 'c1',
          title: 'shell',
          status: 'in_progress',
        ),
      )
      ..apply(const AcpMessageSignal('B', messageId: 'm'));
    final messages = folder.snapshot().segments.whereType<AcpMessageSegment>();
    expect(messages.single.text, 'AB');
  });

  test('settled host text replaces the provisional buffer', () {
    final folder = AcpTurnFolder()
      ..apply(const AcpHostTextSignal(phase: 'delta', text: 'Hel'))
      ..apply(const AcpHostTextSignal(phase: 'delta', text: 'lo'));
    expect(folder.snapshot().prose, 'Hello');
    folder.apply(const AcpHostTextSignal(phase: 'settled', text: 'Hello'));
    final snap = folder.snapshot();
    expect(snap.prose, 'Hello');
    expect(snap.segments, hasLength(1));
    expect(snap.needsAttachment, isFalse);
  });

  test('a failed host turn keeps the provisional buffer', () {
    final folder = AcpTurnFolder()
      ..apply(const AcpHostTextSignal(phase: 'delta', text: 'Hel'))
      ..apply(const AcpHostTextSignal(phase: 'failed', text: 'Hello'));
    final message = folder.snapshot().segments.single as AcpMessageSegment;
    expect(message.text, 'Hel');
    expect(message.failed, isTrue);
    expect(folder.snapshot().needsAttachment, isTrue);
  });

  test('thought and tool preview caps stay visible', () {
    final folder = AcpTurnFolder()
      ..apply(AcpThoughtSignal('a' * (acpThoughtCap + 1)))
      ..apply(
        AcpToolSignal(
          toolCallId: 'c1',
          title: 'read',
          status: 'completed',
          contentLines: ['b' * (acpToolPreviewCap + 1)],
        ),
      );
    final snap = folder.snapshot();
    final thought = snap.segments[0] as AcpThoughtSegment;
    expect(thought.truncated, isTrue);
    expect(thought.text, '${'a' * acpThoughtCap}…');
    final tool = snap.segments[1] as AcpToolSegment;
    expect(tool.truncated, isTrue);
    expect(tool.preview, '${'b' * acpToolPreviewCap}…');
  });

  test('a later plan replaces entries and keeps its place', () {
    final folder = AcpTurnFolder()
      ..apply(
        const AcpPlanSignal([
          AcpPlanSignalEntry(content: 'look', status: 'pending'),
        ]),
      )
      ..apply(
        const AcpToolSignal(
          toolCallId: 'c1',
          title: 'shell',
          status: 'pending',
        ),
      )
      ..apply(
        const AcpPlanSignal([
          AcpPlanSignalEntry(content: 'look', status: 'completed'),
        ]),
      );
    final snap = folder.snapshot();
    expect(snap.segments.first, isA<AcpPlanSegment>());
    final plan = snap.segments.first as AcpPlanSegment;
    expect(plan.entries.single.status, 'completed');
    expect(snap.segments[1], isA<AcpToolSegment>());
  });

  test('a tool result lands on the matching open tool', () {
    final folder = AcpTurnFolder()
      ..apply(
        const AcpToolSignal(
          toolCallId: 'c1',
          title: 'shell',
          name: 'bash',
          status: 'in_progress',
        ),
      )
      ..apply(
        const AcpHostObservationSignal(
          label: 'shell',
          detail: 'listed two files',
          kind: 'toolResult',
        ),
      )
      ..apply(
        const AcpHostObservationSignal(
          label: 'other',
          detail: 'no row',
          kind: 'toolResult',
        ),
      );
    final tools = folder.snapshot().segments.whereType<AcpToolSegment>();
    expect(tools, hasLength(2));
    expect(tools.first.preview, 'listed two files');
    expect(tools.first.status, 'in_progress');
    expect(tools.last.id, 'obs:other');
    expect(tools.last.status, 'completed');
    expect(folder.activeToolTitle, 'shell');
  });

  test('a status observation attaches to the open tool', () {
    final folder = AcpTurnFolder()
      ..apply(const AcpToolSignal(toolCallId: 'c1', status: 'in_progress'))
      ..apply(
        const AcpHostObservationSignal(
          label: 'phase',
          detail: 'still reading',
          kind: 'status',
        ),
      );
    final tool = folder.snapshot().segments.single as AcpToolSegment;
    expect(tool.title, 'c1');
    expect(tool.preview, 'still reading');
  });

  test('an empty content list clears the preview', () {
    final folder = AcpTurnFolder()
      ..apply(
        const AcpToolSignal(
          toolCallId: 'c1',
          title: 'shell',
          contentLines: ['noise'],
        ),
      )
      ..apply(const AcpToolSignal(toolCallId: 'c1', contentLines: []));
    final tool = folder.snapshot().segments.single as AcpToolSegment;
    expect(tool.preview, isNull);
  });

  test('legacy deltas and a titled tool fold without a signal', () {
    final folder = AcpTurnFolder()
      ..applyUpdate(const AcpPromptUpdate(textDelta: 'Hello'))
      ..applyUpdate(const AcpPromptUpdate(textDelta: ', world'))
      ..applyUpdate(
        const AcpPromptUpdate(message: 'shell', toolStatus: 'completed'),
      );
    final snap = folder.snapshot();
    expect(snap.prose, 'Hello, world');
    expect(snap.needsAttachment, isTrue);
    final tool = snap.segments.whereType<AcpToolSegment>().single;
    expect(tool.title, 'shell');
    expect(tool.status, 'completed');
  });

  test('a single successful message needs no attachment', () {
    final snap = (AcpTurnFolder()..apply(const AcpMessageSignal('GATE-OK')))
        .snapshot();
    expect(snap.saysNothing, isFalse);
    expect(snap.needsAttachment, isFalse);
    expect(snap.prose, 'GATE-OK');
  });

  test('a tools-only turn says a space and keeps the attachment', () {
    final snap =
        (AcpTurnFolder()..apply(
              const AcpToolSignal(
                toolCallId: 'c1',
                title: 'shell',
                status: 'completed',
              ),
            ))
            .snapshot();
    expect(snap.prose.trim(), isEmpty);
    expect(snap.saysNothing, isFalse);
    expect(snap.needsAttachment, isTrue);
    final parsed = acpTurnOf([snap.attachment()]);
    expect(parsed!.segments.single, isA<AcpToolSegment>());
  });

  test('attachment json round-trips the segment order', () {
    final snap =
        (AcpTurnFolder()
              ..apply(const AcpThoughtSignal('hmm', messageId: 't'))
              ..apply(const AcpMessageSignal('Hi')))
            .snapshot();
    final parsed = acpTurnOf([snap.attachment()])!;
    expect(parsed.segments[0], isA<AcpThoughtSegment>());
    expect((parsed.segments[0] as AcpThoughtSegment).messageId, 't');
    expect((parsed.segments[1] as AcpMessageSegment).text, 'Hi');
  });
}
