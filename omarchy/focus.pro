QT += gui qml quick quickcontrols2 network
CONFIG += c++17
TARGET = focus
TEMPLATE = app

CONFIG += link_pkgconfig
PKGCONFIG += wayland-client
HEADERS += src/focus.h src/session.h src/appearance.h
SOURCES += src/main.cpp src/focus.cpp src/session.cpp src/appearance.cpp
RESOURCES += src/resources.qrc

PROTOCOLS = $$PWD/protocols/hyprland-lock-notify-v1.xml \
            /usr/share/wayland-protocols/staging/ext-idle-notify/ext-idle-notify-v1.xml
protocol_header.input = PROTOCOLS
protocol_header.output = ${QMAKE_FILE_BASE}-client.h
protocol_header.commands = wayland-scanner client-header ${QMAKE_FILE_IN} ${QMAKE_FILE_OUT}
protocol_header.variable_out = HEADERS
protocol_header.CONFIG += no_link target_predeps
protocol_code.input = PROTOCOLS
protocol_code.output = ${QMAKE_FILE_BASE}-protocol.c
protocol_code.commands = wayland-scanner private-code ${QMAKE_FILE_IN} ${QMAKE_FILE_OUT}
protocol_code.variable_out = SOURCES
protocol_code.CONFIG += no_link target_predeps
QMAKE_EXTRA_COMPILERS += protocol_header protocol_code
INCLUDEPATH += $$OUT_PWD
session_dependencies.depends = hyprland-lock-notify-v1-client.h ext-idle-notify-v1-client.h
session_dependencies.target = session.o
QMAKE_EXTRA_TARGETS += session_dependencies

contains(CONFIG, focus_tests) {
    QT += testlib
    TARGET = focus-tests
    SOURCES -= src/main.cpp
    SOURCES += tests/focus_tests.cpp
    INCLUDEPATH += src
}
