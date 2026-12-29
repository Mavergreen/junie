cmake_minimum_required(VERSION 3.25)

file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/UPSTREAM_VERSION" JUNIE_UPSTREAM LIMIT_COUNT 1)
set(JUNIE_VERSION "${JUNIE_UPSTREAM}")
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION")
  file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" JUNIE_VERSION LIMIT_COUNT 1)
endif()

project(Junie LANGUAGES C OBJC)

find_package(MavericksShipyard REQUIRED)
include(Mavericks)
include(MavericksMode)
mavericks_build_mode(MAVERICKS_MODE)
message(STATUS "Junie for Mavericks ${JUNIE_VERSION}: build mode ${MAVERICKS_MODE}")

option(JUNIE_BUILD_UPDATER "Build the Sparkle updater (needs junie in the installed shipyard's product registry)" OFF)

if(JUNIE_BUILD_UPDATER)
  include(MavericksSparkle)
  mavericks_add_updater_app(
    PRODUCT junie
    PRODUCT_NAME "Mavericks Junie"
    ALLOW_GENERIC
    VERSION "${JUNIE_VERSION}"
    CONFIRM_TITLE "Mavericks Junie updated"
    CONFIRM_BODY "The next junie you start uses the new launcher.")
endif()
