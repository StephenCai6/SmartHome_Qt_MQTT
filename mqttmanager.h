#ifndef MQTTMANAGER_H
#define MQTTMANAGER_H

#include <QObject>
#include <QList>
#include <QMap>
#include <QVariant>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include "qmqttclient.h"
#include "GlobalDef.h"
#include <QSqlDatabase>
#include <QTimer>
#include <QTime>
#include <QDateTime>
#include <QHash>
#include <QSet>

/**
 * @brief MqttManager 类：系统的“神经中枢”
 * 负责：用户登录、多场景管理、按需加载设备、MQTT 消息路由与 Topic 自动合成
 */
class MqttManager : public QObject
{
Q_OBJECT
    // --- QML 交互属性 ---
    // MQTT 连接状态：用于界面显示信号强度图标或掉线提示
    Q_PROPERTY(bool isConnected READ isConnected NOTIFY isConnectedChanged)
    // 当前登录的用户名：用于主页顶部的"欢迎回来，XXX"
    Q_PROPERTY(QString currentUserName READ currentUserName NOTIFY currentUserNameChanged)
    // 当前选中的大场景索引
    Q_PROPERTY(int currentHomeIndex READ currentHomeIndex WRITE setCurrentHomeIndex NOTIFY currentHomeChanged)
    // 当前选中的小场景索引
    Q_PROPERTY(int currentSceneIndex READ currentSceneIndex WRITE setCurrentSceneIndex NOTIFY currentSceneChanged)
    // 当前大场景名称
    Q_PROPERTY(QString currentHomeName READ currentHomeName NOTIFY currentHomeChanged)
    // 当前小场景名称
    Q_PROPERTY(QString currentSceneName READ currentSceneName NOTIFY currentSceneChanged)
    // 当前场景下的设备总数：GridView 根据此值生成对应数量的卡片
    Q_PROPERTY(int deviceCount READ deviceCount NOTIFY deviceListChanged)
    Q_PROPERTY(double todayTotalEnergy READ getTodayTotalEnergy NOTIFY todayEnergyChanged)
    // ComboBox 直接绑定
    Q_PROPERTY(QStringList homeNames READ homeNames NOTIFY currentUserNameChanged)
    Q_PROPERTY(QStringList sceneNames READ sceneNames NOTIFY currentSceneChanged)
    Q_PROPERTY(bool realtimeModeOn READ realtimeModeOn WRITE setRealtimeMode NOTIFY realtimeModeChanged)
    Q_PROPERTY(QString currentUserId READ currentUserId NOTIFY currentUserNameChanged)
    Q_PROPERTY(bool loggedIn READ loggedIn NOTIFY loggedInChanged)

public:
    explicit MqttManager(QObject *parent = nullptr);

    // --- 基础连接控制 ---
    Q_INVOKABLE void connectToHost();
    Q_INVOKABLE void login(QString userId, QString password);
    Q_INVOKABLE void registerUser(QString userName, QString userId, QString password);
    Q_INVOKABLE QVariantMap getLoginConfig() const;
    Q_INVOKABLE void saveLoginConfig(QString userId, QString password, bool remember, bool autoLogin);
    Q_INVOKABLE void clearLoginConfig();
    Q_INVOKABLE void logout();
    Q_INVOKABLE bool deleteCurrentAccount();

