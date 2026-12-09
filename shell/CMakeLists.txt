cmake_minimum_required(VERSION 3.21)
project(leon-shell VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Quick DBus)

qt_standard_project_setup()

qt_add_executable(leon-shell
    src/main.cpp
    src/privacyclient.cpp
    src/privacyclient.h
)

qt_add_qml_module(leon-shell
    URI LeonOSShell
    VERSION 1.0
    # Pinned so the resource URL is the same on Qt 6.4 (arm64 runner images)
    # and Qt 6.5+ (amd64). Without it the path depends on the Qt version.
    RESOURCE_PREFIX "/qt/qml"
    QML_FILES
        qml/Main.qml
        qml/Theme.qml
        qml/TopBar.qml
        qml/BarButton.qml
        qml/Dock.qml
        qml/PrivacyPanel.qml
        qml/PrivacyRow.qml
        qml/SettingsView.qml
        qml/SidebarItem.qml
        qml/LeonSwitch.qml
        qml/InstallerView.qml
        qml/PrimaryButton.qml
        qml/FormField.qml
)

target_link_libraries(leon-shell PRIVATE Qt6::Quick Qt6::DBus)

install(TARGETS leon-shell
    BUNDLE DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
