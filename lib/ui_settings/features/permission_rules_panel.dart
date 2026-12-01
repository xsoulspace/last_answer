import 'package:flutter/material.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_agents/permissions/permission_rule_store_holder.dart';

class PermissionRulesPanel extends StatefulWidget {
  const PermissionRulesPanel({super.key});

  @override
  State<PermissionRulesPanel> createState() => _PermissionRulesPanelState();
}

class _PermissionRulesPanelState extends State<PermissionRulesPanel> {
  static const _monoStyle = TextStyle(fontFamily: 'monospace', fontSize: 12);

  @override
  Widget build(final BuildContext context) {
    if (!PermissionRuleStoreHolder.isInitialized) {
      return const Text('permission store not loaded', style: _monoStyle);
    }
    final store = PermissionRuleStoreHolder.instance.store.store;
    final rules = store.rules;
    if (rules.isEmpty) {
      return const Text('no saved rulings', style: _monoStyle);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final rule in rules)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${rule.id} · ${rule.effect.name} · ${rule.scope} · '
                    '${rule.kinds.map((k) => k.wireName).join(',')}',
                    style: _monoStyle,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                LaButton(
                  variant: LaButtonVariant.ghost,
                  size: LaButtonSize.sm,
                  onPressed: () {
                    store.revoke(rule.id);
                    setState(() {});
                  },
                  child: const Text('[revoke]', style: _monoStyle),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
