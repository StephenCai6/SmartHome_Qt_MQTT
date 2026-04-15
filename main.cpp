#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include "mqttmanager.h"
#include "voicemanager.h"
#include <QQmlContext>
#include "GlobalDef.h"
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    qRegisterMetaType<DeviceInfo>("DeviceInfo");
    qRegisterMetaType<SceneInfo>("SceneInfo");
    qRegisterMetaType<UserInfo>("UserInfo");
    QQuickStyle::setStyle("Basic");

    QQmlApplicationEngine engine;

    // 实例化管理类
    MqttManager *mqtt = new MqttManager(&app);
    VoiceManager *voice = new VoiceManager(mqtt, &app);

    // 将单例对象暴露给 QML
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
