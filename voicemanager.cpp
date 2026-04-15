#include "voicemanager.h"
#include "mqttmanager.h"
#include <QDebug>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QMessageAuthenticationCode>
#include <QLocale>
#include <QDateTime>
#include <QNetworkRequest>
#include <QUrlQuery>
#include <QTimer>

VoiceManager::VoiceManager(MqttManager *mqtt, QObject *parent)
    : QObject(parent), mqttManager(mqtt), m_audioDevice(nullptr)  {
    m_webSocket = new QWebSocket();

    m_silenceTimer = new QTimer(this);
    connect(m_silenceTimer, &QTimer::timeout, this, &VoiceManager::stopRecognition);

    // 连接 WebSocket 相关信号
    connect(m_webSocket, &QWebSocket::connected, this, &VoiceManager::onConnected);
    connect(m_webSocket, &QWebSocket::textMessageReceived, this, &VoiceManager::onTextMessageReceived);
    connect(m_webSocket, QOverload<QAbstractSocket::SocketError>::of(&QWebSocket::errorOccurred),
            this, &VoiceManager::onError);

    // 1. 音频格式配置 (讯飞要求：16k, 16bit, 单声道)
    QAudioFormat format;
    format.setSampleRate(16000);
    format.setChannelCount(1);
    format.setSampleFormat(QAudioFormat::Int16);

    // 2. 初始化录音设备
    m_audioSource = new QAudioSource(format, this);
}

void VoiceManager::startRecognition() {
    if (m_webSocket->state() == QAbstractSocket::ConnectedState) return;

    // 构造鉴权请求
    QNetworkRequest request(QUrl("wss://iat-api.xfyun.cn/v2/iat"));
    request.setRawHeader("Host", "iat-api.xfyun.cn");
    request.setRawHeader("Date", generateDate().toUtf8());
    request.setRawHeader("Authorization", generateAuthorization());

    m_webSocket->open(request);
    emit statusChanged("正在连接...");

    // 增加 10 秒强制超时保护，防止程序卡在录音状态
    QTimer::singleShot(10000, this, &VoiceManager::stopRecognition);
}

void VoiceManager::stopRecognition() {
    // if (m_audioSource) m_audioSource->stop();
    // if (m_webSocket) m_webSocket->close();
    // m_audioDevice = nullptr;
    // emit statusChanged("已停止");

    if (m_audioSource) m_audioSource->stop();
    if (m_webSocket) m_webSocket->close();
    m_audioDevice = nullptr;

    // 停止时强制重置唤醒状态
    m_isAwake = false;
    emit awakeChanged();

    emit statusChanged("已停止");
}

void VoiceManager::onConnected() {
    qDebug() << "连接成功，开始录音...";
    emit statusChanged("请说话...");

    // 发送第一帧（配置帧）
    QJsonObject frame;
    QJsonObject common; common.insert("app_id", "17550210");

    QJsonObject business;
    business.insert("language", "zh_cn");
    business.insert("domain", "iat");
    business.insert("accent", "mandarin");
    business.insert("vinfo", 1);
    // 【优化】增加静音检测时间到 2 秒，防止话没说完就断开
    business.insert("vad_eos", 2000);

    QJsonObject data;
    data.insert("status", 0); // 0 代表第一帧
    data.insert("format", "audio/L16;rate=16000");
    data.insert("encoding", "raw");
    data.insert("audio", "");

    frame.insert("common", common);
    frame.insert("business", business);
    frame.insert("data", data);
    m_webSocket->sendTextMessage(QJsonDocument(frame).toJson(QJsonDocument::Compact));

    // 启动麦克风采集
    m_audioDevice = m_audioSource->start();
    if (m_audioDevice) {
        // 【修复】使用成员函数指针以支持 UniqueConnection
        connect(m_audioDevice, &QIODevice::readyRead, this, &VoiceManager::handleAudioData, Qt::UniqueConnection);
    }
}

void VoiceManager::handleAudioData() {
    if (!m_audioDevice) return;
    QByteArray audioData = m_audioDevice->readAll();
    if(audioData.isEmpty()) return;

    // 【优化】软件增益：将音量放大约 2 倍，解决收音精准度问题
    short *samples = reinterpret_cast<short*>(audioData.data());
    int sampleCount = audioData.size() / sizeof(short);
    for (int i = 0; i < sampleCount; ++i) {
        int val = samples[i] * 2;
        samples[i] = static_cast<short>(qBound(-32768, val, 32767)); // 防止溢出
    }

    // 发送音频帧（status 为 1）
    QJsonObject subFrame;
    QJsonObject subData;
    subData.insert("status", 1);
    subData.insert("format", "audio/L16;rate=16000");
    subData.insert("encoding", "raw");
    subData.insert("audio", QString(audioData.toBase64()));

    subFrame.insert("data", subData);
    m_webSocket->sendTextMessage(QJsonDocument(subFrame).toJson(QJsonDocument::Compact));
}

