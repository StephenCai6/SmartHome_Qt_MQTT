#include "mqttmanager.h"
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QDebug>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QSqlError>
#include <QFile>
#include <QTimer>
#include <QDate>
#include <QRandomGenerator>
#include <QRegularExpression>
#include <QNetworkRequest>
#include <QUrl>
#include <QUrlQuery>
#include <QHostInfo>
#include <QNetworkProxy>
#include <QCoreApplication>
#include <QDir>
#include <QRegularExpression>
#include <zlib.h>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QSqlError>
#include <QFile>
#include <QTimer>
#include <QDate>
#include <QRandomGenerator>
#include <QNetworkRequest>
#include <QUrl>
#include <QSslSocket>
#include <QHostInfo>
#include <QNetworkProxy>

namespace {
const QSet<QString> &settingWrapperKeys() {
    static const QSet<QString> keys = {"ack", "value", "status", "setting"};
    return keys;
}

const QSet<QString> &settingMetaKeys() {
    static const QSet<QString> keys = {"ack", "ok", "property", "ts", "type", "op", "value", "status", "setting"};
    return keys;
}

QVariantMap sanitizeDeviceSettingMap(const QVariantMap &input) {
    QVariantMap result;

    for (auto it = input.begin(); it != input.end(); ++it) {
        const QString &key = it.key();
        if (settingWrapperKeys().contains(key) && it.value().canConvert<QVariantMap>()) {
            const QVariantMap nested = sanitizeDeviceSettingMap(it.value().toMap());
            for (auto nestedIt = nested.begin(); nestedIt != nested.end(); ++nestedIt) {
                result[nestedIt.key()] = nestedIt.value();
            }
        }
    }

    for (auto it = input.begin(); it != input.end(); ++it) {
        const QString &key = it.key();
        if (settingMetaKeys().contains(key)) continue;
        if (it.value().canConvert<QVariantMap>() || it.value().canConvert<QVariantList>()) continue;
        result[key] = it.value();
    }

    return result;
}

void mergeSanitizedSettings(QVariantMap &target, const QVariantMap &incoming) {
    const QVariantMap cleanIncoming = sanitizeDeviceSettingMap(incoming);
    for (auto it = cleanIncoming.begin(); it != cleanIncoming.end(); ++it) {
        target[it.key()] = it.value();
    }
    target = sanitizeDeviceSettingMap(target);
}

QByteArray mqttPayloadBytes(const QVariant &value) {
    if (value.canConvert<QVariantMap>()) {
        return QJsonDocument(QJsonObject::fromVariantMap(sanitizeDeviceSettingMap(value.toMap()))).toJson(QJsonDocument::Compact);
    }
    if (value.canConvert<QVariantList>()) {
        return QJsonDocument(QJsonArray::fromVariantList(value.toList())).toJson(QJsonDocument::Compact);
    }
    return value.toString().toUtf8();
}
}

MqttManager::MqttManager(QObject *parent) : QObject(parent)
{
    m_client = new QMqttClient(this);
    m_client->setHostname("127.0.0.1");
    m_client->setPort(1883);
    m_client->setUsername("Stephen");
    m_client->setPassword("123456");
    m_todayTotalEnergy = 0.0;
    m_networkManager = new QNetworkAccessManager(this);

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

        // 创建 users 表（如果不存在）
        QSqlQuery createUsersTable(m_db);
        createUsersTable.exec("CREATE TABLE IF NOT EXISTS users ("
                            "userId TEXT PRIMARY KEY, "
                            "userName TEXT NOT NULL, "
                            "password TEXT NOT NULL, "
                            "pendingDeletion INTEGER DEFAULT 0, "
                            "deleteRequestedAt TEXT DEFAULT '', "
                            "deleteAfter TEXT DEFAULT '')");
        if (createUsersTable.exec()) {
            qDebug() << "[用户表] 创建成功";
        }

        {
            QSqlQuery q(m_db);
            q.exec("PRAGMA table_info(users)");
            QStringList userCols;
            while (q.next()) {
                userCols << q.value(1).toString();
            }
            if (!userCols.contains("pendingDeletion")) {
                QSqlQuery(m_db).exec("ALTER TABLE users ADD COLUMN pendingDeletion INTEGER DEFAULT 0");
            }
            if (!userCols.contains("deleteRequestedAt")) {
                QSqlQuery(m_db).exec("ALTER TABLE users ADD COLUMN deleteRequestedAt TEXT DEFAULT ''");
            }
            if (!userCols.contains("deleteAfter")) {
                QSqlQuery(m_db).exec("ALTER TABLE users ADD COLUMN deleteAfter TEXT DEFAULT ''");
            }
        }

        // 如果 users 表为空，创建测试用户
        QSqlQuery checkUsers(m_db);
        checkUsers.exec("SELECT COUNT(*) FROM users");
        if (checkUsers.next() && checkUsers.value(0).toInt() == 0) {
            QSqlQuery insertUser(m_db);
            insertUser.exec("INSERT INTO users (userId, userName, password) VALUES ('1001', '测试用户', '123456')");
            qDebug() << "[测试用户] 已创建";
        }

        // --- 核心测试：遍历所有用户信息 ---
        QSqlQuery testQuery("SELECT * FROM users", m_db);
        int userCount = 0;

        while (testQuery.next()) {
            QString dbId = testQuery.value(0).toString();
            QString dbName = testQuery.value(1).toString();
            QString dbPwd = testQuery.value(2).toString();

            qDebug() << ">> 发现有效数据 -> ID:[" << dbId << "] Name:[" << dbName << "] Pwd:[" << dbPwd << "]";
            userCount++;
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

    // 创建 homes 表
    QSqlQuery homeTableQuery(m_db);
    homeTableQuery.exec("CREATE TABLE IF NOT EXISTS homes ("
                       "homeId TEXT PRIMARY KEY, "
                       "userId TEXT NOT NULL, "
                       "homeName TEXT NOT NULL, "
                       "alias TEXT, "
                       "province TEXT DEFAULT '广东', "
                       "city TEXT DEFAULT '东莞', "
                       "district TEXT DEFAULT '', "
                       "todayEnergy REAL DEFAULT 0, "
                       "recordDate TEXT)");
    if (homeTableQuery.exec()) {
        qDebug() << "[大场景表] 创建成功";
    } else {
        qDebug() << "[大场景表] 创建失败:" << homeTableQuery.lastError().text();
    }

    // 检查并添加 province, city, district 列（如果不存在）
    QSqlQuery checkCol(m_db);
    checkCol.exec("PRAGMA table_info(homes)");
    QStringList existingCols;
    while (checkCol.next()) {
        existingCols << checkCol.value(1).toString();
    }
    if (!existingCols.contains("province")) {
        QSqlQuery(m_db).exec("ALTER TABLE homes ADD COLUMN province TEXT DEFAULT '广东'");
    }
    if (!existingCols.contains("city")) {
        QSqlQuery(m_db).exec("ALTER TABLE homes ADD COLUMN city TEXT DEFAULT '东莞'");
    }
    if (!existingCols.contains("district")) {
        QSqlQuery(m_db).exec("ALTER TABLE homes ADD COLUMN district TEXT DEFAULT ''");
    }

    // 创建/迁移 scenes 表
    QSqlQuery sceneTableQuery(m_db);
    sceneTableQuery.exec("CREATE TABLE IF NOT EXISTS scenes ("
                       "sceneId TEXT PRIMARY KEY, "
                       "userId TEXT NOT NULL, "
                       "homeId TEXT, "
                       "sceneName TEXT NOT NULL, "
                       "alias TEXT, "
                       "todayEnergy REAL DEFAULT 0, "
                       "recordDate TEXT)");
    if (sceneTableQuery.exec()) {
        qDebug() << "[场景表] 创建成功";
    } else {
        qDebug() << "[场景表] 创建失败:" << sceneTableQuery.lastError().text();
    }

    // 给 scenes 添加缺失的列
    {
        QSqlQuery q(m_db);
        q.exec("PRAGMA table_info(scenes)");
        bool hasHomeId = false, hasAlias = false;
        while (q.next()) {
            QString colName = q.value(1).toString();
            if (colName == "homeId") hasHomeId = true;
            if (colName == "alias") hasAlias = true;
        }
        if (!hasHomeId) q.exec("ALTER TABLE scenes ADD COLUMN homeId TEXT");
        if (!hasAlias) q.exec("ALTER TABLE scenes ADD COLUMN alias TEXT");
    }

    // 创建/迁移 devices 表
    QSqlQuery deviceTableQuery(m_db);
    deviceTableQuery.exec("CREATE TABLE IF NOT EXISTS devices ("
                       "deviceId TEXT PRIMARY KEY, "
                       "userId TEXT NOT NULL, "
                       "sceneId TEXT NOT NULL, "
                       "homeId TEXT, "
                       "alias TEXT NOT NULL, "
                       "type TEXT NOT NULL, "
                       "location TEXT, "
                       "setting TEXT)");
    if (deviceTableQuery.exec()) {
        qDebug() << "[设备表] 创建成功";
    } else {
        qDebug() << "[设备表] 创建失败:" << deviceTableQuery.lastError().text();
    }

    // 给 devices 添加缺失列
    {
        QSqlQuery q(m_db);
        q.exec("PRAGMA table_info(devices)");
        bool hasHomeId = false;
        bool hasUserId = false;
        while (q.next()) {
            const QString col = q.value(1).toString();
            if (col == "homeId") hasHomeId = true;
            if (col == "userId") hasUserId = true;
        }
        if (!hasHomeId) q.exec("ALTER TABLE devices ADD COLUMN homeId TEXT");
        if (!hasUserId) q.exec("ALTER TABLE devices ADD COLUMN userId TEXT");
    }

    {
        QSqlQuery q(m_db);
        q.exec("UPDATE devices SET userId = (SELECT userId FROM scenes WHERE scenes.sceneId = devices.sceneId) WHERE userId IS NULL OR userId = ''");
    }

    // 产品已下线温湿度传感器，启动时自动清理旧库中的历史记录。
    {
        QSqlQuery q(m_db);
        if (q.exec("DELETE FROM devices WHERE type = 'SensorTempHumi'")) {
            const qint64 removed = q.numRowsAffected();
            if (removed > 0) {
                qDebug() << "[迁移] 已清理旧温湿度设备记录:" << removed << "条";
            }
        }
    }

    ensureEnergyDailyTable();
        cleanupExpiredPendingDeletions();

    loadSettings();

    } else {
        qDebug() << "!! 严重错误 !!: 数据库物理路径连接失败 -" << m_db.lastError().text();
    }

    // 2. 信号绑定
    connect(m_client, &QMqttClient::stateChanged, this, &MqttManager::isConnectedChanged);
    connect(m_client, &QMqttClient::connected, this, &MqttManager::onConnected);
    connect(m_client, &QMqttClient::messageReceived, this, &MqttManager::onMessageReceived);
    qDebug() << "MQTT信号绑定完成";

    // 3. 根据本地配置决定是否自动登录
    const QVariantMap loginConfig = getLoginConfig();
    if (loginConfig.value("autoLogin").toBool()
        && !loginConfig.value("userId").toString().trimmed().isEmpty()
        && !loginConfig.value("password").toString().isEmpty()) {
        this->login(loginConfig.value("userId").toString(),
                    loginConfig.value("password").toString());
    }

    qDebug() << "开始MQTT连接...";
    m_client->connectToHost();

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

    cleanupExpiredPendingDeletions();

    qDebug() << "--- 正在查询数据库 --- 账号:" << userId << "密码:" << password;

    // 3. 执行查询
    QSqlQuery query(m_db);
    // 使用占位符防止 SQL 注入，同时也避免了手动拼接引号的麻烦
    query.prepare("SELECT userId, userName, password, pendingDeletion, deleteAfter FROM users WHERE userId = :id AND password = :pwd");
    query.bindValue(":id", userId.trimmed());
    query.bindValue(":pwd", password);

    if (!query.exec()) {
        qDebug() << "查询执行失败:" << query.lastError().text();
        emit loginFailed();
        return;
    }

    // 4. 处理结果
    if (query.next()) {
        const bool pendingDeletion = query.value("pendingDeletion").toInt() == 1;
        const QDateTime deleteAfter = QDateTime::fromString(query.value("deleteAfter").toString(), Qt::ISODate);

        if (pendingDeletion && deleteAfter.isValid() && deleteAfter <= QDateTime::currentDateTime()) {
            deleteAccountData(query.value("userId").toString());
            setLoggedIn(false);
            emit loginFailed();
            emit authNotice("该账户的注销已生效，相关数据已清理");
            return;
        }

        if (pendingDeletion) {
            QSqlQuery restoreQuery(m_db);
            restoreQuery.prepare("UPDATE users SET pendingDeletion = 0, deleteRequestedAt = '', deleteAfter = '' WHERE userId = ?");
            restoreQuery.bindValue(0, query.value("userId").toString());
            restoreQuery.exec();
            emit authNotice("已为你取消注销申请，账户和数据均已恢复");
        }

        // 登录成功：填充当前用户信息
        m_currentUser.userId = query.value("userId").toString();
        m_currentUser.userName = query.value("userName").toString();
        m_currentUser.password = query.value("password").toString();

        qDebug() << "登录成功！用户名:" << m_currentUser.userName;

        // 加载大场景列表
        loadHomes();
        setLoggedIn(true);
        emit loginSucceeded();
    } else {
        qDebug() << "登录失败";
        setLoggedIn(false);
        emit loginFailed();
    }
}

void MqttManager::registerUser(QString userName, QString userId, QString password) {
    userName = userName.trimmed();
    userId = userId.trimmed();

    if (userName.isEmpty()) {
        emit registerFailed("用户名不能为空");
        return;
    }
    if (userId.isEmpty()) {
        emit registerFailed("账号不能为空");
        return;
    }
    if (!QRegularExpression("^[A-Za-z0-9_]{4,20}$").match(userId).hasMatch()) {
        emit registerFailed("账号需为4-20位字母、数字或下划线");
        return;
    }
    if (password.length() < 6) {
        emit registerFailed("密码长度至少为6位");
        return;
    }
    if (!m_db.isOpen() && !m_db.open()) {
        emit registerFailed("数据库不可用，请稍后重试");
        return;
    }

    QSqlQuery checkQuery(m_db);
    checkQuery.prepare("SELECT COUNT(*) FROM users WHERE userId = ?");
    checkQuery.bindValue(0, userId);
    if (!checkQuery.exec()) {
        emit registerFailed("注册失败，请稍后重试");
        return;
    }
    if (checkQuery.next() && checkQuery.value(0).toInt() > 0) {
        emit registerFailed("账号已存在，请更换一个账号");
        return;
    }

    QSqlQuery insertQuery(m_db);
    insertQuery.prepare("INSERT INTO users (userId, userName, password) VALUES (?, ?, ?)");
    insertQuery.bindValue(0, userId);
    insertQuery.bindValue(1, userName);
    insertQuery.bindValue(2, password);
    if (!insertQuery.exec()) {
        qDebug() << "注册失败:" << insertQuery.lastError().text();
        emit registerFailed("注册失败，请稍后重试");
        return;
    }

    emit registerSucceeded();
}

