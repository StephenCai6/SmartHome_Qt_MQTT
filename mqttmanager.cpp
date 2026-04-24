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
#include <QNetworkRequest>
#include <QUrl>
#include <QHostInfo>
#include <QNetworkProxy>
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
                            "password TEXT NOT NULL)");
        if (createUsersTable.exec()) {
            qDebug() << "[用户表] 创建成功";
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
                       "district TEXT DEFAULT '松山湖', "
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
        QSqlQuery(m_db).exec("ALTER TABLE homes ADD COLUMN district TEXT DEFAULT '松山湖'");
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

    // 给 devices 添加 homeId 列
    {
        QSqlQuery q(m_db);
        q.exec("PRAGMA table_info(devices)");
        bool hasHomeId = false;
        while (q.next()) {
            if (q.value(1).toString() == "homeId") hasHomeId = true;
        }
        if (!hasHomeId) q.exec("ALTER TABLE devices ADD COLUMN homeId TEXT");
    }

    loadSettings();

    } else {
        qDebug() << "!! 严重错误 !!: 数据库物理路径连接失败 -" << m_db.lastError().text();
    }

    // 2. 信号绑定
    connect(m_client, &QMqttClient::stateChanged, this, &MqttManager::isConnectedChanged);
    connect(m_client, &QMqttClient::connected, this, &MqttManager::onConnected);
    connect(m_client, &QMqttClient::messageReceived, this, &MqttManager::onMessageReceived);
    qDebug() << "MQTT信号绑定完成";

    // 3. 自动执行登录（测试账号）
    this->login("1001", "123456");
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

        // 加载大场景列表
        loadHomes();
    } else {
        qDebug() << "登录失败";
        emit loginFailed();
    }
}

void MqttManager::loadHomes() {
    if (m_db.isOpen()) {
        // 数据迁移：如果没有大场景，创建默认"家"
        QSqlQuery checkHomes(m_db);
        checkHomes.exec("SELECT COUNT(*) FROM homes WHERE userId = '" + m_currentUser.userId + "'");
        if (checkHomes.next() && checkHomes.value(0).toInt() == 0) {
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

            // 将现有场景归到默认家
            QSqlQuery updateScenes(m_db);
            updateScenes.prepare("UPDATE scenes SET homeId = ? WHERE userId = ? AND (homeId IS NULL OR homeId = '')");
            updateScenes.bindValue(0, defaultHomeId);
            updateScenes.bindValue(1, m_currentUser.userId);
            updateScenes.exec();

            // 更新设备的 homeId
            QSqlQuery updateDevices(m_db);
            updateDevices.prepare("UPDATE devices SET homeId = (SELECT homeId FROM scenes WHERE scenes.sceneId = devices.sceneId) WHERE devices.sceneId IN (SELECT sceneId FROM scenes WHERE scenes.userId = ?)");
            updateDevices.bindValue(0, m_currentUser.userId);
            updateDevices.exec();

            qDebug() << "[迁移] 已创建默认大场景并将现有数据归入";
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
                    home.district = "松山湖";
                    QSqlQuery updateLoc(m_db);
                    updateLoc.prepare("UPDATE homes SET province = ?, city = ?, district = ? WHERE homeId = ?");
                    updateLoc.bindValue(0, "广东");
                    updateLoc.bindValue(1, "东莞");
                    updateLoc.bindValue(2, "松山湖");
                    updateLoc.bindValue(3, home.homeId);
                    updateLoc.exec();
                }
                home.todayEnergy = homeQuery.value("todayEnergy").toDouble();
                home.recordDate = homeQuery.value("recordDate").toString();

                QString today = QDate::currentDate().toString("yyyy-MM-dd");
                if (home.recordDate != today) {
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
                                dev.settings = QJsonDocument::fromJson(devQuery.value("setting").toString().toUtf8()).toVariant().toMap();
                                scene.devices << dev;
                            }
                        }
                        home.scenes << scene;
                    }
                }
                m_currentUser.homes << home;
            }
        }

        emit currentUserNameChanged();

        // 初始化索引
        if (!m_currentUser.homes.isEmpty()) {
            setCurrentHomeIndex(0);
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
                        dev.settings = QJsonDocument::fromJson(devQuery.value("setting").toString().toUtf8()).toVariant().toMap();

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
    addHomeWithCity(homeName, alias, "东莞 松山湖");
}

