cmake_minimum_required(VERSION 3.22)
project(eron_native_consumer CXX)
include(FetchContent)
FetchContent_Declare(eron_native
  GIT_REPOSITORY "https://github.com/hemandroid/eron-hq.git"
  GIT_TAG main
  SOURCE_SUBDIR cpp)
# CI and local checks build against this checkout instead of downloading.
if(DEFINED LOCAL_SOURCE_DIR)
  string(TOUPPER eron_native _name)
  set(FETCHCONTENT_SOURCE_DIR_${_name} "${LOCAL_SOURCE_DIR}")
endif()
FetchContent_MakeAvailable(eron_native)
add_executable(consumer main.cc)
target_link_libraries(consumer PRIVATE eron_native)
eron_copy_handler(consumer)
