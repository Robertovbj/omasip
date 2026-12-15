cmake_minimum_required(VERSION 3.21)
project(omasip LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 Sql)
if(UNIX AND NOT APPLE AND NOT ANDROID)
  find_package(Qt6 REQUIRED COMPONENTS DBus)
  set(OMASIP_USE_DBUS ON)
endif()
if(NOT ANDROID)
  find_package(Qt6 QUIET COMPONENTS Test)
endif()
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
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Sql)
if(OMASIP_USE_DBUS)
  target_link_libraries(omasip_core PUBLIC Qt6::DBus)
  target_compile_definitions(omasip_core PUBLIC OMASIP_HAS_DBUS=1)
endif()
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
if(NOT MSVC)
  target_compile_options(omasip_core PUBLIC -Wall -Wextra)
endif()

if(ANDROID)
  qt_add_executable(omasip MANUAL_FINALIZATION src/main.cpp src/resources.qrc)
  target_link_libraries(omasip PRIVATE omasip_core)
  set_target_properties(omasip PROPERTIES
    QT_ANDROID_PACKAGE_NAME "com.higorhgon.omasip"
    QT_ANDROID_VERSION_NAME "0.1.0"
    QT_ANDROID_VERSION_CODE 1
  )
  qt_finalize_executable(omasip)
else()
  add_executable(omasip WIN32 MACOSX_BUNDLE src/main.cpp src/resources.qrc)
  target_link_libraries(omasip PRIVATE omasip_core)
  if(APPLE)
    set_target_properties(omasip PROPERTIES
      OUTPUT_NAME "Omasip"
      MACOSX_BUNDLE_GUI_IDENTIFIER "com.higorhgon.omasip"
      MACOSX_BUNDLE_BUNDLE_VERSION "0.1.0"
      MACOSX_BUNDLE_SHORT_VERSION_STRING "0.1.0"
    )
  endif()
endif()

# The tests load the real Main.qml, so they carry the resources too.
if(Qt6Test_FOUND AND NOT ANDROID)
  enable_testing()
  add_executable(omasip_tests tests/omasip_tests.cpp src/resources.qrc)
  target_link_libraries(omasip_tests PRIVATE omasip_core Qt6::Test)
  add_test(NAME omasip_tests COMMAND omasip_tests)
  set_tests_properties(omasip_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)
endif()

# `cmake --install build --prefix ~/.local` puts the app in the launcher
# before it is packaged; a package installs the same files under /usr.
include(GNUInstallDirs)
install(TARGETS omasip
  RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
  LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
  BUNDLE DESTINATION .
)
if(UNIX AND NOT APPLE AND NOT ANDROID)
  install(FILES share/omasip.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
  install(FILES share/omasip.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
  install(FILES LICENSE DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/omasip)
endif()
