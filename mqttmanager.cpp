#include "mqttmanager.h"
#include <QJsonDocument>
#include <QJsonObject>
#include <QDebug>
// #include <algorithm>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QSqlError>
#include <QJsonDocument>
#include <QJsonObject>
#include <QFile>
#include <QTimer>
#include <QDate>
#include <QRandomGenerator>

MqttManager::MqttManager(QObject *parent) : QObject(parent)
{
    m_client = new QMqttClient(this);
    m_client->setHostname("127.0.0.1");
    m_client->setPort(1883);
    m_client->setUsername("Stephen");
    m_client->setPassword("123456");
    m_todayTotalEnergy = 0.0;

    // 1. 初始化数据库
    if (QSqlDatabase::contains("qt_sql_default_connection")) {
        m_db = QSqlDatabase::database("qt_sql_default_connection");
    } else {
        m_db = QSqlDatabase::addDatabase("QSQLITE");
    }
    m_db.setDatabaseName("D:/QT/QtProject/SmartHome_Qt_MQTT/database.db"); // 确保路径正确

    // if (!m_db.open()) {
    //     qDebug() << "数据库打开失败：" << m_db.lastError().text();
    // }else {
    //     qDebug() << "数据库连接已就绪。";
    // }


    if (m_db.open()) {
        qDebug() << "--- [数据库联通测试] 成功打开 ---";

        // --- 核心测试：遍历所有用户信息 ---
        QSqlQuery testQuery("SELECT * FROM users", m_db);
        int userCount = 0;

        while (testQuery.next()) {
            // 根据你的 DB Browser 截图：0位是 userId, 1位是 userName, 2位是 password
            QString dbId = testQuery.value(0).toString();
            QString dbName = testQuery.value(1).toString();
            QString dbPwd = testQuery.value(2).toString();

            qDebug() << ">> 发现有效数据 -> ID:[" << dbId << "] Name:[" << dbName << "] Pwd:[" << dbPwd << "]";
            userCount++;
        }

if (userCount == 0) {
            qDebug() << "!! 警告 !!: 数据库虽然打开了，但 users 表是空的。请检查 DB Browser 是否点击了'写入更改'。";
        }
        qDebug() << "--- [测试结束] 共读取到" << userCount << "条记录 ---";

        // 创建设置表（如果不存在）
        QSqlQuery settingsQuery(m_db);
        settingsQuery.exec("CREATE TABLE IF NOT EXISTS app_settings ("
                        "id INTEGER PRIMARY KEY, "
                        "realtime_mode INTEGER DEFAULT 1)");
        if (settingsQuery.exec()) {
            qDebug() << "[设置表] 创建成功";
            // 插入默认设置
            QSqlQuery insertQuery(m_db);
            insertQuery.exec("INSERT OR IGNORE INTO app_settings (id, realtime_mode) VALUES (1, 1)");
        } else {
            qDebug() << "[设置表] 创建失败:" << settingsQuery.lastError().text();
        }
        loadSettings();

    } else {
        qDebug() << "!! 严重错误 !!: 数据库物理路径连接失败 -" << m_db.lastError().text();
    }

    // 2. 信号绑定
    connect(m_client, &QMqttClient::stateChanged, this, &MqttManager::isConnectedChanged);
    connect(m_client, &QMqttClient::connected, this, &MqttManager::onConnected);
    connect(m_client, &QMqttClient::messageReceived, this, &MqttManager::onMessageReceived);

    // 3. 自动执行登录（测试账号）
    this->login("1001", "123456");
    // m_client->connectToHost();   // 强行触发连接

    // 4. 启动全局电量计算定时器
    m_lastDate = QDate::currentDate(); // 初始化为当前日期
    m_energyTimer = new QTimer(this);
    connect(m_energyTimer, &QTimer::timeout, this, &MqttManager::processGlobalEnergy);
    m_energyTimer->start(1000); // 每 1000 毫秒（1秒）触发一次
}

