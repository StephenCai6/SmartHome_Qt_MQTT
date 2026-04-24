cmake_minimum_required(VERSION 3.16)

project(SmartHome_Qt_MQTT VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Quick QuickControls2 Sql Network WebSockets Multimedia Svg)

include_directories(${CMAKE_CURRENT_SOURCE_DIR}/QtMqtt)

file(GLOB MQTT_SOURCES
    "${CMAKE_CURRENT_SOURCE_DIR}/QtMqtt/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/QtMqtt/*.h"
)

qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(appSmartHome_Qt_MQTT
    main.cpp
    ${MQTT_SOURCES} # 这里把 MQTT 源码塞进去
    mqttmanager.h
    mqttmanager.cpp
    GlobalDef.h
    voicemanager.h
    voicemanager.cpp
)

qt_add_qml_module(appSmartHome_Qt_MQTT
    URI SmartHome_Qt_MQTT
    VERSION 1.0
    QML_FILES
        Main.qml
        Login.qml
        DevicePage.qml
        DeviceEditPage.qml
        SceneManagerPage.qml
        ProfilePage.qml
        components/DeviceCard.qml
        components/LightCard.qml
        components/AirCard.qml
        components/CurtainCard.qml
        components/PlugCard.qml
        components/SensorCard.qml
        components/TVCard.qml
        components/LockCard.qml
        components/WeatherCard.qml

        icons/mic_on.svg
        icons/mic_off.svg
        icons/weather_sunny.svg
        icons/weather_cloudy.svg
        icons/weather_rainy.svg
)

# Qt for iOS sets MACOSX_BUNDLE_GUI_IDENTIFIER automatically since Qt 6.1.
# If you are developing for iOS or macOS you should consider setting an
# explicit, fixed bundle identifier manually though.
set_target_properties(appSmartHome_Qt_MQTT PROPERTIES
#    MACOSX_BUNDLE_GUI_IDENTIFIER com.example.appSmartHome_Qt_MQTT
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
)

target_link_libraries(appSmartHome_Qt_MQTT
    PRIVATE Qt6::Quick
    Qt6::QuickControls2
    Qt6::Sql
    Qt6::Network
    Qt6::WebSockets
    Qt6::Multimedia
    Qt6::Svg
    z
)

include(GNUInstallDirs)
install(TARGETS appSmartHome_Qt_MQTT
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
