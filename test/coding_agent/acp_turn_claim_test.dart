import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_agents/acp/acp_turn_claim.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';

void main() {
  late Directory temp;
  late RealmControlStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('la_acp_claim_');
    final dir = Directory('${temp.path}/coordination');
    await dir.create(recursive: true);
    store = RealmControlStore(dir);
  });

  tearDown(() async {
    await temp.delete(recursive: true);
  });

  const threadId = 'thread-a';
  const actorId = 'grok-ungated';
  final now = DateTime.utc(2026, 11, 24, 20, 39);

  test('the first take wins and the second does not open a session', () async {
    final first = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now,
      ),
    );
    final second = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now.add(const Duration(seconds: 1)),
      ),
    );
    expect(first, isTrue);
    expect(second, isFalse);
  });

  test('a failure releases the claim and the next take wins', () async {
    await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now,
      ),
    );
    await store.transact(
      (final tx) => releaseAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
      ),
    );
    final again = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now.add(const Duration(minutes: 1)),
      ),
    );
    expect(again, isTrue);
  });

  test('a settled claim is not taken again', () async {
    await store.transact((final tx) {
      takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now,
      );
      settleAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now,
      );
    });
    final later = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now.add(acpTurnClaimStaleAfter + const Duration(minutes: 1)),
      ),
    );
    expect(later, isFalse);
  });

  test('a stale unsettled claim with no reply can be taken', () async {
    await store.transact((final tx) {
      tx.put(
        acpTurnClaimCollection,
        acpTurnClaimKey(threadId, 1, actorId),
        <String, Object?>{
          'threadId': threadId,
          'beat': 1,
          'actorId': actorId,
          'at': now.toIso8601String(),
        },
      );
    });
    final taken = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now.add(acpTurnClaimStaleAfter + const Duration(minutes: 1)),
      ),
    );
    expect(taken, isTrue);
  });

  test('a stale claim with a reply beat stays taken', () async {
    await store.transact((final tx) {
      tx
        ..put(
          acpTurnClaimCollection,
          acpTurnClaimKey(threadId, 1, actorId),
          <String, Object?>{
            'threadId': threadId,
            'beat': 1,
            'actorId': actorId,
            'at': now.toIso8601String(),
          },
        )
        ..put('thread_beats', '$threadId#2', <String, Object?>{
          'threadId': threadId,
          'beat': 2,
          'author': actorId,
          'replyTo': 1,
          'text': 'already',
        });
    });
    final taken = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now.add(acpTurnClaimStaleAfter + const Duration(minutes: 1)),
      ),
    );
    expect(taken, isFalse);
  });

  test('a continuation from a different parent is a different node', () async {
    // 1 human root
    // ├─ 2 actor, continues 1
    // │  ├─ 3 human, continues 2
    // │  └─ 5 actor, continues 2
    // └─ 4 human, continues 1 (sibling of 2)
    await store.transact((final tx) {
      void beat(final int number, final String author, final int? replyTo) {
        tx.put('thread_beats', '$threadId#$number', <String, Object?>{
          'threadId': threadId,
          'beat': number,
          'author': author,
          'text': 'n$number',
          if (replyTo != null) 'replyTo': replyTo,
        });
      }

      beat(1, 'human', null);
      beat(2, actorId, 1);
      beat(3, 'human', 2);
      beat(4, 'human', 1);
      beat(5, actorId, 2);
      settleAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now,
      );
      settleAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 2,
        actorId: actorId,
        now: now,
      );
    });

    final later = now.add(const Duration(minutes: 5));
    final downTheReply = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 3,
        actorId: actorId,
        now: later,
      ),
    );
    final siblingOfReply = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 4,
        actorId: actorId,
        now: later,
      ),
    );
    final againDown = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 3,
        actorId: actorId,
        now: later,
      ),
    );
    final parentAgain = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: later.add(acpTurnClaimStaleAfter),
      ),
    );
    final answeredBranch = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 2,
        actorId: actorId,
        now: later.add(acpTurnClaimStaleAfter),
      ),
    );

    // Continuing from 2 and continuing from 1 are both new nodes.
    // The actor's existing reply to 1 does not answer the sibling,
    // and the reply to 2 does not answer the child of 2.
    expect(downTheReply, isTrue);
    expect(siblingOfReply, isTrue);
    expect(againDown, isFalse);
    expect(parentAgain, isFalse);
    expect(answeredBranch, isFalse);
  });

  test('a fresh claim is not taken over', () async {
    await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now,
      ),
    );
    final taken = await store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: threadId,
        beat: 1,
        actorId: actorId,
        now: now.add(const Duration(minutes: 5)),
      ),
    );
    expect(taken, isFalse);
  });
}