void VoiceManager::onTextMessageReceived(const QString &message) {
    qDebug() << "讯飞返回原始消息：" << message;

    // --- 1. JSON 基础解析 (获取 resultText) ---
    QJsonDocument doc = QJsonDocument::fromJson(message.toUtf8());
    QJsonObject root = doc.object();
    QString resultText = "";
    QJsonObject data = root.value("data").toObject();
    QJsonArray ws = data.value("result").toObject().value("ws").toArray();
    for (int i = 0; i < ws.size(); ++i) {
        QJsonArray cw = ws[i].toObject().value("cw").toArray();
        for (int j = 0; j < cw.size(); ++j) resultText += cw[j].toObject().value("w").toString();
    }

    if (resultText.isEmpty()) return;
    qDebug() << "【语音助手】识别到：" << resultText;

    if (!m_isAwake) {
        // 增加谐音容错：小菜、小才、小白（有时候收音不清会跳这个）
        if (resultText.contains("小菜") || resultText.contains("小才") || resultText.contains("小蔡")) {
            m_isAwake = true;
            emit awakeChanged();
            emit wakeUpTriggered();
            emit statusChanged("在呢！"); // 换个更亲切的回复

            // 把唤醒词删掉，防止干扰后续“空调”、“灯”的匹配
            resultText.remove("小菜").remove("小才").remove("小蔡");

            // 7秒自动休眠
            QTimer::singleShot(7000, this, [this](){
                if(m_isAwake) {
                    m_isAwake = false;
                    emit awakeChanged();
                    emit statusChanged("离线");
                }
            });

            // 如果删掉唤醒词后剩下的内容为空，说明用户只喊了名字，不往下走指令解析
            if (resultText.trimmed().isEmpty()) return;

        } else {
            return; // 没喊“小菜”就不理会
        }
    }

    // --- 2. 初始化指令变量 ---
    int targetIndex = -1;
    QString prop = "";
    QString val = "";

    // --- 3. 特权模式 ---
    if (resultText.contains("666")) {
        // 动态寻找“客厅大灯”当前的索引，而不是写死 0
        int xIdx = mqttManager->getIndexByAlias("客厅大灯");

        if (xIdx != -1) {
            qDebug() << "【特权触发】找到客厅大灯索引：" << xIdx << " -> 设置亮度 100%";
            targetIndex = xIdx;
            // prop = "brightness";
            val = "100";

            // 如果你担心灯没开看不到效果，可以在这里直接让 mqtt 控制器开灯（不通过信号，更稳）
            mqttManager->sendDeviceControl(targetIndex, "power", 1);
        } else {
            qDebug() << "【特权失败】数据库里没找到名为‘客厅大灯’的设备";
            return;
        }
    }
    // --- 4. 【通用逻辑】动态设备匹配 ---
    else {
        // A. 动态寻找设备索引 (通过遍历 myMqtt 里的别名)
        // 这里的 myMqtt 指针需要你在初始化 VoiceManager 时传入
        for (int i = 0; i < mqttManager->deviceCount(); i++) {
            QString dbAlias = mqttManager->getDeviceAlias(i);
            if (resultText.contains(dbAlias)) {
                targetIndex = i;
                qDebug() << "【设备匹配】命中：" << dbAlias << "索引：" << i;
                break;
            }
        }

        if (targetIndex != -1) {
            // B. 根据设备类型锁定解析范围
            // QString type = mqttManager->getDeviceType(targetIndex);

            static QRegularExpression numRe("(\\d+)");
            QString numStr = numRe.match(resultText).captured(1);
            bool hasNum = !numStr.isEmpty();
            int valFromText = hasNum ? numStr.toInt() : -1;

            // 2. 语义归一化：处理步长和特殊词
            int step = 1;
            if (resultText.contains("一")) step = 1;
            else if (resultText.contains("两") || resultText.contains("二")) step = 2;
            else if (resultText.contains("三")) step = 3;
            else if (hasNum) step = valFromText;

            // 3. 寻找设备
            int targetIndex = mqttManager->getIndexByAlias(resultText);
            if (targetIndex == -1) return;

            QString type = mqttManager->getDeviceType(targetIndex);
            QString prop = "";
            QString val = "";

            // ===================== A. 灯 (light) =====================
            if (type == "light") {
                if (resultText.contains("开")) { prop = "power"; val = "1"; }
                else if (resultText.contains("关")) { prop = "power"; val = "0"; }
                else if (resultText.contains("亮") || resultText.contains("暗") || resultText.contains("一半") || (hasNum && resultText.contains("%"))) {
                    prop = "brightness";
                    if (resultText.contains("一半") || numStr == "50") val = "50";
                    else if (hasNum && !resultText.contains("亮") && !resultText.contains("暗")) {
                        val = QString::number(qBound(0, valFromText, 100));
                    } else {
                        int cur = mqttManager->getDeviceBrightness(targetIndex);
                        int offset = resultText.contains("暗") ? -20 * step : 20 * step;
                        val = QString::number(qBound(0, cur + offset, 100));
                    }
                }
                else if (resultText.contains("模式") || resultText.contains("档")) {
                    prop = "mode";
                    int cur = mqttManager->getDeviceMode(targetIndex);
                    if (resultText.contains("上一")) val = QString::number((cur - 1 + 3) % 3);
                    else val = QString::number((cur + 1) % 3);
                }
            }

            // ===================== B. 空调 (ac) =====================
            else if (type == "ac") {
                if (resultText.contains("开")) { prop = "power"; val = "1"; }
                else if (resultText.contains("关")) { prop = "power"; val = "0"; }
                // 温度：支持“26度”或“调高一度”
                else if (resultText.contains("度") || resultText.contains("高") || resultText.contains("低") || resultText.contains("升") || resultText.contains("降")) {
                    prop = "temp";
                    if (hasNum && !resultText.contains("高") && !resultText.contains("低") && !resultText.contains("升") && !resultText.contains("降")) {
                        val = QString::number(qBound(16, valFromText, 30));
                    } else {
                        int cur = mqttManager->getDeviceTemp(targetIndex);
                        int offset = (resultText.contains("高") || resultText.contains("升")) ? step : -step;
                        val = QString::number(qBound(16, cur + offset, 30));
                    }
                }
                // 风速：支持“大风”、“加一档”、“2档”
                else if (resultText.contains("风") || (resultText.contains("档") && !resultText.contains("模式"))) {
                    prop = "fan";
                    int cur = mqttManager->getDeviceFan(targetIndex);
                    if (hasNum && !resultText.contains("加") && !resultText.contains("减")) {
                        val = QString::number(qBound(0, valFromText, 3));
                    } else {
                        int offset = (resultText.contains("加") || resultText.contains("大") || resultText.contains("高")) ? step : -step;
                        val = QString::number(qBound(0, cur + offset, 3));
                    }
                }
                else if (resultText.contains("模式")) {
                    prop = "mode";
                    int cur = mqttManager->getDeviceMode(targetIndex);
                    val = QString::number((cur + 1) % 4);
                }
            }

            // ===================== C. 窗帘 (curtain) =====================
            else if (type == "curtain") {
                prop = "position";
                int cur = mqttManager->getDevicePos(targetIndex);
                if (resultText.contains("一半") || numStr == "50") val = "50";
                else if (resultText.contains("开") && !resultText.contains("关")) {
                    int change = (resultText.contains("全")) ? 100 : (25 * step);
                    val = resultText.contains("全") ? "100" : QString::number(qMin(100, cur + change));
                } else if (resultText.contains("关")) {
                    int change = (resultText.contains("全")) ? 100 : (25 * step);
                    val = resultText.contains("全") ? "0" : QString::number(qMax(0, cur - change));
                } else if (hasNum) {
                    val = QString::number(qBound(0, valFromText, 100));
                }
            }

            // ===================== D. 插座 (plug) =====================
            else if (type == "plug") {
                if (resultText.contains("开")) { prop = "power"; val = "1"; }
                else if (resultText.contains("关")) { prop = "power"; val = "0"; }
            }

            // 4. 指令合成下发
            if (!prop.isEmpty() && !val.isEmpty()) {
                emit textRecognized(QString("%1|%2|%3").arg(targetIndex).arg(prop).arg(val));
            }
        }
    }

    // --- 5. 最终发射 ---
    if (targetIndex != -1 && !prop.isEmpty()) {
        QString finalCmd = QString("%1|%2|%3").arg(targetIndex).arg(prop).arg(val);
        qDebug() << "【指令合成】" << finalCmd;
        emit textRecognized(finalCmd);
    }

    if (data.value("status").toInt() == 2) stopRecognition();
}

