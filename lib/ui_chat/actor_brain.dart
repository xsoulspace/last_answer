/// ADR 0023 §1a — an actor's brain binding.
///
/// A roster `ActorProfile.brainRef` names the model that speaks FOR the
/// actor. The same binding format serves humans minting actors from
/// Settings and the (later) actor-spawn path, so an identity is the same
/// kind of object whoever mints it.
///
/// Format:
/// - `local:<cast>[?key=value&…]` — a local MLX cast (macOS). `cast` is
///   `qwen` (the default Qwen3 snapshot), `lfm` (LFM2.5), or any cached
///   Qwen3 variant name (`qwen3-1.7b`, `qwen3-0.6b-bf16`, …). Keys are
///   sampling overrides: `temperature` (≥ 0) and `repetitionPenalty`
///   (≥ 1, HF semantics), plus the runtime-adapter binding: `lora` names a
///   PEFT/mlx-lm adapter safetensors file (a REGISTRY id — no `/` —
///   resolves under the loras root, see [resolveLoraAdapterPath]; a value
///   containing `/` is a filesystem path, used as-is) and `loraScale` is
///   the final `alpha / r` multiplier (default 1.0). Unknown keys are
///   ignored; malformed values fall back to the chat defaults — a binding
///   never fails to parse. A `lora` registry id that names nothing makes
///   the whole ref resolve to null (a binding to an adapter this machine
///   does not have names nothing), while a filesystem path is checked at
///   attach time (a missing file is a named generate-time error).
/// - `openrouter:<model-id>` — a hosted OpenRouter model.
/// - `cast:<palette-entry-id>` — a rung of the DISCOVERED ecsai palette
///   (phase G6): the entry's provider transport, endpoint and credential
///   env name come from the config document, never from here. A builtin
///   local name (`cast:qwen`) routes to the local engine; an
///   `openai_compatible` or `openrouter` provider rides the hosted wire
///   with the palette's base_url. An entry the palette does not declare
///   resolves to null — the ref names nothing this world serves.
/// - `subscription:<provider-id>/<model-id>` — a subscription provider
///   (ADR 0031: ChatGPT plan, Grok plan). The model is this actor's.
///   The device account is resolved at generate time and is never
///   written back as a global selected model. A provider this device
///   cannot run (signed out, plan off, unknown id) resolves to null.
/// - `acp:<model-id>` — provider `acp`. The model is one launchable
///   agent (`grok`, `codex`, a saved server key). The actor host runs
///   the session. The ref does not mint an actor.
///
/// Local casts are deliberately first-class: small context windows are
/// the designed-for condition. Their engine lives on ONE persistent
/// background isolate (weights load there once per app run; generates
/// queue through the isolate's port — two bots sharing one engine just
/// queue, now without ever touching the UI isolate).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File, Platform;
import 'dart:isolate';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:headless_core/headless_core.dart' hide ChatMessage;
import 'package:http/http.dart' as http;
import 'package:lastanswer/data_journal/palette_lanes.dart';
import 'package:lastanswer/ui_models/local_runtime_ledger.dart';
import 'package:xsoulspace_inference_core/xsoulspace_inference_core.dart';
import 'package:xsoulspace_inference_mlx_native/xsoulspace_inference_mlx_native.dart'
    if (dart.library.js_interop) 'actor_brain_mlx_stub.dart';
import 'package:xsoulspace_inference_openrouter/xsoulspace_inference_openrouter.dart';

/// Chat brains are not greedy: the echo evidence pinned pure-argmax decode
/// as the degenerate attractor, so a local chat cast decodes at this
/// temperature unless its binding overrides it. A future coding lane may
/// pin 0.0 explicitly.
const defaultChatTemperature = 0.7;

/// Mild HF/CTRL repetition penalty for local chat casts — the second half
/// of the echo evidence. 1.0 (off) is one query parameter away.
const defaultChatRepetitionPenalty = 1.1;

/// One generation plus the tool calls that produced it. Brains without a
/// native tool channel return an empty [toolCalls] and let the host parse
/// declared action envelopes out of [text] — the same contract the local
/// models were bench-proven on (ADR 0121).
final class BrainToolResult {
  const BrainToolResult({
    required this.text,
    this.toolCalls = const <ToolCall>[],
    this.meta = const <String, Object?>{},
  });

  final String text;
  final List<ToolCall> toolCalls;
  final Map<String, Object?> meta;
}

/// One conversation turn as the brain sees it: the actor's own past
/// utterances are assistant turns, everyone else's are user turns.
final class BrainTurn {
  const BrainTurn({required this.fromMe, required this.content});
  final bool fromMe;
  final String content;
}

/// One actor's generation binding: a persona-agnostic conversation call.
abstract interface class ActorBrain {
  /// The brainRef this brain was built from.
  String get ref;

  /// Human-readable label for pickers and status rows.
  String get label;

  /// One completion over the conversation. Throws [BrainUnavailable]
  /// when the engine or credential is missing, [BrainGenerationFailed]
  /// on a failed call.
  Future<String> generate({
    required String system,
    required List<BrainTurn> turns,
  });

  /// Optional token-level stream for conversational callers. A brain that
  /// cannot stream keeps the null answer and the caller falls back to the
  /// awaited [generate]. Deltas are presentation-clean; the caller still
  /// writes ONE durable final beat.
  Stream<String>? streamGenerate({
    required String system,
    required List<BrainTurn> turns,
  });

  /// Tool-aware completion. The default keeps every existing brain usable:
  /// it answers as plain text with no calls, and the host still parses
  /// declared envelopes from that text. A brain with a native tool channel
  /// overrides this and passes [registry] to its inference client.
  Future<BrainToolResult> generateWithTools({
    required String system,
    required List<BrainTurn> turns,
    ToolRegistry? registry,
  }) async {
    final text = await generate(system: system, turns: turns);
    return BrainToolResult(text: text);
  }
}

/// The local part of a `local:` brainRef, parsed.
final class LocalBrainParams {
  const LocalBrainParams({
    required this.cast,
    this.temperature,
    this.repetitionPenalty,
    this.lora,
    this.loraScale,
  });

  /// The cast name (`qwen`, `lfm`, `qwen3-1.7b`, …).
  final String cast;

  /// Explicit sampling override; null = the chat default.
  final double? temperature;
  final double? repetitionPenalty;

  /// The RAW `lora=` binding value: a registry id (no `/` — resolved
  /// against the loras root by [resolveBrain]) or a filesystem path
  /// (containing `/`, used as-is). Null = the bare base weights.
  final String? lora;

  /// The parsed `loraScale=` multiplier; null = the engine default (1.0).
  final double? loraScale;
}