// --- 业务逻辑：登录与按需加载 ---
void MqttManager::login(QString userId, QString password) {
    // 1. 物理检查：确认文件路径
    QFile dbFile("D:/QT/QtProject/SmartHome_Qt_MQTT/database.db");
    if (!dbFile.exists()) {
        qDebug() << "CRITICAL ERROR: 磁盘上找不到数据库文件！路径:" << dbFile.fileName();
        emit loginFailed();
        return;
    }

    // 2. 状态检查：确保数据库已打开
    if (!m_db.isOpen()) {
        if (!m_db.open()) {
            qDebug() << "SQL ERROR: 数据库无法打开 -" << m_db.lastError().text();
            emit loginFailed();
            return;
        }
    }

    qDebug() << "--- 正在查询数据库 --- 账号:" << userId << "密码:" << password;

    // 3. 执行查询
    QSqlQuery query(m_db);
    // 使用占位符防止 SQL 注入，同时也避免了手动拼接引号的麻烦
    query.prepare("SELECT userId, userName, password FROM users WHERE userId = :id AND password = :pwd");
    query.bindValue(":id", userId.trimmed());
    query.bindValue(":pwd", password);

    if (!query.exec()) {
        qDebug() << "查询执行失败:" << query.lastError().text();
        emit loginFailed();
        return;
    }

    // 4. 处理结果
    if (query.next()) {
        // 登录成功：填充当前用户信息
        m_currentUser.userId = query.value("userId").toString();
        m_currentUser.userName = query.value("userName").toString();
        m_currentUser.password = query.value("password").toString();

        qDebug() << "登录成功！用户名:" << m_currentUser.userName;

        // 立即加载该用户的场景列表
        m_currentUser.scenes.clear();
        QSqlQuery sceneQuery(m_db);
        sceneQuery.prepare("SELECT sceneId, sceneName, todayEnergy, recordDate FROM scenes WHERE userId = :uid");
        sceneQuery.bindValue(":uid", m_currentUser.userId);

        if (sceneQuery.exec()) {
            while (sceneQuery.next()) {
                SceneInfo scene;
                scene.sceneId = sceneQuery.value("sceneId").toString();
                scene.sceneName = sceneQuery.value("sceneName").toString();
                scene.todayEnergy = sceneQuery.value("todayEnergy").toDouble();
                scene.recordDate = sceneQuery.value("recordDate").toString();

                // 检查日期是否需要重置
                QString today = QDate::currentDate().toString("yyyy-MM-dd");
                if (scene.recordDate != today) {
                    scene.todayEnergy = 0.0;
                    scene.recordDate = today;
                    // 更新数据库
                    QSqlQuery updateQuery(m_db);
                    updateQuery.prepare("UPDATE scenes SET todayEnergy = 0, recordDate = ? WHERE sceneId = ?");
                    updateQuery.bindValue(0, today);
                    updateQuery.bindValue(1, scene.sceneId);
                    updateQuery.exec();
                }

                // 加载该场景所有设备
                QSqlQuery devQuery(m_db);
                devQuery.prepare("SELECT deviceId, alias, type, location, setting FROM devices WHERE sceneId = :sid");
                devQuery.bindValue(":sid", scene.sceneId);

                if (devQuery.exec()) {
                    while (devQuery.next()) {
                        DeviceInfo dev;
                        dev.deviceId = devQuery.value("deviceId").toString();
                        dev.alias = devQuery.value("alias").toString();
                        dev.type = devQuery.value("type").toString();
                        dev.location = devQuery.value("location").toString();
                        dev.settings = QJsonDocument::fromJson(devQuery.value("setting").toString().toUtf8()).toVariant().toMap();

                        scene.devices << dev;
                    }
                }
                m_currentUser.scenes << scene;
            }
            updateActiveList();
        }

        // 触发 UI 刷新信号
        emit currentUserNameChanged(); // 刷新左上角名字
        emit deviceListChanged();      // 刷新设备列表

        // 默认选中第一个场景并加载设备
        if (!m_currentUser.scenes.isEmpty()) {
            setCurrentSceneIndex(0);
        }

        // 登录成功后启动 MQTT 连接
        if (m_client->state() == QMqttClient::Disconnected) {
            m_client->connectToHost();
            qDebug() << "正在启动 MQTT 连接...";
        }
    } else {
        // 账号或密码不匹配
        qDebug() << "登录失败：用户不存在或密码错误。尝试 ID:" << userId << "Pwd:" << password;
        emit loginFailed();
    }
}