    // --- 大场景管理 ---
    Q_INVOKABLE void addHome(QString homeName, QString alias);
    Q_INVOKABLE void addHomeWithCity(QString homeName, QString alias, QString city);
    Q_INVOKABLE void loadHomes();
    Q_INVOKABLE int getHomeCount() const;
    Q_INVOKABLE QString getHomeNameByIndex(int index) const;
    Q_INVOKABLE QString getHomeLocationByIndex(int index) const;
    Q_INVOKABLE int getHomeSceneCountByIndex(int index) const;
    Q_INVOKABLE int getHomeDeviceCountByIndex(int index) const;
    Q_INVOKABLE double getHomeTodayEnergyByIndex(int index) const;
    Q_INVOKABLE QString getHomeRecordDateByIndex(int index) const;
    Q_INVOKABLE void updateHomeName(int homeIndex, QString newHomeName);
    Q_INVOKABLE void deleteHome(int homeIndex);
    Q_INVOKABLE QString getHomeCity() const;
    Q_INVOKABLE QString getHomeCityForApi() const;
    Q_INVOKABLE void setHomeLocation(QString province, QString city, QString district);
    Q_INVOKABLE void addHomeWithLocation(QString homeName, QString alias, QString province, QString city, QString district);
    Q_INVOKABLE void updateHomeProfile(int homeIndex, QString newHomeName, QString province, QString city, QString district);

    // --- 天气数据 ---
    Q_PROPERTY(int weatherTemp READ weatherTemp NOTIFY weatherDataChanged)
    Q_PROPERTY(QString weatherStatus READ weatherStatus NOTIFY weatherDataChanged)
    Q_PROPERTY(QString weatherIcon READ weatherIcon NOTIFY weatherDataChanged)
    Q_PROPERTY(QString weatherDistrict READ weatherDistrict NOTIFY weatherDataChanged)
    Q_INVOKABLE void updateWeather();

    // getters
    int weatherTemp() const;
    QString weatherStatus() const;
    QString weatherIcon() const;
    QString weatherDistrict() const;

    // --- 小场景管理 ---
    Q_INVOKABLE void addScene(QString sceneName, QString alias);
    Q_INVOKABLE void loadScenes();
    Q_INVOKABLE int getSceneCount() const;
    Q_INVOKABLE QString getSceneNameByIndex(int index) const;
    Q_INVOKABLE int getSceneDeviceCountByIndex(int index) const;
    Q_INVOKABLE double getSceneTodayEnergyByIndex(int index) const;
    Q_INVOKABLE double getSceneTodayEnergy(int homeIndex, int sceneIndex) const;
    Q_INVOKABLE QString getSceneRecordDateByIndex(int index) const;
    Q_INVOKABLE void updateSceneName(int sceneIndex, QString newSceneName);
    Q_INVOKABLE void deleteScene(int sceneIndex);

    // --- 设备控制指令 (核心逻辑：自动合成 Topic) ---
    /**
     * @brief 发送通用控制指令
     * @param deviceIndex: 当前场景下的设备索引 (0, 1, 2...)
     * @param action: 执行的操作，如 "power", "temp"
     * @param value: 设定的值
     */
    Q_INVOKABLE void sendDeviceControl(int deviceIndex, QString action, QVariant value);

    // 空调复合指令：一次性发送开关、温度、模式、风速
    Q_INVOKABLE void setAirConditioner(int index, int power, int temp, QString mode, QString fan);

    // 窗帘百分比控制
    Q_INVOKABLE void setCurtain(int index, int pos);

    //停止窗帘当前动作
    Q_INVOKABLE void stopCurtain(int index);

    // --- 数据提取接口 (供 QML 初始化卡片使用) ---
    // 大场景
    Q_INVOKABLE QStringList homeNames() const;
    Q_INVOKABLE QString getHomeIdByIndex(int index) const;
    Q_INVOKABLE QString getHomeAliasByIndex(int index) const;

