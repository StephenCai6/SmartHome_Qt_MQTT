#ifndef MQTTMANAGER_H
#define MQTTMANAGER_H

#include <QObject>
#include <QList>
#include <QMap>
#include <QVariant>
#include "qmqttclient.h"
#include "GlobalDef.h"
#include <QSqlDatabase>
#include <QTimer>
#include <QTime>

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
    // 当前登录的用户名：用于主页顶部的“欢迎回来，XXX”
    Q_PROPERTY(QString currentUserName READ currentUserName NOTIFY currentUserNameChanged)
    // 当前选中的场景索引：改变此值会触发“按需加载”逻辑
    Q_PROPERTY(int currentSceneIndex READ currentSceneIndex WRITE setCurrentSceneIndex NOTIFY currentSceneChanged)
    // 当前场景的显示名称：如“我的家”、“办公室”
    Q_PROPERTY(QString currentSceneName READ currentSceneName NOTIFY currentSceneChanged)
    // 当前场景下的设备总数：GridView 根据此值生成对应数量的卡片
    Q_PROPERTY(int deviceCount READ deviceCount NOTIFY deviceListChanged)
    // ComboBox 直接绑定
    Q_PROPERTY(QStringList sceneNames READ sceneNames NOTIFY currentUserNameChanged)

public:
    explicit MqttManager(QObject *parent = nullptr);

    // --- 基础连接控制 ---
    Q_INVOKABLE void connectToHost();
    Q_INVOKABLE void login(QString userId, QString password);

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
    Q_INVOKABLE QStringList sceneNames() const;     // 获取场景名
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
    Q_INVOKABLE double getDeviceEnergy(int index);     // 获取累计电量 (kWh)

    Q_INVOKABLE int getIndexByAlias(const QString &alias);
    // Q_INVOKABLE QString getDeviceType(int index);

    // --- 属性读取函数 ---
    bool isConnected() const;
    QString currentUserName() const { return m_currentUser.userName; }
    int currentSceneIndex() const { return m_currentUser.currentSceneIndex; }
    int deviceCount() const;
    QString currentSceneName() const;

    ~MqttManager();

public slots:
    /**
     * @brief 切换场景槽函数
     * 执行流程：修改索引 -> 检查并从“数据库”加载设备 -> 更新 MQTT 订阅 -> 刷新 UI
     */
    void setCurrentSceneIndex(int index);

signals:
    void isConnectedChanged();
    void currentUserNameChanged();
    void currentSceneChanged();     // 场景（家/办公室）切换时触发
    void deviceListChanged();       // 设备列表刷新时触发（如切场景或增减设备）
    void loginFailed();             // 账号或密码错误通知
    /**
     * @brief 设备状态变更信号
     * 当收到 MQTT 推送的消息（status）时，通知 QML 对应的卡片更新状态
     */
    void deviceDataChanged(int deviceIndex, QString property, QVariant value);

private slots:
    void onConnected();             // 连接成功后的初始化订阅
    void onMessageReceived(const QByteArray &message, const QMqttTopicName &topic);  //消息分发中心

    void processGlobalEnergy();  // 每秒执行一次的计算逻辑
    void saveAllDevicesToDb();   // 定时将内存数据同步到数据库

private:
    QMqttClient *m_client;
    QSqlDatabase m_db;
    UserInfo m_currentUser;                  // 当前登录用户实像（包含其名下的场景目录和已加载的设备）
    QList<UserInfo> m_userTable;             // 模拟“用户表”：存账号、密码及关联的场景清单
    QMap<QString, QList<DeviceInfo>> m_dbDevices; // 模拟“设备详情表”：Key 为 sceneId，Value 为该场景下的所有设备

    QString m_currentSubscription;           // 记录当前正在订阅的 Topic 路径（如 "1001/home/#"），切换时用于退订旧路径
    QTimer *m_energyTimer;                   // 用于电量累加的定时器
    QDate m_lastDate;                        // 记录上次执行计算的日期
    QSet<QPair<int, int>> m_activePlugs;     // 使用 QSet 可以防止重复注册

    // --- 内部逻辑函数 ---
    void initMockDatabase();                 // 启动时初始化模拟数据（相当于 DB 的数据持久化）
    void loadDevicesForCurrentScene();       // 【核心】懒加载逻辑：只在需要时才去 m_dbDevices 查数据
    void updateMqttSubscription();           // 【核心】动态 Topic 管理：确保只接收当前看得到的场景消息
    void updateActiveList();                 // 根据当前状态刷新注册表
};

#endif // MQTTMANAGER_H