void MqttManager::addHomeWithCity(QString homeName, QString alias, QString city) {
    if (m_currentUser.userId.isEmpty()) return;

    QString homeId = m_currentUser.userId + "_" + alias.toLower();
    QString today = QDate::currentDate().toString("yyyy-MM-dd");

    QSqlQuery query(m_db);
    query.prepare("INSERT INTO homes (homeId, userId, homeName, alias, city, todayEnergy, recordDate) VALUES (?, ?, ?, ?, ?, 0, ?)");
    query.bindValue(0, homeId);
    query.bindValue(1, m_currentUser.userId);
    query.bindValue(2, homeName);
    query.bindValue(3, alias.toLower());
    query.bindValue(4, city);
    query.bindValue(5, today);

    if (query.exec()) {
        HomeInfo home;
        home.homeId = homeId;
        home.homeName = homeName;
        home.alias = alias.toLower();
        home.city = city;
        home.todayEnergy = 0.0;
        home.recordDate = today;
        m_currentUser.homes.append(home);
        emit currentUserNameChanged();
    }
}

QString MqttManager::getHomeCity() const {
    if (m_currentUser.homes.isEmpty() || m_currentUser.currentHomeIndex < 0) return "广东 东莞 松山湖";
    if (m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "广东 东莞 松山湖";
    const HomeInfo &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.city.isEmpty()) return "广东 东莞 松山湖";
    return home.province + " " + home.city + " " + home.district;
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

    qDebug() << "[天气] SSL支持状态:" << QSslSocket::supportsSsl();

    // 使用城市ID (101281601 = 东莞)
    QString locationId = "101281601";
    QString apiKey = "5530085f691e44038a50dd0d9c71e689";

    // 使用专属API Host
    QString apiHost = "nj2tuq4tn5.re.qweatherapi.com";
    QString urlStr = QString("https://%1/v7/weather/3d?location=%2&lang=zh")
                     .arg(apiHost)
                     .arg(locationId);

    qDebug() << "[天气] 请求URL:" << urlStr;

    QNetworkRequest request;
    request.setUrl(QUrl(urlStr));
    // 请求Gzip压缩数据
    request.setRawHeader("Accept-Encoding", "gzip");
    request.setRawHeader("X-QW-Api-Key", apiKey.toUtf8());
    request.setHeader(QNetworkRequest::UserAgentHeader, "Mozilla/5.0");

    qDebug() << "[天气] API Key认证头:" << request.rawHeader("X-QW-Api-Key");

    QNetworkReply *reply = m_networkManager->get(request);
    qDebug() << "[天气] 网络请求已发送";

connect(reply, &QNetworkReply::finished, this, &MqttManager::onWeatherReplied, Qt::QueuedConnection);
}

