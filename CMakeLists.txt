cmake_minimum_required(VERSION 3.16)

project(SmartHome_Qt_MQTT VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Quick QuickControls2 Sql Network WebSockets Multimedia Svg)

option(ENABLE_IFLYTEK_WAKE_SDK "Enable local Iflytek wake SDK integration" OFF)

set(IFLYTEK_SDK_DIR "${CMAKE_CURRENT_SOURCE_DIR}/sdk_unpack/windows_ivw_e867a88f2_cnenesr_e75f07b62_xtts_e2e44feff_2.2.15_rc6/windows_ivw_e867a88f2_cnenesr_e75f07b62_xtts_e2e44feff_2.2.15_rc6")
set(IFLYTEK_SDK_LIB_DIR "${IFLYTEK_SDK_DIR}/libs/64")
set(IFLYTEK_SDK_IMPORT_LIB_MINGW "${IFLYTEK_SDK_LIB_DIR}/libAEE_lib.a")
set(IFLYTEK_SDK_IMPORT_LIB_MSVC "${IFLYTEK_SDK_LIB_DIR}/AEE_lib.lib")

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
    iflytekwakeengine.h
    iflytekwakeengine.cpp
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
        components/TVCard.qml
        components/LockCard.qml
        components/FanCard.qml
        components/HeaterCard.qml
        components/SpeakerCard.qml
        components/CameraCard.qml
        components/WeatherCard.qml
    RESOURCES
        icons/mic_on.svg
        icons/mic_off.svg
        icons/weather_sunny.svg
        icons/weather_cloudy.svg
        icons/weather_partly_cloudy.svg
        icons/weather_overcast.svg
        icons/weather_rainy.svg
        icons/weather_heavy_rain.svg
        icons/weather_snow.svg
        icons/weather_sleet.svg
        icons/weather_storm.svg
        icons/weather_fog.svg
        icons/weather_haze.svg
        icons/weather_sand.svg
        icons/weather_wind.svg
        data/china_regions_level.min.json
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

if (ENABLE_IFLYTEK_WAKE_SDK AND EXISTS "${IFLYTEK_SDK_DIR}")
    target_include_directories(appSmartHome_Qt_MQTT PRIVATE "${IFLYTEK_SDK_DIR}/include")
    target_link_directories(appSmartHome_Qt_MQTT PRIVATE "${IFLYTEK_SDK_LIB_DIR}")
    if (MSVC AND EXISTS "${IFLYTEK_SDK_IMPORT_LIB_MSVC}")
        target_link_libraries(appSmartHome_Qt_MQTT PRIVATE "${IFLYTEK_SDK_IMPORT_LIB_MSVC}")
    elseif (MINGW AND EXISTS "${IFLYTEK_SDK_IMPORT_LIB_MINGW}")
        target_link_libraries(appSmartHome_Qt_MQTT PRIVATE "${IFLYTEK_SDK_IMPORT_LIB_MINGW}")
    else()
        target_link_libraries(appSmartHome_Qt_MQTT PRIVATE AEE_lib)
    endif()

    file(GLOB IFLYTEK_DLLS "${IFLYTEK_SDK_LIB_DIR}/*.dll")
    foreach(IFLYTEK_DLL ${IFLYTEK_DLLS})
        add_custom_command(TARGET appSmartHome_Qt_MQTT POST_BUILD
            COMMAND ${CMAKE_COMMAND} -E copy_if_different
                "${IFLYTEK_DLL}"
                "$<TARGET_FILE_DIR:appSmartHome_Qt_MQTT>"
        )
    endforeach()

    add_custom_command(TARGET appSmartHome_Qt_MQTT POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_FILE_DIR:appSmartHome_Qt_MQTT>/resource"
        COMMAND ${CMAKE_COMMAND} -E copy_directory
            "${IFLYTEK_SDK_DIR}/bin/resource/ivw70"
            "$<TARGET_FILE_DIR:appSmartHome_Qt_MQTT>/resource/ivw70"
    )
endif()

include(GNUInstallDirs)
install(TARGETS appSmartHome_Qt_MQTT
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
