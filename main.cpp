#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include "mqttmanager.h"
#include "voicemanager.h"
#include "GlobalDef.h"
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    qputenv("QML_XHR_ALLOW_FILE_READ", QByteArrayLiteral("1"));
    QGuiApplication app(argc, argv);

    qRegisterMetaType<DeviceInfo>("DeviceInfo");
    qRegisterMetaType<SceneInfo>("SceneInfo");
    qRegisterMetaType<UserInfo>("UserInfo");
    QQuickStyle::setStyle("Basic");

    QQmlApplicationEngine engine;

    MqttManager *mqtt = new MqttManager(&app);
    VoiceManager *voice = new VoiceManager(mqtt, &app);

    // 根据设置自动启动实时模式
    QTimer::singleShot(500, [&]() {
        if (mqtt->realtimeModeOn()) {
            voice->startRealtimeMode();
        }
    });

    engine.rootContext()->setContextProperty("voiceManager", voice);
    engine.rootContext()->setContextProperty("myMqtt", mqtt);

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);

    engine.loadFromModule("SmartHome_Qt_MQTT", "Main");

    return app.exec();
}