void MqttManager::loadDevicesForCurrentScene() {
    if (m_currentUser.scenes.isEmpty()) return;

    int sceneIdx = m_currentUser.currentSceneIndex;
    auto &currentDevices = m_currentUser.scenes[sceneIdx].devices; // 引用当前场景的设备列表
    QString sid = m_currentUser.scenes[sceneIdx].sceneId;

    // --- 【关键点 1】：不要使用 devices.clear() ---
    // 否则正在后台计费的 Plug 会被从内存抹除，导致电量停止计算

    QSqlQuery query(m_db);
    // --- 【关键点 2】：只查非插座设备，因为插座已经在 login 时加载过了 ---
    query.prepare("SELECT deviceId, alias, type, location, setting FROM devices "
                  "WHERE sceneId = :sid AND type != 'Plug'");
    query.bindValue(":sid", sid);

    if (query.exec()) {
        while (query.next()) {
            QString did = query.value("deviceId").toString();

            // --- 【关键点 3】：防重复检查 ---
            // 确保不会因为多次点击场景导致“灯”或“窗帘”被重复添加
            bool exists = false;
            for (const auto &existingDev : currentDevices) {
                if (existingDev.deviceId == did) {
                    exists = true;
                    break;
                }
            }

            if (!exists) {
                DeviceInfo dev;
                dev.deviceId = did;
                dev.alias = query.value("alias").toString();
                dev.type = query.value("type").toString();
                dev.location = query.value("location").toString();

                QString jsonStr = query.value("setting").toString();
                dev.settings = QJsonDocument::fromJson(jsonStr.toUtf8()).toVariant().toMap();

                currentDevices << dev;
            }
        }

        qDebug() << "场景 [" << m_currentUser.scenes[sceneIdx].sceneName << "] 设备补全成功，当前总数:" << currentDevices.size();

        // 注意：这里不需要 updateActiveList()，因为 Plug 没变，活跃清单就是准的
        emit deviceListChanged();
    } else {
        qDebug() << "补全加载失败:" << query.lastError().text();
    }
}

void MqttManager::setCurrentSceneIndex(int index) {
    if (index < 0 || index >= m_currentUser.scenes.size()) return;
    m_currentUser.currentSceneIndex = index;

    loadDevicesForCurrentScene();
    updateMqttSubscription();

    emit currentSceneChanged();
    emit deviceListChanged();
}

// --- 通讯层：接收消息并同步状态 ---
void MqttManager::onMessageReceived(const QByteArray &message, const QMqttTopicName &topic) {
    qDebug() << "收到MQTT消息 - Topic:" << topic.name() << "Payload:" << message;
    
    QStringList parts = topic.name().split("/");
    if (parts.size() < 3 || parts[0] != m_currentUser.userId) return;

    QString incomingDeviceId = parts[2];

    // 遍历所有场景，确保后台设备也能收到消息更新状态
    for (int s = 0; s < m_currentUser.scenes.size(); ++s) {
        auto &devices = m_currentUser.scenes[s].devices;
        for (int i = 0; i < devices.size(); ++i) {
            if (devices[i].deviceId == incomingDeviceId) {
                QJsonObject obj = QJsonDocument::fromJson(message).object();
                for (auto it = obj.begin(); it != obj.end(); ++it) {
                    devices[i].settings[it.key()] = it.value().toVariant();

                    // 只有当前正在看的场景，才发信号刷 UI
                    if (s == m_currentUser.currentSceneIndex) {
                        emit deviceDataChanged(i, it.key(), it.value().toVariant());
                    }
                }
                // 写入数据库
                saveDeviceToDb(devices[i]);
                return;
            }
        }
    }
}

