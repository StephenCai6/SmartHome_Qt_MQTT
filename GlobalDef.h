// 结构体定义
#ifndef GLOBALDEF_H
#define GLOBALDEF_H
#include <QString>
#include <QVariant>

// 1. 设备信息 (最底层)
struct DeviceInfo {
    QString deviceId;
    QString alias;
    QString location;
    QString type;
    QString homeId;
    QString sceneId;
    QVariantMap settings;
    bool isOnline = false;  // MQTT在线状态，收到消息时更新
    qint64 lastSeen = 0;     // 最后收到MQTT消息的时间戳

    QString getBaseTopic() const {
        return QString("%1/%2/%3").arg(location, sceneId, deviceId);
    }
};

// 2. 小场景信息 (房间)
struct SceneInfo {
    QString sceneId;
    QString sceneName;
    QString alias;
    QString homeId;
    QList<DeviceInfo> devices;
    double todayEnergy = 0.0;
    QString recordDate;
};

// 3. 大场景信息 (家/办公室)
struct HomeInfo {
    QString homeId;
    QString homeName;
    QString alias;
    QString province;
    QString city;
    QString district;
    QList<SceneInfo> scenes;
    double todayEnergy = 0.0;
    QString recordDate;
};

// 4. 用户信息 (最顶层)
struct UserInfo {
    QString userId;
    QString userName;
    QString password;
    QList<HomeInfo> homes;
    int currentHomeIndex = 0;
    int currentSceneIndex = 0;
};

#endif // GLOBALDEF_H
