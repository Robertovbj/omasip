cmake_minimum_required(VERSION 3.21)
project(omasip LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 Sql DBus Test)
find_package(PkgConfig QUIET)
if(PkgConfig_FOUND)
  if(EXISTS "${CMAKE_BINARY_DIR}/pjsip/lib/pkgconfig")
    set(ENV{PKG_CONFIG_PATH} "${CMAKE_BINARY_DIR}/pjsip/lib/pkgconfig:$ENV{PKG_CONFIG_PATH}")
  endif()
  pkg_check_modules(PJPROJECT IMPORTED_TARGET libpjproject)
endif()

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB omasip_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM omasip_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(omasip_core STATIC ${omasip_sources})
target_include_directories(omasip_core PUBLIC src)
target_link_libraries(omasip_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Sql Qt6::DBus)
if(PJPROJECT_FOUND)
  if(EXISTS "${CMAKE_BINARY_DIR}/pjsip/lib/pkgconfig/libpjproject.pc")
    target_include_directories(omasip_core PUBLIC ${PJPROJECT_STATIC_INCLUDE_DIRS})
    target_compile_options(omasip_core PUBLIC ${PJPROJECT_STATIC_CFLAGS_OTHER})
    target_link_libraries(omasip_core PUBLIC ${PJPROJECT_STATIC_LDFLAGS})
  else()
    target_link_libraries(omasip_core PUBLIC PkgConfig::PJPROJECT)
  endif()
  target_compile_definitions(omasip_core PUBLIC OMASIP_HAS_PJSIP=1)
endif()
target_compile_options(omasip_core PUBLIC -Wall -Wextra)

add_executable(omasip src/main.cpp src/resources.qrc)
target_link_libraries(omasip PRIVATE omasip_core)

# The tests load the real Main.qml, so they carry the resources too.
enable_testing()
add_executable(omasip_tests tests/omasip_tests.cpp src/resources.qrc)
target_link_libraries(omasip_tests PRIVATE omasip_core Qt6::Test)
add_test(NAME omasip_tests COMMAND omasip_tests)
set_tests_properties(omasip_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)

# `cmake --install build --prefix ~/.local` puts the app in the launcher
# before it is packaged; a package installs the same files under /usr.
include(GNUInstallDirs)
install(TARGETS omasip RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES share/omasip.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES share/omasip.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(FILES LICENSE DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/omasip)