// --- 控制层：发送指令 ---
void MqttManager::sendDeviceControl(int index, QString property, QVariant value) {
    if (index < 0 || index >= m_currentUser.scenes[m_currentUser.currentSceneIndex].devices.size()) return;

    int sIdx = m_currentUser.currentSceneIndex; // 记录当前场景索引
    DeviceInfo &dev = m_currentUser.scenes[sIdx].devices[index];

    // 1. 发送 MQTT - 格式: userId/sceneId/deviceId/property
    QString sceneId = m_currentUser.scenes[sIdx].sceneId;
    QString topic = QString("%1/%2/%3/%4").arg(m_currentUser.userId, sceneId, dev.deviceId, property);
    qDebug() << "发送控制指令 -> Topic:" << topic << "Value:" << value;
    m_client->publish(topic, value.toString().toUtf8());

    // 2. 更新内存中的状态
    dev.settings[property] = value;
    emit deviceDataChanged(index, property, value);

    // --- 【新增逻辑】：维护活跃计费清单 ---
    if (dev.type == "Plug" && property == "power") {
        if (value.toInt() == 1) {
            // 开机：加入清单，定时器开始累加运行时间
            m_activePlugs.insert(qMakePair(sIdx, index));
            qDebug() << "插座已开机，加入运行清单";
            // 重置运行时间
            dev.settings["runTime"] = 0;
            dev.settings["timerDuration"] = 0;
            dev.settings["timerRemaining"] = 0;
            emit deviceDataChanged(index, "runTime", 0);
            emit deviceDataChanged(index, "timerRemaining", 0);
        } else {
            // 关机：移出清单，停止计算，并立即保存
            m_activePlugs.remove(qMakePair(sIdx, index));
            qDebug() << "插座已关机，停止运行";
            // 关机时立即保存数据
            saveDeviceToDb(dev);
            qDebug() << "插座已保存数据到数据库";
        }
    }
    // ------------------------------------

    // 3. 重新排列 JSON 顺序 (你的原有逻辑)
    QJsonObject orderedObj;
    if (dev.settings.contains("power")) {
        orderedObj.insert("power", QJsonValue::fromVariant(dev.settings.value("power")));
    }
    if (dev.settings.contains("mode")) {
        orderedObj.insert("mode", QJsonValue::fromVariant(dev.settings.value("mode")));
    }
    QMapIterator<QString, QVariant> it(dev.settings);
    while (it.hasNext()) {
        it.next();
        QString key = it.key();
        if (key != "power" && key != "mode") {
            orderedObj.insert(key, QJsonValue::fromVariant(it.value()));
        }
    }

    // 4. 存回数据库
    QJsonDocument doc(orderedObj);
    QString settingsJson = doc.toJson(QJsonDocument::Compact);

    QSqlQuery query(m_db);
    query.exec("PRAGMA busy_timeout = 500;");
    query.prepare("UPDATE devices SET setting = :val WHERE deviceId = :did");
    query.bindValue(":val", settingsJson);
    query.bindValue(":did", dev.deviceId);

    if(!query.exec()) {
        qDebug() << "数据库更新失败:" << query.lastError().text();
    }
}

void MqttManager::saveDeviceToDb(const DeviceInfo &dev) {
    QJsonObject orderedObj;
    if (dev.settings.contains("power")) {
        orderedObj.insert("power", QJsonValue::fromVariant(dev.settings.value("power")));
    }
    if (dev.settings.contains("mode")) {
        orderedObj.insert("mode", QJsonValue::fromVariant(dev.settings.value("mode")));
    }
    QMapIterator<QString, QVariant> it(dev.settings);
    while (it.hasNext()) {
        it.next();
        QString key = it.key();
        if (key != "power" && key != "mode") {
            orderedObj.insert(key, QJsonValue::fromVariant(it.value()));
        }
    }

    QJsonDocument doc(orderedObj);
    QString settingsJson = doc.toJson(QJsonDocument::Compact);

    QSqlQuery query(m_db);
    query.exec("PRAGMA busy_timeout = 500;");
    query.prepare("UPDATE devices SET setting = :val WHERE deviceId = :did");
    query.bindValue(":val", settingsJson);
    query.bindValue(":did", dev.deviceId);

    if(!query.exec()) {
        qDebug() << "数据库更新失败:" << query.lastError().text();
    }
}