/// Parses the local binding grammar after `local:`: `<cast>[?k=v&…]`.
/// Tolerant by law: unknown keys are ignored, malformed values read as
/// unset (the defaults apply), an empty cast names nothing (null).
LocalBrainParams? parseLocalBrainRef(String brainRef) {
  final ref = brainRef.trim();
  if (!ref.startsWith('local:')) return null;
  var rest = ref.substring('local:'.length);
  var paramsPart = '';
  final query = rest.indexOf('?');
  if (query >= 0) {
    paramsPart = rest.substring(query + 1);
    rest = rest.substring(0, query);
  }
  final cast = rest.trim();
  if (cast.isEmpty) return null;
  double? temperature;
  double? repetitionPenalty;
  String? lora;
  double? loraScale;
  for (final pair in paramsPart.split('&')) {
    final eq = pair.indexOf('=');
    if (eq <= 0) continue; // no key, or bare junk: ignored
    final key = pair.substring(0, eq).trim();
    final value = pair.substring(eq + 1).trim();
    switch (key) {
      case 'temperature':
        temperature = double.tryParse(value);
      case 'repetitionPenalty':
        repetitionPenalty = double.tryParse(value);
      case 'lora' when value.isNotEmpty:
        lora = value;
      case 'loraScale':
        loraScale = double.tryParse(value);
      default:
        break; // unknown keys are ignored, never fatal
    }
  }
  return LocalBrainParams(
    cast: cast,
    temperature: temperature,
    repetitionPenalty: repetitionPenalty,
    lora: lora,
    loraScale: loraScale,
  );
}

/// The loras root a REGISTRY id resolves against when no explicit root is
/// injected: `~/.xsoulspace/loras` (the realm's shared adapter registry).
String defaultLoraRoot() {
  final home = Platform.environment['HOME'];
  return home == null || home.isEmpty
      ? '.xsoulspace/loras'
      : '$home/.xsoulspace/loras';
}

/// The default safetensors file name inside a registry adapter directory.
const _registryAdapterFileName = 'adapter.safetensors';

/// Resolves a `lora=` binding value to a filesystem path, or null when it
/// names nothing.
///
/// Two shapes, decided by the value itself:
/// - A value containing `/` is a FILESYSTEM PATH, used verbatim (relative
///   paths ride the process cwd; ABSOLUTE paths are allowed and logged —
///   a brainRef carrying one is visible in chats, so the log is the audit
///   trail). No `~` expansion and no URL decoding: a binding is plain text.
/// - Otherwise it is a REGISTRY id, resolved ONLY inside the loras root
///   (path traversal is refused by construction: an id must match
///   `[A-Za-z0-9][A-Za-z0-9._-]*`, so it can never name `..`, an absolute
///   path, or a nested directory). The deterministic resolution:
///   1. `<root>/<id>/adapter.safetensors` when that exact file exists;
///   2. else the lexicographically-first `*.safetensors` file DIRECTLY
///      inside `<root>/<id>/` (a flat, non-recursive scan — one id can
///      never reach outside its own directory);
///   3. else null — the ref names nothing this machine has.
String? resolveLoraAdapterPath(String raw, {String? root}) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  if (value.contains('/')) {
    if (value.startsWith('/')) {
      debugPrint('actor_brain: brainRef lora uses an absolute path: $value');
    }
    return value;
  }
  // Registry id shape guard: no separators, no traversal, not dot-names.
  final id = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$').firstMatch(value);
  if (id == null || value == '.' || value == '..') return null;
  final base = Directory(
    root == null || root.isEmpty ? defaultLoraRoot() : root,
  );
  final dir = Directory('${base.path}/$value');
  final defaultFile = File('${dir.path}/$_registryAdapterFileName');
  if (defaultFile.existsSync()) return defaultFile.path;
  if (!dir.existsSync()) return null;
  final candidates =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.safetensors'))
          .map((f) => f.path)
          .toList()
        ..sort();
  return candidates.isEmpty ? null : candidates.first;
}

/// One palette rung's wire facts, as the Models surface discovered them
/// (G6): everything a `cast:` brain needs to speak, and nothing more —
/// the palette document stays the only source of models.
final class CastBrainDecl {
  const CastBrainDecl({
    required this.id,
    required this.model,
    required this.transport,
    this.providerId,
    this.baseUrl,
    this.credentialEnv,
    this.maxOutputTokens,
    this.reasoningEffort,
    this.includeReasoning,
  });

  final String id;
  final String model;

  /// The palette provider this rung belongs to, when the document
  /// names one. The actor picker groups models under that provider.
  final String? providerId;

  /// The palette transport wire name (`openrouter`, `openai_compatible`,
  /// `system_one`) or `builtin` for the composition root's local lanes.
  final String transport;
  final String? baseUrl;

  /// The environment VARIABLE name holding the credential (the palette
  /// never carries values).
  final String? credentialEnv;
  final int? maxOutputTokens;
  final String? reasoningEffort;

  /// The declaration's include_reasoning flag (wave N2: the wire
  /// carries it; the old render dropped it).
  final bool? includeReasoning;

  bool get isBuiltinLocal =>
      transport == 'builtin' && builtinLaneIsLocal(builtinLaneFamily(id));
}

/// Reads a credential the way a GUI-spawned process must: the process
/// environment first (a terminal-launched app inherits the shell), then
/// the harness's flat EnvConfig stores (global, then project-local) —
/// the same precedence chain the harness actor lanes use
/// (`xsoulspace_inference_core` EnvConfig). Values are never logged.
String? readInferenceCredential(
  final String envName, {
  final String? Function()? resolveHome,
  final Map<String, String>? environment,
}) {
  if (envName.isEmpty) return null;
  final env = environment ?? Platform.environment;
  final direct = env[envName];
  if (direct != null && direct.isNotEmpty) return direct;
  final home = resolveHome?.call() ?? env['HOME'] ?? env['USERPROFILE'];
  final candidates = <String>[
    if (home != null && home.isNotEmpty)
      '$home/.config/xsoulspace/inference/config.json',
    '.xsoulspace/config.json',
  ];
  for (final path in candidates) {
    try {
      final file = File(path);
      if (!file.existsSync()) continue;
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) continue;
      final value = decoded[envName];
      if (value is String && value.isNotEmpty) return value;
    } on Object {
      // An unreadable store is an absence, never a crash.
    }
  }
  return null;
}

/// Builds the inference client for one actor's subscription model.
/// Null means this device cannot run that provider and model (the
/// account is absent, the plan is off, or the id is not a subscription
/// provider). The returned factory is called when the brain generates,
/// so a later token refresh is the client's own.
typedef ResolveSubscription =
    InferenceClient Function()? Function(String providerId, String model);

