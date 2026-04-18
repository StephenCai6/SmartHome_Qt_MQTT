// 结构体定义
#ifndef GLOBALDEF_H
#define GLOBALDEF_H
#include <QString>
#include <QVariant>

// 1. 设备信息 (最底层)
struct DeviceInfo {
    QString deviceId;   // 唯一 ID
    QString alias;      // 别名
    QString location;   // 区域
    QString type;       // 设备类型

    // --- 万能状态仓库 ---
    QVariantMap settings;
  /*  int power = 0;         // 开关: 0/1
    int brightness = 0;    // 灯亮度: 0-100
    QVariant mode = 0;          // 模式: 灯(0-2) / 空调(QString等)
    int temp = 26;         // 空调温度
    QString fan = "auto";  // 空调风速
    int pos = 0;           // 窗帘位置: 0-100
    double currentPower = 0.0;  // 当前实时功率 (单位: W)
    double runTime = 0.0;       // 今日累计运行时间 (单位: 秒)
    int timerDuration = 0;      // 定时时长 (单位: 秒，0表示未定时)
    int timerRemaining = 0;     // 定时剩余时间 (单位: 秒)
    double voltage = 220.0;     // 当前电压 (单位: V)*/

    // 拼装 Topic 的最后两段
    QString getBaseTopic() const {
        return QString("%1/%2").arg(location, deviceId);
    }
};

// 2. 场景信息 (中间层)
struct SceneInfo {
    QString sceneId;
    QString sceneName;

    // 该场景包含的所有设备
    QList<DeviceInfo> devices;

    // 今日累计用电
    double todayEnergy = 0.0;
    QString recordDate;
};

// 3. 用户信息 (最顶层)
struct UserInfo {
    QString userId;
    QString userName;
    QString password;

    QList<SceneInfo> scenes;
    int currentSceneIndex = 0; // 当前选中的是哪个场景
};

#endif // GLOBALDEF_H