// --- 属性提取接口 (带索引检查宏，彻底解决 index out of range 问题) ---
#define DEV_CHECK(idx, val) \
int sIdx = m_currentUser.currentSceneIndex; \
    if (sIdx < 0 || sIdx >= m_currentUser.scenes.size() || idx < 0 || idx >= m_currentUser.scenes[sIdx].devices.size()) return val; \
    const DeviceInfo &dev = m_currentUser.scenes[sIdx].devices[idx];

QString  MqttManager::getDeviceType(int index) {
    DEV_CHECK(index, "")
    return dev.type;
}
QString  MqttManager::getDeviceAlias(int index) {
    DEV_CHECK(index, "")
    return dev.alias;
}
QString  MqttManager::getDeviceLocation(int index)  {
    DEV_CHECK(index, "")
    return dev.location;
}

int MqttManager::deviceCount() const {
    int sIdx = m_currentUser.currentSceneIndex;
    if (m_currentUser.scenes.isEmpty() || sIdx < 0 || sIdx >= m_currentUser.scenes.size()) return 0; // [cite: 58]
    return m_currentUser.scenes[sIdx].devices.size();
}

QString MqttManager::currentSceneName() const {
    if (m_currentUser.scenes.isEmpty()) return ""; // [cite: 59]
    return m_currentUser.scenes[m_currentUser.currentSceneIndex].sceneName;
}

int MqttManager::getDevicePower(int index) {
    DEV_CHECK(index, 0)
    return dev.settings.value("power", 0).toInt();
}

int MqttManager::getDeviceTemp(int index) {
    DEV_CHECK(index, 26)
    return dev.settings.value("temp", 26).toInt();
}

int MqttManager::getDeviceMode(int index) {
    DEV_CHECK(index, 0)
    // return dev.settings.value("mode", "cool");
    return dev.settings.value("mode", 0).toInt();
}

int MqttManager::getDevicePos(int index) {
    DEV_CHECK(index, 0)
    return dev.settings.value("position", 0).toInt();
}

int MqttManager::getDeviceBrightness(int index) {
    DEV_CHECK(index, 0)
    return dev.settings.value("brightness", 0).toInt();
}

int MqttManager::getDeviceFan(int index) {
    DEV_CHECK(index, 0)
    return dev.settings.value("fan", 0).toInt();
}

double MqttManager::getDevicePowerVal(int index) {
    DEV_CHECK(index, 0.0)
    return dev.settings.value("currentPower", 0.0).toDouble();
}

double MqttManager::getDeviceRunTime(int index) {
    DEV_CHECK(index, 0.0)
    return dev.settings.value("runTime", 0.0).toDouble();
}

int MqttManager::getDeviceTimerRemaining(int index) {
    DEV_CHECK(index, 0)
    return dev.settings.value("timerRemaining", 0).toInt();
}

double MqttManager::getTodayTotalEnergy() {
    return m_todayTotalEnergy;
}

double MqttManager::getCurrentSceneEnergy() {
    int idx = m_currentUser.currentSceneIndex;
    if (idx >= 0 && idx < m_currentUser.scenes.size()) {
        return m_currentUser.scenes[idx].todayEnergy;
    }
    return 0.0;
}

void MqttManager::setDeviceTimer(int index, int minutes) {
    int sIdx = m_currentUser.currentSceneIndex;
    if (sIdx < 0 || sIdx >= m_currentUser.scenes.size() || index < 0 || index >= m_currentUser.scenes[sIdx].devices.size()) return;
    
    DeviceInfo &dev = m_currentUser.scenes[sIdx].devices[index];
    dev.settings["timerDuration"] = minutes * 60;
    dev.settings["timerRemaining"] = minutes * 60;
    emit deviceDataChanged(index, "timerRemaining", minutes * 60);
    saveDeviceToDb(dev);
    qDebug() << "设置定时:" << minutes << "分钟";
}

