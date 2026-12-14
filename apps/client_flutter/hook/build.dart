import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';

// Builds the Rust bridge in core/bridge with Cargo and bundles it with the app
// as a native code asset. The crate pins its toolchain and targets in
// core/bridge/rust-toolchain.toml.
void main(List<String> args) async {
  await build(args, (input, output) async {
    await const FlutterRustBridgeNativeAssetsBuilder(
      cratePath: '../../core/bridge',
    ).run(input: input, output: output);
  });
}
