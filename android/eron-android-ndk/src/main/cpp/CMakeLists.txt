cmake_minimum_required(VERSION 3.22)
project(eron_native_jni LANGUAGES CXX)

add_subdirectory("${CMAKE_CURRENT_LIST_DIR}/../../../../../cpp" native)

add_library(eron_native_jni SHARED eron_jni.cc)
target_link_libraries(eron_native_jni PRIVATE eron_native log)
# 16 KB pages: Android 15+ devices refuse libraries aligned to less.
target_link_options(eron_native_jni PRIVATE -Wl,-z,max-page-size=16384)