QVariantMap MqttManager::getLoginConfig() const {
    QVariantMap config;
    config["userId"] = "";
    config["password"] = "";
    config["remember"] = false;
    config["autoLogin"] = false;

    QFile file(loginConfigPath());
    if (!file.exists() || !file.open(QIODevice::ReadOnly)) {
        return config;
    }

    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    file.close();
    if (!doc.isObject()) {
        return config;
    }

    const QJsonObject obj = doc.object();
    config["userId"] = obj.value("userId").toString();
    config["password"] = obj.value("password").toString();
    config["remember"] = obj.value("remember").toBool(false);
    config["autoLogin"] = obj.value("autoLogin").toBool(false);
    if (!config.value("remember").toBool()) {
        config["password"] = "";
        config["autoLogin"] = false;
    }
    return config;
}

void MqttManager::saveLoginConfig(QString userId, QString password, bool remember, bool autoLogin) {
    QJsonObject obj;
    obj["userId"] = userId.trimmed();
    obj["password"] = remember ? password : "";
    obj["remember"] = remember;
    obj["autoLogin"] = remember && autoLogin;

    QFile file(loginConfigPath());
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        qDebug() << "保存登录配置失败:" << file.fileName();
        return;
    }
    file.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
    file.close();
}

void MqttManager::clearLoginConfig() {
    saveLoginConfig("", "", false, false);
}

void MqttManager::logout() {
    if (!m_currentSubscription.isEmpty()) {
        m_client->unsubscribe(m_currentSubscription);
        m_currentSubscription.clear();
    }

    m_currentUser = UserInfo{};
    m_currentUser.currentHomeIndex = -1;
    m_currentUser.currentSceneIndex = -1;
    m_todayTotalEnergy = 0.0;
    setLoggedIn(false);

    emit currentUserNameChanged();
    emit currentHomeChanged();
    emit currentSceneChanged();
    emit deviceListChanged();
    emit todayEnergyChanged();
}

bool MqttManager::deleteCurrentAccount() {
    if (m_currentUser.userId.trimmed().isEmpty()) {
        return false;
    }
    if (!m_db.isOpen() && !m_db.open()) {
        return false;
    }

    const QString userId = m_currentUser.userId.trimmed();
    const QDateTime now = QDateTime::currentDateTime();
    const QDateTime deleteAfter = now.addDays(7);

    QSqlQuery q(m_db);
    q.prepare("UPDATE users SET pendingDeletion = 1, deleteRequestedAt = ?, deleteAfter = ? WHERE userId = ?");
    q.bindValue(0, now.toString(Qt::ISODate));
    q.bindValue(1, deleteAfter.toString(Qt::ISODate));
    q.bindValue(2, userId);
    if (!q.exec()) {
        return false;
    }

    clearLoginConfig();
    logout();
    emit authNotice("已提交注销申请，7天内重新登录可自动撤销");
    return true;
}

void MqttManager::cleanupExpiredPendingDeletions() {
    if (!m_db.isOpen() && !m_db.open()) {
        return;
    }

    QSqlQuery q(m_db);
    q.prepare("SELECT userId, deleteAfter FROM users WHERE pendingDeletion = 1");
    if (!q.exec()) {
        return;
    }

    const QDateTime now = QDateTime::currentDateTime();
    QStringList expiredUsers;
    while (q.next()) {
        const QDateTime deleteAfter = QDateTime::fromString(q.value("deleteAfter").toString(), Qt::ISODate);
        if (deleteAfter.isValid() && deleteAfter <= now) {
            expiredUsers << q.value("userId").toString();
        }
    }

    for (const QString &userId : expiredUsers) {
        deleteAccountData(userId);
    }
}

bool MqttManager::deleteAccountData(const QString &userId) {
    if (userId.trimmed().isEmpty()) {
        return false;
    }
    if (!m_db.isOpen() && !m_db.open()) {
        return false;
    }
    if (!m_db.transaction()) {
        return false;
    }

    QSqlQuery q1(m_db);
    q1.prepare("DELETE FROM devices WHERE userId = ?");
    q1.bindValue(0, userId);
    const bool ok1 = q1.exec();

    QSqlQuery q2(m_db);
    q2.prepare("DELETE FROM scenes WHERE userId = ?");
    q2.bindValue(0, userId);
    const bool ok2 = q2.exec();

    QSqlQuery q3(m_db);
    q3.prepare("DELETE FROM homes WHERE userId = ?");
    q3.bindValue(0, userId);
    const bool ok3 = q3.exec();

    QSqlQuery q4(m_db);
    q4.prepare("DELETE FROM energy_daily WHERE userId = ?");
    q4.bindValue(0, userId);
    const bool ok4 = q4.exec();

    QSqlQuery q5(m_db);
    q5.prepare("DELETE FROM users WHERE userId = ?");
    q5.bindValue(0, userId);
    const bool ok5 = q5.exec();

    if (!ok1 || !ok2 || !ok3 || !ok4 || !ok5) {
        m_db.rollback();
        return false;
    }
    return m_db.commit();
}

void MqttManager::loadHomes() {
    if (m_db.isOpen()) {
        // 数据迁移：仅当存在旧场景数据但缺失 home 层时，补一个默认"家"
        QSqlQuery checkHomes(m_db);
        checkHomes.prepare("SELECT COUNT(*) FROM homes WHERE userId = ?");
        checkHomes.bindValue(0, m_currentUser.userId);
        if (checkHomes.next() && checkHomes.value(0).toInt() == 0) {
            QSqlQuery checkLegacyScenes(m_db);
            checkLegacyScenes.prepare("SELECT COUNT(*) FROM scenes WHERE userId = ?");
            checkLegacyScenes.bindValue(0, m_currentUser.userId);
            const bool hasLegacyScenes =
                checkLegacyScenes.exec() && checkLegacyScenes.next() && checkLegacyScenes.value(0).toInt() > 0;

            if (hasLegacyScenes) {
                QString defaultHomeId = m_currentUser.userId + "_home";
                QString today = QDate::currentDate().toString("yyyy-MM-dd");
                QSqlQuery insertHome(m_db);
                insertHome.prepare("INSERT INTO homes (homeId, userId, homeName, alias, todayEnergy, recordDate) VALUES (?, ?, ?, ?, 0, ?)");
                insertHome.bindValue(0, defaultHomeId);
                insertHome.bindValue(1, m_currentUser.userId);
                insertHome.bindValue(2, "家");
                insertHome.bindValue(3, "home");
                insertHome.bindValue(4, today);
                insertHome.exec();

                QSqlQuery updateScenes(m_db);
                updateScenes.prepare("UPDATE scenes SET homeId = ? WHERE userId = ? AND (homeId IS NULL OR homeId = '')");
                updateScenes.bindValue(0, defaultHomeId);
                updateScenes.bindValue(1, m_currentUser.userId);
                updateScenes.exec();

                QSqlQuery updateDevices(m_db);
                updateDevices.prepare("UPDATE devices SET homeId = (SELECT homeId FROM scenes WHERE scenes.sceneId = devices.sceneId) WHERE devices.sceneId IN (SELECT sceneId FROM scenes WHERE scenes.userId = ?)");
                updateDevices.bindValue(0, m_currentUser.userId);
                updateDevices.exec();

                qDebug() << "[迁移] 已创建默认大场景并将现有数据归入";
            }
        }

        m_currentUser.homes.clear();
        QSqlQuery homeQuery(m_db);
homeQuery.prepare("SELECT homeId, homeName, alias, city, province, district, todayEnergy, recordDate FROM homes WHERE userId = :uid");
        homeQuery.bindValue(":uid", m_currentUser.userId);

        if (homeQuery.exec()) {
while (homeQuery.next()) {
                HomeInfo home;
                home.homeId = homeQuery.value("homeId").toString();
                home.homeName = homeQuery.value("homeName").toString();
                home.alias = homeQuery.value("alias").toString();
                home.province = homeQuery.value("province").toString();
                home.city = homeQuery.value("city").toString();
                home.district = homeQuery.value("district").toString();
                if (home.alias.isEmpty()) {
                    QStringList parts = home.homeId.split("_");
                    home.alias = parts.last();
                }
                if (home.city.isEmpty()) {
                    home.province = "广东";
                    home.city = "东莞";
                    home.district.clear();
                    QSqlQuery updateLoc(m_db);
                    updateLoc.prepare("UPDATE homes SET province = ?, city = ?, district = ? WHERE homeId = ?");
                    updateLoc.bindValue(0, "广东");
                    updateLoc.bindValue(1, "东莞");
                    updateLoc.bindValue(2, "");
                    updateLoc.bindValue(3, home.homeId);
                    updateLoc.exec();
                }
                home.todayEnergy = homeQuery.value("todayEnergy").toDouble();
                home.recordDate = homeQuery.value("recordDate").toString();

                QString today = QDate::currentDate().toString("yyyy-MM-dd");
                if (home.recordDate != today) {
                    QSqlQuery ins(m_db);
                    ins.prepare("INSERT OR REPLACE INTO energy_daily (userId, scope, homeId, sceneId, date, energy) VALUES (?, 'home', ?, '', ?, ?)");
                    ins.bindValue(0, m_currentUser.userId);
                    ins.bindValue(1, home.homeId);
                    ins.bindValue(2, home.recordDate);
                    ins.bindValue(3, home.todayEnergy);
                    ins.exec();
                    home.todayEnergy = 0.0;
                    home.recordDate = today;
                    QSqlQuery updateQuery(m_db);
                    updateQuery.prepare("UPDATE homes SET todayEnergy = 0, recordDate = ? WHERE homeId = ?");
                    updateQuery.bindValue(0, today);
                    updateQuery.bindValue(1, home.homeId);
                    updateQuery.exec();
                }

                // 加载该大场景下的小场景
                QSqlQuery sceneQuery(m_db);
                sceneQuery.prepare("SELECT sceneId, sceneName, alias, todayEnergy, recordDate FROM scenes WHERE homeId = :hid");
                sceneQuery.bindValue(":hid", home.homeId);

                if (sceneQuery.exec()) {
                    while (sceneQuery.next()) {
                        SceneInfo scene;
                        scene.sceneId = sceneQuery.value("sceneId").toString();
                        scene.sceneName = sceneQuery.value("sceneName").toString();
                        scene.alias = sceneQuery.value("alias").toString();
                        scene.homeId = home.homeId;
                        if (scene.alias.isEmpty()) {
                            // sceneId = "1001_home_living" -> 取最后一段 "living"
                            QStringList parts = scene.sceneId.split("_");
                            scene.alias = parts.last();
                        }
                        scene.todayEnergy = sceneQuery.value("todayEnergy").toDouble();
                        scene.recordDate = sceneQuery.value("recordDate").toString();

                        if (scene.recordDate != today) {
                            QSqlQuery ins(m_db);
                            ins.prepare("INSERT OR REPLACE INTO energy_daily (userId, scope, homeId, sceneId, date, energy) VALUES (?, 'scene', ?, ?, ?, ?)");
                            ins.bindValue(0, m_currentUser.userId);
                            ins.bindValue(1, home.homeId);
                            ins.bindValue(2, scene.sceneId);
                            ins.bindValue(3, scene.recordDate);
                            ins.bindValue(4, scene.todayEnergy);
                            ins.exec();
                            scene.todayEnergy = 0.0;
                            scene.recordDate = today;
                            QSqlQuery updateQuery(m_db);
                            updateQuery.prepare("UPDATE scenes SET todayEnergy = 0, recordDate = ? WHERE sceneId = ?");
                            updateQuery.bindValue(0, today);
                            updateQuery.bindValue(1, scene.sceneId);
                            updateQuery.exec();
                        }

                        // 加载该小场景的设备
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
                                dev.homeId = home.homeId;
                                dev.sceneId = scene.sceneId;
                                dev.settings = sanitizeDeviceSettingMap(QJsonDocument::fromJson(devQuery.value("setting").toString().toUtf8()).toVariant().toMap());
                                if (!dev.settings.contains("ratedPowerW")) {
                                    if (dev.type == "Light") dev.settings["ratedPowerW"] = 50.0;
                                    else if (dev.type == "Curtain") dev.settings["ratedPowerW"] = 50.0;
                                    else if (dev.type == "TV") dev.settings["ratedPowerW"] = 120.0;
                                    else if (dev.type == "Speaker") dev.settings["ratedPowerW"] = 30.0;
                                    else if (dev.type == "Camera") dev.settings["ratedPowerW"] = 10.0;
                                    else if (dev.type == "Fan") dev.settings["ratedPowerW"] = 60.0;
                                    else if (dev.type == "Heater") dev.settings["ratedPowerW"] = 1200.0;
                                    else if (dev.type == "Lock") dev.settings["ratedPowerW"] = 5.0;
                                    else if (dev.type == "SensorTempHumi") dev.settings["ratedPowerW"] = 1.0;
                                    else if (dev.type == "AC") dev.settings["ratedPowerW"] = 800.0;
                                    else if (dev.type == "Plug") dev.settings["ratedPowerW"] = 0.0;
                                }
                                scene.devices << dev;
                            }
                        }
                        home.scenes << scene;
                    }
                }
                m_currentUser.homes << home;
            }
        }

        seedEnergyDailyIfEmpty();

        emit currentUserNameChanged();

        // 初始化索引
        if (!m_currentUser.homes.isEmpty()) {
            setCurrentHomeIndex(0);
        } else {
            m_currentUser.currentHomeIndex = -1;
            m_currentUser.currentSceneIndex = -1;
            if (!m_currentSubscription.isEmpty()) {
                m_client->unsubscribe(m_currentSubscription);
                m_currentSubscription.clear();
            }
            emit currentHomeChanged();
            emit currentSceneChanged();
            emit deviceListChanged();
        }
    }
}