/// Resolves a brainRef to a live brain, or null when the ref names
/// nothing this build can run.
///
/// [loraRoot] injects the loras registry root (tests point it at a
/// fixture directory); null means [defaultLoraRoot]. A REGISTRY-id lora
/// that resolves to nothing makes the whole ref null (the binding names
/// nothing); a filesystem-path lora is validated at attach time instead.
ActorBrain? resolveBrain(
  String brainRef, {
  required String? Function() resolveOpenRouterApiKey,
  String? loraRoot,
  CastBrainDecl? Function(String entryId)? resolveCast,
  String? Function(String envName)? resolveCredential,
  ResolveSubscription? resolveSubscription,
}) {
  final ref = brainRef.trim();
  if (ref.startsWith('cast:')) {
    final entryId = ref.substring('cast:'.length).trim();
    if (entryId.isEmpty) return null;
    final decl = resolveCast?.call(entryId);
    if (decl == null) return null; // the palette names no such rung
    if (decl.isBuiltinLocal) {
      // A builtin cast IS the local lane: same engine, same law.
      return resolveBrain(
        'local:${decl.id}',
        resolveOpenRouterApiKey: resolveOpenRouterApiKey,
        loraRoot: loraRoot,
      );
    }
    if (decl.transport == 'builtin') {
      // The other builtins are OUT-OF-APP lanes: `afm` is Apple-provided;
      // `laya` is the System-One decision lane served by the laya-serve
      // SIDECAR (its laya-mlx checkpoint lives under
      // ~/.cache/xsoulspace — fetched from HF, not installed by this
      // app). In-app silence while no sidecar answers — never a fake
      // client (the unknown_local_cast black hole, N2).
      return null;
    }
    final credentialEnv = decl.credentialEnv;
    return PaletteCastBrain(
      decl: decl,
      reasoningOverride: brainParam(ref, 'reasoning'),
      resolveApiKey: () => credentialEnv == null
          ? null
          : (resolveCredential ?? readInferenceCredential)(credentialEnv),
    );
  }
  final subscription = parseSubscriptionBrainRef(ref);
  if (subscription != null) {
    final create = resolveSubscription?.call(
      subscription.providerId,
      subscription.model,
    );
    if (create == null) return null;
    return SubscriptionBrain(
      providerId: subscription.providerId,
      model: subscription.model,
      reasoningOverride: brainParam(ref, 'reasoning'),
      createClient: create,
    );
  }
  final local = parseLocalBrainRef(ref);
  if (local != null) {
    if (!mlxSupported) return null;
    switch (local.cast) {
      case 'qwen' || 'lfm':
        break; // the default casts always resolve when MLX is supported
      default:
        // A named variant must exist in the hub cache — a binding to a
        // model this machine never cached names nothing.
        if (resolveQwen3SnapshotVariant(local.cast) == null) return null;
    }
    String? loraPath;
    if (local.lora != null) {
      loraPath = resolveLoraAdapterPath(local.lora!, root: loraRoot);
      if (loraPath == null) return null;
    }
    return _LocalCastBrain._(
      ref: ref,
      cast: local.cast,
      temperature: local.temperature ?? defaultChatTemperature,
      repetitionPenalty:
          local.repetitionPenalty ?? defaultChatRepetitionPenalty,
      loraPath: loraPath,
      loraScale: local.loraScale ?? 1.0,
    );
  }
  if (ref.startsWith('openrouter:')) {
    // The grammar's params ride the ref (wave N2): the model id is the
    // BASE, the reasoning level is an override on the brain.
    final model = brainRefBase(ref).substring('openrouter:'.length).trim();
    if (model.isEmpty) {
      return null;
    }
    return OpenRouterBrain(
      model: model,
      reasoningOverride: brainParam(ref, 'reasoning'),
      resolveApiKey: resolveOpenRouterApiKey,
    );
  }
  return null;
}

/// Provider id for local ACP agents. A model under it is an agent id.
const acpProviderId = 'acp';

/// `acp:<modelId>`.
String acpBrainRef(final String modelId) => 'acp:${modelId.trim()}';

/// The model id of an `acp:` brain, or null when the ref is another scheme.
String? parseAcpBrainRef(final String brainRef) {
  final base = brainRefBase(brainRef.trim());
  if (!base.startsWith('acp:')) return null;
  final model = base.substring('acp:'.length).trim();
  return model.isEmpty ? null : model;
}

/// One provider in the actor picker, with the models it can run.
final class BrainProvider {
  const BrainProvider({
    required this.id,
    required this.label,
    required this.models,
  });

  final String id;
  final String label;
  final List<({String ref, String label})> models;
}

/// Groups flat brain refs into provider → model. Palette casts use
/// [castProviderOf] (rung id → provider id). A cast with no provider
/// lands under `palette`.
List<BrainProvider> groupBrainOptions(
  final List<({String ref, String label})> options, {
  final Map<String, String> castProviderOf = const {},
}) {
  final buckets = <String, List<({String ref, String label})>>{};
  final order = <String>[];
  final labels = <String, String>{};

  void add(final String id, final ({String ref, String label}) model) {
    final list = buckets.putIfAbsent(id, () {
      order.add(id);
      return <({String ref, String label})>[];
    });
    if (list.any((final row) => row.ref == model.ref)) return;
    list.add(model);
  }

  for (final option in options) {
    final ref = option.ref;
    final subscription = parseSubscriptionBrainRef(ref);
    if (subscription != null) {
      final split = option.label.split(' · ');
      if (split.length > 1) labels[subscription.providerId] = split.last;
      add(subscription.providerId, option);
      continue;
    }
    if (parseAcpBrainRef(ref) != null) {
      add(acpProviderId, option);
      continue;
    }
    if (ref.startsWith('local:')) {
      add('local', option);
      continue;
    }
    if (ref.startsWith('openrouter:')) {
      add('openrouter', option);
      continue;
    }
    if (ref.startsWith('cast:')) {
      final rungId = ref.substring('cast:'.length);
      final provider = castProviderOf[rungId]?.trim() ?? '';
      add(provider.isEmpty ? 'palette' : provider, option);
      continue;
    }
    add('other', option);
  }

  String labelFor(final String id) {
    final given = labels[id];
    if (given != null && given.isNotEmpty) return given;
    return switch (id) {
      'local' => 'On-device',
      'openrouter' => 'OpenRouter',
      acpProviderId => 'ACP',
      'palette' => 'Palette',
      'other' => 'Other',
      _ => brainModelLabel(id: id),
    };
  }

  return <BrainProvider>[
    for (final id in order)
      BrainProvider(id: id, label: labelFor(id), models: buckets[id]!),
  ];
}

/// The rung id → provider id map the picker uses to nest palette models.
Map<String, String> castProviderIndex(final List<CastBrainDecl> rungs) =>
    <String, String>{
      for (final rung in rungs)
        if (rung.providerId != null && rung.providerId!.trim().isNotEmpty)
          rung.id: rung.providerId!.trim(),
    };