void MqttManager::cancelDeviceTimer(int index) {
    int sIdx = m_currentUser.currentSceneIndex;
    if (sIdx < 0 || sIdx >= m_currentUser.scenes.size() || index < 0 || index >= m_currentUser.scenes[sIdx].devices.size()) return;
    
    DeviceInfo &dev = m_currentUser.scenes[sIdx].devices[index];
    dev.settings["timerDuration"] = 0;
    dev.settings["timerRemaining"] = 0;
    emit deviceDataChanged(index, "timerRemaining", 0);
    saveDeviceToDb(dev);
    qDebug() << "取消定时并保存";
}

// --- MQTT 基础状态管理 ---
void MqttManager::updateMqttSubscription() {
    if (m_client->state() != QMqttClient::Connected || m_currentUser.scenes.isEmpty()) return; // [cite: 42]
    if (!m_currentSubscription.isEmpty()) m_client->unsubscribe(m_currentSubscription); // [cite: 43]

    QString sceneId = m_currentUser.scenes[m_currentUser.currentSceneIndex].sceneId;
    m_currentSubscription = QString("%1/%2/#").arg(m_currentUser.userId, sceneId); // [cite: 44]
    qDebug() << "订阅Topic:" << m_currentSubscription;
    m_client->subscribe(m_currentSubscription);
}

void MqttManager::onConnected() { updateMqttSubscription(); emit isConnectedChanged(); } // [cite: 63]
void MqttManager::connectToHost() { m_client->connectToHost(); } // [cite: 63]
bool MqttManager::isConnected() const { return m_client->state() == QMqttClient::Connected; } // [cite: 64]

// 快捷控制接口
void MqttManager::setAirConditioner(int index, int power, int temp, QString mode, QString fan) {
    QJsonObject obj; obj["power"] = power; obj["temp"] = temp; obj["mode"] = mode; obj["fan"] = fan; // [cite: 56, 57]
    sendDeviceControl(index, "status", QJsonDocument(obj).toVariant());
}
void MqttManager::setCurtain(int index, int pos) { sendDeviceControl(index, "position", pos); } // [cite: 61]
void MqttManager::stopCurtain(int index) { sendDeviceControl(index, "action", "stop"); } // [cite: 62]

QStringList MqttManager::sceneNames() const {
    QStringList names;
    // 遍历当前登录用户的所有场景
    for (const auto &scene : m_currentUser.scenes) {
        names << scene.sceneName; // 提取场景名字，如 "张三的家", "办公室"
    }
    return names;
}

