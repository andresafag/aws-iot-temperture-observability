# The following lines of boilerplate have to be in your project's
# CMakeLists in this exact order for cmake to work correctly
cmake_minimum_required(VERSION 3.16)

# Disable ccache on Windows – the long include path list exceeds the
# CreateProcess command-line limit and causes silent compile failures.
set(CCACHE_ENABLE 0)

include($ENV{IDF_PATH}/tools/cmake/project.cmake)
project(app-template)