    // 小场景
    Q_INVOKABLE QStringList sceneNames() const;
    Q_INVOKABLE QStringList sceneNamesForHome(int homeIndex) const;
    Q_INVOKABLE QString getDeviceType(int index);    // 获取设备类型：AC, Light, Plug
    Q_INVOKABLE QString getDeviceAlias(int index);   // 获取别名：卧室空调
    Q_INVOKABLE QString getDeviceLocation(int index);// 获取位置：bedroom
    Q_INVOKABLE int getDevicePower(int index);     // 获取开关状态
    Q_INVOKABLE int getDeviceTemp(int index);      // 获取空调温度
    Q_INVOKABLE int getDeviceMode(int index); // 获取模式
    Q_INVOKABLE int getDevicePos(int index);       // 获取窗帘位置
    Q_INVOKABLE int getDeviceBrightness(int index);// 获取亮度
    Q_INVOKABLE int getDeviceFan(int index);   // 获取风速
    Q_INVOKABLE double getDevicePowerVal(int index);   // 获取实时功率 (W)
    Q_INVOKABLE double getDeviceRunTime(int index);      // 获取今日运行时间 (秒)
    Q_INVOKABLE int getDeviceTimerRemaining(int index); // 获取定时剩余时间 (秒)
    Q_INVOKABLE double getDeviceTemperature(int index); // 获取温度(传感器)
    Q_INVOKABLE double getDeviceHumidity(int index);    // 获取湿度(传感器)
    Q_INVOKABLE int getDeviceChannel(int index);        // 获取电视频道
    Q_INVOKABLE int getDeviceVolume(int index);         // 获取电视音量
    Q_INVOKABLE int getDeviceLocked(int index);         // 获取门锁状态
    Q_INVOKABLE double getTodayTotalEnergy() const;           // 获取今日总用电量
    Q_INVOKABLE QVariantList getEnergyHistory(int days, int scope, int homeIndex = -1, int sceneIndex = -1);
    Q_INVOKABLE double getEnergyHistorySum(int days, int scope, int homeIndex = -1, int sceneIndex = -1);
    Q_INVOKABLE int getRunningDeviceCount();         // 获取运行中设备数量
    Q_INVOKABLE int getDeviceOnline(int index);       // 获取设备在线状态
    Q_INVOKABLE double getCurrentSceneEnergy();         // 获取当前场景用电量
    Q_INVOKABLE void setDeviceTimer(int index, int minutes); // 设置定时 (分钟)
    Q_INVOKABLE void cancelDeviceTimer(int index);      // 取消定时

    // --- 设备增删改查 ---
    Q_INVOKABLE void addDevice(QString alias, QString type, QString location, QString deviceId = "");
    Q_INVOKABLE QString addDeviceToScene(int sceneIndex, QString alias, QString type, QString location, QString deviceId = "");
    Q_INVOKABLE void moveDevice(QString deviceId, int targetHomeIndex, int targetSceneIndex, QString newAlias);
    Q_INVOKABLE int getDeviceSceneIndexInCurrentHome(QString deviceId) const;
    Q_INVOKABLE void deleteDevice(int index);
    Q_INVOKABLE void updateDevice(int index, QString newAlias, QString newLocation);
    Q_INVOKABLE QString getDeviceIdByIndex(int index);
    Q_INVOKABLE QString getSceneIdByIndex(int index) const;
    Q_INVOKABLE QString getSceneAliasByIndex(int index) const;
    Q_INVOKABLE QString getHomeIdByIndexCurrent() const;
    Q_INVOKABLE QString getSceneIdByIndexCurrent() const;
    Q_INVOKABLE QString getCurrentSceneAlias() const;
    Q_INVOKABLE QString getCurrentSceneId() const;
    Q_INVOKABLE QStringList getAllDeviceTypes() const;
    Q_INVOKABLE QStringList getAllDeviceTypeNames() const;

    Q_INVOKABLE int getIndexByAlias(const QString &alias);
    // Q_INVOKABLE QString getDeviceType(int index);

    // --- 属性读取函数 ---
    bool isConnected() const;
    QString currentUserName() const { return m_currentUser.userName; }
    QString currentUserId() const { return m_currentUser.userId; }
    int currentHomeIndex() const { return m_currentUser.currentHomeIndex; }
    int currentSceneIndex() const { return m_currentUser.currentSceneIndex; }
    int deviceCount() const;
    QString currentHomeName() const;
    QString currentSceneName() const;
    bool realtimeModeOn() const { return m_realtimeMode; }
    bool loggedIn() const { return m_loggedIn; }