void MqttManager::loadScenes() {
    if (m_db.isOpen() && m_currentUser.currentHomeIndex >= 0 && m_currentUser.currentHomeIndex < m_currentUser.homes.size()) {
        HomeInfo &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
        home.scenes.clear();
        QSqlQuery sceneQuery(m_db);
        sceneQuery.prepare("SELECT sceneId, sceneName, alias, todayEnergy, recordDate FROM scenes WHERE homeId = :hid");
        sceneQuery.bindValue(":hid", home.homeId);

        if (sceneQuery.exec()) {
            while (sceneQuery.next()) {
                SceneInfo scene;
                scene.sceneId = sceneQuery.value("sceneId").toString();
                scene.sceneName = sceneQuery.value("sceneName").toString();
                scene.alias = sceneQuery.value("alias").toString();
                if (scene.alias.isEmpty()) {
                    // sceneId = "1001_home_living" -> alias = "living" (取最后一段)
                    QStringList parts = scene.sceneId.split("_");
                    scene.alias = parts.last();
                }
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
                        dev.settings = sanitizeDeviceSettingMap(QJsonDocument::fromJson(devQuery.value("setting").toString().toUtf8()).toVariant().toMap());

                        scene.devices << dev;
                    }
                }
                home.scenes << scene;
            }
        }
        updateActiveList();
    }
}

void MqttManager::addHome(QString homeName, QString alias) {
    addHomeWithLocation(homeName, alias, "广东", "东莞", "");
}

void MqttManager::addHomeWithCity(QString homeName, QString alias, QString city) {
    QString province = "广东";
    QString cityName = "东莞";
    QString district;

    QStringList parts = city.split(QRegularExpression("\\s+"), Qt::SkipEmptyParts);
    if (parts.size() == 1) {
        cityName = parts[0];
    } else if (parts.size() >= 2) {
        cityName = parts[0];
        district = parts[1];
    }

    addHomeWithLocation(homeName, alias, province, cityName, district);
}

void MqttManager::addHomeWithLocation(QString homeName, QString alias, QString province, QString city, QString district) {
    if (m_currentUser.userId.isEmpty()) return;
    const bool wasEmpty = m_currentUser.homes.isEmpty();
    homeName = homeName.trimmed();
    alias = alias.trimmed().toLower();
    province = province.trimmed();
    city = city.trimmed();
    district = district.trimmed();
    if (homeName.isEmpty() || alias.isEmpty()) return;
    if (province.isEmpty()) province = "广东";
    if (city.isEmpty()) city = "东莞";

    QString homeId = m_currentUser.userId + "_" + alias;
    QString today = QDate::currentDate().toString("yyyy-MM-dd");

    QSqlQuery query(m_db);
    query.prepare("INSERT INTO homes (homeId, userId, homeName, alias, province, city, district, todayEnergy, recordDate) VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?)");
    query.bindValue(0, homeId);
    query.bindValue(1, m_currentUser.userId);
    query.bindValue(2, homeName);
    query.bindValue(3, alias);
    query.bindValue(4, province);
    query.bindValue(5, city);
    query.bindValue(6, district);
    query.bindValue(7, today);

    if (query.exec()) {
        HomeInfo home;
        home.homeId = homeId;
        home.homeName = homeName;
        home.alias = alias;
        home.province = province;
        home.city = city;
        home.district = district;
        home.todayEnergy = 0.0;
        home.recordDate = today;
        m_currentUser.homes.append(home);
        if (wasEmpty) {
            setCurrentHomeIndex(m_currentUser.homes.size() - 1);
        } else {
            emit currentHomeChanged();
        }
        emit currentUserNameChanged();
        emit homeCreated(wasEmpty);
    }
}

int MqttManager::getHomeCount() const {
    return m_currentUser.homes.size();
}

QString MqttManager::getHomeNameByIndex(int index) const {
    if (index < 0 || index >= m_currentUser.homes.size()) return "";
    return m_currentUser.homes[index].homeName;
}

QString MqttManager::getHomeLocationByIndex(int index) const {
    if (index < 0 || index >= m_currentUser.homes.size()) return "";
    const auto &h = m_currentUser.homes[index];
    QStringList parts;
    if (!h.province.trimmed().isEmpty()) parts << h.province.trimmed();
    if (!h.city.trimmed().isEmpty()) parts << h.city.trimmed();
    if (!h.district.trimmed().isEmpty()) parts << h.district.trimmed();
    return parts.join(" ");
}

int MqttManager::getHomeSceneCountByIndex(int index) const {
    if (index < 0 || index >= m_currentUser.homes.size()) return 0;
    return m_currentUser.homes[index].scenes.size();
}

int MqttManager::getHomeDeviceCountByIndex(int index) const {
    if (index < 0 || index >= m_currentUser.homes.size()) return 0;
    const auto &home = m_currentUser.homes[index];
    int total = 0;
    for (const auto &scene : home.scenes) total += scene.devices.size();
    return total;
}

double MqttManager::getHomeTodayEnergyByIndex(int index) const {
    if (index < 0 || index >= m_currentUser.homes.size()) return 0.0;
    return m_currentUser.homes[index].todayEnergy;
}

QString MqttManager::getHomeRecordDateByIndex(int index) const {
    if (index < 0 || index >= m_currentUser.homes.size()) return "";
    return m_currentUser.homes[index].recordDate;
}

void MqttManager::updateHomeName(int homeIndex, QString newHomeName) {
    if (homeIndex < 0 || homeIndex >= m_currentUser.homes.size()) return;
    const HomeInfo &home = m_currentUser.homes[homeIndex];
    updateHomeProfile(homeIndex, newHomeName, home.province, home.city, home.district);
}

void MqttManager::updateHomeProfile(int homeIndex, QString newHomeName, QString province, QString city, QString district) {
    if (m_currentUser.userId.isEmpty()) return;
    if (homeIndex < 0 || homeIndex >= m_currentUser.homes.size()) return;
    newHomeName = newHomeName.trimmed();
    if (newHomeName.isEmpty()) return;
    province = province.trimmed();
    city = city.trimmed();
    district = district.trimmed();
    if (province.isEmpty()) province = "广东";
    if (city.isEmpty()) city = "东莞";

    const QString homeId = m_currentUser.homes[homeIndex].homeId;
    QSqlQuery query(m_db);
    query.prepare("UPDATE homes SET homeName = ?, province = ?, city = ?, district = ? WHERE homeId = ? AND userId = ?");
    query.bindValue(0, newHomeName);
    query.bindValue(1, province);
    query.bindValue(2, city);
    query.bindValue(3, district);
    query.bindValue(4, homeId);
    query.bindValue(5, m_currentUser.userId);

    if (query.exec()) {
        m_currentUser.homes[homeIndex].homeName = newHomeName;
        m_currentUser.homes[homeIndex].province = province;
        m_currentUser.homes[homeIndex].city = city;
        m_currentUser.homes[homeIndex].district = district;
        emit currentUserNameChanged();
        emit currentHomeChanged();
        if (homeIndex == m_currentUser.currentHomeIndex) updateWeather();
    }
}

void MqttManager::deleteHome(int homeIndex) {
    if (m_currentUser.userId.isEmpty()) return;
    if (homeIndex < 0 || homeIndex >= m_currentUser.homes.size()) return;

    const QString homeId = m_currentUser.homes[homeIndex].homeId;

    if (!m_db.transaction()) return;

    QSqlQuery q1(m_db);
    q1.prepare("DELETE FROM devices WHERE homeId = ?");
    q1.bindValue(0, homeId);
    const bool ok1 = q1.exec();

    QSqlQuery q2(m_db);
    q2.prepare("DELETE FROM scenes WHERE homeId = ? AND userId = ?");
    q2.bindValue(0, homeId);
    q2.bindValue(1, m_currentUser.userId);
    const bool ok2 = q2.exec();

    QSqlQuery q3(m_db);
    q3.prepare("DELETE FROM homes WHERE homeId = ? AND userId = ?");
    q3.bindValue(0, homeId);
    q3.bindValue(1, m_currentUser.userId);
    const bool ok3 = q3.exec();

    if (!ok1 || !ok2 || !ok3) {
        m_db.rollback();
        return;
    }
    if (!m_db.commit()) return;

    m_currentUser.homes.removeAt(homeIndex);

    if (m_currentUser.homes.isEmpty()) {
        m_currentUser.currentHomeIndex = -1;
        m_currentUser.currentSceneIndex = -1;
        if (!m_currentSubscription.isEmpty()) {
            m_client->unsubscribe(m_currentSubscription);
            m_currentSubscription.clear();
        }
        emit currentUserNameChanged();
        emit currentHomeChanged();
        emit currentSceneChanged();
        emit deviceListChanged();
        return;
    }

    int hIdx = m_currentUser.currentHomeIndex;
    if (hIdx == homeIndex) {
        if (homeIndex >= m_currentUser.homes.size()) hIdx = m_currentUser.homes.size() - 1;
    } else if (hIdx > homeIndex) {
        hIdx -= 1;
    }
    m_currentUser.currentHomeIndex = hIdx;
    m_currentUser.currentSceneIndex = -1;

    loadAllDevicesForCurrentHome();
    updateMqttSubscription();

    emit currentUserNameChanged();
    emit currentHomeChanged();
    emit currentSceneChanged();
    emit deviceListChanged();
}

