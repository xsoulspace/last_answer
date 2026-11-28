/// The supervised ecsai world adapter — the SDK piece of the
/// supervisor-managed world design. Last Answer launches and stops the
/// machine's ONE harness world through the oka_supervisor LIBRARY
/// (`DesiredState` + `Supervisor.converge`), never through the oka exe
/// and never through plan files.
///
/// ONE declared service spec since harness ADR 0156: `ecsai-daemon` —
/// the daemon executable with `--mcp --local-mcp-seats --idle-exit-minutes
/// 0`, readiness gated on the daemon's OWN liveness truth (the owner
/// pointer file with a live recorded pid, read through the host
/// doctor's probe). The daemon is resident AND it is the executor's
/// owner: it starts the realm scheduler and its actor processes when
/// queued work may run, and that executor leaves when the queue drains
/// — so the app arms no scheduler and no executor ever needs a hand
/// start. (`startSupervisedEcsaiScheduler` stays as an EXPLICIT
/// standalone scheduler start; the world arm never mounts it.)
/// `startSupervisedWorld` converges the daemon in ONE pass. Stop is
/// declarative too: the supervisor record's identity drives a verified
/// stop ladder (a standalone scheduler record first when one exists,
/// then the daemon, with a pointer-pid SIGTERM fallback for daemons
/// started outside the supervisor; the converge API has no absent verb).
///
/// History — leg B gap G1 (2026-11-05) declared TWO components, daemon
/// AND a resident scheduler, because nothing else started the claimant
/// pump; that second component is retired by the daemon-owned executor.
///
/// Conditional-import law: `oka_supervisor` imports `dart:io`
/// transitively (through `oka_core`'s process machinery), so it can
/// never compile into a web build. The `io` variant serves mobile and
/// desktop; the web stub answers with named `unsupported` reports
/// instead of pretending. The pure argv grammar lives in
/// `supervised_world_commands.dart`, which BOTH variants export.
library;

export 'supervised_world_none.dart'
    if (dart.library.io) 'supervised_world_io.dart';