void MqttManager::processGlobalEnergy() {
    if (m_currentUser.scenes.isEmpty()) return;

    // 定义固定功率
    const double lightPower = 50.0;
    const double curtainPower = 50.0;
    const double acDefaultPower = 800.0;

    // --- 按场景累加用电量 ---
    m_todayTotalEnergy = 0.0;
    for (int s = 0; s < m_currentUser.scenes.size(); ++s) {
        SceneInfo &scene = m_currentUser.scenes[s];
        double sceneEnergyThisSecond = 0.0;

        for (int i = 0; i < scene.devices.size(); ++i) {
            DeviceInfo &dev = scene.devices[i];
            int power = dev.settings.value("power", 0).toInt();
            if (power != 1) continue;

            double devicePower = 0.0;
            QString devType = dev.type;

            if (devType == "Plug" || devType == "AC") {
                devicePower = dev.settings.value("currentPower", 0.0).toDouble();
                if (devType == "AC" && devicePower <= 0) {
                    devicePower = acDefaultPower;
                }
            } else if (devType == "Light") {
                devicePower = lightPower;
            } else if (devType == "Curtain") {
                devicePower = curtainPower;
            }

            if (devicePower > 0) {
                sceneEnergyThisSecond += devicePower / 3600000.0;
            }
        }

        scene.todayEnergy += sceneEnergyThisSecond;
        m_todayTotalEnergy += scene.todayEnergy;
    }

    // 每60秒保存一次场景能耗到数据库
    static int saveCounter = 0;
    saveCounter++;
    if (saveCounter >= 60) {
        saveCounter = 0;
        saveScenesEnergyToDb();
    }

    emit todayEnergyChanged();
    
    // 每10秒打印一次用电统计
    static int printCounter = 0;
    printCounter++;
    if (printCounter >= 10) {
        printCounter = 0;
        int currentSIdx = m_currentUser.currentSceneIndex;
        if (currentSIdx >= 0 && currentSIdx < m_currentUser.scenes.size()) {
            qDebug() << "===== 当前场景用电 =====";
            qDebug() << m_currentUser.scenes[currentSIdx].sceneName 
                     << " 今日用电:" << QString::number(m_currentUser.scenes[currentSIdx].todayEnergy, 'f', 4) << "度";
            
            // 打印各设备用电详情
            auto &devs = m_currentUser.scenes[currentSIdx].devices;
            for (int i = 0; i < devs.size(); ++i) {
                int power = devs[i].settings.value("power", 0).toInt();
                if (power == 1) {
                    double p = 0;
                    if (devs[i].type == "Plug" || devs[i].type == "AC") {
                        p = devs[i].settings.value("currentPower", 0.0).toDouble();
                        if (devs[i].type == "AC" && p <= 0) p = acDefaultPower;
                    } else if (devs[i].type == "Light") {
                        p = lightPower;
                    } else if (devs[i].type == "Curtain") {
                        p = curtainPower;
                    }
                    if (p > 0) {
                        qDebug() << "  -" << devs[i].alias << "(" << devs[i].type << "):" << p << "W";
                    }
                }
            }
            qDebug() << "====================";
        }
    }

    // --- 3. 更新活跃插座的运行时间 + 定时器 ---
    if (m_activePlugs.isEmpty()) {
        // 没有活跃插座但可能有其他设备在运行，仍需存盘
    } else {
        bool hasDataChanged = false;
        int currentSIdx = m_currentUser.currentSceneIndex;

        for (const auto &pos : m_activePlugs) {
            int sIdx = pos.first;
            int dIdx = pos.second;

            DeviceInfo &dev = m_currentUser.scenes[sIdx].devices[dIdx];
            
            // 运行时间累加
            double currentRunTime = dev.settings.value("runTime", 0.0).toDouble();
            double newRunTime = currentRunTime + 1.0;
            dev.settings["runTime"] = newRunTime;
            
            if (sIdx == currentSIdx) {
                emit deviceDataChanged(dIdx, "runTime", newRunTime);
            }
            
            // 定时器倒计时
            int timerRemaining = dev.settings.value("timerRemaining", 0).toInt();
            if (timerRemaining > 0) {
                timerRemaining--;
                dev.settings["timerRemaining"] = timerRemaining;
                
                if (sIdx == currentSIdx) {
                    emit deviceDataChanged(dIdx, "timerRemaining", timerRemaining);
                }
                
                if (timerRemaining == 0) {
                    dev.settings["power"] = 0;
                    emit deviceDataChanged(dIdx, "power", 0);
                    m_activePlugs.remove(qMakePair(sIdx, dIdx));
                    qDebug() << "定时到，自动关闭插座";
                }
                hasDataChanged = true;
            }
        }

        // 每分钟存盘
        int currentSec = QTime::currentTime().second();
        if (hasDataChanged && (currentSec == 0)) {
            saveAllDevicesToDb();
        }
    }
}

