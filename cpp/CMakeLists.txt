cmake_minimum_required(VERSION 3.22)
project(eron_native VERSION 0.1.0 LANGUAGES C CXX)

include(cmake/crashpad.cmake)

# handler_path NULL means "next to the executable", so every desktop app gets a copy beside it.
function(eron_copy_handler target)
  add_custom_command(TARGET ${target} POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy "${CRASHPAD_OUT}/crashpad_handler" $<TARGET_FILE_DIR:${target}>)
endfunction()

add_library(eron_native STATIC src/eron_native.cc src/internal.cc)
if(NOT ANDROID)
  target_sources(eron_native PRIVATE src/upload.cc)
endif()
target_include_directories(eron_native PUBLIC include)
target_compile_features(eron_native PUBLIC cxx_std_17)
# PUBLIC: Crashpad is built without RTTI, so every consumer of its headers must match.
target_compile_options(eron_native PUBLIC -fno-rtti PRIVATE -Wall -Wextra)
target_link_libraries(eron_native PUBLIC crashpad::client)

if(PROJECT_IS_TOP_LEVEL)
  enable_testing()
  add_executable(eron_native_test test/eron_native_test.cc)
  target_include_directories(eron_native_test PRIVATE src)
  target_compile_options(eron_native_test PRIVATE -Wall -Wextra)
  target_compile_definitions(eron_native_test PRIVATE
    TEST_HANDLER_PATH="${CRASHPAD_OUT}/crashpad_handler")
  target_link_libraries(eron_native_test PRIVATE eron_native)
  add_test(NAME eron_native_test COMMAND eron_native_test)

  # Desktop only: Android has no crashpad_handler executable and uploads from Kotlin.
  if(NOT ANDROID)
    add_executable(crash_once test/crash_once.cc)
    target_link_libraries(crash_once PRIVATE eron_native)
    eron_copy_handler(crash_once)
    add_test(NAME e2e_desktop COMMAND bash ${CMAKE_CURRENT_SOURCE_DIR}/test/e2e_desktop.sh
             ${CMAKE_CURRENT_BINARY_DIR})
    set_tests_properties(e2e_desktop PROPERTIES LABELS e2e)
  endif()
endif()
