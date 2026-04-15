#ifndef QTMQTTEXPORTS_H
#define QTMQTTEXPORTS_H

#include <QtCore/qglobal.h>

// 强制定义为静态编译模式，这样就不会报 dllimport 的错误了
#define Q_MQTT_EXPORT 

#endif // QTMQTTEXPORTS_H