QString MqttManager::getHomeCity() const {
    if (m_currentUser.homes.isEmpty() || m_currentUser.currentHomeIndex < 0) return "";
    if (m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    const HomeInfo &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    QStringList parts;
    if (!home.province.trimmed().isEmpty()) parts << home.province.trimmed();
    if (!home.city.trimmed().isEmpty()) parts << home.city.trimmed();
    if (!home.district.trimmed().isEmpty()) parts << home.district.trimmed();
    return parts.join(" ");
}

QString MqttManager::getHomeCityForApi() const {
    if (m_currentUser.homes.isEmpty() || m_currentUser.currentHomeIndex < 0) return "东莞";
    if (m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "东莞";
    QString city = m_currentUser.homes[m_currentUser.currentHomeIndex].city;
    return city.isEmpty() ? "东莞" : city;
}

void MqttManager::setHomeLocation(QString province, QString city, QString district) {
    if (m_currentUser.homes.isEmpty() || m_currentUser.currentHomeIndex < 0) return;
    if (m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return;

    m_currentUser.homes[m_currentUser.currentHomeIndex].province = province;
    m_currentUser.homes[m_currentUser.currentHomeIndex].city = city;
    m_currentUser.homes[m_currentUser.currentHomeIndex].district = district;

    QSqlQuery query(m_db);
    query.prepare("UPDATE homes SET province = ?, city = ?, district = ? WHERE homeId = ?");
    query.bindValue(0, province);
    query.bindValue(1, city);
    query.bindValue(2, district);
    query.bindValue(3, m_currentUser.homes[m_currentUser.currentHomeIndex].homeId);
    query.exec();

    emit currentHomeChanged();
    updateWeather();
}

int MqttManager::weatherTemp() const {
    return m_weatherTemp;
}

QString MqttManager::weatherStatus() const {
    return m_weatherStatus;
}

QString MqttManager::weatherIcon() const {
    return m_weatherIcon;
}

QString MqttManager::weatherDistrict() const {
    return m_weatherDistrict;
}

void MqttManager::updateWeather() {
    // 第一次请求不延迟
    static bool firstTime = true;
    if (!firstTime) {
        // 频率控制：至少5秒间隔
        static qint64 lastRequestTime = 0;
        qint64 currentTime = QDateTime::currentMSecsSinceEpoch();
        if (currentTime - lastRequestTime < 5000) {
            qDebug() << "[天气] 请求频率过高，跳过";
            return;
        }
        lastRequestTime = currentTime;
    }
    firstTime = false;

    QString province = "广东";
    QString city = "东莞";
    QString district;
    if (!m_currentUser.homes.isEmpty()
        && m_currentUser.currentHomeIndex >= 0
        && m_currentUser.currentHomeIndex < m_currentUser.homes.size()) {
        const HomeInfo &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
        if (!home.province.isEmpty()) province = home.province;
        if (!home.city.isEmpty()) city = home.city;
        if (!home.district.isEmpty()) district = home.district;
    }

    m_weatherDistrict = district;
    QString apiKey = "5530085f691e44038a50dd0d9c71e689";
    QString lookupKeyword = city;
    QString adminRegion = province;

    QString apiHost = "nj2tuq4tn5.re.qweatherapi.com";
    QUrl url(QString("https://%1/geo/v2/city/lookup").arg(apiHost));
    QUrlQuery query;
    query.addQueryItem("location", lookupKeyword);
    if (!adminRegion.isEmpty()) query.addQueryItem("adm", adminRegion);
    query.addQueryItem("range", "cn");
    query.addQueryItem("number", "1");
    query.addQueryItem("lang", "zh");
    url.setQuery(query);

    QNetworkRequest request;
    request.setUrl(url);
    request.setRawHeader("Accept-Encoding", "gzip");
    request.setRawHeader("X-QW-Api-Key", apiKey.toUtf8());
    request.setHeader(QNetworkRequest::UserAgentHeader, "Mozilla/5.0");

    QNetworkReply *reply = m_networkManager->get(request);
    reply->setProperty("weatherRequestType", "geo");
    reply->setProperty("weatherApiKey", apiKey);
    reply->setProperty("weatherDistrict", district);
    reply->setProperty("weatherHomeIndex", m_currentUser.currentHomeIndex);
    connect(reply, &QNetworkReply::finished, this, &MqttManager::onWeatherReplied, Qt::QueuedConnection);
}

void MqttManager::onWeatherReplied() {
    QNetworkReply *reply = qobject_cast<QNetworkReply*>(sender());
    if (!reply) return;

    const QString requestType = reply->property("weatherRequestType").toString();
    int statusCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();

    int requestHomeIndex = reply->property("weatherHomeIndex").toInt();
    if (requestHomeIndex != m_currentUser.currentHomeIndex) {
        qDebug() << "[天气] 忽略过期响应，requestHomeIndex =" << requestHomeIndex
                 << "currentHomeIndex =" << m_currentUser.currentHomeIndex;
        reply->deleteLater();
        return;
    }

    if (reply->error() != QNetworkReply::NoError) {
        qDebug() << "[天气] 请求失败:" << requestType << reply->errorString();
        reply->deleteLater();
        return;
    }

    auto unpackPayload = [&](QByteArray data) -> QByteArray {
        if (data.size() >= 2 && (uchar)data[0] == 0x1f && (uchar)data[1] == 0x8b) {
            z_stream strm;
            memset(&strm, 0, sizeof(z_stream));
            strm.zalloc = Z_NULL;
            strm.zfree = Z_NULL;
            strm.opaque = Z_NULL;
            strm.avail_in = data.size();
            strm.next_in = (Bytef*)data.data();

            int ret = inflateInit2(&strm, 15 + 32);
            if (ret != Z_OK) {
                qDebug() << "[天气] zlib初始化失败:" << ret;
                return QByteArray();
            }

            QByteArray result;
            char outBuffer[4096];
            do {
                strm.avail_out = sizeof(outBuffer);
                strm.next_out = (Bytef*)outBuffer;
                ret = inflate(&strm, Z_NO_FLUSH);

                if (ret == Z_STREAM_ERROR || ret == Z_NEED_DICT || ret == Z_DATA_ERROR || ret == Z_MEM_ERROR) {
                    qDebug() << "[天气] 解压过程错误:" << ret;
                    inflateEnd(&strm);
                    return QByteArray();
                }

                int bytesUncompressed = sizeof(outBuffer) - strm.avail_out;
                if (bytesUncompressed > 0) result.append(outBuffer, bytesUncompressed);
            } while (strm.avail_out == 0);

            inflateEnd(&strm);
            data = result;
        }
        return data;
    };

    QByteArray data = unpackPayload(reply->readAll());
    if (data.isEmpty()) {
        reply->deleteLater();
        return;
    }

    QJsonDocument doc = QJsonDocument::fromJson(data);
    if (!doc.isObject()) {
        qDebug() << "[天气] JSON解析失败";
        reply->deleteLater();
        return;
    }

    QJsonObject root = doc.object();
    QString code = root["code"].toString();

    if (code != "200") {
        qDebug() << "[天气] 接口错误:" << root["message"].toString();
        reply->deleteLater();
        return;
    }

    if (requestType == "geo") {
        QJsonArray locations = root["location"].toArray();
        if (locations.isEmpty()) {
            qDebug() << "[天气] 地理查询无结果";
            reply->deleteLater();
            return;
        }

        QJsonObject firstLocation = locations[0].toObject();
        QString locationId = firstLocation["id"].toString();
        m_weatherDistrict = reply->property("weatherDistrict").toString();

        QString apiKey = reply->property("weatherApiKey").toString();
        QString apiHost = "nj2tuq4tn5.re.qweatherapi.com";
        QString urlStr = QString("https://%1/v7/weather/now?location=%2&lang=zh")
                         .arg(apiHost)
                         .arg(locationId);

        QNetworkRequest request;
        request.setUrl(QUrl(urlStr));
        request.setRawHeader("Accept-Encoding", "gzip");
        request.setRawHeader("X-QW-Api-Key", apiKey.toUtf8());
        request.setHeader(QNetworkRequest::UserAgentHeader, "Mozilla/5.0");

        QNetworkReply *nowReply = m_networkManager->get(request);
        nowReply->setProperty("weatherRequestType", "now");
        nowReply->setProperty("weatherHomeIndex", requestHomeIndex);
        connect(nowReply, &QNetworkReply::finished, this, &MqttManager::onWeatherReplied, Qt::QueuedConnection);

        reply->deleteLater();
        return;
    }

    if (requestType == "now") {
        QJsonObject now = root["now"].toObject();
        QString text = now["text"].toString();
        double temp = now["temp"].toString().toDouble();

        m_weatherStatus = text.isEmpty() ? "未知" : text;
        m_weatherTemp = qRound(temp);

        if (text.contains("雨夹雪")) m_weatherIcon = "sleet";
        else if (text.contains("晴间多云") || text.contains("少云")) m_weatherIcon = "partly_cloudy";
        else if (text.contains("暴雨") || text.contains("大雨") || text.contains("中雨")) m_weatherIcon = "heavy_rain";
        else if (text.contains("雾")) m_weatherIcon = "fog";
        else if (text.contains("霾")) m_weatherIcon = "haze";
        else if (text.contains("扬沙") || text.contains("浮尘") || text.contains("沙尘") || text.contains("尘")) m_weatherIcon = "sand";
        else if (text.contains("风")) m_weatherIcon = "wind";
        else if (text.contains("雪")) m_weatherIcon = "snow";
        else if (text.contains("雷")) m_weatherIcon = "storm";
        else if (text.contains("雨")) m_weatherIcon = "rainy";
        else if (text.contains("阴")) m_weatherIcon = "overcast";
        else if (text.contains("云")) m_weatherIcon = "cloudy";
        else if (text.contains("晴")) m_weatherIcon = "sunny";
        else m_weatherIcon = "cloudy";

        emit weatherDataChanged();
    }

    reply->deleteLater();
}

void MqttManager::addScene(QString sceneName, QString alias) {
    if (m_currentUser.userId.isEmpty()) return;
    if (m_currentUser.homes.isEmpty()) return;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return;

    QString homeId = m_currentUser.homes[m_currentUser.currentHomeIndex].homeId;
    QString sceneId = homeId + "_" + alias.toLower();
    QString today = QDate::currentDate().toString("yyyy-MM-dd");

    QSqlQuery query(m_db);
    query.prepare("INSERT INTO scenes (sceneId, userId, homeId, sceneName, alias, todayEnergy, recordDate) VALUES (?, ?, ?, ?, ?, 0, ?)");
    query.bindValue(0, sceneId);
    query.bindValue(1, m_currentUser.userId);
    query.bindValue(2, homeId);
    query.bindValue(3, sceneName);
    query.bindValue(4, alias.toLower());
    query.bindValue(5, today);

    if (query.exec()) {
        SceneInfo scene;
        scene.sceneId = sceneId;
        scene.sceneName = sceneName;
        scene.alias = alias.toLower();
        scene.homeId = homeId;
        scene.todayEnergy = 0.0;
        scene.recordDate = today;
        m_currentUser.homes[m_currentUser.currentHomeIndex].scenes.append(scene);
        emit currentSceneChanged();
    }
}

int MqttManager::getSceneCount() const {
    if (m_currentUser.homes.isEmpty()) return 0;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return 0;
    return m_currentUser.homes[m_currentUser.currentHomeIndex].scenes.size();
}

QString MqttManager::getSceneNameByIndex(int index) const {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (index < 0 || index >= home.scenes.size()) return "";
    return home.scenes[index].sceneName;
}

int MqttManager::getSceneDeviceCountByIndex(int index) const {
    if (m_currentUser.homes.isEmpty()) return 0;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return 0;
    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (index < 0 || index >= home.scenes.size()) return 0;
    return home.scenes[index].devices.size();
}

double MqttManager::getSceneTodayEnergyByIndex(int index) const {
    if (m_currentUser.homes.isEmpty()) return 0.0;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return 0.0;
    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (index < 0 || index >= home.scenes.size()) return 0.0;
    return home.scenes[index].todayEnergy;
}

double MqttManager::getSceneTodayEnergy(int homeIndex, int sceneIndex) const {
    if (m_currentUser.homes.isEmpty()) return 0.0;
    if (homeIndex < 0 || homeIndex >= m_currentUser.homes.size()) return 0.0;
    const auto &home = m_currentUser.homes[homeIndex];
    if (sceneIndex < 0 || sceneIndex >= home.scenes.size()) return 0.0;
    return home.scenes[sceneIndex].todayEnergy;
}

QString MqttManager::getSceneRecordDateByIndex(int index) const {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (index < 0 || index >= home.scenes.size()) return "";
    return home.scenes[index].recordDate;
}

void MqttManager::updateSceneName(int sceneIndex, QString newSceneName) {
    if (m_currentUser.userId.isEmpty()) return;
    if (m_currentUser.homes.isEmpty()) return;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (sceneIndex < 0 || sceneIndex >= home.scenes.size()) return;

    newSceneName = newSceneName.trimmed();
    if (newSceneName.isEmpty()) return;

    const QString sceneId = home.scenes[sceneIndex].sceneId;

    QSqlQuery query(m_db);
    query.prepare("UPDATE scenes SET sceneName = ? WHERE sceneId = ? AND userId = ? AND homeId = ?");
    query.bindValue(0, newSceneName);
    query.bindValue(1, sceneId);
    query.bindValue(2, m_currentUser.userId);
    query.bindValue(3, home.homeId);

    if (query.exec()) {
        home.scenes[sceneIndex].sceneName = newSceneName;
        emit currentSceneChanged();
    }
}

void MqttManager::deleteScene(int sceneIndex) {
    if (m_currentUser.userId.isEmpty()) return;
    if (m_currentUser.homes.isEmpty()) return;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (sceneIndex < 0 || sceneIndex >= home.scenes.size()) return;

    const QString sceneId = home.scenes[sceneIndex].sceneId;

    if (!m_db.transaction()) return;

    QSqlQuery q1(m_db);
    q1.prepare("DELETE FROM devices WHERE sceneId = ?");
    q1.bindValue(0, sceneId);
    const bool ok1 = q1.exec();

    QSqlQuery q2(m_db);
    q2.prepare("DELETE FROM scenes WHERE sceneId = ? AND userId = ? AND homeId = ?");
    q2.bindValue(0, sceneId);
    q2.bindValue(1, m_currentUser.userId);
    q2.bindValue(2, home.homeId);
    const bool ok2 = q2.exec();

    if (!ok1 || !ok2) {
        m_db.rollback();
        return;
    }
    if (!m_db.commit()) return;

    home.scenes.removeAt(sceneIndex);

    int sIdx = m_currentUser.currentSceneIndex;
    if (home.scenes.isEmpty()) {
        sIdx = -1;
    } else {
        if (sIdx == -1) {
        } else if (sIdx == sceneIndex) {
            if (sceneIndex >= home.scenes.size()) sIdx = home.scenes.size() - 1;
        } else if (sIdx > sceneIndex) {
            sIdx -= 1;
        }
    }
    m_currentUser.currentSceneIndex = sIdx;

    updateMqttSubscription();
    emit currentSceneChanged();
    emit deviceListChanged();
}

void MqttManager::loadDevicesForCurrentScene() {
    if (m_currentUser.homes.isEmpty()) return;
    int hIdx = m_currentUser.currentHomeIndex;
    int sIdx = m_currentUser.currentSceneIndex;
    if (hIdx < 0 || hIdx >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty()) return;
    if (sIdx < 0 || sIdx >= home.scenes.size()) return;

    auto &currentDevices = home.scenes[sIdx].devices;
    QString sid = home.scenes[sIdx].sceneId;

    QSqlQuery query(m_db);
    query.prepare("SELECT deviceId, alias, type, location, setting FROM devices "
                  "WHERE sceneId = :sid AND type != 'Plug'");
    query.bindValue(":sid", sid);

    if (query.exec()) {
        while (query.next()) {
            QString did = query.value("deviceId").toString();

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
                dev.settings = sanitizeDeviceSettingMap(QJsonDocument::fromJson(jsonStr.toUtf8()).toVariant().toMap());

                currentDevices << dev;
            }
        }

        qDebug() << "场景 [" << home.scenes[sIdx].sceneName << "] 设备补全成功，当前总数:" << currentDevices.size();

        emit deviceListChanged();
    } else {
        qDebug() << "补全加载失败:" << query.lastError().text();
    }
}

void MqttManager::loadAllDevicesForCurrentHome() {
    if (m_currentUser.homes.isEmpty()) return;
    int hIdx = m_currentUser.currentHomeIndex;
    if (hIdx < 0 || hIdx >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty()) return;

    for (int s = 0; s < home.scenes.size(); ++s) {
        auto &scene = home.scenes[s];
        QString sid = scene.sceneId;
        QSqlQuery query(m_db);
        query.prepare("SELECT deviceId, alias, type, location, setting FROM devices WHERE sceneId = :sid AND type != 'Plug'");
        query.bindValue(":sid", sid);

        if (query.exec()) {
            while (query.next()) {
                QString did = query.value("deviceId").toString();

                bool exists = false;
                for (const auto &existingDev : scene.devices) {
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
                    dev.homeId = home.homeId;
                    dev.sceneId = sid;

                    QString jsonStr = query.value("setting").toString();
                    dev.settings = sanitizeDeviceSettingMap(QJsonDocument::fromJson(jsonStr.toUtf8()).toVariant().toMap());

                    scene.devices << dev;
                }
            }
        }
    }

    qDebug() << "【全部】模式: 已加载大场景 [" << home.homeName << "] 下所有 " << home.scenes.size() << " 个小场景的设备";
    emit deviceListChanged();
}

void MqttManager::setCurrentHomeIndex(int index) {
    if (index < 0 || index >= m_currentUser.homes.size()) return;
    m_currentUser.currentHomeIndex = index;
    m_currentUser.currentSceneIndex = -1;

    loadAllDevicesForCurrentHome();
    updateMqttSubscription();

    emit currentHomeChanged();
    emit currentSceneChanged();
    emit deviceListChanged();
    updateWeather();
}

void MqttManager::setCurrentSceneIndex(int index) {
    if (m_currentUser.homes.isEmpty()) return;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return;

    auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty()) return;

    if (index == -1) {
        m_currentUser.currentSceneIndex = -1;
        loadAllDevicesForCurrentHome();
    } else if (index >= 0 && index < home.scenes.size()) {
        m_currentUser.currentSceneIndex = index;
        loadDevicesForCurrentScene();
    } else {
        return;
    }
    updateMqttSubscription();

    emit currentSceneChanged();
    emit deviceListChanged();
}

// --- 通讯层：接收消息并同步状态 ---
void MqttManager::onMessageReceived(const QByteArray &message, const QMqttTopicName &topic) {
    qDebug() << "===== 收到MQTT消息 =====";
    qDebug() << "Topic:" << topic.name() << "Payload:" << message;

    QStringList parts = topic.name().split("/");
    if (parts.size() < 4 || parts[0] != m_currentUser.userId) {
        qDebug() << "用户不匹配或topic格式错误，忽略";
        return;
    }

    qDebug() << "解析Topic: user=" << parts[0] << "home=" << parts[1] << "scene=" << parts[2] << "device=" << parts[3];

    QString incomingHomeAlias = parts[1];
    QString incomingSceneAlias = parts[2];
    QString incomingDeviceId = parts[3];
    QString channel = parts.size() >= 5 ? parts[4] : "status";

    QJsonParseError earlyErr;
    QJsonDocument earlyDoc = QJsonDocument::fromJson(message, &earlyErr);
    QJsonObject earlyObj = earlyDoc.isObject() ? earlyDoc.object() : QJsonObject();

    auto finalizePendingPairing = [&](bool markOnline, const QJsonObject &payload) -> bool {
        if (!m_pendingPairingDeviceIds.contains(incomingDeviceId) || !m_pendingDevices.contains(incomingDeviceId)) {
            return false;
        }

        const PendingDevice pd = m_pendingDevices.take(incomingDeviceId);
        m_pendingPairingDeviceIds.remove(incomingDeviceId);

        QVariantMap mergedSetting = sanitizeDeviceSettingMap(pd.setting);
        if (channel == "status") {
            mergeSanitizedSettings(mergedSetting, payload.toVariantMap());
        } else if (payload.contains("setting") && payload.value("setting").isObject()) {
            mergeSanitizedSettings(mergedSetting, payload.value("setting").toObject().toVariantMap());
        }

        const bool allowMetaOverride = (channel != "ack");
        const QString finalAlias = allowMetaOverride ? payload.value("alias").toString(pd.alias) : pd.alias;
        const QString finalType = allowMetaOverride ? payload.value("type").toString(pd.type) : pd.type;
        const QString finalLocation = allowMetaOverride ? payload.value("location").toString(pd.location) : pd.location;

        QSqlQuery query(m_db);
        query.prepare("INSERT INTO devices (deviceId, userId, sceneId, homeId, alias, type, location, setting) VALUES (?, ?, ?, ?, ?, ?, ?, ?)");
        query.bindValue(0, incomingDeviceId);
        query.bindValue(1, m_currentUser.userId);
        query.bindValue(2, pd.sceneId);
        query.bindValue(3, pd.homeId);
        query.bindValue(4, finalAlias);
        query.bindValue(5, finalType);
        query.bindValue(6, finalLocation);
        query.bindValue(7, QJsonDocument(QJsonObject::fromVariantMap(mergedSetting)).toJson(QJsonDocument::Compact));

        if (!query.exec()) {
            emit devicePairingFinished(incomingDeviceId, false, "保存设备信息失败");
            return false;
        }

        if (pd.homeIndex >= 0 && pd.homeIndex < m_currentUser.homes.size()) {
            auto &home = m_currentUser.homes[pd.homeIndex];
            if (pd.sceneIndex >= 0 && pd.sceneIndex < home.scenes.size()) {
                bool existsInMemory = false;
                for (const auto &existingDev : home.scenes[pd.sceneIndex].devices) {
                    if (existingDev.deviceId == incomingDeviceId) {
                        existsInMemory = true;
                        break;
                    }
                }

                if (!existsInMemory) {
                    DeviceInfo newDev;
                    newDev.deviceId = incomingDeviceId;
                    newDev.alias = finalAlias;
                    newDev.type = finalType;
                    newDev.location = finalLocation;
                    newDev.homeId = pd.homeId;
                    newDev.sceneId = pd.sceneId;
                    newDev.settings = mergedSetting;
                    newDev.isOnline = markOnline;
                    newDev.lastSeen = QDateTime::currentSecsSinceEpoch();
                    home.scenes[pd.sceneIndex].devices.append(newDev);
                }
            }
        }

        emit devicePairingFinished(incomingDeviceId, true, "设备已连接");
        emit deviceListChanged();
        qDebug() << "待配网设备已完成接入:" << incomingDeviceId << "trigger:" << channel;
        return true;
    };

    // 新配网设备的 ACK 到来时，设备尚未进入正式设备列表，必须先处理。
    if (channel == "ack") {
        if (earlyErr.error != QJsonParseError::NoError || !earlyDoc.isObject()) return;
        const QString ackType = earlyObj.value("type").toString();
        const QString op = earlyObj.value("op").toString();
        qDebug() << "收到ACK:" << incomingDeviceId << "op:" << op;
        if (ackType != "ack") return;

        if (op == "meta" && m_pendingPairingDeviceIds.contains(incomingDeviceId)) {
            finalizePendingPairing(true, earlyObj);
        }
        return;
    }

    // meta 是 App 主动发起的初始化消息，可能会被自己订阅回显，不能作为成功依据。
    if (channel == "meta" && m_pendingPairingDeviceIds.contains(incomingDeviceId)) {
        qDebug() << "忽略待配网设备的meta回显，继续等待 ack/presence/status:" << incomingDeviceId;
    }

    // 只有设备反向回包才算真实接入成功。
    if ((channel == "presence" || channel == "status") && m_pendingPairingDeviceIds.contains(incomingDeviceId)) {
        const bool markOnline = (channel == "presence")
                                ? earlyObj.value("status").toString() != "offline"
                                : true;
        finalizePendingPairing(markOnline, earlyObj);
    }

    int targetHomeIdx = -1;
    int targetSceneIdx = -1;
    int targetDevIdx = -1;
    DeviceInfo* targetDev = nullptr;

    // 找到对应设备
    for (int h = 0; h < m_currentUser.homes.size(); ++h) {
        HomeInfo &home = m_currentUser.homes[h];
        if (home.alias != incomingHomeAlias) continue;
        for (int s = 0; s < home.scenes.size(); ++s) {
            SceneInfo &scene = home.scenes[s];
            if (scene.alias != incomingSceneAlias) continue;
            targetHomeIdx = h;
            targetSceneIdx = s;
            for (int i = 0; i < scene.devices.size(); ++i) {
                if (scene.devices[i].deviceId == incomingDeviceId) {
                    targetDevIdx = i;
                    targetDev = &scene.devices[i];
                    break;
                }
            }
            if (targetDev) break;
        }
        if (targetDev) break;
    }

    if (targetDev) {
        qDebug() << "找到设备:" << targetDev->alias << "devIdx:" << targetDevIdx;
    } else {
        qDebug() << "未在当前 home/scene 中找到设备，遍历所有...";
        // 搜索所有 home/scene
        for (int h2 = 0; h2 < m_currentUser.homes.size(); ++h2) {
            for (int s2 = 0; s2 < m_currentUser.homes[h2].scenes.size(); ++s2) {
                for (int i2 = 0; i2 < m_currentUser.homes[h2].scenes[s2].devices.size(); ++i2) {
                    if (m_currentUser.homes[h2].scenes[s2].devices[i2].deviceId == incomingDeviceId) {
                        qDebug() << "找到了！在 home=" << m_currentUser.homes[h2].alias
                                << "scene=" << m_currentUser.homes[h2].scenes[s2].alias
                                << "index=" << i2;
                        targetHomeIdx = h2;
                        targetDev = &m_currentUser.homes[h2].scenes[s2].devices[i2];
                        targetSceneIdx = s2;
                        targetDevIdx = i2;
                        break;
                    }
                }
            }
        }
    }

    if (!targetDev) {
        qDebug() << "===== 完全未找到设备:" << incomingDeviceId << "忽略 =====";
        return;
    }

    qDebug() << "找到设备:" << targetDev->alias << "devIdx:" << targetDevIdx;

    int signalIndex = targetDevIdx;
    if (m_currentUser.currentSceneIndex == -1 && targetHomeIdx == m_currentUser.currentHomeIndex && targetSceneIdx >= 0) {
        int offset = 0;
        const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
        for (int s = 0; s < targetSceneIdx; ++s) offset += home.scenes[s].devices.size();
        signalIndex = offset + targetDevIdx;
    }

    QJsonParseError err;
    QJsonDocument doc = earlyDoc;
    QJsonObject obj = earlyObj;

    if (channel == "presence") {
        QString status;
        if (err.error == QJsonParseError::NoError && doc.isObject()) {
            status = obj.value("status").toString();
        }
        if (status.isEmpty()) status = QString::fromUtf8(message).trimmed();
        bool online = (status != "offline");
        targetDev->isOnline = online;
        targetDev->lastSeen = QDateTime::currentSecsSinceEpoch();
        emit deviceDataChanged(signalIndex, "presence", status);
        saveDeviceToDb(*targetDev);
        return;
    }

    if (channel == "meta") {
        if (err.error != QJsonParseError::NoError || !doc.isObject()) return;
        if (obj.contains("alias")) targetDev->alias = obj.value("alias").toString(targetDev->alias);
        if (obj.contains("location")) targetDev->location = obj.value("location").toString(targetDev->location);
        if (obj.contains("type")) targetDev->type = obj.value("type").toString(targetDev->type);
        if (obj.contains("setting") && obj.value("setting").isObject()) {
            const QVariantMap cleanSetting = sanitizeDeviceSettingMap(obj.value("setting").toObject().toVariantMap());
            for (auto it = cleanSetting.begin(); it != cleanSetting.end(); ++it) {
                targetDev->settings[it.key()] = it.value();
                emit deviceDataChanged(signalIndex, it.key(), it.value());
            }
            targetDev->settings = sanitizeDeviceSettingMap(targetDev->settings);
        }
        saveDeviceToDb(*targetDev);
        emit deviceListChanged();
        return;
    }

    if (channel == "status") {
        if (err.error != QJsonParseError::NoError || !doc.isObject()) return;
        targetDev->isOnline = true;
        targetDev->lastSeen = QDateTime::currentSecsSinceEpoch();
        const QVariantMap cleanStatus = sanitizeDeviceSettingMap(obj.toVariantMap());
        for (auto it = cleanStatus.begin(); it != cleanStatus.end(); ++it) {
            targetDev->settings[it.key()] = it.value();
            qDebug() << ">>> emit deviceDataChanged(" << targetDevIdx << "," << it.key() << "," << it.value() << ")";
            emit deviceDataChanged(signalIndex, it.key(), it.value());
        }
        targetDev->settings = sanitizeDeviceSettingMap(targetDev->settings);
        saveDeviceToDb(*targetDev);
        qDebug() << "===== 处理完成 =====";
        return;
    }

    if (err.error == QJsonParseError::NoError && doc.isObject()) {
        targetDev->isOnline = true;
        targetDev->lastSeen = QDateTime::currentSecsSinceEpoch();
        const QVariantMap cleanPayload = sanitizeDeviceSettingMap(obj.toVariantMap());
        for (auto it = cleanPayload.begin(); it != cleanPayload.end(); ++it) {
            targetDev->settings[it.key()] = it.value();
            emit deviceDataChanged(signalIndex, it.key(), it.value());
        }
        targetDev->settings = sanitizeDeviceSettingMap(targetDev->settings);
        saveDeviceToDb(*targetDev);
    }
}

// --- 控制层：发送指令 ---
void MqttManager::sendDeviceControl(int index, QString property, QVariant value) {
    int hIdx = m_currentUser.currentHomeIndex;
    int sIdx = m_currentUser.currentSceneIndex;
    if (m_currentUser.homes.isEmpty() || hIdx < 0 || hIdx >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty()) return;

    DeviceInfo *devPtr = nullptr;
    QString targetSceneAlias;

    // 支持"全部"模式：遍历所有场景找设备
    if (sIdx == -1) {
        int globalIdx = index;
        for (int s = 0; s < home.scenes.size(); ++s) {
            if (globalIdx < home.scenes[s].devices.size()) {
                devPtr = &home.scenes[s].devices[globalIdx];
                targetSceneAlias = home.scenes[s].alias;
                break;
            }
            globalIdx -= home.scenes[s].devices.size();
        }
    } else {
        if (sIdx < 0 || sIdx >= home.scenes.size()) return;
        if (index < 0 || index >= home.scenes[sIdx].devices.size()) return;
        devPtr = &home.scenes[sIdx].devices[index];
        targetSceneAlias = home.scenes[sIdx].alias;
    }

    if (!devPtr) return;
    DeviceInfo &dev = *devPtr;

    // 1. 发送 MQTT - 格式: userId/homeAlias/sceneAlias/deviceId/property
    QString topic = QString("%1/%2/%3/%4/%5").arg(m_currentUser.userId, home.alias, targetSceneAlias, dev.deviceId, property);
    qDebug() << "发送控制指令 -> Topic:" << topic << "Value:" << value;
    m_client->publish(topic, mqttPayloadBytes(value));

    // 2. 更新内存中的状态
    if (property == "status" && value.canConvert<QVariantMap>()) {
        const QVariantMap cleanStatus = sanitizeDeviceSettingMap(value.toMap());
        for (auto it = cleanStatus.begin(); it != cleanStatus.end(); ++it) {
            dev.settings[it.key()] = it.value();
            emit deviceDataChanged(index, it.key(), it.value());
        }
    } else {
        dev.settings[property] = value;
        emit deviceDataChanged(index, property, value);
    }
    dev.settings = sanitizeDeviceSettingMap(dev.settings);

    // --- 【更新逻辑】：维护活跃计费清单
    if (dev.type == "Plug" && property == "power") {
        if (value.toInt() == 1) {
            qDebug() << "插座已开机，加入运行清单";
            dev.settings["runTime"] = 0;
            dev.settings["timerDuration"] = 0;
            dev.settings["timerRemaining"] = 0;
            emit deviceDataChanged(index, "runTime", 0);
            emit deviceDataChanged(index, "timerRemaining", 0);
        } else {
            qDebug() << "插座已关机，停止运行";
            saveDeviceToDb(dev);
        }
        // "全部"模式下重新生成活跃清单
        updateActiveList();
    }
    // ------------------------------------

    // 3. 重新排列 JSON 顺序 (你的原有逻辑)
    QJsonObject orderedObj;
    const QVariantMap cleanSettings = sanitizeDeviceSettingMap(dev.settings);
    if (cleanSettings.contains("power")) {
        orderedObj.insert("power", QJsonValue::fromVariant(cleanSettings.value("power")));
    }
    if (cleanSettings.contains("mode")) {
        orderedObj.insert("mode", QJsonValue::fromVariant(cleanSettings.value("mode")));
    }
    QMapIterator<QString, QVariant> it(cleanSettings);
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
    const QVariantMap cleanSettings = sanitizeDeviceSettingMap(dev.settings);
    QJsonObject orderedObj;
    if (cleanSettings.contains("power")) {
        orderedObj.insert("power", QJsonValue::fromVariant(cleanSettings.value("power")));
    }
    if (cleanSettings.contains("mode")) {
        orderedObj.insert("mode", QJsonValue::fromVariant(cleanSettings.value("mode")));
    }
    QMapIterator<QString, QVariant> it(cleanSettings);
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

// --- 属性提取接口 (带索引检查宏) ---
// 支持"全部"模式(index==-1)：从所有场景收集设备
#define DEV_CHECK(idx, val) \
int hIdx = m_currentUser.currentHomeIndex; \
int sIdx = m_currentUser.currentSceneIndex; \
if (m_currentUser.homes.isEmpty() || hIdx < 0 || hIdx >= m_currentUser.homes.size()) return val; \
const HomeInfo &home = m_currentUser.homes[hIdx]; \
if (home.scenes.isEmpty()) return val; \
int globalIdx = idx; \
const DeviceInfo *devPtr = nullptr; \
if (sIdx == -1) { \
    for (const auto &sc : home.scenes) { \
        if (globalIdx < sc.devices.size()) { \
            devPtr = &sc.devices[globalIdx]; \
            break; \
        } \
        globalIdx -= sc.devices.size(); \
    } \
    if (!devPtr) return val; \
} else { \
    if (sIdx < 0 || sIdx >= home.scenes.size()) return val; \
    if (idx < 0 || idx >= home.scenes[sIdx].devices.size()) return val; \
    devPtr = &home.scenes[sIdx].devices[idx]; \
} \
const DeviceInfo &dev = *devPtr;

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
    int hIdx = m_currentUser.currentHomeIndex;
    int sIdx = m_currentUser.currentSceneIndex;
    if (m_currentUser.homes.isEmpty() || hIdx < 0 || hIdx >= m_currentUser.homes.size()) return 0;
    const auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty()) return 0;

    // "全部"模式：统计所有场景的设备总数
    if (sIdx == -1) {
        int total = 0;
        for (const auto &scene : home.scenes) {
            total += scene.devices.size();
        }
        return total;
    }
    if (sIdx < 0 || sIdx >= home.scenes.size()) return 0;
    return home.scenes[sIdx].devices.size();
}

