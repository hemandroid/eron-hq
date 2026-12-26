#ifndef ERON_NATIVE_H_
#define ERON_NATIVE_H_
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

#define ERON_NATIVE_OK 0
#define ERON_NATIVE_EINVAL (-1)   /* bad or missing config field */
#define ERON_NATIVE_EHANDLER (-2) /* Crashpad handler or database failed */
#define ERON_NATIVE_ESTATE (-3)   /* already started, not started, or still busy */

typedef struct eron_native_config {
  const char* endpoint;     /* ingest URL; desktop uploads use its sibling /minidump. Ignored on Android. */
  const char* app_token;    /* Bearer token. Never given to the handler. Ignored on Android. */
  const char* app_version;  /* required */
  const char* commit_sha;   /* required; selects releases/<sha>/ on the server */
  const char* platform;     /* "macos" | "linux" | "windows" | "android" */
  const char* database_dir; /* required; app-private and writable */
  const char* handler_path; /* desktop: crashpad_handler, NULL = next to the running executable.
                               Android: the handler trampoline library, as <apk>!/lib/<abi>/<name>. */
} eron_native_config;

typedef void (*eron_native_report_fn)(void* user, const char* uuid, const char* minidump_path,
                                          int64_t created_at_ms, const char* app_version,
                                          const char* commit_sha);

int eron_native_start(const eron_native_config* config);
int eron_native_for_each_pending(eron_native_report_fn fn, void* user); /* count, or ESTATE */
int eron_native_delete(const char* uuid);                                   /* OK or EINVAL */
int eron_native_flush(int timeout_ms); /* desktop: OK when the startup upload finished, else ESTATE */

#ifdef __cplusplus
}
#endif
#endif