    // --- 设置管理 ---
    Q_INVOKABLE void setRealtimeMode(bool enabled);
    Q_INVOKABLE void toggleRealtimeMode();
    Q_INVOKABLE void updateCurrentUserName(QString newName);

    ~MqttManager();

public slots:
    void setCurrentHomeIndex(int index);
    void setCurrentSceneIndex(int index);

    // 天气响应
    void onWeatherReplied();

signals:
    void isConnectedChanged();
    void currentUserNameChanged();
    void currentHomeChanged();       // 大场景切换时触发
    void currentSceneChanged();     // 小场景切换时触发
    void deviceListChanged();       // 设备列表刷新时触发（如切场景或增减设备）
    void loggedInChanged();
    void loginSucceeded();
    void loginFailed();             // 账号或密码错误通知
    void registerSucceeded();
    void registerFailed(QString reason);
    void authNotice(QString message);
    void homeCreated(bool firstHome);
    void todayEnergyChanged();      // 今日总用电量变化
    void deviceAdded(int index);    // 设备添加成功
    void devicePairingStarted(QString deviceId, QString alias, QString type, QString sceneName);
    void devicePairingFinished(QString deviceId, bool ok, QString message);
    void deviceDeleted();           // 设备删除成功
    void deviceUpdated();           // 设备更新成功
    void weatherDataChanged();      // 天气数据更新
    void realtimeModeChanged();
    /**
     * @brief 设备状态变更信号
     * 当收到 MQTT 推送的消息（status）时，通知 QML 对应的卡片更新状态
     */
    void deviceDataChanged(int deviceIndex, QString property, QVariant value);
    void deviceAttributeChanged(int index, QString attr, QVariant value);

private slots:
    void onConnected();             // 连接成功后的初始化订阅
    void onMessageReceived(const QByteArray &message, const QMqttTopicName &topic);  //消息分发中心

    void processGlobalEnergy();  // 每秒执行一次的计算逻辑
    void saveAllDevicesToDb();   // 定时将内存数据同步到数据库
    void saveScenesEnergyToDb(); // 定时保存场景能耗到数据库

private:
    QMqttClient *m_client;
    QSqlDatabase m_db;
    QSet<QString> m_pendingPairingDeviceIds;
    struct PendingDevice {
        int homeIndex = -1;
        int sceneIndex = -1;
        QString homeId;
        QString homeAlias;
        QString sceneId;
        QString sceneAlias;
        QString sceneName;
        QString alias;
        QString type;
        QString location;
        QVariantMap setting;
    };
    QHash<QString, PendingDevice> m_pendingDevices;
    UserInfo m_currentUser;
    QList<UserInfo> m_userTable;
    QMap<QString, QList<DeviceInfo>> m_dbDevices;

    QString m_currentSubscription;
    QSet<QPair<int, int>> m_activePlugs;
    QTimer *m_energyTimer;
    QDate m_lastDate;
    double m_todayTotalEnergy;  // 今日总用电量 (kWh)
    bool m_realtimeMode = true;
    bool m_loggedIn = false;

    // 天气数据
    int m_weatherTemp = 0;
    QString m_weatherStatus = "加载中...";
    QString m_weatherIcon = "cloudy";
    QString m_weatherDistrict;
    QNetworkAccessManager *m_networkManager;

    void initMockDatabase();
    void loadDevicesForCurrentScene();
    void loadAllDevicesForCurrentHome();
    void updateMqttSubscription();
    void updateActiveList();
    void saveDeviceToDb(const DeviceInfo &dev);
    void loadSettings();
    void saveSettings();
    void ensureEnergyDailyTable();
    void persistDailyTotals(const QString &date);
    void pruneEnergyDaily(const QDate &today);
    void rolloverEnergyIfNeeded();
    void saveHomesEnergyToDb();
    void seedEnergyDailyIfEmpty();
    QString loginConfigPath() const;
    void setLoggedIn(bool loggedIn);
    void cleanupExpiredPendingDeletions();
    bool deleteAccountData(const QString &userId);
};

#endif // MQTTMANAGER_H