QString MqttManager::currentHomeName() const {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    return m_currentUser.homes[m_currentUser.currentHomeIndex].homeName;
}

QString MqttManager::currentSceneName() const {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty()) return "";
    if (m_currentUser.currentSceneIndex == -1) return "全部";
    if (m_currentUser.currentSceneIndex < 0 || m_currentUser.currentSceneIndex >= home.scenes.size()) return "";
    return home.scenes[m_currentUser.currentSceneIndex].sceneName;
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

double MqttManager::getDeviceTemperature(int index) {
    DEV_CHECK(index, 0.0)
    return dev.settings.value("temperature", 25.0).toDouble();
}

double MqttManager::getDeviceHumidity(int index) {
    DEV_CHECK(index, 0.0)
    return dev.settings.value("humidity", 50.0).toDouble();
}

int MqttManager::getDeviceChannel(int index) {
    DEV_CHECK(index, 1)
    return dev.settings.value("channel", 1).toInt();
}

int MqttManager::getDeviceVolume(int index) {
    DEV_CHECK(index, 20)
    return dev.settings.value("volume", 20).toInt();
}

int MqttManager::getDeviceLocked(int index) {
    DEV_CHECK(index, 1)
    return dev.settings.value("locked", 1).toInt();
}

double MqttManager::getTodayTotalEnergy() const {
    return m_todayTotalEnergy;
}

