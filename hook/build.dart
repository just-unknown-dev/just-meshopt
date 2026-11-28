import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

/// Builds meshoptimizer (from `src/meshoptimizer/`) and just_meshopt's C
/// layer (`src/jm/`) into one bundled library, `just_meshopt`.
///
/// Nothing is built unless the app asks for it in its own pubspec, so an app
/// that has just_meshopt only as a dependency of a dependency neither
/// compiles nor ships it:
///
/// ```yaml
/// hooks:
///   user_defines:
///     just_meshopt:
///       build: true
/// ```
///
/// Without it `MeshOpt.isAvailable` is false and says why.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    if (input.userDefines['build'] != true) return;
    final os = input.config.code.targetOS;
    final root = input.packageRoot;
    final sources = <String>[
      ...Directory.fromUri(root.resolve('src/meshoptimizer/'))
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.cpp'))
          .map((f) => f.path),
      File.fromUri(root.resolve('src/jm/jm_capi.cpp')).path,
    ]..sort();
    final isMsvc = os == OS.windows;
    await CBuilder.library(
      name: 'just_meshopt',
      assetName: 'just_meshopt',
      sources: sources,
      includes: [
        Directory.fromUri(root.resolve('src/meshoptimizer/')).path,
        Directory.fromUri(root.resolve('src/jm/')).path,
      ],
      defines: const {'JM_BUILD': null},
      flags: [
        if (isMsvc) ...['/GR-', '/fp:fast', '/wd4267', '/wd4244'],
        if (!isMsvc) ...['-fno-rtti', '-fno-exceptions', '-fvisibility=hidden'],
        if (os == OS.android) '-Wno-unused-command-line-argument',
      ],
      std: 'c++17',
      language: Language.cpp,
      libraries: [if (os == OS.android || os == OS.linux) 'm'],
      cppLinkStdLib: os == OS.android ? 'c++_static' : null,
      buildMode: BuildMode.release,
    ).run(input: input, output: output);
  });
}