/// The brain options the runtime can offer a creator right now.
///
/// Lists every cached Qwen3 variant the hub cache can discover (labeled
/// with its parameter count) next to the default casts. The variant scan
/// is injectable so tests never touch a real cache. `local:qwen` already
/// names the default 0.6B 4-bit snapshot, so that one variant is not
/// listed twice.
List<({String ref, String label})> availableBrainOptions({
  required String defaultOpenRouterModel,
  List<CachedQwen3Snapshot> Function()? discoverQwen3Variants,
  List<CastBrainDecl> paletteRungs = const [],
  List<({String providerId, String model, String label})> subscriptionModels =
      const [],
  List<({String id, String label})> acpModels = const [],
  bool Function()? lfm2Discoverable,
}) {
  final variants = discoverQwen3Variants != null
      ? discoverQwen3Variants()
      : (mlxSupported
            ? listCachedQwen3Snapshots()
            : const <CachedQwen3Snapshot>[]);
  // `local:qwen` names the default 0.6B 4-bit snapshot specifically, so
  // the rung only lists when that snapshot is DISCOVERABLE (weights
  // resolve — the 2026-11-18 dangling-blob law): an option whose load
  // can only answer `snapshot absent` is a lie, not a choice. Once the
  // manager installs the 0.6B again, discovery names it and the rung
  // returns.
  final defaultQwenDiscoverable = variants.any(
    (final v) => v.refName == 'qwen3-0.6b',
  );
  // The LFM rung rides the SAME honesty law as the qwen default (the
  // 2026-11-18 dangling-blob law's lfm twin): an option whose load can
  // only answer `lfm2 snapshot absent` is a lie, not a choice. The
  // manager's LFM2.5 install (the shared hub cache IS the lane's
  // provisioning) makes it discoverable and the rung returns. The
  // probe is injectable (tests never touch a real $HOME).
  bool defaultLfm2Discoverable() {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    return resolveLfm2SnapshotDir(null) != null;
  }

  final lfmDiscoverable =
      mlxSupported && (lfm2Discoverable ?? defaultLfm2Discoverable)();
  return [
    if (mlxSupported) ...[
      if (defaultQwenDiscoverable)
        (ref: 'local:qwen', label: 'Qwen3 · local (MLX)'),
      if (lfmDiscoverable) (ref: 'local:lfm', label: 'LFM 2.5 · local (MLX)'),
      for (final variant in variants)
        if (variant.refName != 'qwen3-0.6b')
          (
            ref: 'local:${variant.refName}',
            label: '${_qwen3VariantLabel(variant)} · local (MLX)',
          ),
    ],
    if (defaultOpenRouterModel.isNotEmpty) ...[
      (
        ref: 'openrouter:$defaultOpenRouterModel',
        label: 'OpenRouter · $defaultOpenRouterModel',
      ),
    ],
    // The discovered palette's generative rungs (G6) — REMOTE casts
    // only. A builtin-transport rung rides the flip: the local MLX
    // lanes are already listed above with their spoken labels (the
    // plain `Qwen` / `LFM` rung entries duplicated them — the 2026-11-18
    // dedupe law), and the out-of-app builtins (AFM; laya via the
    // laya-serve sidecar) answer nothing in-app (the
    // unknown-local-cast black-hole law, N2) —
    // listing what the runtime cannot run here is a lie, not a choice.
    for (final rung in paletteRungs)
      if (rung.transport != 'builtin')
        (
          ref: 'cast:${rung.id}',
          label: brainModelLabel(id: rung.id, model: rung.model),
        ),
    // Subscription providers (ADR 0031). Each signed-in plan contributes
    // its own models; two actors can name two models of one plan, or
    // two different plans, without a shared selected-model pointer.
    for (final entry in subscriptionModels)
      if (entry.providerId.isNotEmpty && entry.model.isNotEmpty)
        (
          ref: subscriptionBrainRef(entry.providerId, entry.model),
          label: entry.label.isEmpty
              ? brainModelLabel(id: entry.providerId, model: entry.model)
              : entry.label,
        ),
    for (final model in acpModels)
      if (model.id.trim().isNotEmpty)
        (
          ref: acpBrainRef(model.id),
          label: model.label.trim().isEmpty ? model.id.trim() : model.label,
        ),
  ];
}

/// `qwen3-1.7b` → `Qwen3 1.7B`; `qwen3-0.6b-bf16` → `Qwen3 0.6B bf16`;
/// the dotted family carries its own prefix: `qwen3.5-0.8b` →
/// `Qwen3.5 0.8B` (a naive `qwen3-` strip would garble it into
/// "Qwen3 5-0.8B").
String _qwen3VariantLabel(CachedQwen3Snapshot variant) {
  const families = ['qwen3.5-', 'qwen3-'];
  final family = families.firstWhere(
    variant.refName.startsWith,
    orElse: () => 'qwen3-',
  );
  final tail = variant.refName.substring(family.length);
  final parts = tail.split('-');
  final size = parts.first.toUpperCase();
  final rest = parts.skip(1).join(' ');
  final base = family == 'qwen3.5-' ? 'Qwen3.5' : 'Qwen3';
  return rest.isEmpty ? '$base $size' : '$base $size $rest';
}

/// Local MLX casts are a macOS/Metal capability.
bool get mlxSupported => !kIsWeb && Platform.isMacOS;

/// Raised when a brain's engine or credential is absent.
final class BrainUnavailable implements Exception {
  const BrainUnavailable(this.reason);
  final String reason;
  @override
  String toString() => 'brain_unavailable: $reason';
}

/// Raised when a generate call fails.
final class BrainGenerationFailed implements Exception {
  const BrainGenerationFailed(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => 'brain_generation_failed: $code $message';
}

final class _LocalCastBrain implements ActorBrain {
  _LocalCastBrain._({
    required this.ref,
    required this.cast,
    required this.temperature,
    required this.repetitionPenalty,
    required this.loraPath,
    required this.loraScale,
  });

  @override
  final String ref;

  /// The cast name (after `local:`, before `?`).
  final String cast;
  final double temperature;
  final double repetitionPenalty;

  /// The RESOLVED adapter path (registry id or filesystem path through
  /// [resolveLoraAdapterPath]); null = the bare base weights. The isolate
  /// attaches it BEFORE the first generate that needs it and skips the
  /// re-attach while (path, scale) are unchanged.
  final String? loraPath;

  /// The adapter's final `alpha / r` multiplier ([resolveBrain] already
  /// applied the parse default).
  final double loraScale;

  @override
  String get label => switch (cast) {
    'qwen' => 'Qwen3 · local (MLX)',
    'lfm' => 'LFM 2.5 · local (MLX)',
    _ => () {
      final variant = listCachedQwen3Snapshots().firstWhere(
        (final c) => c.refName == cast,
        orElse: () => CachedQwen3Snapshot(
          refName: cast,
          paramLabel: cast,
          snapshotDir: '',
        ),
      );
      return '${_qwen3VariantLabel(variant)} · local (MLX)';
    }(),
  };

  @override
  Future<String> generate({
    required String system,
    required List<BrainTurn> turns,
  }) async {
    // The observation seam (2026-11-18 ledger law): the generate is
    // timed at its only host-side boundary, so the models surface can
    // show the run in flight and the last speed without any engine
    // change. Tokens are the reply-text estimate (the FFI carries no
    // counter) — the ledger renders it with the "≈" that honesty
    // requires.
    final ledger = LocalRuntimeLedger.instance;
    final watch = Stopwatch()..start();
    ledger.beginRun(cast);
    try {
      final reply = await _engineHost.generate(
        cast: cast,
        system: system,
        turns: turns,
        temperature: temperature,
        repetitionPenalty: repetitionPenalty,
        loraPath: loraPath,
        loraScale: loraScale,
      );
      final text = _checkedReply(reply);
      watch.stop();
      ledger.endRun(cast, tokens: approxTokens(text), elapsed: watch.elapsed);
      return text;
    } on Object catch (error) {
      watch.stop();
      ledger.failRun(cast, switch (error) {
        final BrainGenerationFailed failed =>
          '${failed.code} · ${failed.message}',
        final BrainUnavailable unavailable => unavailable.reason,
        _ => '$error',
      });
      rethrow;
    }
  }

