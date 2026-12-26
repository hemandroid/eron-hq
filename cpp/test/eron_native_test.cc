#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

#include <filesystem>
#include <memory>
#include <string>
#include <vector>

#include "base/files/file_path.h"
#include "client/crash_report_database.h"
#include "eron_native.h"
#include "internal.h"

// assert() vanishes under NDEBUG, and these are release builds.
#define CHECK(cond)                                                              \
  do {                                                                           \
    if (!(cond)) {                                                               \
      fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond);   \
      exit(1);                                                                   \
    }                                                                            \
  } while (0)

namespace in = eron_native::internal;

namespace {

struct Seen {
  std::string uuid, path, version, sha;
  int64_t created_ms;
};

void Collect(void* user, const char* uuid, const char* path, int64_t created_ms,
             const char* version, const char* sha) {
  static_cast<std::vector<Seen>*>(user)->push_back({uuid, path, version, sha, created_ms});
}

void TestHelpers() {
  CHECK(in::JsonEscape("a\"b\\c\n\x01") == "a\\\"b\\\\c\\n\\u0001");
  CHECK(in::IsoUtc(1764000000000) == "2025-11-24T16:00:00.000Z");
  CHECK(in::IsoUtc(1764000000123) == "2025-11-24T16:00:00.123Z");

  CHECK(in::SafeEndpoint("https://x/ingest"));
  CHECK(in::SafeEndpoint("http://127.0.0.1:8788/ingest"));
  CHECK(in::SafeEndpoint("http://10.0.2.2:8788/ingest"));
  CHECK(in::SafeEndpoint("http://localhost/ingest"));
  CHECK(!in::SafeEndpoint("http://example.com/ingest"));
  CHECK(!in::SafeEndpoint("http://127.0.0.1.evil.com/ingest"));
  CHECK(!in::SafeEndpoint("https://user@host/ingest"));
  CHECK(!in::SafeEndpoint("ftp://x"));
  CHECK(!in::SafeEndpoint("https://"));
  CHECK(!in::SafeEndpoint("https://x/in\r\ngest"));

  CHECK(in::SafeToken("fake-token"));
  CHECK(!in::SafeToken("a\r\nb"));
  CHECK(!in::SafeToken(""));
  CHECK(!in::SafeToken("  "));

  CHECK(in::SiblingUrl("https://h/base/ingest", "minidump") == "https://h/base/minidump");
  CHECK(in::SiblingUrl("https://h", "minidump") == "https://h/minidump");

  const std::string id(32, 'a');
  CHECK(in::ParseMinidumpId("{\"minidump\":\"" + id + "\"}") == id);
  CHECK(in::ParseMinidumpId("{ \"minidump\" : \"" + id + "\" }") == id);
  CHECK(in::ParseMinidumpId("{\"minidump\":\"" + std::string(32, 'A') + "\"}").empty());
  CHECK(in::ParseMinidumpId("{\"minidump\":\"" + std::string(31, 'a') + "\"}").empty());
  CHECK(in::ParseMinidumpId("{\"minidump\":\"" + std::string(33, 'a') + "\"}").empty());
  CHECK(in::ParseMinidumpId("{\"other\":1}").empty());
  CHECK(in::ParseMinidumpId("").empty());

  const in::PendingReport report{"u-1", 1764000000000, {"1.2.3", "abc\"def"}};
  CHECK(in::EronEventJson(report, "m1", "macos") ==
        "[{\"schema\":2,\"runtime\":\"native\",\"id\":\"u-1\","
        "\"captured_at\":\"2025-11-24T16:00:00.000Z\",\"source\":\"nativeCrash\","
        "\"error\":\"Native crash\",\"stack_trace\":\"\",\"app_version\":\"1.2.3\","
        "\"commit_sha\":\"abc\\\"def\",\"platform\":\"macos\","
        "\"context\":{\"minidump\":\"m1\"}}]");
}

void TestLastBuild(const std::string& dir) {
  const std::string path = dir + "/lb";
  CHECK(in::ReadLastBuild(path).app_version.empty());
  CHECK(in::StageLastBuild(path, {"1.0", "sha1"}));
  CHECK(in::ReadLastBuild(path).app_version.empty());  // Staged only: not visible yet.
  CHECK(in::CommitLastBuild(path));
  const in::BuildInfo read = in::ReadLastBuild(path);
  CHECK(read.app_version == "1.0" && read.commit_sha == "sha1");
  CHECK(!std::filesystem::exists(path + ".tmp"));
  CHECK(!in::StageLastBuild(dir + "/missing/lb", {"1.0", "sha1"}));
  CHECK(!in::CommitLastBuild(dir + "/missing/lb"));
}

eron_native_config Config(const std::string& dir) {
  return {"http://127.0.0.1:1/ingest", "fake-token", "2.0", "def", "macos", dir.c_str(),
          TEST_HANDLER_PATH};
}

void TestApi(const std::string& dir) {
  CHECK(eron_native_for_each_pending(Collect, nullptr) == ERON_NATIVE_ESTATE);
  CHECK(eron_native_delete("00000000-0000-0000-0000-000000000000") == ERON_NATIVE_ESTATE);
  CHECK(eron_native_flush(10) == ERON_NATIVE_ESTATE);

  CHECK(eron_native_start(nullptr) == ERON_NATIVE_EINVAL);
  eron_native_config bad = Config(dir);
  bad.commit_sha = nullptr;
  CHECK(eron_native_start(&bad) == ERON_NATIVE_EINVAL);
  bad = Config(dir);
  bad.endpoint = "http://example.com/ingest";
  CHECK(eron_native_start(&bad) == ERON_NATIVE_EINVAL);
  bad = Config(dir);
  bad.app_token = "a\nb";
  CHECK(eron_native_start(&bad) == ERON_NATIVE_EINVAL);
  bad = Config(dir);
  bad.app_version = "1.0\n2";
  CHECK(eron_native_start(&bad) == ERON_NATIVE_EINVAL);

  // The pending reports belong to the build recorded in last-build before this start.
  // A staged .tmp left by a start whose handler went live is the previous build, not last-build.
  CHECK(in::StageLastBuild(dir + "/last-build", {"0.9", "old"}));
  CHECK(in::CommitLastBuild(dir + "/last-build"));
  CHECK(in::StageLastBuild(dir + "/last-build", {"1.0", "abc"}));
  auto db = crashpad::CrashReportDatabase::Initialize(base::FilePath(dir));
  CHECK(db);
  std::unique_ptr<crashpad::CrashReportDatabase::NewReport> fresh;
  CHECK(db->PrepareNewCrashReport(&fresh) == crashpad::CrashReportDatabase::kNoError);
  crashpad::UUID uuid;
  CHECK(fresh->Writer()->Write("MDMP", 4));
  CHECK(db->FinishedWritingCrashReport(std::move(fresh), &uuid) ==
        crashpad::CrashReportDatabase::kNoError);

  // A failed start must leave last-build alone, or a retry labels the reports with this build.
  bad = Config(dir);
  bad.handler_path = "/nonexistent/crashpad_handler";
  CHECK(eron_native_start(&bad) == ERON_NATIVE_EHANDLER);
  const in::BuildInfo kept = in::ReadLastBuild(dir + "/last-build");
  CHECK(kept.app_version == "0.9" && kept.commit_sha == "old");
  CHECK(!std::filesystem::exists(dir + "/last-build.tmp"));  // Marker dropped with the failure.

  // An unwritable last-build.tmp fails before the handler starts, so a retry is safe.
  const eron_native_config config = Config(dir);
  std::filesystem::create_directory(dir + "/last-build.tmp");
  CHECK(eron_native_start(&config) == ERON_NATIVE_EHANDLER);
  CHECK(in::ReadLastBuild(dir + "/last-build").commit_sha == "old");
  CHECK(!std::filesystem::exists(dir + "/last-build.tmp"));  // Failed stage drops the marker.
  CHECK(in::StageLastBuild(dir + "/last-build", {"1.0", "abc"}));

  CHECK(eron_native_start(&config) == ERON_NATIVE_OK);
  CHECK(eron_native_start(&config) == ERON_NATIVE_ESTATE);
  // Nothing listens on port 1: the upload fails, flush still reports it finished.
  CHECK(eron_native_flush(15000) == ERON_NATIVE_OK);
  const in::BuildInfo now = in::ReadLastBuild(dir + "/last-build");
  CHECK(now.app_version == "2.0" && now.commit_sha == "def");

  std::vector<Seen> seen;
  CHECK(eron_native_for_each_pending(Collect, &seen) == 1);
  CHECK(seen[0].uuid == uuid.ToString());
  CHECK(seen[0].version == "1.0" && seen[0].sha == "abc");
  CHECK(seen[0].created_ms > 0 && seen[0].created_ms % 1000 == 0);
  CHECK(std::filesystem::exists(seen[0].path));  // A failed upload keeps the report for the next launch.

  CHECK(eron_native_delete("not-a-uuid") == ERON_NATIVE_EINVAL);
  CHECK(eron_native_delete(nullptr) == ERON_NATIVE_EINVAL);
  CHECK(eron_native_delete(seen[0].uuid.c_str()) == ERON_NATIVE_OK);
  CHECK(eron_native_delete(seen[0].uuid.c_str()) == ERON_NATIVE_OK);
  seen.clear();
  CHECK(eron_native_for_each_pending(Collect, &seen) == 0);
}

}  // namespace

int main() {
  char tmpl[] = "/tmp/eron_native_test.XXXXXX";
  CHECK(mkdtemp(tmpl) != nullptr);
  const std::string dir = tmpl;
  TestHelpers();
  TestLastBuild(dir);
  TestApi(dir);
  std::filesystem::remove_all(dir);
  puts("eron_native_test: ok");
  return 0;
}