void MqttManager::onWeatherReplied() {
    QNetworkReply *reply = qobject_cast<QNetworkReply*>(sender());
    if (!reply) return;

    qDebug() << "[天气] 收到响应";
    int statusCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    qDebug() << "[天气] HTTP状态码:" << statusCode;

    if (reply->error() != QNetworkReply::NoError) {
        qDebug() << "[天气] 请求失败:" << reply->errorString();
        reply->deleteLater();
        return;
    }

    // 读取返回数据
    QByteArray data = reply->readAll();
    qDebug() << "[天气] 返回数据前20字节:" << data.left(20);

    // Gzip解压逻辑
    if (data.size() >= 2 && (uchar)data[0] == 0x1f && (uchar)data[1] == 0x8b) {
        qDebug() << "[天气] 检测到Gzip格式，开始解压...";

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
            reply->deleteLater();
            return;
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
                reply->deleteLater();
                return;
            }

            int bytesUncompressed = sizeof(outBuffer) - strm.avail_out;
            if (bytesUncompressed > 0) {
                result.append(outBuffer, bytesUncompressed);
            }
        } while (strm.avail_out == 0);

        inflateEnd(&strm);
        data = result;
        qDebug() << "[天气] Gzip解压成功，长度:" << data.size();
    }

    qDebug() << "[天气] 解压后数据前100字节:" << data.left(100);

    QJsonDocument doc = QJsonDocument::fromJson(data);
    if (!doc.isObject()) {
        qDebug() << "[天气] JSON解析失败";
        reply->deleteLater();
        return;
    }

    QJsonObject root = doc.object();
    QString code = root["code"].toString();
    qDebug() << "[天气] API返回码:" << code;

    if (code == "200") {
        if (root.contains("daily") && root["daily"].isArray()) {
            QJsonArray daily = root["daily"].toArray();
            if (!daily.isEmpty()) {
                QJsonObject today = daily[0].toObject();
                QString tempMin = today["tempMin"].toString();
                QString tempMax = today["tempMax"].toString();
                m_weatherStatus = today["textDay"].toString();
                m_weatherTemp = (tempMin.toInt() + tempMax.toInt()) / 2;

                QString textDay = today["textDay"].toString();
                if (textDay.contains("晴")) m_weatherIcon = "sunny";
                else if (textDay.contains("云") || textDay.contains("阴")) m_weatherIcon = "cloudy";
                else if (textDay.contains("雨")) m_weatherIcon = "rainy";
                else m_weatherIcon = "cloudy";

                qDebug() << "[天气] 解析成功:" << m_weatherStatus << " " << tempMin << "~" << tempMax << "℃";
                emit weatherDataChanged();
            }
        }
    } else {
        qDebug() << "[天气] 接口错误:" << root["message"].toString();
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
                dev.settings = QJsonDocument::fromJson(jsonStr.toUtf8()).toVariant().toMap();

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
                    dev.settings = QJsonDocument::fromJson(jsonStr.toUtf8()).toVariant().toMap();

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

    // 更新在线状态
    targetDev->isOnline = true;
    targetDev->lastSeen = QDateTime::currentSecsSinceEpoch();

    // 更新状态并发送信号
    QJsonObject obj = QJsonDocument::fromJson(message).object();
    for (auto it = obj.begin(); it != obj.end(); ++it) {
        targetDev->settings[it.key()] = it.value().toVariant();
        qDebug() << ">>> emit deviceDataChanged(" << targetDevIdx << "," << it.key() << "," << it.value() << ")";
        emit deviceDataChanged(targetDevIdx, it.key(), it.value().toVariant());
    }

    saveDeviceToDb(*targetDev);
    qDebug() << "===== 处理完成 =====";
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
    m_client->publish(topic, value.toString().toUtf8());

    // 2. 更新内存中的状态
    dev.settings[property] = value;
    emit deviceDataChanged(index, property, value);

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

double MqttManager::getTodayTotalEnergy() {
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

void MqttManager::processGlobalEnergy() {
    if (m_currentUser.homes.isEmpty()) return;

    // 定义固定功率
    const double lightPower = 50.0;
    const double curtainPower = 50.0;
    const double acDefaultPower = 800.0;

    // --- 按大场景和小场景累加用电量 ---
    m_todayTotalEnergy = 0.0;
    for (int h = 0; h < m_currentUser.homes.size(); ++h) {
        HomeInfo &home = m_currentUser.homes[h];
        double homeEnergyThisSecond = 0.0;

        for (int s = 0; s < home.scenes.size(); ++s) {
            SceneInfo &scene = home.scenes[s];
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
            homeEnergyThisSecond += scene.todayEnergy;
        }

        home.todayEnergy += homeEnergyThisSecond;
        m_todayTotalEnergy += home.todayEnergy;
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
        if (m_currentUser.currentHomeIndex >= 0 && currentSIdx >= 0 && currentSIdx < m_currentUser.homes[m_currentUser.currentHomeIndex].scenes.size()) {
            qDebug() << "===== 当前场景用电 =====";
            qDebug() << m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[currentSIdx].sceneName
                     << " 今日用电:" << QString::number(m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[currentSIdx].todayEnergy, 'f', 4) << "度";

            // 打印各设备用电详情
            auto &devs = m_currentUser.homes[m_currentUser.currentHomeIndex].scenes[currentSIdx].devices;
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
    return QStringList() << "AC" << "Light" << "Curtain" << "Plug" << "SensorTempHumi" << "TV" << "Lock";
}

QStringList MqttManager::getAllDeviceTypeNames() const {
    return QStringList() << "空调" << "灯" << "窗帘" << "插座" << "温湿度传感器" << "电视" << "门锁";
}

QString MqttManager::getDeviceIdByIndex(int index) {
    if (m_currentUser.homes.isEmpty()) return "";
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return "";
    const auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty()) return "";
    if (m_currentUser.currentSceneIndex < 0 || m_currentUser.currentSceneIndex >= home.scenes.size()) return "";
    const auto &scene = home.scenes[m_currentUser.currentSceneIndex];
    if (index < 0 || index >= scene.devices.size()) return "";
    return scene.devices[index].deviceId;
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
    if (m_currentUser.currentSceneIndex < 0 || m_currentUser.currentSceneIndex >= home.scenes.size()) return "";
    return home.scenes[m_currentUser.currentSceneIndex].sceneId;
}

void MqttManager::addDevice(QString alias, QString type, QString location, QString deviceId) {
    if (m_currentUser.homes.isEmpty()) return;
    if (m_currentUser.currentHomeIndex < 0 || m_currentUser.currentHomeIndex >= m_currentUser.homes.size()) return;

    auto &home = m_currentUser.homes[m_currentUser.currentHomeIndex];
    if (home.scenes.isEmpty()) return;
    if (m_currentUser.currentSceneIndex < 0 || m_currentUser.currentSceneIndex >= home.scenes.size()) return;

    int sIdx = m_currentUser.currentSceneIndex;
    QString homeId = home.homeId;
    QString sceneId = home.scenes[sIdx].sceneId;

    if (deviceId.isEmpty()) {
        int rand = QRandomGenerator::global()->bounded(1000, 10000);
        QString typeLower = type.toLower();
        QString locationAlias = home.scenes[sIdx].alias;
        deviceId = QString("%1_%2_%3").arg(sceneId, typeLower).arg(rand);
    }

    // 构建默认 setting
    QJsonObject setting;
    setting["power"] = 0;

    if (type == "AC") {
        setting["temp"] = 26;
        setting["mode"] = 0;
        setting["fan"] = 0;
    } else if (type == "Light") {
        setting["brightness"] = 0;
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
    }

    QJsonDocument doc(setting);
    QString settingJson = doc.toJson(QJsonDocument::Compact);

    QSqlQuery query(m_db);
    query.prepare("INSERT INTO devices (deviceId, sceneId, homeId, alias, type, location, setting) VALUES (?, ?, ?, ?, ?, ?, ?)");
    query.bindValue(0, deviceId);
    query.bindValue(1, sceneId);
    query.bindValue(2, homeId);
    query.bindValue(3, alias);
    query.bindValue(4, type);
    query.bindValue(5, location);
    query.bindValue(6, settingJson);

    if (query.exec()) {
        DeviceInfo newDev;
        newDev.deviceId = deviceId;
        newDev.alias = alias;
        newDev.type = type;
        newDev.location = location;
        newDev.homeId = homeId;
        newDev.sceneId = sceneId;
        newDev.settings = setting.toVariantMap();

        home.scenes[sIdx].devices.append(newDev);

        // 发布 MQTT 通知设备上线 - 格式: userId/homeAlias/sceneAlias/deviceId/init
        QString topic = QString("%1/%2/%3/init").arg(m_currentUser.userId, home.alias, home.scenes[sIdx].alias);
        m_client->publish(topic, "{\"status\":\"online\"}");

        int newIndex = home.scenes[sIdx].devices.size() - 1;
        emit deviceAdded(newIndex);
        emit deviceListChanged();
        qDebug() << "设备添加成功:" << alias << "类型:" << type << "ID:" << deviceId;
    } else {
        qDebug() << "设备添加失败:" << query.lastError().text();
    }
}

void MqttManager::deleteDevice(int index) {
    if (m_currentUser.homes.isEmpty()) return;
    int hIdx = m_currentUser.currentHomeIndex;
    int sIdx = m_currentUser.currentSceneIndex;
    if (hIdx < 0 || hIdx >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty() || sIdx < 0 || sIdx >= home.scenes.size()) return;
    if (index < 0 || index >= home.scenes[sIdx].devices.size()) return;

    DeviceInfo &dev = home.scenes[sIdx].devices[index];
    QString deviceId = dev.deviceId;

    // 发布 MQTT 通知设备离线 - 格式: userId/homeAlias/sceneAlias/deviceId/offline
    QString topic = QString("%1/%2/%3/offline").arg(m_currentUser.userId, home.alias, home.scenes[sIdx].alias);
    m_client->publish(topic, "{\"status\":\"offline\"}");

    QSqlQuery query(m_db);
    query.prepare("DELETE FROM devices WHERE deviceId = ?");
    query.bindValue(0, deviceId);

    if (query.exec()) {
        home.scenes[sIdx].devices.removeAt(index);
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
    int sIdx = m_currentUser.currentSceneIndex;
    if (hIdx < 0 || hIdx >= m_currentUser.homes.size()) return;
    auto &home = m_currentUser.homes[hIdx];
    if (home.scenes.isEmpty() || sIdx < 0 || sIdx >= home.scenes.size()) return;
    if (index < 0 || index >= home.scenes[sIdx].devices.size()) return;

    DeviceInfo &dev = home.scenes[sIdx].devices[index];
    QString deviceId = dev.deviceId;

    dev.alias = newAlias;
    dev.location = newLocation;

    QSqlQuery query(m_db);
    query.prepare("UPDATE devices SET alias = ?, location = ? WHERE deviceId = ?");
    query.bindValue(0, newAlias);
    query.bindValue(1, newLocation);
    query.bindValue(2, deviceId);

    if (query.exec()) {
        // 发布 MQTT 通知设备信息更新 - 格式: userId/homeAlias/sceneAlias/deviceId/update
        QString topic = QString("%1/%2/%3/update").arg(m_currentUser.userId, home.alias, home.scenes[sIdx].alias, deviceId);
        QJsonObject obj;
        obj["alias"] = newAlias;
        obj["location"] = newLocation;
        m_client->publish(topic, QJsonDocument(obj).toJson(QJsonDocument::Compact));

        emit deviceUpdated();
        emit deviceListChanged();
        qDebug() << "设备更新成功:" << deviceId << "新名称:" << newAlias << "新位置:" << newLocation;
    } else {
        qDebug() << "设备更新失败:" << query.lastError().text();
    }
}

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
