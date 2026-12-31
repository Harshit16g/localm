cmake_minimum_required(VERSION 3.22.1)
project("cactus_bridge")

add_library(cactus_static STATIC IMPORTED)
set_target_properties(cactus_static PROPERTIES
    IMPORTED_LOCATION ${CMAKE_CURRENT_SOURCE_DIR}/libs/${ANDROID_ABI}/libcactus.a
)

add_library(cactus_bridge SHARED
    cactus_bridge.cpp
)

target_include_directories(cactus_bridge PRIVATE
    include
)

target_link_libraries(cactus_bridge
    cactus_static
    android
    log
)
