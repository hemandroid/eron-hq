# Nimbus for C++

[This command-line app](src/main.cc) exercises the [ERON C API](../../cpp/include/eron_native.h) from C++17. Crashpad saves a local minidump on a fatal fault. The next launch sends the dump and a `native / nativeCrash` event. This demo has no handled-error button, watchdog or GUI.

## Build

Use an Apple silicon Mac with Xcode command-line tools or x86-64 Linux with a C++17 compiler. Install Git, Python 3, CMake 3.22+, Ninja and the build tools for Chromium's `depot_tools`. On Ubuntu install `build-essential cmake ninja-build git python3 curl ca-certificates libcurl4-openssl-dev`. Work in a Git clone because [CMake](CMakeLists.txt) embeds the commit.

```sh
git clone https://github.com/hemandroid/eron-hq.git
cd eron-hq
git clone --depth 1 https://chromium.googlesource.com/chromium/tools/depot_tools.git ../depot_tools
export PATH="$PWD/../depot_tools:$PATH"
gclient --version
```

Use an existing initialized `depot_tools` checkout on `PATH` if available. The next block selects the target in the same terminal. The [build script](../../cpp/tool/build_crashpad.sh) fetches the [pinned revision](../../cpp/CRASHPAD_VERSION) and dependencies. The first run needs internet access.

```sh
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) target=mac-arm64 ;;
  Linux-x86_64) target=linux-x64 ;;
  *) echo "Use macOS arm64 or Linux x86-64" ; exit 1 ;;
esac
cpp/tool/build_crashpad.sh "$target"
cmake -S examples/cpp_nimbus -B examples/cpp_nimbus/build -G Ninja \
  -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCRASHPAD_OUT="$PWD/cpp/out/$target"
cmake --build examples/cpp_nimbus/build
```

Keep `crashpad_handler` beside `cpp_nimbus`. macOS also produces `cpp_nimbus.dSYM`. Linux uses the executable's debug information.

## Crash and recover

1. Start the [local test listener](../../guide/README.md#local-test-listener) from the clone root in another terminal. Use a disposable directory for pending reports. The function below isolates the demo from your usual desktop profile. Run it from `eron-hq`.

```sh
demo_home=$(mktemp -d)
nimbus_demo() {
  HOME="$demo_home" XDG_DATA_HOME="$demo_home" \
    ERON_ENDPOINT=http://127.0.0.1:47831/ingest ERON_APP_TOKEN=fake-token \
    examples/cpp_nimbus/build/cpp_nimbus "$@"
}
nimbus_demo
```

2. Run `nimbus_demo checkout`. The demo deliberately reads a null pointer. Wait for termination, then run `nimbus_demo` without arguments in the **same shell**. Repeat with `nimbus_demo sync` for a deliberate abort, followed by `nimbus_demo`. Run the commands separately so the expected nonzero crash status does not prevent recovery.
3. [Inspect uploads](../../guide/README.md#check-a-report). Expect two `.dmp` files and two `native / nativeCrash` rows after both cycles. A successful flush alone cannot prove that a crash occurred. The listener does not decode symbols. Keep dumps private and remove the test directories when done.

Without the wrapper the database lives under `~/Library/Application Support/cpp_nimbus/crashpad` on macOS or `$XDG_DATA_HOME/cpp_nimbus/crashpad` on Linux (default `~/.local/share`). Use a separate HTTPS test server for decoding and notifications. See the [native guide](../../guide/getting-started-native.md) for Breakpad and release symbols.

## Add ERON to your executable

For an app alongside the clone, after `add_executable(app ...)` use the following in `CMakeLists.txt`. Configure with `-DCRASHPAD_OUT` pointing at the same absolute build directory used above.

```cmake
add_subdirectory("../eron-hq/cpp" eron-build)
target_link_libraries(app PRIVATE eron_native)
eron_copy_handler(app)
```

Start once early in `main`. Pass a writable private directory you have already created, the exact build commit and `"macos"` or `"linux"`. The final null pointer selects the adjacent handler. Allow outbound HTTPS in sandboxed apps.

```cpp
#include "eron_native.h"

int startCapture(const char* endpoint, const char* token, const char* commit,
                 const char* platform, const char* directory) {
    const eron_native_config config = {
        endpoint, token, "1.0.0", commit, platform, directory, nullptr
    };
    return eron_native_start(&config);
}
```

Check for `ERON_NATIVE_OK`. Long-running apps can upload on startup. For a short-lived program call `eron_native_flush(15000)` before normal exit. Validate with the demo or a disposable test executable. For Dart desktop apps see [Flutter Nimbus](../flutter_nimbus/README.md).

## Tests and troubleshooting

From the clone root with `target` still set, run the native unit and crash/relaunch tests.

```sh
cmake -S cpp -B cpp/build -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DCRASHPAD_OUT="$PWD/cpp/out/$target"
cmake --build cpp/build
ctest --test-dir cpp/build --output-on-failure
```

- **gn not found** or **python3_bin_reldir.txt not found**. Put `depot_tools` on `PATH`, initialize it with `gclient --version` and retry. Keep the fetched `cpp/third_party/crashpad` headers with the matching output.
- **Exit 2 before capture**. Check both environment values, the database directory and the command spelling. **Upload still running** means the flush did not complete successfully. Check the listener and retry without a crash argument using the same directory.
