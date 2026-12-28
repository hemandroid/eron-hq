# ERON guide

When an app crashes in production, ERON turns the crash into a ready-to-work Jira ticket: the decoded stack trace, the root cause, reproduction steps, a suggested fix and acceptance criteria, with a Slack alert. A small package in your app sends each crash to a server your team runs in its own cloud, with its own Jira, Slack and AI model.

## Choose an example

For a first run, use a disposable emulator, simulator or desktop profile and synthetic data. You need Git, Python 3 and the platform tools in the example. No ERON server or external accounts are required. Use the integration guides when you are ready to connect a separate test server.

| Platform | Example | Integration |
|---|---|---|
| Native Android | [Compose app](../examples/android_nimbus/README.md) | [Android](getting-started-android.md) |
| Native iOS | [SwiftUI app](../examples/ios_nimbus/README.md) | [iOS and macOS](getting-started-apple.md) |
| Flutter | [Mobile and desktop](../examples/flutter_nimbus/README.md) | [Flutter](getting-started-flutter.md) |
| Android add-to-app | [Host](../examples/android_flutter_hybrid/README.md) | [Flutter module](../examples/android_flutter_hybrid/flutter_module/README.md) |
| iOS add-to-app | [Host](../examples/ios_flutter_hybrid/README.md) | [Flutter module](../examples/ios_flutter_hybrid/flutter_module/README.md) |
| Desktop C++ | [Crashpad demo](../examples/cpp_nimbus/README.md) | [C and C++](getting-started-native.md) |

## Local test listener

From the root of a fresh clone, run this in a **separate terminal**. Leave it open for one example at a time. The [test server](../cpp/tool/fake_ingest.py) binds only to `127.0.0.1`. It needs an existing output directory. The token below is the fixture's own test value.

```sh
out=$(mktemp -d)
echo "$out"
python3 cpp/tool/fake_ingest.py --port 47831 --out "$out" --token fake-token
```

Use `http://127.0.0.1:47831/ingest` on the same machine or iOS Simulator. Android Emulator uses `10.0.2.2` or the port reversal in the Flutter example. Physical devices need a reachable test server over HTTPS. Use fresh app data to avoid retrying an old queue against the wrong listener.

### Check a report

After triggering an event, press Ctrl-C in the listener terminal and run the following **in that terminal**. Restart the listener before another test. Keep the same directory to compare counts, or use a new one for a clean run.

```sh
python3 - "$out" <<'PYTHON'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
for path in root.glob('*.jsonl'):
    for line in path.read_text().splitlines():
        event = json.loads(line)
        print(event.get('platform'), event.get('runtime'), event.get('source'))
print('minidumps', len(list(root.glob('*.dmp'))))
PYTHON
```

Look for one new row with the expected runtime and source. Platform capitalization varies by layer. A native C++ crash also adds a minidump. The listener is silent on success. A missing row means delivery is unconfirmed. Check the port, path, token, cleartext policy and relaunch instructions. For Dart events keep the app foregrounded for up to 60 seconds. Remove the private output directory when finished since dumps, logs and stack traces can contain sensitive data.

This listener records uploads only. To test decoding, grouping, Jira or Slack, use the relevant platform guide with a dedicated server, project and channel. Replace the fixture values, rebuild and trigger one test report. Check the server, test ticket and channel separately. Keep provider credentials on the server. Check [preview compatibility](../README.md#quick-start) before using container deployment or Apple symbols.

## Further reading

- [configuration.md](configuration.md): every SDK setting, and where the server settings are.
- [troubleshooting.md](troubleshooting.md): what to check when no event arrives.
- [security.md](security.md): what is captured, where it goes and what the app token is.

## Steps every page shares

### The setup page

`eron create my_server --ui` opens a setup page on `127.0.0.1`. A strip on top shows the path a crash takes (your app, server, AI model, Jira, Slack) and lights each stop as its check passes. A rail on the left lists the six steps: Project, AI model, Jira, Slack, Deploy, Test. Each step checks your values against the real service, so a wrong key stops you here. The Activity log at the bottom shows what each check did. Run `eron create my_server` without `--ui` for the same questions in the terminal. Details: [packages/eron_cli/README.md](../packages/eron_cli/README.md#quick-start).

### Running the server locally

`eron run` listens on port `8787` (unless you chose another) on all network interfaces, not only `127.0.0.1`, so the emulator and containers can reach it. The generated Dockerfile and Render blueprint depend on the [pending engine image](../README.md#quick-start). For this preview, run the downloaded engine on a supported host. Run it locally only on a trusted network or behind a firewall: it accepts uploads from anything that can reach your machine.

### The ticket and the alert

Open your Jira project: a new ticket holds the decoded trace, root cause and suggested fix. The Slack channel has the alert with a link to it. Crash again and the server adds a comment to the same ticket instead of filing a second one.
