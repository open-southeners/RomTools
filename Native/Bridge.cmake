add_library(RomToolsParser SHARED "${CMAKE_CURRENT_LIST_DIR}/RomToolsParser.cpp")
target_include_directories(RomToolsParser PRIVATE
    "${CMAKE_CURRENT_LIST_DIR}/include"
    "${CMAKE_SOURCE_DIR}/src"
    "${CMAKE_BINARY_DIR}/src"
)
target_link_libraries(RomToolsParser PRIVATE romdata i18n)
target_compile_options(RomToolsParser PRIVATE
    "-fapplication-extension"
    "SHELL:-include \"${CMAKE_BINARY_DIR}/src/config.libc.h\""
    "SHELL:-include \"${CMAKE_SOURCE_DIR}/src/compiler-compat.h\""
)
target_link_options(RomToolsParser PRIVATE "LINKER:-application_extension")
set_target_properties(RomToolsParser PROPERTIES
    CXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN YES
    INSTALL_NAME_DIR "@rpath"
    BUILD_WITH_INSTALL_NAME_DIR YES
)
