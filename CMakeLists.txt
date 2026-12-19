cmake_minimum_required(VERSION 3.16)

# ── iOS toolchain settings ───────────────────────────────────
# These must be set BEFORE project(): CMake reads them to pick the
# compiler target and to find the iPhoneOS SDK base headers.
# The code imports UIKit and links the iOS-only JRMemory library,
# so this target must build against the iPhoneOS SDK, not macOS.
set(CMAKE_SYSTEM_NAME iOS)
set(CMAKE_OSX_ARCHITECTURES "arm64")
set(CMAKE_OSX_DEPLOYMENT_TARGET "15.0")

if(NOT DEFINED CMAKE_OSX_SYSROOT)
    execute_process(
        COMMAND xcrun --sdk iphoneos --show-sdk-path
        OUTPUT_VARIABLE CMAKE_OSX_SYSROOT
        OUTPUT_STRIP_TRAILING_WHITESPACE
    )
endif()
message(STATUS "iOS SDK: ${CMAKE_OSX_SYSROOT}")

project(bypass-x LANGUAGES C CXX OBJC OBJCXX)

# ── Source files ─────────────────────────────────────────────
set(SRC_FILES
    ImGuiDrawView.mm
    Esp/ImGuiLoad.m
    Esp/JHUIViewControllerDecoupler.m
    Esp/JailbreakDetection.m
    Esp/FTNotificationIndicator.m
    Esp/JHDragView.m
    Esp/JHPP.m
    Esp/LoadView.mm
    IMGUI/imgui.cpp
    IMGUI/imgui_draw.cpp
    IMGUI/imgui_tables.cpp
    IMGUI/imgui_widgets.cpp
    IMGUI/imgui_impl_metal.mm
    hook/hook.c
    hook/mach_excServer.c
)

# ── Header include directories ───────────────────────────────
include_directories(
    .
    Esp
    Helper
    IMGUI
    hook
    oxorany
    fmt
    JRMemory.framework/Headers
)

# ── Compiler flags ───────────────────────────────────────────
if(CMAKE_C_COMPILER_ID MATCHES "Clang")
    set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -Wall -Wno-deprecated-declarations -Wno-unused-variable -Wno-unused-value -Wno-unused-function -fvisibility=hidden")
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -std=c++17 -fno-rtti -DNDEBUG -fvisibility=hidden")
    set(CMAKE_OBJC_FLAGS "${CMAKE_OBJC_FLAGS} -fobjc-arc")
    set(CMAKE_OBJCXX_FLAGS "${CMAKE_OBJCXX_FLAGS} -fobjc-arc -std=c++17 -fno-rtti -DNDEBUG -fvisibility=hidden")
endif()

# ── Frameworks ───────────────────────────────────────────────
set(FRAMEWORKS
    Foundation
    Security
    QuartzCore
    CoreGraphics
    CoreText
    AVFoundation
    Accelerate
    GLKit
    SystemConfiguration
    GameController
    Metal
    MetalKit
    UIKit
)

# ── JRMemory static library (arm64, built for iPhoneOS) ──────
set(JRMEMORY_FRAMEWORK "${CMAKE_SOURCE_DIR}/JRMemory.framework")
set(JRMEMORY_LIBRARY "${JRMEMORY_FRAMEWORK}/JRMemory")

# ── Target ───────────────────────────────────────────────────
add_library(bypass-x SHARED ${SRC_FILES})

# The Makefiles generator maps bare names to -l<name>, which fails for
# Apple frameworks. Pass them as -framework <name> link flags instead.
set(FRAMEWORK_FLAGS)
foreach(fw ${FRAMEWORKS})
    list(APPEND FRAMEWORK_FLAGS "-framework ${fw}")
endforeach()

target_link_libraries(bypass-x
    "${JRMEMORY_LIBRARY}"
    ${FRAMEWORK_FLAGS}
)

# Make sure the Objective-C++ sources are compiled as C++17 (std::clamp).
target_compile_options(bypass-x PRIVATE
    "$<$<COMPILE_LANGUAGE:CXX>:-std=c++17>"
    "$<$<COMPILE_LANGUAGE:OBJCXX>:-std=c++17>"
)

# Hooking symbols (MSHookFunction, etc.) are provided by the loader at
# runtime, so allow them to stay unresolved at link time. Also disable
# code signing: this is a plain dylib, not an app bundle.
target_link_options(bypass-x PRIVATE "-Wl,-undefined,dynamic_lookup")

set_target_properties(bypass-x PROPERTIES
    OUTPUT_NAME "bypass-x"
    MACOSX_BUNDLE FALSE
    FRAMEWORK FALSE
    XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "com.bypass-x"
    XCODE_ATTRIBUTE_PRODUCT_MODULE_NAME "bypass-x"
    XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED "NO"
)

# ── Build output ─────────────────────────────────────────────
# Put libbypass-x.dylib directly in the build folder so the workflow
# and build script find it at build/libbypass-x.dylib.
set_target_properties(bypass-x PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}"
)
