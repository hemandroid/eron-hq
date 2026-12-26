#include "eron_native.h"

int main() {
  // Taking the address makes the linker resolve the library without starting Crashpad.
  auto f = &eron_native_start;
  (void)f;
  return 0;
}