void MqttManager::saveAllDevicesToDb() {
    if (!m_db.isOpen()) return;

    QSqlQuery query(m_db);
    query.exec("PRAGMA busy_timeout = 500;");
    m_db.transaction();

    // 遍历所有场景的所有设备，确保后台数据也存进去
    for (int s = 0; s < m_currentUser.scenes.size(); ++s) {
        for (const auto &dev : m_currentUser.scenes[s].devices) {
            QJsonDocument doc(QJsonObject::fromVariantMap(dev.settings));
            query.prepare("UPDATE devices SET setting = :val WHERE deviceId = :did");
            query.bindValue(":val", doc.toJson(QJsonDocument::Compact));
            query.bindValue(":did", dev.deviceId);
            query.exec();
        }
    }

    if (m_db.commit()) {
        qDebug() << "所有设备状态已成功同步至数据库";
    }
}

void MqttManager::saveScenesEnergyToDb() {
    if (!m_db.isOpen()) return;

    QSqlQuery query(m_db);
    query.exec("PRAGMA busy_timeout = 500;");
    m_db.transaction();

    QString today = QDate::currentDate().toString("yyyy-MM-dd");

    for (int s = 0; s < m_currentUser.scenes.size(); ++s) {
        query.prepare("UPDATE scenes SET todayEnergy = :energy, recordDate = :date WHERE sceneId = :sid");
        query.bindValue(":energy", m_currentUser.scenes[s].todayEnergy);
        query.bindValue(":date", today);
        query.bindValue(":sid", m_currentUser.scenes[s].sceneId);
        query.exec();
    }

    if (m_db.commit()) {
        qDebug() << "场景能耗已同步至数据库";
    }
}

void MqttManager::updateActiveList() {
    m_activePlugs.clear(); // 先清空，防止重复调用导致数据乱了

    for (int s = 0; s < m_currentUser.scenes.size(); ++s) {
        auto &devices = m_currentUser.scenes[s].devices;
        for (int i = 0; i < devices.size(); ++i) {
            // 只要是插座且处于开启状态
            if (devices[i].type == "Plug") {
                int pState = devices[i].settings.value("power", 0).toInt();
                if (pState == 1) {
                    m_activePlugs.insert(qMakePair(s, i));
                }
            }
        }
    }
}

// 根据别名查找设备索引
int MqttManager::getIndexByAlias(const QString &alias) {
    for (int s = 0; s < m_currentUser.scenes.size(); ++s) {
        auto &devices = m_currentUser.scenes[s].devices;
        for (int i = 0; i < devices.size(); ++i) {
            // 只要用户说的话里包含了数据库存的 alias
            if (alias.contains(devices[i].alias)) {
                return i;
            }
        }
    }
    return -1;
}

// 根据索引获取设备类型 (用于锁定 setting 范围)
// QString MqttManager::getDeviceType(int index) {
//     // 假设在当前活跃场景寻找
//     if (index >= 0 && index < m_currentUser.scenes[0].devices.size()) {
//         return m_currentUser.scenes[0].devices[index].type;
//     }
//     return "";
// }

void MqttManager::loadSettings() {
    QSqlQuery query(m_db);
    query.exec("SELECT realtime_mode FROM app_settings WHERE id = 1");
    if (query.next()) {
        m_realtimeMode = query.value(0).toInt() == 1;
        qDebug() << "[设置] 实时模式:" << (m_realtimeMode ? "开启" : "关闭");
    }
}

void MqttManager::saveSettings() {
    QSqlQuery query(m_db);
    query.prepare("UPDATE app_settings SET realtime_mode = :mode WHERE id = 1");
    query.bindValue(":mode", m_realtimeMode ? 1 : 0);
    query.exec();
}

void MqttManager::setRealtimeMode(bool enabled) {
    m_realtimeMode = enabled;
    saveSettings();
    qDebug() << "[设置] 实时模式已设为:" << (enabled ? "开启" : "关闭");
    emit currentUserNameChanged();
}

void MqttManager::toggleRealtimeMode() {
    setRealtimeMode(!m_realtimeMode);
}

MqttManager::~MqttManager()
{
    qDebug() << "程序正在关闭，正在执行最后一次存档...";
    saveAllDevicesToDb(); // 确保最后的电量数据不丢失
}