  @override
  Future<BrainToolResult> generateWithTools({
    required String system,
    required List<BrainTurn> turns,
    ToolRegistry? registry,
  }) async {
    final ledger = LocalRuntimeLedger.instance;
    final watch = Stopwatch()..start();
    ledger.beginRun(cast);
    try {
      final reply = await _engineHost.generate(
        cast: cast,
        system: system,
        turns: turns,
        temperature: temperature,
        repetitionPenalty: repetitionPenalty,
        loraPath: loraPath,
        loraScale: loraScale,
        registry: registry,
      );
      final result = _checkedToolReply(reply);
      watch.stop();
      ledger.endRun(
        cast,
        tokens: approxTokens(result.text),
        elapsed: watch.elapsed,
      );
      return result;
    } on Object catch (error) {
      watch.stop();
      ledger.failRun(cast, switch (error) {
        final BrainGenerationFailed failed =>
          '${failed.code} · ${failed.message}',
        final BrainUnavailable unavailable => unavailable.reason,
        _ => '$error',
      });
      rethrow;
    }
  }

  @override
  Stream<String> streamGenerate({
    required String system,
    required List<BrainTurn> turns,
  }) {
    final controller = StreamController<String>.broadcast();
    unawaited(() async {
      try {
        await _engineHost.generate(
          cast: cast,
          system: system,
          turns: turns,
          temperature: temperature,
          repetitionPenalty: repetitionPenalty,
          loraPath: loraPath,
          loraScale: loraScale,
          onDelta: controller.add,
        );
        await controller.close();
      } on Object catch (error) {
        controller.addError(error);
        await controller.close();
      }
    }());
    return controller.stream;
  }
}

final class OpenRouterBrain implements ActorBrain {
  OpenRouterBrain({
    required this.model,
    required this._resolveApiKey,
    this.reasoningOverride,
  });

  @override
  Future<BrainToolResult> generateWithTools({
    required String system,
    required List<BrainTurn> turns,
    ToolRegistry? registry,
  }) async => BrainToolResult(
    text: await generate(system: system, turns: turns),
  );

  @override
  String get ref => 'openrouter:$model';

  @override
  String get label => 'OpenRouter · $model';

  /// OpenRouter model id (the part after the `openrouter:` prefix).
  final String model;

  /// The per-actor level from the brainRef grammar (wave N2).
  final String? reasoningOverride;
  final String? Function() _resolveApiKey;
  OpenRouterInferenceClient? _client;

  InferenceClient _effectiveClient() {
    final key = _resolveApiKey();
    if (key == null || key.isEmpty) {
      throw const BrainUnavailable('openrouter_api_key_missing');
    }
    return _client ??= OpenRouterInferenceClient(
      apiKey: key,
      defaultModel: model,
    );
  }

  @override
  Stream<String>? streamGenerate({
    required String system,
    required List<BrainTurn> turns,
  }) => null;

  @override
  Future<String> generate({
    required String system,
    required List<BrainTurn> turns,
  }) async {
    final result = await _effectiveClient().infer(
      _renderRequest(
        system: system,
        turns: turns,
        // Chat is not greedy anywhere: hosted casts get the same chat
        // temperature. The repetition penalty stays opt-in for hosted
        // models (they handle repetition natively; the echo evidence was
        // a local-cast fact).
        temperature: defaultChatTemperature,
        repetitionPenalty: null,
        // Wave N2: the per-actor level rides the ref grammar.
        reasoningEffort: reasoningOverride,
      ),
    );
    return _checkedResult(result);
  }
}

/// One actor speaking through a signed-in subscription provider.
/// The model is the actor's brainRef. The account is the device's,
/// read when the client is created, and selecting this model does not
/// change any other actor's model.
final class SubscriptionBrain implements ActorBrain {
  SubscriptionBrain({
    required this.providerId,
    required this.model,
    required this.createClient,
    this.reasoningOverride,
  });

  @override
  Future<BrainToolResult> generateWithTools({
    required String system,
    required List<BrainTurn> turns,
    ToolRegistry? registry,
  }) async => BrainToolResult(
    text: await generate(system: system, turns: turns),
  );

  final String providerId;
  final String model;
  final InferenceClient Function() createClient;
  final String? reasoningOverride;
  InferenceClient? _client;

  @override
  String get ref => subscriptionBrainRef(providerId, model);

  @override
  String get label => brainModelLabel(id: providerId, model: model);

  InferenceClient _effectiveClient() => _client ??= createClient();

  @override
  Stream<String>? streamGenerate({
    required String system,
    required List<BrainTurn> turns,
  }) => null;

  @override
  Future<String> generate({
    required String system,
    required List<BrainTurn> turns,
  }) async {
    final result = await _effectiveClient().infer(
      _renderRequest(
        system: system,
        turns: turns,
        temperature: defaultChatTemperature,
        repetitionPenalty: null,
        reasoningEffort: reasoningOverride,
      ),
    );
    return _checkedResult(result);
  }
}

/// A palette rung as a conversational brain (G6): the openai-compatible
/// wire through the same client the OpenRouter lane uses, pointed at the
/// palette's endpoint. The credential is the palette's env NAME resolved
/// at generate time (a key rotated or added later takes effect without
/// re-resolving the brain); its absence is the typed [BrainUnavailable],
/// never a silent empty key.
final class PaletteCastBrain implements ActorBrain {
  PaletteCastBrain({
    required this.decl,
    required this.resolveApiKey,
    this.httpClient,
    this.reasoningOverride,
  });

  @override
  Future<BrainToolResult> generateWithTools({
    required String system,
    required List<BrainTurn> turns,
    ToolRegistry? registry,
  }) async => BrainToolResult(
    text: await generate(system: system, turns: turns),
  );

  final CastBrainDecl decl;
  final String? Function() resolveApiKey;

  /// The per-actor level from the brainRef grammar (wave N2): it
  /// overrides the model's declaration for THIS actor only.
  final String? reasoningOverride;

  /// Test seam: the wire client under the OpenAI-compatible lane.
  final Object? httpClient;
  OpenRouterInferenceClient? _client;

  @override
  String get ref => 'cast:${decl.id}';

  @override
  String get label => brainModelLabel(id: decl.id, model: decl.model);

  InferenceClient _effectiveClient() {
    final key = resolveApiKey();
    if (key == null || key.isEmpty) {
      throw BrainUnavailable(
        'cast_credential_absent:${decl.credentialEnv ?? 'unnamed'}',
      );
    }
    return _client ??= OpenRouterInferenceClient(
      apiKey: key,
      defaultModel: decl.model,
      baseUrl: decl.baseUrl ?? 'https://openrouter.ai/api/v1',
      httpClient: httpClient as http.Client?,
    );
  }

  @override
  Stream<String>? streamGenerate({
    required String system,
    required List<BrainTurn> turns,
  }) => null;