void VoiceManager::onError(QAbstractSocket::SocketError error) {
    qDebug() << "WebSocket 错误:" << error << m_webSocket->errorString();
    emit statusChanged("连接错误");
    stopRecognition();
}

QString VoiceManager::generateDate() {
    return QLocale(QLocale::English).toString(
        QDateTime::currentDateTimeUtc(),
        "ddd, dd MMM yyyy HH:mm:ss 'GMT'"
        );
}

QByteArray VoiceManager::generateAuthorization() {
    QString apiKey = "76a179c9d6d07780e87d78c25c839c32";
    QString apiSecret = "NjA3Y2Q0MDhlODllMTBmOWQ4ZjdlOTYw";
    QString host = "iat-api.xfyun.cn";
    QString date = generateDate();
    QString requestLine = "GET /v2/iat HTTP/1.1";

    QString signatureOrigin = QString("host: %1\ndate: %2\n%3").arg(host, date, requestLine);
    QByteArray hmac = QMessageAuthenticationCode::hash(
        signatureOrigin.toUtf8(),
        apiSecret.toUtf8(),
        QCryptographicHash::Sha256
        );
    QString signature = hmac.toBase64();

    return QString("api_key=\"%1\", algorithm=\"hmac-sha256\", headers=\"host date request-line\", signature=\"%2\"")
        .arg(apiKey, signature).toUtf8();
}
