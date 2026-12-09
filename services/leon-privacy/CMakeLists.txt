cmake_minimum_required(VERSION 3.21)
project(leon-privacy VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core DBus)

qt_standard_project_setup()

qt_add_executable(leon-privacy
    src/main.cpp
    src/privacy_store.cpp
    src/privacy_store.h
)

target_link_libraries(leon-privacy PRIVATE Qt6::Core Qt6::DBus)

install(TARGETS leon-privacy
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