  @override
  Future<String> generate({
    required String system,
    required List<BrainTurn> turns,
  }) async {
    final result = await _effectiveClient().infer(
      _renderRequest(
        system: system,
        turns: turns,
        temperature: defaultChatTemperature,
        repetitionPenalty: null,
        // The per-actor level (brainRef grammar) overrides the model's
        // declaration; the declaration is the default (the Zed law).
        reasoningEffort: reasoningOverride ?? decl.reasoningEffort,
        includeReasoning: decl.includeReasoning,
      ),
    );
    return _checkedResult(result);
  }
}

/// Both wire shapes on one call: chat-native providers (the local MLX
/// casts) render `messages` through their own templates and ignore the
/// prompt; prompt-composing providers (OpenRouter) fold
/// `systemPrompt`+`prompt` and ignore `messages`. Each kind takes the
/// shape it speaks; neither double-renders.
InferenceRequest _renderRequest({
  required String system,
  required List<BrainTurn> turns,
  required double? temperature,
  required double? repetitionPenalty,
  String? reasoningEffort,
  bool? includeReasoning,
}) {
  final transcript = [
    for (final turn in turns)
      '${turn.fromMe ? 'you' : 'other'}: ${turn.content}',
  ].join('\n');
  return InferenceRequest(
    prompt: transcript.isEmpty
        ? 'Say your first message.'
        : '$transcript\nReply as one message.',
    systemPrompt: system,
    temperature: temperature,
    repetitionPenalty: repetitionPenalty,
    // Wave N2 — the declared/per-actor reasoning rides the wire: the
    // old render dropped both fields, so a palette declaration never
    // reached the provider through the in-app brains.
    reasoningEffort: reasoningEffort,
    includeReasoning: includeReasoning,
    messages: [
      ChatMessage.system(system),
      for (final turn in turns)
        if (turn.fromMe)
          ChatMessage.assistant(turn.content)
        else
          ChatMessage.user(turn.content),
    ],
  );
}

/// Maps a wire result to text or the typed brain errors.
String _checkedResult(InferenceResult<InferenceResponse> result) {
  if (!result.success) {
    final error = result.error;
    throw BrainGenerationFailed(
      error?.code ?? 'unknown',
      error?.message ?? 'no message',
    );
  }
  // The core already cleaned ChatML tokens, think spans and tool envelopes
  // out of `presentationText`; the verbatim `rawOutput` is evidence, not an
  // answer. Sending raw text to a beat is how `<|endoftext|>` leaked live.
  return result.data?.presentationText ?? result.data?.rawOutput ?? '';
}

/// Maps the engine isolate's reply to text or the typed brain errors.
String _checkedReply(Map<String, Object?> reply) =>
    _checkedToolReply(reply).text;

/// The tool-aware sibling of [_checkedReply]: keeps the parsed calls so
/// the host can execute them. Execution is NEVER done in the isolate.
BrainToolResult _checkedToolReply(Map<String, Object?> reply) {
  if (reply['ok'] == true) {
    return BrainToolResult(
      text: reply['text'] as String? ?? '',
      toolCalls: [
        for (final raw in (reply['toolCalls'] as List? ?? const <Object?>[]))
          if (raw is Map) ToolCall.fromJson(Map<String, dynamic>.from(raw)),
      ],
    );
  }
  final code = '${reply['code'] ?? 'unknown'}';
  final message = '${reply['message'] ?? 'no message'}';
  if (reply['retryable'] == true) {
    // The lazy weight load (or the isolate itself) is not there yet —
    // the same typed unavailability the direct client used to answer.
    throw BrainUnavailable(message);
  }
  throw BrainGenerationFailed(code, message);
}

// ---------------------------------------------------------------------------
// The engine isolate: ONE long-lived background isolate owns the local MLX
// clients. Weights load THERE (the expensive FFI — the old shape blocked
// the UI isolate 20–60 s per first load), and every generate queues
// through the command port, so the isolate's event loop serializes them:
// two bots sharing one engine just queue, off the UI isolate entirely.
// ---------------------------------------------------------------------------

/// One generate request over the port protocol (plain sendable maps).
Map<String, Object?> _engineRequest({
  required int id,
  required String cast,
  required String system,
  required List<BrainTurn> turns,
  required double? temperature,
  required double? repetitionPenalty,
  String? loraPath,
  double loraScale = 1.0,
  bool stream = false,
  ToolRegistry? registry,
}) => <String, Object?>{
  'id': id,
  'op': 'generate',
  'stream': stream,
  'cast': cast,
  'system': system,
  'turns': [
    for (final turn in turns)
      <String, Object?>{'fromMe': turn.fromMe, 'content': turn.content},
  ],
  'temperature': ?temperature,
  'repetitionPenalty': ?repetitionPenalty,
  'loraPath': ?loraPath,
  'loraScale': loraScale,
  // Sendable only: the engine isolate renders tool contracts into the
  // prompt and parses calls; EXECUTION stays on the host (ADR 0121).
  if (registry != null) 'tools': registry.getToolsJsons(),
};

/// Rebuild a prompt-only registry inside the engine isolate. The `execute`
/// callbacks never run there — they are host-side authority.
ToolRegistry? _toolRegistryFromWire(Object? raw) {
  if (raw is! List) return null;
  final registry = ToolRegistry();
  for (final entry in raw) {
    if (entry is! Map) continue;
    final name = '${entry['name'] ?? ''}';
    if (name.isEmpty) continue;
    registry.register(
      ToolDef(
        name: ToolName(name),
        description: '${entry['description'] ?? ''}',
        execute: (arguments) async => null,
      ),
    );
  }
  return registry;
}

BrainTurn _turnFromJson(Object? raw) => switch (raw) {
  final Map raw => BrainTurn(
    fromMe: raw['fromMe'] == true,
    content: '${raw['content'] ?? ''}',
  ),
  _ => const BrainTurn(fromMe: false, content: ''),
};

/// The real cast factory (runs inside the engine isolate): lazy clients,
/// one per cast per isolate lifetime, so weights load once. A named
/// Qwen3 variant resolves its snapshot dir here, off the UI isolate.
InferenceClient _realCastClient(String cast) => switch (cast) {
  'qwen' => MlxNativeTextClient.lazyQwen(),
  'lfm' => MlxNativeTextClient.lazyLfm2(),
  _ => () {
    final dir = resolveQwen3SnapshotVariant(cast);
    if (dir == null) {
      throw BrainUnavailable('unknown_local_cast:$cast');
    }
    return MlxNativeTextClient.lazyQwen(snapshotDir: dir, model: cast);
  }(),
};

/// Serves generate — and runtime-LoRA attach — requests SERIALLY: messages
/// arrive on the command port, queue, and run one at a time — the native
/// engine's own serialization, kept explicit so the ordering law holds by
/// construction. THE ATTACH→GENERATE PAIRING is a property of that queue:
/// an `attachLora` command is one job; a generate that names a lora runs
/// its ensure-attached step INLINE, ahead of `client.infer`, inside the
/// same job — so no attach can interleave with the generate it feeds and
/// no generate can decode on the bare base while its adapter attaches.
/// (The Rust side additionally folds the adapter digest into the engine's
/// weight identity, so its exact-prefix pool drops bare-base entries by
/// itself — the Dart-side records here exist to SKIP the re-attach when
/// (path, scale) are unchanged, not to invalidate caches.)
/// Static and injectable so tests run the same loop with a fake engine
/// in-process (no isolate needed to test the protocol).
final class BrainEngineServer {
  BrainEngineServer._(this._replies, this._newClient);

  final SendPort _replies;
  final InferenceClient Function(String cast) _newClient;
  final _clients = <String, InferenceClient>{};

  /// The attached adapter per cast — the skip-when-unchanged record
  /// (path, scale, digest, applied). A freshly built client always runs
  /// the bare base, so building one drops the record and the next
  /// lora-bearing generate re-attaches.
  final _attachedLora =
      <String, ({String path, double scale, String digest, int applied})>{};
  final _queue = <Map<String, Object?>>[];
  var _draining = false;

