// Test-only: `crash` starts the core and dies; `upload` starts it and waits for the startup upload.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "eron_native.h"

int main(int argc, char** argv) {
  if (argc != 2 || (strcmp(argv[1], "crash") != 0 && strcmp(argv[1], "upload") != 0)) {
    fprintf(stderr, "usage: crash_once crash|upload\n");
    return 2;
  }
  // No default: a test run must never touch a real data folder.
  const char* db = getenv("ERON_DB_DIR");
  if (db == nullptr || *db == '\0') {
    fprintf(stderr, "ERON_DB_DIR is not set\n");
    return 2;
  }
  const eron_native_config config = {getenv("ERON_ENDPOINT"), getenv("ERON_APP_TOKEN"),
                                         "1.0.0", "e2e0sha", "macos", db, nullptr};
  if (eron_native_start(&config) != ERON_NATIVE_OK) {
    fprintf(stderr, "eron_native_start failed\n");
    return 3;
  }
  if (strcmp(argv[1], "crash") == 0) {
    *static_cast<volatile int*>(nullptr) = 1;
    return 0;
  }
  return eron_native_flush(15000) == ERON_NATIVE_OK ? 0 : 1;
}
