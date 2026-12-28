# Getting started: C and C++ apps (macOS, Linux)

For a local test without accounts, [build and run Nimbus](../examples/cpp_nimbus/README.md). For the server workflow below use a dedicated test project and channel.

1. **Install the CLI.** Install it from the repository:

   ```sh
   dart pub global activate --source git https://github.com/hemandroid/eron-hq.git --git-path packages/eron_cli
   ```

2. **Create your server.** `eron create my_server`, answering the wizard ([quick start](../packages/eron_cli/README.md#quick-start)).
3. **Run it locally.** In `my_server`, run `eron engine fetch` once, then `eron run`. The compiled server decodes C and C++ crashes with Breakpad's `minidump_stackwalk`. The Docker image includes it; to run the server outside Docker (`eron run`), build Breakpad once at tag `v2026.07.24` and point the server at it:

   ```sh
   git clone --depth 1 --branch v2026.07.24 https://chromium.googlesource.com/breakpad/breakpad ~/breakpad
   (cd ~/breakpad && ./configure && make src/processor/minidump_stackwalk)
   export MINIDUMP_STACKWALK=$HOME/breakpad/src/processor/minidump_stackwalk
   ```

   On Linux, also clone `linux-syscall-support` before you run `./configure`:

   ```sh
   git clone https://chromium.googlesource.com/linux-syscall-support ~/breakpad/src/third_party/lss
   git -C ~/breakpad/src/third_party/lss checkout 29164a80da4d41134950d76d55199ea33fbb9613
   ```

   Without the tool, tickets are still filed, but they have no stack trace. With the tool but without symbols (step 8), frames show only module offsets.
4. **Add the library.** Crashpad must be built before CMake configures the library, so clone the repository once and build Crashpad for your target (`mac-arm64` or `linux-x64`; needs [depot_tools](https://commondatastorage.googleapis.com/chrome-infra-docs/flat/depot_tools/docs/html/depot_tools_tutorial.html) on `PATH`, and `libcurl4-openssl-dev` on Linux):

   ```sh
   git clone https://github.com/hemandroid/eron-hq.git ~/eron-native
   gclient --version
   ~/eron-native/cpp/tool/build_crashpad.sh mac-arm64
   ```

   On Linux replace `mac-arm64` with `linux-x64`. Then in your `CMakeLists.txt` after defining the `app` executable:

   ```cmake
   include(FetchContent)
   FetchContent_Declare(eron_native
     GIT_REPOSITORY "https://github.com/hemandroid/eron-hq.git"
     GIT_TAG main
     SOURCE_SUBDIR cpp)
   FetchContent_MakeAvailable(eron_native)
   target_link_libraries(app PRIVATE eron_native)
   eron_copy_handler(app)
   ```

   `SOURCE_SUBDIR cpp` builds the library from the `cpp/` folder of the repository. For reproducible builds, set `GIT_TAG` to a commit SHA instead of `main`, and check out the same commit in `~/eron-native`.

   Configure with `-DCRASHPAD_OUT=$HOME/eron-native/cpp/out/<target> -DFETCHCONTENT_SOURCE_DIR_ERON_NATIVE=$HOME/eron-native`, so CMake uses the clone that holds the Crashpad build instead of downloading a second copy. `eron_copy_handler` puts `crashpad_handler` next to your executable.
5. **Start it.** Early in `main`:

   ```c
   #include "eron_native.h"

   eron_native_config config = {endpoint, app_token, "1.0.0", commit_sha, "macos", database_dir, NULL};
   if (eron_native_start(&config) != ERON_NATIVE_OK) { /* report and carry on */ }
   ```

   `database_dir` must be app-private and writable. `commit_sha` selects the symbols on the server.
6. **Send a test crash.** `eron test-crash --dir my_server`, then use the [disposable demo](../examples/cpp_nimbus/README.md#crash-and-recover) to test a fatal fault and relaunch. Its default listener only verifies local delivery. Use your dedicated server endpoint and token to test ticket creation.
7. **See the Jira ticket and Slack alert.**
8. **For release builds,** build with debug info (`-DCMAKE_BUILD_TYPE=RelWithDebInfo`). On macOS, also run `dsymutil` on the executable, so the build folder holds its `.dSYM`. Install `dump_syms` once (with Homebrew, `brew install rust` gives you `cargo`):

   ```sh
   cargo install dump_syms --locked --version 2.3.9
   export PATH="$HOME/.cargo/bin:$PATH"
   ```

   Then run `eron bundle-symbols --native build` ([releasing an app](../packages/eron_cli/README.md#releasing-an-app)). Tickets then show function names with file and line for your code.