int MqttManager::getRunningDeviceCount() {
    int hIdx = m_currentUser.currentHomeIndex;
    if (m_currentUser.homes.isEmpty() || hIdx < 0 || hIdx >= m_currentUser.homes.size()) return 0;
    const auto &home = m_currentUser.homes[hIdx];
    int count = 0;
    int sIdx = m_currentUser.currentSceneIndex;

    if (sIdx == -1) {
        for (const auto &scene : home.scenes) {
            for (const auto &dev : scene.devices) {
                if (dev.settings.value("power", 0).toInt() == 1) count++;
            }
        }
    } else {
        if (sIdx >= 0 && sIdx < home.scenes.size()) {
            for (const auto &dev : home.scenes[sIdx].devices) {
                if (dev.settings.value("power", 0).toInt() == 1) count++;
            }
        }
        return count;
    }
    return count;
}

int MqttManager::getDeviceOnline(int index) {
    int hIdx = m_currentUser.currentHomeIndex;
    int sIdx = m_currentUser.currentSceneIndex;
    if (m_currentUser.homes.isEmpty() || hIdx < 0 || hIdx >= m_currentUser.homes.size()) return 0;
    const auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty()) return 0;

    // "全部"模式：遍历所有场景找设备
    if (sIdx == -1) {
        int globalIdx = index;
        for (const auto &scene : home.scenes) {
            if (globalIdx < scene.devices.size()) {
                return scene.devices[globalIdx].isOnline ? 1 : 0;
            }
            globalIdx -= scene.devices.size();
        }
        return 0;
    }
    if (sIdx < 0 || sIdx >= home.scenes.size()) return 0;
    if (index < 0 || index >= home.scenes[sIdx].devices.size()) return 0;
    return home.scenes[sIdx].devices[index].isOnline ? 1 : 0;
}

double MqttManager::getCurrentSceneEnergy() {
    int hIdx = m_currentUser.currentHomeIndex;
    int sIdx = m_currentUser.currentSceneIndex;
    if (m_currentUser.homes.isEmpty() || hIdx < 0 || hIdx >= m_currentUser.homes.size()) return 0.0;
    const auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty() || sIdx < 0 || sIdx >= home.scenes.size()) return 0.0;
    return home.scenes[sIdx].todayEnergy;
}

void MqttManager::setDeviceTimer(int index, int minutes) {
    int sIdx = m_currentUser.currentSceneIndex;
    if (m_currentUser.currentHomeIndex < 0 || sIdx < 0 || sIdx >= m_currentUser.homes[m_currentUser.currentHomeIndex].scenes.size() || index < 0 || index >= m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[sIdx].devices.size()) return;

    DeviceInfo &dev = m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[sIdx].devices[index];
    dev.settings["timerDuration"] = minutes * 60;
    dev.settings["timerRemaining"] = minutes * 60;
    emit deviceDataChanged(index, "timerRemaining", minutes * 60);
    saveDeviceToDb(dev);
    qDebug() << "设置定时:" << minutes << "分钟";
}

void MqttManager::cancelDeviceTimer(int index) {
    int sIdx = m_currentUser.currentSceneIndex;
    if (m_currentUser.currentHomeIndex < 0 || sIdx < 0 || sIdx >= m_currentUser.homes[m_currentUser.currentHomeIndex].scenes.size() || index < 0 || index >= m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[sIdx].devices.size()) return;

    DeviceInfo &dev = m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[sIdx].devices[index];
    dev.settings["timerDuration"] = 0;
    dev.settings["timerRemaining"] = 0;
    emit deviceDataChanged(index, "timerRemaining", 0);
    saveDeviceToDb(dev);
    qDebug() << "取消定时并保存";
}

// --- MQTT 基础状态管理 ---
void MqttManager::updateMqttSubscription() {
    qDebug() << "===== updateMqttSubscription =====";
    if (m_currentUser.homes.isEmpty()) return;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return;

    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty()) return;

    if (!m_currentSubscription.isEmpty()) m_client->unsubscribe(m_currentSubscription);

    // 如果是"全部"模式 (currentSceneIndex == -1)，订阅整个大场景
    if (m_currentUser.currentSceneIndex == -1) {
        QString allTopic = QString("%1/%2/#").arg(m_currentUser.userId, home.alias);
        m_currentSubscription = allTopic;
        qDebug() << "【全部】模式，订阅Topic:" << allTopic;
    } else {
        // 单场景订阅
        if (m_currentUser.currentSceneIndex < 0 || m_currentUser.currentSceneIndex >= home.scenes.size()) return;
        QString sceneAlias = home.scenes[m_currentUser.currentSceneIndex].alias;
        m_currentSubscription = QString("%1/%2/%3/#").arg(m_currentUser.userId, home.alias, sceneAlias);
        qDebug() << "订阅Topic:" << m_currentSubscription;
    }
    m_client->subscribe(m_currentSubscription);
}

void MqttManager::onConnected() {
    qDebug() << "MQTT连接成功";
    updateMqttSubscription();
    emit isConnectedChanged();

    // 延迟请求天气
    QTimer::singleShot(500, this, &MqttManager::updateWeather);
}
void MqttManager::connectToHost() { m_client->connectToHost(); } // [cite: 63]
bool MqttManager::isConnected() const { return m_client->state() == QMqttClient::Connected; } // [cite: 64]

// 快捷控制接口
void MqttManager::setAirConditioner(int index, int power, int temp, QString mode, QString fan) {
    QJsonObject obj; obj["power"] = power; obj["temp"] = temp; obj["mode"] = mode; obj["fan"] = fan; // [cite: 56, 57]
    sendDeviceControl(index, "status", QJsonDocument(obj).toVariant());
}
void MqttManager::setCurtain(int index, int pos) { sendDeviceControl(index, "position", pos); } // [cite: 61]
void MqttManager::stopCurtain(int index) { sendDeviceControl(index, "action", "stop"); } // [cite: 62]

QStringList MqttManager::homeNames() const {
    QStringList names;
    for (const auto &home : m_currentUser.homes) {
        names << home.homeName;
    }
    return names;
}

QStringList MqttManager::sceneNames() const {
    QStringList names;
    if (m_currentUser.homes.isEmpty()) return names;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return names;

    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    for (const auto &scene : home.scenes) {
        names << scene.sceneName;
    }
    return names;
}

QStringList MqttManager::sceneNamesForHome(int homeIndex) const {
    QStringList names;
    if (m_currentUser.homes.isEmpty()) return names;
    if (homeIndex < 0 || homeIndex >= m_currentUser.homes.size()) return names;
    const auto &home = m_currentUser.homes[homeIndex];
    for (const auto &scene : home.scenes) {
        names << scene.sceneName;
    }
    return names;
}