  /// The treadmill bound (2026-11-14): a local model decodes 100x
  /// slower than a remote one; unbounded port queues kept the machine
  /// generating forever while new beats kept arriving. At most this
  /// many requests WAIT (the running job is not counted); a deeper
  /// arrival gets the named busy refusal immediately.
  static const int _maxQueued = 8;

  static void serve({
    required SendPort replies,
    required InferenceClient Function(String cast) newClient,
  }) {
    final server = BrainEngineServer._(replies, newClient);
    final port = RawReceivePort(server._onMessage);
    replies.send(port.sendPort);
  }

  void _onMessage(Object? message) {
    if (message is! Map) return;
    final id = message['id'];
    if (_queue.length >= _maxQueued) {
      // Refuse at the door: retrying NOW cannot help (the lane is
      // saturated), so this rides the non-retryable branch and the
      // caller surfaces `engine_busy` instead of waiting forever.
      _replies.send(
        _engineReply(
          id: id is int ? id : null,
          code: 'engine_busy',
          message:
              'the local engine lane is saturated '
              '(${_queue.length} queued); back off and retry',
          retryable: false,
        ),
      );
      return;
    }
    _queue.add(Map<String, Object?>.from(message));
    if (!_draining) {
      _draining = true;
      unawaited(_drain());
    }
  }

  Future<void> _drain() async {
    while (_queue.isNotEmpty) {
      final request = _queue.removeAt(0);
      _replies.send(await _handle(request));
    }
    _draining = false;
    // A request landing between the last emptiness check and this reset
    // would otherwise never drain: re-check under the reset.
    if (_queue.isNotEmpty && !_draining) {
      _draining = true;
      unawaited(_drain());
    }
  }

  Future<Map<String, Object?>> _handle(Map<String, Object?> request) async {
    final id = request['id'];
    if (id is! int) {
      return _badRequest(id, 'unsupported engine request');
    }
    switch (request['op']) {
      case 'attachLora':
        return _handleAttachLora(id, request);
      case 'generate':
        return _handleGenerate(id, request);
      default:
        return _badRequest(id, 'unsupported engine request');
    }
  }

  /// The `attachLora` command: eagerly attach (or re-confirm) the adapter
  /// for one cast, replying with the engine's attachment record (`digest`
  /// + `applied`) so a host can surface adapter state without generating.
  Future<Map<String, Object?>> _handleAttachLora(
    int id,
    Map<String, Object?> request,
  ) async {
    final path = request['loraPath'];
    if (path is! String || path.isEmpty) {
      return _badRequest(id, 'attachLora needs a loraPath');
    }
    try {
      final cast = '${request['cast'] ?? ''}';
      final client = _clientFor(cast);
      final attachment = await _ensureLoraAttached(
        cast,
        client,
        path,
        _scaleOf(request),
      );
      return <String, Object?>{
        'id': id,
        'ok': true,
        'digest': attachment.digest,
        'applied': attachment.applied,
      };
    } on BrainUnavailable catch (error) {
      return _engineFailure(id, 'unavailable', error.reason, retryable: true);
    } on NativeLoraAttachUnavailable {
      return _engineFailure(id, 'lora_abi_missing', _loraAbiMissingMessage);
    } on Object catch (error) {
      return _engineFailure(id, 'lora_attach_failed', '$error');
    }
  }

  Future<Map<String, Object?>> _handleGenerate(
    int id,
    Map<String, Object?> request,
  ) async {
    try {
      final cast = '${request['cast'] ?? ''}';
      final client = _clientFor(cast);
      // THE explicit attach→generate pairing (see the class docs): when
      // the request names an adapter, the ensure-attached step runs HERE —
      // serialized ahead of infer by the very queue that dispatched this
      // job — and a failed attach REFUSES the generate with a named error,
      // never a bare-base decode pretending the adapter rode along.
      final loraPath = request['loraPath'] as String?;
      if (loraPath != null) {
        try {
          await _ensureLoraAttached(cast, client, loraPath, _scaleOf(request));
        } on NativeLoraAttachUnavailable {
          return _engineFailure(id, 'lora_abi_missing', _loraAbiMissingMessage);
        } on BrainUnavailable catch (error) {
          return _engineFailure(
            id,
            'unavailable',
            error.reason,
            retryable: true,
          );
        } on BrainGenerationFailed catch (error) {
          return _engineFailure(id, error.code, error.message);
        } on Object catch (error) {
          return _engineFailure(id, 'lora_attach_failed', '$error');
        }
      }
      // Token-level stream for the live typing line. The durable answer
      // stays ONE map at the end; deltas are presentation-only events and
      // never become beats. A client without native streaming keeps the
      // awaited path below.
      if (request['stream'] == true && client is MlxNativeTextClient) {
        try {
          final buffer = StringBuffer();
          await for (final slice in client.streamText(
            _renderRequest(
              system: '${request['system'] ?? ''}',
              turns: [
                for (final raw
                    in (request['turns'] as List? ?? const <Object?>[]))
                  _turnFromJson(raw),
              ],
              temperature: switch (request['temperature']) {
                final num value => value.toDouble(),
                _ => null,
              },
              repetitionPenalty: switch (request['repetitionPenalty']) {
                final num value => value.toDouble(),
                _ => null,
              },
            ),
          )) {
            buffer.write(slice);
            _replies.send(<String, Object?>{'id': id, 'delta': slice});
          }
          return <String, Object?>{
            'id': id,
            'ok': true,
            'text': buffer.toString(),
          };
        } on StateError {
          // Named `stream_unavailable`: fall through to the awaited path.
        }
      }
      final result = await client.infer(
        _renderRequest(
          system: '${request['system'] ?? ''}',
          turns: [
            for (final raw in (request['turns'] as List? ?? const <Object?>[]))
              _turnFromJson(raw),
          ],
          temperature: switch (request['temperature']) {
            final num value => value.toDouble(),
            _ => null,
          },
          repetitionPenalty: switch (request['repetitionPenalty']) {
            final num value => value.toDouble(),
            _ => null,
          },
          reasoningEffort: request['reasoningEffort'] as String?,
          includeReasoning: request['includeReasoning'] as bool?,
        ),
        toolRegistry: _toolRegistryFromWire(request['tools']),
      );
      if (!result.success) {
        final error = result.error;
        return <String, Object?>{
          'id': id,
          'ok': false,
          'code': error?.code ?? 'unknown',
          'message': error?.message ?? 'no message',
          // The lazy weight load answers `unavailable` retryable —
          // surfaced to the caller as BrainUnavailable, everything else
          // as BrainGenerationFailed (the same split as before).
          'retryable': error?.code == 'unavailable',
        };
      }
      return <String, Object?>{
        'id': id,
        'ok': true,
        'text': result.data?.presentationText ?? result.data?.rawOutput ?? '',
        if ((result.data?.toolCalls ?? const <ToolCall>[]).isNotEmpty)
          'toolCalls': [
            for (final call in result.data?.toolCalls ?? const <ToolCall>[])
              call.toJson(),
          ],
      };
    } on BrainUnavailable catch (error) {
      return <String, Object?>{
        'id': id,
        'ok': false,
        'code': 'unavailable',
        'message': error.reason,
        'retryable': true,
      };
    } on Object catch (error) {
      return <String, Object?>{
        'id': id,
        'ok': false,
        'code': 'engine_error',
        'message': '$error',
        'retryable': false,
      };
    }
  }

