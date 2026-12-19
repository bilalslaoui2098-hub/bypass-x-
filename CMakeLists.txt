cmake_minimum_required(VERSION 3.16)
project(bypass-x LANGUAGES C CXX OBJC OBJCXX)

# ── macOS SDK paths ──────────────────────────────────────────
set(CMAKE_OSX_ARCHITECTURES "arm64;x86_64")
set(CMAKE_OSX_DEPLOYMENT_TARGET "13.0")

if(NOT DEFINED CMAKE_OSX_SYSROOT)
    execute_process(
        COMMAND xcrun --sdk macosx --show-sdk-path
        OUTPUT_VARIABLE CMAKE_OSX_SYSROOT
        OUTPUT_STRIP_TRAILING_WHITESPACE
    )
endif()
message(STATUS "macOS SDK: ${CMAKE_OSX_SYSROOT}")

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
if(CMAKE_COMPILER_IS_CLANG)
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
    AppKit
)

# ── JRMemory framework ───────────────────────────────────────
set(JRMEMORY_FRAMEWORK "${CMAKE_SOURCE_DIR}/JRMemory.framework")

# ── Target ───────────────────────────────────────────────────
add_library(bypass-x SHARED ${SRC_FILES})

target_link_libraries(bypass-x
    "${JRMEMORY_FRAMEWORK}"
    ${FRAMEWORKS}
)

set_target_properties(bypass-x PROPERTIES
    OUTPUT_NAME "bypass-x"
    MACOSX_BUNDLE FALSE
    FRAMEWORK FALSE
    XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "com.bypass-x"
    XCODE_ATTRIBUTE_PRODUCT_MODULE_NAME "bypass-x"
)

# ── Build output ─────────────────────────────────────────────
set_target_properties(bypass-x PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/build"
)