void MqttManager::processGlobalEnergy() {
    if (m_currentUser.homes.isEmpty()) return;

    rolloverEnergyIfNeeded();

    // --- 按大场景和小场景累加用电量 ---
    m_todayTotalEnergy = 0.0;
    for (int h = 0; h < m_currentUser.homes.size(); ++h) {
        HomeInfo &home = m_currentUser.homes[h];

        for (int s = 0; s < home.scenes.size(); ++s) {
            SceneInfo &scene = home.scenes[s];
            double sceneEnergyThisSecond = 0.0;

            for (int i = 0; i < scene.devices.size(); ++i) {
                DeviceInfo &dev = scene.devices[i];
                int power = dev.settings.value("power", 0).toInt();
                if (power != 1) continue;

                double devicePowerW = 0.0;
                const QString devType = dev.type;
                const double ratedPowerW = dev.settings.value("ratedPowerW", 0.0).toDouble();

                if (devType == "Plug") {
                    devicePowerW = dev.settings.value("currentPower", 0.0).toDouble();
                } else if (devType == "AC") {
                    devicePowerW = dev.settings.value("currentPower", 0.0).toDouble();
                    if (devicePowerW <= 0) devicePowerW = (ratedPowerW > 0 ? ratedPowerW : 800.0);
                } else if (devType == "Light") {
                    const double b = dev.settings.value("brightness", 100).toDouble();
                    devicePowerW = (ratedPowerW > 0 ? ratedPowerW : 50.0) * qBound(0.0, b, 100.0) / 100.0;
                } else {
                    devicePowerW = ratedPowerW;
                }

                if (devicePowerW > 0) {
                    sceneEnergyThisSecond += devicePowerW / 3600000.0;
                }
            }

            scene.todayEnergy += sceneEnergyThisSecond;
        }

        double homeSum = 0.0;
        for (const auto &scene : home.scenes) homeSum += scene.todayEnergy;
        home.todayEnergy = homeSum;
        m_todayTotalEnergy += home.todayEnergy;
    }

    // 每60秒保存一次场景能耗到数据库
    static int saveCounter = 0;
    saveCounter++;
    if (saveCounter >= 60) {
        saveCounter = 0;
        saveScenesEnergyToDb();
        saveHomesEnergyToDb();
        persistDailyTotals(QDate::currentDate().toString("yyyy-MM-dd"));
    }

    emit todayEnergyChanged();

    // 每10秒打印一次用电统计
    static int printCounter = 0;
    printCounter++;
    if (printCounter >= 10) {
        printCounter = 0;
        int currentSIdx = m_currentUser.currentSceneIndex;
        if (m_currentUser.currentHomeIndex >= 0 && currentSIdx >= 0 && currentSIdx < m_currentUser.homes[m_currentUser.currentHomeIndex].scenes.size()) {
            qDebug() << "===== 当前场景用电 =====";
            qDebug() << m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[currentSIdx].sceneName
                     << " 今日用电:" << QString::number(m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[currentSIdx].todayEnergy, 'f', 4) << "度";

            // 打印各设备用电详情
            auto &devs = m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[currentSIdx].devices;
            for (int i = 0; i < devs.size(); ++i) {
                int power = devs[i].settings.value("power", 0).toInt();
                if (power == 1) {
                    double pW = 0.0;
                    const QString type = devs[i].type;
                    const double ratedPowerW = devs[i].settings.value("ratedPowerW", 0.0).toDouble();

                    if (type == "Plug") {
                        pW = devs[i].settings.value("currentPower", 0.0).toDouble();
                    } else if (type == "AC") {
                        pW = devs[i].settings.value("currentPower", 0.0).toDouble();
                        if (pW <= 0) pW = (ratedPowerW > 0 ? ratedPowerW : 800.0);
                    } else if (type == "Light") {
                        const double b = devs[i].settings.value("brightness", 100).toDouble();
                        pW = (ratedPowerW > 0 ? ratedPowerW : 50.0) * qBound(0.0, b, 100.0) / 100.0;
                    } else {
                        pW = ratedPowerW;
                    }

                    if (pW > 0) {
                        qDebug() << "  -" << devs[i].alias << "(" << devs[i].type << "):" << pW << "W";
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

            DeviceInfo &dev = m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[sIdx].devices[dIdx];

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

void MqttManager::ensureEnergyDailyTable() {
    if (!m_db.isOpen()) return;
    QSqlQuery q(m_db);
    q.exec("CREATE TABLE IF NOT EXISTS energy_daily ("
           "userId TEXT NOT NULL, "
           "scope TEXT NOT NULL, "
           "homeId TEXT NOT NULL, "
           "sceneId TEXT NOT NULL, "
           "date TEXT NOT NULL, "
           "energy REAL NOT NULL, "
           "PRIMARY KEY(userId, scope, homeId, sceneId, date))");
    q.exec("UPDATE energy_daily SET homeId = '' WHERE homeId IS NULL");
    q.exec("UPDATE energy_daily SET sceneId = '' WHERE sceneId IS NULL");
}

void MqttManager::pruneEnergyDaily(const QDate &today) {
    if (!m_db.isOpen()) return;
    const QString cutoff = today.addDays(-29).toString("yyyy-MM-dd");
    QSqlQuery q(m_db);
    q.prepare("DELETE FROM energy_daily WHERE date < ?");
    q.bindValue(0, cutoff);
    q.exec();
}

void MqttManager::persistDailyTotals(const QString &date) {
    if (!m_db.isOpen()) return;
    if (m_currentUser.userId.isEmpty()) return;

    QSqlQuery q(m_db);
    q.exec("PRAGMA busy_timeout = 500;");
    m_db.transaction();

    q.prepare("INSERT OR REPLACE INTO energy_daily (userId, scope, homeId, sceneId, date, energy) VALUES (?, ?, ?, ?, ?, ?)");

    for (const auto &home : m_currentUser.homes) {
        q.bindValue(0, m_currentUser.userId);
        q.bindValue(1, "home");
        q.bindValue(2, home.homeId);
        q.bindValue(3, "");
        q.bindValue(4, date);
        q.bindValue(5, home.todayEnergy);
        q.exec();

        for (const auto &scene : home.scenes) {
            q.bindValue(0, m_currentUser.userId);
            q.bindValue(1, "scene");
            q.bindValue(2, home.homeId);
            q.bindValue(3, scene.sceneId);
            q.bindValue(4, date);
            q.bindValue(5, scene.todayEnergy);
            q.exec();
        }
    }

    m_db.commit();
}

void MqttManager::rolloverEnergyIfNeeded() {
    const QDate today = QDate::currentDate();
    if (m_lastDate.isValid() && m_lastDate == today) return;

    if (m_lastDate.isValid()) {
        const QString lastDateStr = m_lastDate.toString("yyyy-MM-dd");
        persistDailyTotals(lastDateStr);
    }

    for (auto &home : m_currentUser.homes) {
        home.todayEnergy = 0.0;
        home.recordDate = today.toString("yyyy-MM-dd");
        for (auto &scene : home.scenes) {
            scene.todayEnergy = 0.0;
            scene.recordDate = today.toString("yyyy-MM-dd");
        }
    }

    m_lastDate = today;
    pruneEnergyDaily(today);
}

void MqttManager::saveHomesEnergyToDb() {
    if (!m_db.isOpen()) return;
    QSqlQuery q(m_db);
    q.exec("PRAGMA busy_timeout = 500;");
    m_db.transaction();
    q.prepare("UPDATE homes SET todayEnergy = :energy, recordDate = :date WHERE homeId = :hid");
    const QString today = QDate::currentDate().toString("yyyy-MM-dd");
    for (const auto &home : m_currentUser.homes) {
        q.bindValue(":energy", home.todayEnergy);
        q.bindValue(":date", today);
        q.bindValue(":hid", home.homeId);
        q.exec();
    }
    m_db.commit();
}

void MqttManager::seedEnergyDailyIfEmpty() {
    if (!m_db.isOpen() && !m_db.open()) return;
    if (m_currentUser.userId.isEmpty()) return;

    QSqlQuery chk(m_db);
    chk.prepare("SELECT COUNT(*) FROM energy_daily WHERE userId = ?");
    chk.bindValue(0, m_currentUser.userId);
    if (!chk.exec() || !chk.next()) return;
    if (chk.value(0).toInt() > 0) return;

    const QDate today = QDate::currentDate();
    m_db.transaction();
    QSqlQuery q(m_db);
    q.prepare("INSERT OR REPLACE INTO energy_daily (userId, scope, homeId, sceneId, date, energy) VALUES (?, ?, ?, ?, ?, ?)");

    for (int dayOffset = 29; dayOffset >= 0; --dayOffset) {
        const QString date = today.addDays(-dayOffset).toString("yyyy-MM-dd");
        for (const auto &home : m_currentUser.homes) {
            double homeEnergy = 0.0;
            for (const auto &scene : home.scenes) {
                const int devCount = scene.devices.size();
                const double base = qMax(0.08, devCount * 0.03);
                const double noise = QRandomGenerator::global()->generateDouble() * 0.18;
                const double mult = 0.7 + QRandomGenerator::global()->generateDouble() * 0.8;
                const double e = (base + noise) * mult;
                homeEnergy += e;

                q.bindValue(0, m_currentUser.userId);
                q.bindValue(1, "scene");
                q.bindValue(2, home.homeId);
                q.bindValue(3, scene.sceneId);
                q.bindValue(4, date);
                q.bindValue(5, e);
                q.exec();
            }

            q.bindValue(0, m_currentUser.userId);
            q.bindValue(1, "home");
            q.bindValue(2, home.homeId);
            q.bindValue(3, "");
            q.bindValue(4, date);
            q.bindValue(5, homeEnergy);
            q.exec();
        }
    }
    m_db.commit();
}

QVariantList MqttManager::getEnergyHistory(int days, int scope, int homeIndex, int sceneIndex) {
    QVariantList result;
    if (days <= 0) return result;
    if (!m_db.isOpen() && !m_db.open()) return result;
    if (m_currentUser.userId.isEmpty()) return result;

    const QDate today = QDate::currentDate();
    const QString start = today.addDays(-(days - 1)).toString("yyyy-MM-dd");
    const QString end = today.toString("yyyy-MM-dd");

    QString scopeStr = "home";
    QString homeId;
    QString sceneId;

    if (scope == 2) scopeStr = "scene";
    if (scope == 1 || scope == 2) {
        if (homeIndex < 0 || homeIndex >= m_currentUser.homes.size()) return result;
        homeId = m_currentUser.homes[homeIndex].homeId;
    }
    if (scope == 2) {
        if (sceneIndex < 0 || sceneIndex >= m_currentUser.homes[homeIndex].scenes.size()) return result;
        sceneId = m_currentUser.homes[homeIndex].scenes[sceneIndex].sceneId;
    }

    QSqlQuery q(m_db);
    if (scope == 0) {
        q.prepare("SELECT date, SUM(energy) AS e FROM energy_daily WHERE userId = ? AND scope = 'home' AND sceneId = '' AND date BETWEEN ? AND ? GROUP BY date ORDER BY date ASC");
        q.bindValue(0, m_currentUser.userId);
        q.bindValue(1, start);
        q.bindValue(2, end);
    } else if (scope == 1) {
        q.prepare("SELECT date, energy AS e FROM energy_daily WHERE userId = ? AND scope = 'home' AND homeId = ? AND sceneId = '' AND date BETWEEN ? AND ? ORDER BY date ASC");
        q.bindValue(0, m_currentUser.userId);
        q.bindValue(1, homeId);
        q.bindValue(2, start);
        q.bindValue(3, end);
    } else {
        q.prepare("SELECT date, energy AS e FROM energy_daily WHERE userId = ? AND scope = 'scene' AND sceneId = ? AND date BETWEEN ? AND ? ORDER BY date ASC");
        q.bindValue(0, m_currentUser.userId);
        q.bindValue(1, sceneId);
        q.bindValue(2, start);
        q.bindValue(3, end);
    }

    if (!q.exec()) return result;
    while (q.next()) {
        QVariantMap row;
        row["date"] = q.value(0).toString();
        row["energy"] = q.value(1).toDouble();
        result.append(row);
    }
    return result;
}

double MqttManager::getEnergyHistorySum(int days, int scope, int homeIndex, int sceneIndex) {
    double sum = 0.0;
    const auto list = getEnergyHistory(days, scope, homeIndex, sceneIndex);
    for (const auto &v : list) {
        const auto m = v.toMap();
        sum += m.value("energy").toDouble();
    }
    return sum;
}

void MqttManager::saveAllDevicesToDb() {
    if (!m_db.isOpen()) return;

    QSqlQuery query(m_db);
    query.exec("PRAGMA busy_timeout = 500;");
    m_db.transaction();

    // 遍历所有家的所有场景的所有设备，确保后台数据也存进去
    for (const auto &home : m_currentUser.homes) {
        for (const auto &scene : home.scenes) {
            for (const auto &dev : scene.devices) {
                QJsonDocument doc(QJsonObject::fromVariantMap(dev.settings));
                query.prepare("UPDATE devices SET setting = :val WHERE deviceId = :did");
                query.bindValue(":val", doc.toJson(QJsonDocument::Compact));
                query.bindValue(":did", dev.deviceId);
                query.exec();
            }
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

    for (const auto &home : m_currentUser.homes) {
        for (const auto &scene : home.scenes) {
            query.prepare("UPDATE scenes SET todayEnergy = :energy, recordDate = :date WHERE sceneId = :sid");
            query.bindValue(":energy", scene.todayEnergy);
            query.bindValue(":date", today);
            query.bindValue(":sid", scene.sceneId);
            query.exec();
        }
    }

    if (m_db.commit()) {
        qDebug() << "场景能耗已同步至数据库";
    }
}

void MqttManager::updateActiveList() {
    m_activePlugs.clear();

    for (int h = 0; h < m_currentUser.homes.size(); ++h) {
        HomeInfo &home = m_currentUser.homes[h];
        for (int s = 0; s < home.scenes.size(); ++s) {
            auto &devices = home.scenes[s].devices;
            for (int i = 0; i < devices.size(); ++i) {
                if (devices[i].type == "Plug") {
                    int pState = devices[i].settings.value("power", 0).toInt();
                    if (pState == 1) {
                        m_activePlugs.insert(qMakePair(s, i));
                    }
                }
            }
        }
    }
}

// 根据别名查找设备索引
int MqttManager::getIndexByAlias(const QString &alias) {
    for (int h = 0; h < m_currentUser.homes.size(); ++h) {
        HomeInfo &home = m_currentUser.homes[h];
        for (int s = 0; s < home.scenes.size(); ++s) {
            auto &devices = home.scenes[s].devices;
            for (int i = 0; i < devices.size(); ++i) {
                if (alias.contains(devices[i].alias)) {
                    return i;
                }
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

// --- 设备增删改查 ---

QStringList MqttManager::getAllDeviceTypes() const {
    return QStringList() << "AC" << "Light" << "Curtain" << "Plug" << "TV" << "Lock"
                         << "Fan" << "Heater" << "Speaker" << "Camera";
}

QStringList MqttManager::getAllDeviceTypeNames() const {
    return QStringList() << "空调" << "灯" << "窗帘" << "插座" << "电视" << "门锁"
                         << "风扇" << "热水器" << "音箱" << "摄像头";
}

QString MqttManager::getDeviceIdByIndex(int index) {
    DEV_CHECK(index, "")
    return dev.deviceId;
}

QString MqttManager::getHomeIdByIndex(int index) const {
    if (m_currentUser.homes.isEmpty() || index < 0 || index >= m_currentUser.homes.size()) {
        return QString();
    }
    return m_currentUser.homes[index].homeId;
}

QString MqttManager::getHomeAliasByIndex(int index) const {
    if (m_currentUser.homes.isEmpty() || index < 0 || index >= m_currentUser.homes.size()) {
        return QString();
    }
    return m_currentUser.homes[index].alias;
}

QString MqttManager::getSceneIdByIndex(int index) const {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty() || index < 0 || index >= home.scenes.size()) return "";
    return home.scenes[index].sceneId;
}

QString MqttManager::getSceneAliasByIndex(int index) const {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty() || index < 0 || index >= home.scenes.size()) return "";
    return home.scenes[index].alias;
}

QString MqttManager::getHomeIdByIndexCurrent() const {
    return getHomeIdByIndex(m_currentUser.currentHomeIndex);
}

QString MqttManager::getSceneIdByIndexCurrent() const {
    return getSceneIdByIndex(m_currentUser.currentSceneIndex);
}

QString MqttManager::getCurrentSceneAlias() const {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty()) return "";
    if (m_currentUser.currentSceneIndex < 0 || m_currentUser.currentSceneIndex >= home.scenes.size()) return "";
    return home.scenes[m_currentUser.currentSceneIndex].alias;
}

QString MqttManager::getCurrentSceneId() const {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty()) return "";
    int idx = m_currentUser.currentSceneIndex;
    if (idx < 0) idx = 0; // 默认第一个场景
    if (idx >= home.scenes.size()) return "";
    return home.scenes[idx].sceneId;
}

void MqttManager::addDevice(QString alias, QString type, QString location, QString deviceId) {
    int sIdx = m_currentUser.currentSceneIndex;
    if (sIdx < 0) sIdx = 0;
    addDeviceToScene(sIdx, alias, type, location, deviceId);
}

QString MqttManager::addDeviceToScene(int sceneIndex, QString alias, QString type, QString location, QString deviceId) {
    if (m_currentUser.homes.isEmpty()) return QString();
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return QString();

    if (m_client->state() != QMqttClient::Connected) return QString();

    auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty()) return QString();
    if (sceneIndex < 0 || sceneIndex >= home.scenes.size()) return QString();

    QString homeId = home.homeId;
    QString sceneId = home.scenes[sceneIndex].sceneId;

    QString pairingCode = deviceId.trimmed();
    if (pairingCode.isEmpty()) return QString();

    auto deviceTypeSlug = [](const QString &rawType) -> QString {
        if (rawType == "SensorTempHumi") return "sensor";
        return rawType.toLower();
    };

    const QString idPrefix = QString("%1_%2").arg(sceneId, deviceTypeSlug(type));
    int nextIndex = 1;
    while (true) {
        const QString candidate = QString("%1%2").arg(idPrefix).arg(nextIndex, 2, 10, QLatin1Char('0'));
        bool existsInPending = m_pendingPairingDeviceIds.contains(candidate) || m_pendingDevices.contains(candidate);

        bool existsInDb = false;
        QSqlQuery existsQ(m_db);
        existsQ.prepare("SELECT COUNT(1) FROM devices WHERE deviceId = ?");
        existsQ.bindValue(0, candidate);
        if (existsQ.exec() && existsQ.next()) {
            existsInDb = existsQ.value(0).toInt() > 0;
        }

        if (!existsInPending && !existsInDb) {
            deviceId = candidate;
            break;
        }
        ++nextIndex;
    }

    QVariantMap setting;
    setting["power"] = 0;
    if (type == "Light") setting["ratedPowerW"] = 50.0;
    else if (type == "Curtain") setting["ratedPowerW"] = 50.0;
    else if (type == "TV") setting["ratedPowerW"] = 120.0;
    else if (type == "Speaker") setting["ratedPowerW"] = 30.0;
    else if (type == "Camera") setting["ratedPowerW"] = 10.0;
    else if (type == "Fan") setting["ratedPowerW"] = 60.0;
    else if (type == "Heater") setting["ratedPowerW"] = 1200.0;
    else if (type == "Lock") setting["ratedPowerW"] = 5.0;
    else if (type == "SensorTempHumi") setting["ratedPowerW"] = 1.0;
    else if (type == "AC") setting["ratedPowerW"] = 800.0;
    else if (type == "Plug") setting["ratedPowerW"] = 0.0;

    if (type == "AC") {
        setting["temp"] = 26;
        setting["mode"] = 0;
        setting["fan"] = 0;
    } else if (type == "Light") {
        setting["brightness"] = 80;
        setting["mode"] = 1;
    } else if (type == "Curtain") {
        setting["position"] = 0;
    } else if (type == "Plug") {
        setting["currentPower"] = 0.0;
        setting["runTime"] = 0.0;
        setting["timerDuration"] = 0;
        setting["timerRemaining"] = 0;
    } else if (type == "SensorTempHumi") {
        setting["temperature"] = 25.0;
        setting["humidity"] = 50.0;
    } else if (type == "TV") {
        setting["channel"] = 1;
        setting["volume"] = 20;
    } else if (type == "Lock") {
        setting["locked"] = 1;
    } else if (type == "Fan") {
        setting["fan"] = 1;
        setting["swing"] = 0;
    } else if (type == "Heater") {
        setting["temp"] = 45;
    } else if (type == "Speaker") {
        setting["volume"] = 30;
    } else if (type == "Camera") {
        setting["mode"] = 0;
    }

    PendingDevice pd;
    pd.homeIndex = m_currentUser.currentHomeIndex;
    pd.sceneIndex = sceneIndex;
    pd.homeId = homeId;
    pd.homeAlias = home.alias;
    pd.sceneId = sceneId;
    pd.sceneAlias = home.scenes[sceneIndex].alias;
    pd.sceneName = home.scenes[sceneIndex].sceneName;
    pd.alias = alias;
    pd.type = type;
    pd.location = location;
    pd.setting = setting;

    m_pendingDevices.insert(deviceId, pd);
    m_pendingPairingDeviceIds.insert(deviceId);

    const QString pairingResponseTopic = QString("%1/%2/%3/%4/#").arg(m_currentUser.userId, pd.homeAlias, pd.sceneAlias, deviceId);
    if (auto *pairingSub = m_client->subscribe(pairingResponseTopic, 1)) {
        qDebug() << "为待配网设备追加订阅:" << pairingResponseTopic;
        Q_UNUSED(pairingSub);
    } else {
        qDebug() << "待配网设备追加订阅失败，继续使用当前订阅:" << pairingResponseTopic
                 << "currentSub:" << m_currentSubscription;
    }

    QString metaTopic = QString("%1/%2/%3/%4/meta").arg(m_currentUser.userId, pd.homeAlias, pd.sceneAlias, deviceId);
    QJsonObject meta;
    meta["alias"] = alias;
    meta["type"] = type;
    meta["location"] = location;
    meta["pairingCode"] = pairingCode;
    meta["setting"] = QJsonObject::fromVariantMap(setting);
    const qint32 mid = m_client->publish(metaTopic, QJsonDocument(meta).toJson(QJsonDocument::Compact), 1, false);
    qDebug() << "发送配网请求 -> Topic:" << metaTopic << "mid:" << mid << "currentSub:" << m_currentSubscription;
    if (mid == -1) {
        m_pendingPairingDeviceIds.remove(deviceId);
        m_pendingDevices.remove(deviceId);
        return QString();
    }

    emit devicePairingStarted(deviceId, alias, type, pd.sceneName);
    QTimer::singleShot(4000, this, [this, deviceId]() {
        if (!m_pendingPairingDeviceIds.contains(deviceId)) return;
        m_pendingPairingDeviceIds.remove(deviceId);
        m_pendingDevices.remove(deviceId);
        emit devicePairingFinished(deviceId, false, "设备未响应，未完成添加");
    });

    qDebug() << "设备已登记，等待设备响应:" << alias << "类型:" << type << "ID:" << deviceId;
    return deviceId;
}

void MqttManager::deleteDevice(int index) {
    if (m_currentUser.homes.isEmpty()) return;
    int hIdx = m_currentUser.currentHomeIndex;
    if (hIdx < 0 || hIdx >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty()) return;

    int sIdx = m_currentUser.currentSceneIndex;
    int targetSceneIdx = -1;
    int localIdx = -1;

    if (sIdx == -1) {
        int globalIdx = index;
        for (int s = 0; s < home.scenes.size(); s++) {
            if (globalIdx < home.scenes[s].devices.size()) {
                targetSceneIdx = s;
                localIdx = globalIdx;
                break;
            }
            globalIdx -= home.scenes[s].devices.size();
        }
    } else {
        targetSceneIdx = sIdx;
        localIdx = index;
    }

    if (targetSceneIdx < 0 || targetSceneIdx >= home.scenes.size()) return;
    if (localIdx < 0 || localIdx >= home.scenes[targetSceneIdx].devices.size()) return;

    DeviceInfo &dev = home.scenes[targetSceneIdx].devices[localIdx];
    QString deviceId = dev.deviceId;

    {
        QString presenceTopic = QString("%1/%2/%3/%4/presence").arg(m_currentUser.userId, home.alias, home.scenes[targetSceneIdx].alias, deviceId);
        m_client->publish(presenceTopic, "{\"status\":\"offline\"}");
    }

    QSqlQuery query(m_db);
    query.prepare("DELETE FROM devices WHERE deviceId = ?");
    query.bindValue(0, deviceId);

    if (query.exec()) {
        home.scenes[targetSceneIdx].devices.removeAt(localIdx);
        updateActiveList();
        emit deviceDeleted();
        emit deviceListChanged();
        qDebug() << "设备删除成功:" << deviceId;
    } else {
        qDebug() << "设备删除失败:" << query.lastError().text();
    }
}

void MqttManager::updateDevice(int index, QString newAlias, QString newLocation) {
    if (m_currentUser.homes.isEmpty()) return;
    int hIdx = m_currentUser.currentHomeIndex;
    if (hIdx < 0 || hIdx >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty()) return;

    // 查找设备
    DeviceInfo *devPtr = nullptr;
    int targetSceneIdx = -1;

    int sIdx = m_currentUser.currentSceneIndex;
    if (sIdx == -1) {
        // "全部"模式：遍历所有场景找设备
        int globalIdx = index;
        for (int s = 0; s < home.scenes.size(); s++) {
            if (globalIdx < home.scenes[s].devices.size()) {
                devPtr = &home.scenes[s].devices[globalIdx];
                targetSceneIdx = s;
                break;
            }
            globalIdx -= home.scenes[s].devices.size();
        }
    } else {
        // 单场景模式
        if (sIdx >= 0 && sIdx < home.scenes.size() && index >= 0 && index < home.scenes[sIdx].devices.size()) {
            devPtr = &home.scenes[sIdx].devices[index];
            targetSceneIdx = sIdx;
        }
    }

    if (!devPtr) return;

    QString deviceId = devPtr->deviceId;
    devPtr->alias = newAlias;
    devPtr->location = newLocation;

    QSqlQuery query(m_db);
    query.prepare("UPDATE devices SET alias = ?, location = ? WHERE deviceId = ?");
    query.bindValue(0, newAlias);
    query.bindValue(1, newLocation);
    query.bindValue(2, deviceId);

    if (query.exec()) {
        QString topic = QString("%1/%2/%3/%4/meta").arg(m_currentUser.userId, home.alias, home.scenes[targetSceneIdx].alias, deviceId);
        QJsonObject obj;
        obj["alias"] = newAlias;
        obj["location"] = newLocation;
        m_client->publish(topic, QJsonDocument(obj).toJson(QJsonDocument::Compact));

        emit deviceUpdated();
        emit deviceDataChanged(index, "alias", newAlias);
        emit deviceDataChanged(index, "location", newLocation);
        emit deviceListChanged();
        qDebug() << "设备更新成功:" << deviceId << "新名称:" << newAlias << "新位置:" << newLocation;
    } else {
        qDebug() << "设备更新失败:" << query.lastError().text();
    }
}

int MqttManager::getDeviceSceneIndexInCurrentHome(QString deviceId) const {
    if (m_currentUser.homes.isEmpty()) return -1;
    int hIdx = m_currentUser.currentHomeIndex;
    if (hIdx < 0 || hIdx >= m_currentUser.homes.size()) return -1;
    const auto &home = m_currentUser.homes[hIdx];
    for (int s = 0; s < home.scenes.size(); s++) {
        const auto &scene = home.scenes[s];
        for (const auto &dev : scene.devices) {
            if (dev.deviceId == deviceId) return s;
        }
    }
    return -1;
}

void MqttManager::moveDevice(QString deviceId, int targetHomeIndex, int targetSceneIndex, QString newAlias) {
    if (m_currentUser.homes.isEmpty()) return;
    if (targetHomeIndex < 0 || targetHomeIndex >= m_currentUser.homes.size()) return;
    auto &targetHome = m_currentUser.homes[targetHomeIndex];
    if (targetHome.scenes.isEmpty()) return;
    if (targetSceneIndex < 0 || targetSceneIndex >= targetHome.scenes.size()) return;

    int fromHomeIdx = -1;
    int fromSceneIdx = -1;
    int fromDevIdx = -1;

    for (int h = 0; h < m_currentUser.homes.size(); h++) {
        auto &home = m_currentUser.homes[h];
        for (int s = 0; s < home.scenes.size(); s++) {
            auto &scene = home.scenes[s];
            for (int i = 0; i < scene.devices.size(); i++) {
                if (scene.devices[i].deviceId == deviceId) {
                    fromHomeIdx = h;
                    fromSceneIdx = s;
                    fromDevIdx = i;
                    break;
                }
            }
            if (fromDevIdx != -1) break;
        }
        if (fromDevIdx != -1) break;
    }

    if (fromDevIdx == -1) return;

    auto &fromHome = m_currentUser.homes[fromHomeIdx];
    auto &fromScene = fromHome.scenes[fromSceneIdx];
    DeviceInfo dev = fromScene.devices[fromDevIdx];

    if (!newAlias.trimmed().isEmpty()) dev.alias = newAlias.trimmed();

    QString oldDeviceId = dev.deviceId;
    QString oldSceneId = dev.sceneId;

    dev.homeId = targetHome.homeId;
    dev.sceneId = targetHome.scenes[targetSceneIndex].sceneId;
    dev.location = targetHome.scenes[targetSceneIndex].alias;

    auto isDeviceIdUsed = [&](const QString &id) -> bool {
        for (const auto &h : m_currentUser.homes) {
            for (const auto &s : h.scenes) {
                for (const auto &d : s.devices) {
                    if (d.deviceId == id && d.deviceId != oldDeviceId) return true;
                }
            }
        }
        return false;
    };

    if (dev.sceneId != oldSceneId) {
        QString tail;
        if (oldDeviceId.startsWith(oldSceneId)) {
            tail = oldDeviceId.mid(oldSceneId.length());  // e.g. "_light01"
        }
        if (tail.trimmed().isEmpty() || !tail.startsWith("_")) {
            QString typeLower = dev.type.toLower();
            tail = "_" + typeLower + "01";
        }

        QString candidate = dev.sceneId + tail;
        if (isDeviceIdUsed(candidate)) {
            int pos = tail.length();
            while (pos > 0 && tail.at(pos - 1).isDigit()) pos--;
            QString base = tail.left(pos);
            QString digits = tail.mid(pos);
            int width = digits.isEmpty() ? 2 : digits.length();
            int start = digits.isEmpty() ? 1 : digits.toInt();

            bool found = false;
            for (int n = start; n < 10000; n++) {
                QString d = QString("%1").arg(n, width, 10, QChar('0'));
                QString tryId = dev.sceneId + base + d;
                if (!isDeviceIdUsed(tryId)) {
                    candidate = tryId;
                    found = true;
                    break;
                }
            }
            if (!found) {
                QString typeLower = dev.type.toLower();
                for (int n = 1; n < 10000; n++) {
                    QString d = QString("%1").arg(n, 2, 10, QChar('0'));
                    QString tryId = QString("%1_%2%3").arg(dev.sceneId, typeLower, d);
                    if (!isDeviceIdUsed(tryId)) {
                        candidate = tryId;
                        break;
                    }
                }
            }
        }

        dev.deviceId = candidate;
    }

    QSqlQuery query(m_db);
    query.prepare("UPDATE devices SET userId = ?, deviceId = ?, sceneId = ?, homeId = ?, alias = ?, location = ? WHERE deviceId = ?");
    query.bindValue(0, m_currentUser.userId);
    query.bindValue(1, dev.deviceId);
    query.bindValue(2, dev.sceneId);
    query.bindValue(3, dev.homeId);
    query.bindValue(4, dev.alias);
    query.bindValue(5, dev.location);
    query.bindValue(6, oldDeviceId);

    if (!query.exec()) {
        qDebug() << "设备移动失败:" << query.lastError().text();
        return;
    }

    if (fromHomeIdx == targetHomeIndex && fromSceneIdx == targetSceneIndex) {
        fromScene.devices[fromDevIdx] = dev;
    } else {
        fromScene.devices.removeAt(fromDevIdx);
        targetHome.scenes[targetSceneIndex].devices.append(dev);
    }

    updateActiveList();
    auto findActiveIndexByDeviceId = [&](const QString &id) -> int {
        int hIdx = m_currentUser.currentHomeIndex;
        int sIdx = m_currentUser.currentSceneIndex;
        if (m_currentUser.homes.isEmpty() || hIdx < 0 || hIdx >= m_currentUser.homes.size()) return -1;
        const auto &home = m_currentUser.homes[hIdx];
        if (home.scenes.isEmpty()) return -1;
        if (sIdx == -1) {
            int offset = 0;
            for (const auto &s : home.scenes) {
                for (int i = 0; i < s.devices.size(); i++) {
                    if (s.devices[i].deviceId == id) return offset + i;
                }
                offset += s.devices.size();
            }
            return -1;
        }
        if (sIdx < 0 || sIdx >= home.scenes.size()) return -1;
        const auto &scene = home.scenes[sIdx];
        for (int i = 0; i < scene.devices.size(); i++) {
            if (scene.devices[i].deviceId == id) return i;
        }
        return -1;
    };

    int activeIdx = findActiveIndexByDeviceId(dev.deviceId);
    emit deviceUpdated();
    if (activeIdx >= 0) {
        emit deviceDataChanged(activeIdx, "alias", dev.alias);
        emit deviceDataChanged(activeIdx, "location", dev.location);
    }
    emit deviceListChanged();
    qDebug() << "设备移动成功:" << oldDeviceId << "->" << dev.deviceId << "homeIdx:" << targetHomeIndex << "sceneIdx:" << targetSceneIndex;
}

void MqttManager::loadSettings() {
    QSqlQuery query(m_db);
    query.exec("SELECT realtime_mode FROM app_settings WHERE id = 1");
    if (query.next()) {
        m_realtimeMode = query.value(0).toInt() == 1;
        qDebug() << "[设置] 实时模式:" << (m_realtimeMode ? "开启" : "关闭");
        emit realtimeModeChanged();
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
    emit realtimeModeChanged();
}

void MqttManager::toggleRealtimeMode() {
    setRealtimeMode(!m_realtimeMode);
}

void MqttManager::updateCurrentUserName(QString newName) {
    newName = newName.trimmed();
    if (newName.isEmpty()) return;
    if (m_currentUser.userId.isEmpty()) return;
    if (!m_db.isOpen() && !m_db.open()) return;

    QSqlQuery q(m_db);
    q.prepare("UPDATE users SET userName = ? WHERE userId = ?");
    q.bindValue(0, newName);
    q.bindValue(1, m_currentUser.userId);
    if (!q.exec()) {
        qDebug() << "更新用户名失败:" << q.lastError().text();
        return;
    }
    m_currentUser.userName = newName;
    emit currentUserNameChanged();
}

QString MqttManager::loginConfigPath() const {
    const QString projectPath = "D:/QT/QtProject/SmartHome_Qt_MQTT/login_config.json";
    if (QFile::exists(projectPath)) {
        return projectPath;
    }
    return QDir(QCoreApplication::applicationDirPath()).filePath("login_config.json");
}

void MqttManager::setLoggedIn(bool loggedIn) {
    if (m_loggedIn == loggedIn) {
        return;
    }
    m_loggedIn = loggedIn;
    emit loggedInChanged();
}

MqttManager::~MqttManager()
{
    qDebug() << "程序正在关闭，正在执行最后一次存档...";
    saveScenesEnergyToDb();
    saveHomesEnergyToDb();
    persistDailyTotals(QDate::currentDate().toString("yyyy-MM-dd"));
    saveAllDevicesToDb();
}