  static double _scaleOf(Map<String, Object?> request) =>
      switch (request['loraScale']) {
        final num value => value.toDouble(),
        _ => 1.0,
      };

  /// Resolves (and builds, once) the client for one cast. Building one
  /// drops the cast's attach record: a fresh engine runs the bare base.
  InferenceClient _clientFor(String cast) => _clients.putIfAbsent(cast, () {
    _attachedLora.remove(cast);
    return _newClient(cast);
  });

  /// THE attach→generate seam: makes (path, scale) the attached adapter
  /// of [cast]'s engine and returns the attachment record. Skips the
  /// native attach when the record says it is already attached (the Rust
  /// side is idempotent on (digest, scale); the skip only avoids the
  /// redundant file-hash round trip — on-disk changes are picked up on
  /// the first attach that names a different path or scale, and an
  /// engine rebuild resets the record). Named refusals, never silent
  /// ignores: [NativeLoraAttachUnavailable] on a dylib without the ABI,
  /// [BrainGenerationFailed](`lora_unsupported_engine`) on an engine
  /// client without an attach surface, [BrainUnavailable] when the lazy
  /// weight load is not there yet, and the engine's own message
  /// otherwise (a bad adapter file, a target the checkpoint lacks).
  Future<NativeLoraAttachment> _ensureLoraAttached(
    String cast,
    InferenceClient client,
    String path,
    double scale,
  ) async {
    final recorded = _attachedLora[cast];
    if (recorded != null && recorded.path == path && recorded.scale == scale) {
      return NativeLoraAttachment(
        digest: recorded.digest,
        applied: recorded.applied,
      );
    }
    if (client is! LoraAttachableInferenceClient) {
      throw const BrainGenerationFailed(
        'lora_unsupported_engine',
        'the cast engine client has no runtime-LoRA attach surface',
      );
    }
    if (!client.loraAttachSupported) {
      throw const NativeLoraAttachUnavailable();
    }
    final attachment = await client.attachLora(path, scale: scale);
    _attachedLora[cast] = (
      path: path,
      scale: scale,
      digest: attachment.digest,
      applied: attachment.applied,
    );
    return attachment;
  }

  /// The named refusal an old dylib earns, surfaced verbatim.
  static const _loraAbiMissingMessage =
      'the loaded native dylib predates the lora attach ABI; the adapter '
      'was NOT applied (refresh the native assets to attach adapters)';

  Map<String, Object?> _badRequest(Object? id, String message) =>
      <String, Object?>{
        'id': id is int ? id : null,
        'ok': false,
        'code': 'bad_request',
        'message': message,
        'retryable': false,
      };

  Map<String, Object?> _engineFailure(
    int id,
    String code,
    String message, {
    bool retryable = false,
  }) => <String, Object?>{
    'id': id,
    'ok': false,
    'code': code,
    'message': message,
    'retryable': retryable,
  };
}

/// The host side of the engine isolate: one per app run, respawned lazily
/// after a crash. Requests correlate by id; an isolate death fails the
/// pending batch with a retryable [BrainUnavailable] and the next
/// generate brings the isolate (and weights) back.
final class _EngineIsolateHost {
  _EngineIsolateHost._();
  static final _EngineIsolateHost instance = _EngineIsolateHost._();

  final _pending = <int, Completer<Map<String, Object?>>>{};
  final _deltas = <int, void Function(String)>{};
  var _nextId = 1;
  SendPort? _enginePort;
  Completer<SendPort>? _starting;

  Future<Map<String, Object?>> generate({
    required String cast,
    required String system,
    required List<BrainTurn> turns,
    required double? temperature,
    required double? repetitionPenalty,
    String? loraPath,
    double loraScale = 1.0,
    void Function(String)? onDelta,
    ToolRegistry? registry,
  }) async {
    final enginePort = await _ensureStarted();
    final id = _nextId++;
    final done = Completer<Map<String, Object?>>();
    _pending[id] = done;
    if (onDelta != null) _deltas[id] = onDelta;
    enginePort.send(
      _engineRequest(
        id: id,
        cast: cast,
        system: system,
        turns: turns,
        temperature: temperature,
        repetitionPenalty: repetitionPenalty,
        loraPath: loraPath,
        loraScale: loraScale,
        stream: onDelta != null,
        registry: registry,
      ),
    );
    try {
      return await done.future;
    } finally {
      _deltas.remove(id);
    }
  }

  Future<SendPort> _ensureStarted() {
    final live = _enginePort;
    if (live != null) return Future.value(live);
    final starting = _starting;
    if (starting != null) return starting.future;
    final ready = Completer<SendPort>();
    _starting = ready;
    final reply = RawReceivePort((final Object? message) {
      if (message is SendPort) {
        _enginePort = message;
        if (!ready.isCompleted) ready.complete(message);
      } else if (message is Map) {
        final id = switch (message['id']) {
          final int id => id,
          _ => null,
        };
        // A streaming delta is NOT a completion: forward it and keep
        // the request pending until the final map arrives.
        if (id != null && message['delta'] is String) {
          _deltas[id]?.call(message['delta']! as String);
          return;
        }
        final pending = id == null ? null : _pending.remove(id);
        pending?.complete(Map<String, Object?>.from(message));
      }
    });
    void failStart(Object error) {
      reply.close();
      _enginePort = null;
      _starting = null;
      if (!ready.isCompleted) ready.completeError(error);
    }

    unawaited(
      Isolate.spawn(
        _engineIsolateMain,
        reply.sendPort,
        onExit: _exitPort()?.sendPort,
      ).then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) => failStart(error),
      ),
    );
    return ready.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        failStart(const BrainUnavailable('engine_isolate_start_timeout'));
        throw const BrainUnavailable('engine_isolate_start_timeout');
      },
    );
  }

  RawReceivePort? _exitPort() {
    final port = RawReceivePort((final Object? message) {
      // The engine isolate died: fail everything pending as retryable
      // unavailability; the next generate respawns it (weights reload).
      _enginePort = null;
      _starting = null;
      for (final pending in _pending.values) {
        pending.complete(
          _engineReply(
            id: null,
            code: 'engine_isolate_dead',
            message: 'the local engine isolate exited',
          ),
        );
      }
      _pending.clear();
    });
    return port;
  }
}

Map<String, Object?> _engineReply({
  required int? id,
  required String code,
  required String message,
  bool retryable = true,
}) => <String, Object?>{
  'id': ?id,
  'ok': false,
  'code': code,
  'message': message,
  'retryable': retryable,
};

/// The engine isolate's entry point.
@pragma('vm:entry-point')
void _engineIsolateMain(SendPort replies) {
  BrainEngineServer.serve(replies: replies, newClient: _realCastClient);
}

/// The shared engine host (one isolate per app run owns the local casts).
final _EngineIsolateHost _engineHost = _EngineIsolateHost.instance;
