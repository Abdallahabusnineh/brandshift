import 'dart:convert';
import 'dart:io';

import 'package:flutter_seasonal_branding/campaign.dart';

void main(List<String> args) {
  if (args.length != 3 || args.last != '--dry-run') {
    stderr.writeln(
      'Usage: dart run tool/merge.dart template.json rules.json --dry-run',
    );
    exitCode = 64;
    return;
  }
  final template =
      jsonDecode(File(args.first).readAsStringSync()) as Map<String, dynamic>;
  final source = File(args[1]).readAsStringSync();
  Rules.parse(source);
  final parameters =
      template.putIfAbsent('parameters', () => <String, dynamic>{}) as Map;
  final old = parameters['seasonal_rules'] as Map? ?? {};
  parameters['seasonal_rules'] = {
    ...old,
    'defaultValue': {'value': jsonEncode(jsonDecode(source))},
  };
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(template));
}
