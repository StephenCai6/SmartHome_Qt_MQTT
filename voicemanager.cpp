#include "voicemanager.h"
#include "iflytekwakeengine.h"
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
#include <QRegularExpression>
#include <QCryptographicHash>
#include <QCoreApplication>
#include <QDir>

VoiceManager::VoiceManager(MqttManager *mqtt, QObject *parent)
    : QObject(parent), mqttManager(mqtt), m_audioDevice(nullptr) {

    m_apiKey = "76a179c9d6d07780e87d78c25c839c32";  // 语音听写apiKey
    m_apiSecret = "NjA3Y2Q0MDhlODllMTBmOWQ4ZjdlOTYw";
    m_appId = "17550210";
    m_rtasrApiKey = "949e5fe64de6263da19692912357635c";  // 实时语音转写apiKey

    m_webSocket = new QWebSocket();

    m_silenceTimer = new QTimer(this);
    m_silenceTimer->setSingleShot(true);
    m_silenceTimer->setInterval(5000);
    connect(m_silenceTimer, &QTimer::timeout, this, &VoiceManager::onSilenceTimeout);

    connect(m_webSocket, &QWebSocket::connected, this, &VoiceManager::onConnected);
    connect(m_webSocket, &QWebSocket::textMessageReceived, this, &VoiceManager::onTextMessageReceived);
    connect(m_webSocket, QOverload<QAbstractSocket::SocketError>::of(&QWebSocket::errorOccurred),
            this, &VoiceManager::onError);

    QAudioFormat format;
    format.setSampleRate(16000);
    format.setChannelCount(1);
    format.setSampleFormat(QAudioFormat::Int16);

    m_audioSource = new QAudioSource(format, this);
    m_wakeEngine = new IflytekWakeEngine(this);

    const QString appDir = QCoreApplication::applicationDirPath();
    m_wakeEngine->configure(
        m_appId,
        m_apiKey,
        m_apiSecret,
        QDir::cleanPath(appDir + "/resource"),
        QDir::cleanPath(appDir + "/resource/ivw70/keyword.txt"),
        QDir::cleanPath(appDir + "/iflytek_work")
    );
    connect(m_wakeEngine, &IflytekWakeEngine::wakeWordDetected, this, &VoiceManager::onWakeWordDetected);
    connect(m_wakeEngine, &IflytekWakeEngine::engineError, this, &VoiceManager::onWakeWordError);
}

void VoiceManager::startRecognition() {
    m_manualSessionActive = true;
    if (m_isRealtimeMode) {
        stopWakeWordListening();
        openRecognition(true);
        emit statusChanged("请说...");
        return;
    }
    openRecognition(false);
}

void VoiceManager::stopRecognition() {
    const bool shouldResumeRealtime = m_isRealtimeMode;
    m_manualSessionActive = false;
    m_wakeUpDetected = false;
    if (shouldResumeRealtime) {
        closeRecognition();
        startWakeWordListening();
    } else {
        closeRecognition("已停止");
    }
}

void VoiceManager::startRealtimeMode() {
    if (m_isRealtimeMode) {
        if (!m_isListening) {
            startWakeWordListening();
        }
        return;
    }

    m_isRealtimeMode = true;
    m_useRtasr = false;
    m_manualSessionActive = false;
    m_wakeUpDetected = false;
    m_waitingForWakeWord = false;
    emit realtimeModeChanged();
    qDebug().noquote() << "[实时模式] 启动持续监听(使用本地唤醒 + rtasr接令)...";
    startWakeWordListening();
}

void VoiceManager::stopRealtimeMode() {
    if (!m_isRealtimeMode && !m_isListening) return;

    stopWakeWordListening();
    m_isRealtimeMode = false;
    m_manualSessionActive = false;
    m_wakeUpDetected = false;
    m_waitingForWakeWord = false;
    emit realtimeModeChanged();
    qDebug().noquote() << "[实时模式] 已关闭";

    closeRecognition("实时监听已关闭");
}

void VoiceManager::openRecognition(bool useRealtimeEngine) {
    stopWakeWordListening();
    if (m_isListening) {
        if (m_webSocket) {
            m_webSocket->abort();
        }
        if (m_audioSource) {
            m_audioSource->stop();
        }
        m_audioDevice = nullptr;
        m_isListening = false;
    }

    m_useRtasr = useRealtimeEngine;
    m_lastHandledText.clear();
    m_lastHandledAtMs = 0;
    m_waitingForWakeWord = false;
    setAwakeState(m_isRealtimeMode && !m_manualSessionActive);

    const QString wsUrl = m_useRtasr ? "wss://rtasr.xfyun.cn/v1/ws" : "wss://iat-api.xfyun.cn/v2/iat";
    const QString host = m_useRtasr ? "rtasr.xfyun.cn" : "iat-api.xfyun.cn";

    qDebug().noquote() << "[语音] 使用接口:" << (m_useRtasr ? "rtasr(实时)" : "iat(普通)");

    if (m_useRtasr) {
        const QString ts = QString::number(QDateTime::currentSecsSinceEpoch());
        const QString baseString = m_appId + ts;
        const QByteArray md5Hash = QCryptographicHash::hash(baseString.toUtf8(), QCryptographicHash::Md5).toHex();
        QString signa = QMessageAuthenticationCode::hash(
            md5Hash,
            m_rtasrApiKey.toUtf8(),
            QCryptographicHash::Sha1
        ).toBase64();

        signa.replace("+", "%2B");
        signa.replace("/", "%2F");
        signa.replace("=", "%3D");

        const QString fullUrl = "wss://rtasr.xfyun.cn/v1/ws?appid=" + m_appId + "&ts=" + ts + "&signa=" + signa;
        m_webSocket->open(QUrl(fullUrl, QUrl::StrictMode));
    } else {
        const QString date = generateDate();
        QNetworkRequest request{QUrl(wsUrl)};
        request.setRawHeader("Host", host.toUtf8());
        request.setRawHeader("Date", date.toUtf8());
        request.setRawHeader("Authorization", generateAuthorization(date));
        m_webSocket->open(request);
    }

    m_isListening = true;
    emit listeningChanged();
    emit statusChanged(m_useRtasr ? (m_isRealtimeMode ? "请说..." : "语音指令中...") : "正在录音...");
}

void VoiceManager::closeRecognition(const QString &status) {
    m_silenceTimer->stop();
    if (m_audioSource) {
        m_audioSource->stop();
    }
    if (m_webSocket) {
        m_webSocket->abort();
    }

    m_audioDevice = nullptr;
    m_waitingForWakeWord = false;

    const bool listeningChangedNow = m_isListening;
    m_isListening = false;
    if (!m_isRealtimeMode) {
        setAwakeState(false);
    } else if (status == "实时监听中...") {
        setAwakeState(false);
    }

    if (listeningChangedNow) {
        emit listeningChanged();
    }
    if (!status.isEmpty()) {
        emit statusChanged(status);
    }
    qDebug().noquote() << "[系统] 语音已关闭";
}

void VoiceManager::startWakeWordListening() {
    if (!m_isRealtimeMode) {
        return;
    }

    if (m_webSocket) {
        m_webSocket->abort();
    }
    m_silenceTimer->stop();

    if (!m_wakeEngine->startListening()) {
        emit statusChanged("唤醒引擎启动失败");
        return;
    }

    m_waitingForWakeWord = true;
    m_manualSessionActive = false;
    m_wakeUpDetected = false;
    m_lastHandledText.clear();
    m_lastHandledAtMs = 0;
    setAwakeState(false);

    if (m_audioSource) {
        m_audioSource->stop();
    }
    m_audioDevice = m_audioSource->start();
    if (m_audioDevice) {
        connect(m_audioDevice, &QIODevice::readyRead, this, &VoiceManager::handleAudioData, Qt::UniqueConnection);
    }

    const bool wasListening = m_isListening;
    m_isListening = m_audioDevice != nullptr;
    if (wasListening != m_isListening) {
        emit listeningChanged();
    }
    emit statusChanged("等待唤醒...");
}

void VoiceManager::stopWakeWordListening() {
    if (!m_waitingForWakeWord && !m_wakeEngine->isListening()) {
        return;
    }

    m_waitingForWakeWord = false;
    m_wakeEngine->stopListening();
}

void VoiceManager::setAwakeState(bool awake) {
    if (m_isAwake == awake) return;
    m_isAwake = awake;
    emit awakeChanged();
}

void VoiceManager::onSilenceTimeout() {
    if (m_isRealtimeMode) {
        closeRecognition();
        startWakeWordListening();
        return;
    }
    closeRecognition("已停止");
}

void VoiceManager::onConnected() {
    qDebug().noquote() << "[语音] 连接成功，发送业务参数...";
    
    QJsonObject frame;
    QJsonObject common;
    common.insert("app_id", m_appId);

    if (m_useRtasr) {
        // rtasr参数 - 需要和Python示例一样！
        QJsonObject business;
        business.insert("language", "zh_cn");
        business.insert("domain", "iat");
        business.insert("accent", "mandarin");
        business.insert("vad_eos", 3000);

        QJsonObject data;
        data.insert("status", 0);
        data.insert("format", "audio/L16;rate=16000");
        data.insert("encoding", "raw");
        data.insert("audio", "");

        frame.insert("business", business);
        frame.insert("data", data);
    } else {
        // iat参数
        QJsonObject business;
        business.insert("language", "zh_cn");
        business.insert("domain", "iat");
        business.insert("accent", "mandarin");
        business.insert("vinfo", 1);
        business.insert("vad_eos", 2000);

        QJsonObject data;
        data.insert("status", 0);
        data.insert("format", "audio/L16;rate=16000");
        data.insert("encoding", "raw");
        data.insert("audio", "");

        frame.insert("business", business);
        frame.insert("data", data);
    }
    
    frame.insert("common", common);
    m_webSocket->sendTextMessage(QJsonDocument(frame).toJson(QJsonDocument::Compact));

    m_audioDevice = m_audioSource->start();
    if (m_audioDevice) {
        connect(m_audioDevice, &QIODevice::readyRead, this, &VoiceManager::handleAudioData, Qt::UniqueConnection);
    }
}

void VoiceManager::handleAudioData() {
    if (!m_audioDevice) return;
    QByteArray audioData = m_audioDevice->readAll();
    if(audioData.isEmpty()) return;

    if (m_waitingForWakeWord) {
        m_wakeEngine->feedAudio(audioData);
        return;
    }

    // 检测到声音，重置5秒计时器
    m_silenceTimer->stop();
    m_silenceTimer->start();

    // 音量放大
    short *samples = reinterpret_cast<short*>(audioData.data());
    int sampleCount = audioData.size() / sizeof(short);
    qint64 maxSample = 0;
    for (int i = 0; i < sampleCount; ++i) {
        maxSample = qMax(maxSample, qAbs(samples[i]));
    }
    if (maxSample < 8000) {
        float gain = 2.0f;
        for (int i = 0; i < sampleCount; ++i) {
            samples[i] = static_cast<short>(qBound(-32768, static_cast<int>(samples[i] * gain), 32767));
        }
    }

    // 分模式发送
    if (m_useRtasr) {
        // RTASR：直接发二进制
        m_webSocket->sendBinaryMessage(audioData);
    } else {
        // IAT：发JSON+Base64
        QJsonObject subFrame;
        QJsonObject subData;
        subData.insert("status", 1);
        subData.insert("format", "audio/L16;rate=16000");
        subData.insert("encoding", "raw");
        subData.insert("audio", QString(audioData.toBase64()));

        subFrame.insert("data", subData);
        m_webSocket->sendTextMessage(QJsonDocument(subFrame).toJson(QJsonDocument::Compact));
    }
}

QString VoiceManager::extractIatText(const QJsonObject &root, bool *isFinal) const {
    if (isFinal) {
        *isFinal = root.value("data").toObject().value("status").toInt() == 2;
    }

    if (root.value("code").toInt() != 0) {
        return QString();
    }

    const QJsonObject result = root.value("data").toObject().value("result").toObject();
    const QJsonArray ws = result.value("ws").toArray();
    QString text;
    for (const QJsonValue &wsValue : ws) {
        const QJsonArray cw = wsValue.toObject().value("cw").toArray();
        if (!cw.isEmpty()) {
            text += cw.first().toObject().value("w").toString();
        }
    }
    return text;
}

QString VoiceManager::extractRtasrText(const QJsonObject &root) const {
    const QString action = root.value("action").toString();
    if (action == "error" || action == "started" || action != "result") {
        return QString();
    }

    const QString dataStr = root.value("data").toString();
    const QJsonObject dataObj = QJsonDocument::fromJson(dataStr.toUtf8()).object();
    const QJsonArray rt = dataObj.value("cn").toObject().value("st").toObject().value("rt").toArray();
    QString resultText;
    for (const QJsonValue &rtValue : rt) {
        const QJsonArray ws = rtValue.toObject().value("ws").toArray();
        for (const QJsonValue &wsValue : ws) {
            const QJsonArray cw = wsValue.toObject().value("cw").toArray();
            if (!cw.isEmpty()) {
                resultText += cw.first().toObject().value("w").toString();
            }
        }
    }
    return resultText;
}

QString VoiceManager::stripWakeWords(QString text) const {
    text.remove("小菜");
    text.remove("小才");
    text.remove("小蔡");
    text.remove(",");
    text.remove("，");
    text.remove("。");
    text.remove(".");
    return text.trimmed();
}

void VoiceManager::onTextMessageReceived(const QString &message) {
    qDebug().noquote() << "[讯飞] 收到消息:" << message.left(500);

    const QJsonObject root = QJsonDocument::fromJson(message.toUtf8()).object();
    bool isFinal = false;
    QString resultText = m_useRtasr ? extractRtasrText(root) : extractIatText(root, &isFinal);
    resultText = resultText.trimmed();

    if (resultText.isEmpty()) {
        if (!m_useRtasr && isFinal && !m_isRealtimeMode) {
            closeRecognition("已停止");
        }
        return;
    }

    qDebug().noquote() << "[用户]" << resultText;

    QString commandText = stripWakeWords(resultText);

    if (m_isRealtimeMode) {
        if (m_waitingForWakeWord) {
            return;
        }
        if (commandText.contains("退出") || commandText.contains("结束") || commandText.contains("停止监听")) {
            stopRealtimeMode();
            return;
        }

        if (commandText.isEmpty()) {
            commandText = resultText;
        }
        setAwakeState(true);

        if (commandText.isEmpty()) {
            return;
        }

        const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
        if (commandText == m_lastHandledText && (nowMs - m_lastHandledAtMs) < 1500) {
            return;
        }

        processDeviceCommand(commandText);
        m_lastHandledText = commandText;
        m_lastHandledAtMs = nowMs;
        m_manualSessionActive = false;
        emit statusChanged("继续说...");
        return;
    }

    const bool isWakeUp = resultText.contains("小菜") || resultText.contains("小才") || resultText.contains("小蔡");
    if (isWakeUp && commandText.isEmpty()) {
        emit statusChanged("在呢");
        if (isFinal && !m_useRtasr) {
            closeRecognition("已停止");
        }
        return;
    }

    if (!commandText.isEmpty()) {
        processDeviceCommand(commandText);
    } else {
        processDeviceCommand(resultText);
    }

    if (!m_useRtasr && isFinal && !m_isRealtimeMode) {
        closeRecognition("已停止");
    }
}

void VoiceManager::onWakeWordDetected(const QString &text) {
    Q_UNUSED(text)
    if (!m_isRealtimeMode) {
        return;
    }

    m_wakeUpDetected = true;
    m_manualSessionActive = false;
    stopWakeWordListening();
    openRecognition(true);
    setAwakeState(true);
    emit statusChanged("在呢，请说...");
}

void VoiceManager::onWakeWordError(const QString &message) {
    qDebug().noquote() << "[唤醒]" << message;
    if (m_isRealtimeMode && m_waitingForWakeWord) {
        emit statusChanged(message);
    }
}

bool VoiceManager::processDeviceCommand(const QString &resultText) {
    int targetIndex = -1;
    QString prop = "";
    QString val = "";
    QString reply = "";

    // 遍历所有设备，查找匹配的设备名
    for (int i = 0; i < mqttManager->deviceCount(); i++) {
        QString dbAlias = mqttManager->getDeviceAlias(i);
        if (resultText.contains(dbAlias)) {
            targetIndex = i;
            qDebug() << "匹配到设备:" << dbAlias << "索引:" << i;
            break;
        }
    }

    if (targetIndex == -1) {
        reply = "未找到相关设备";
        qDebug().noquote() << "[小菜]" << reply;
        return false;
    }

    qDebug() << "设备类型:" << mqttManager->getDeviceType(targetIndex);
    qDebug() << "指令内容:" << resultText;
    qDebug() << "包含开:" << resultText.contains("开");
    qDebug() << "包含关:" << resultText.contains("关");

    QString type = mqttManager->getDeviceType(targetIndex).toLower();

    static QRegularExpression numRe("(\\d+)");
    QString numStr = numRe.match(resultText).captured(1);
    bool hasNum = !numStr.isEmpty();
    int valFromText = hasNum ? numStr.toInt() : -1;

    int step = 1;
    if (resultText.contains("一")) step = 1;
    else if (resultText.contains("两") || resultText.contains("二")) step = 2;
    else if (resultText.contains("三")) step = 3;
    else if (hasNum) step = valFromText;

    if (type == "light") {
        if (resultText.contains("开")) { prop = "power"; val = "1"; reply = "好的，已开灯"; }
        else if (resultText.contains("关")) { prop = "power"; val = "0"; reply = "好的，已关灯"; }
        else if (resultText.contains("亮") || resultText.contains("暗") || resultText.contains("一半")) {
            prop = "brightness";
            if (resultText.contains("一半") || numStr == "50") val = "50";
            else if (hasNum) val = QString::number(qBound(0, valFromText, 100));
            else {
                int cur = mqttManager->getDeviceBrightness(targetIndex);
                int offset = resultText.contains("暗") ? -20 * step : 20 * step;
                val = QString::number(qBound(0, cur + offset, 100));
            }
            reply = "好的";
        }
        else if (resultText.contains("模式") || resultText.contains("档") || resultText.contains("冷光") || resultText.contains("暖光")) {
            prop = "mode";
            int cur = mqttManager->getDeviceMode(targetIndex);
            if (resultText.contains("冷光")) {
                val = "0";  // 冷光模式
                reply = "好的，已切换到冷光模式";
            } else if (resultText.contains("暖光")) {
                val = "1";  // 暖光模式
                reply = "好的，已切换到暖光模式";
            } else if (resultText.contains("上一")) {
                val = QString::number((cur - 1 + 3) % 3);
                reply = "好的，已切换模式";
            } else {
                val = QString::number((cur + 1) % 3);
                reply = "好的，已切换模式";
            }
        }
    }
    else if (type == "ac") {
        // 电源控制
        if (resultText.contains("开")) { prop = "power"; val = "1"; reply = "好的，已开启空调"; }
        else if (resultText.contains("关")) { prop = "power"; val = "0"; reply = "好的，已关闭空调"; }
        
        // 风速控制 - 包含"风"或"风速"
        else if (resultText.contains("风速") || resultText.contains("风")) {
            prop = "fan";
            int cur = mqttManager->getDeviceFan(targetIndex);
            if (resultText.contains("调高") || resultText.contains("调大") || resultText.contains("高") || resultText.contains("大") || resultText.contains("强")) {
                val = QString::number(qMin(3, cur + 1));
                reply = "好的，已调大风速";
            } else if (resultText.contains("调低") || resultText.contains("调小") || resultText.contains("低") || resultText.contains("小") || resultText.contains("弱")) {
                val = QString::number(qMax(0, cur - 1));
                reply = "好的，已调小风速";
            } else if (hasNum) {
                val = QString::number(qBound(0, valFromText, 3));
                reply = "好的";
            } else {
                val = QString::number((cur + 1) % 4);
                reply = "好的，已切换风速";
            }
        }
        
        // 温度控制
        else if (resultText.contains("度") || resultText.contains("温度") || resultText.contains("温")) {
            prop = "temp";
            if (hasNum && !resultText.contains("调")) {
                val = QString::number(qBound(16, valFromText, 30));
                reply = "好的";
            } else {
                int cur = mqttManager->getDeviceTemp(targetIndex);
                int offset = 0;
                if (resultText.contains("调高") || resultText.contains("升高") || resultText.contains("高")) offset = 1;
                else if (resultText.contains("调低") || resultText.contains("降低") || resultText.contains("低")) offset = -1;
                else if (resultText.contains("高")) offset = step;
                else if (resultText.contains("低")) offset = -step;
                val = QString::number(qBound(16, cur + offset, 30));
                reply = "好的";
            }
        }
        else if (resultText.contains("模式")) {
            prop = "mode";
            int cur = mqttManager->getDeviceMode(targetIndex);
            if (resultText.contains("制冷")) { val = "0"; reply = "好的，已切换到制冷模式"; }
            else if (resultText.contains("制热")) { val = "1"; reply = "好的，已切换到制热模式"; }
            else if (resultText.contains("除湿")) { val = "2"; reply = "好的，已切换到除湿模式"; }
            else if (resultText.contains("智控") || resultText.contains("自动")) { val = "3"; reply = "好的，已切换到自动模式"; }
            else { val = QString::number((cur + 1) % 4); reply = "好的，已切换模式"; }
        }
    }
    else if (type == "curtain") {
        prop = "position";
        if (resultText.contains("开") && !resultText.contains("关")) {
            if (resultText.contains("一半") || resultText.contains("半")) { val = "50"; reply = "好的，已打开一半"; }
            else if (resultText.contains("全")) { val = "100"; reply = "好的，已完全打开"; }
            else { val = "100"; reply = "好的，已打开"; }
        }
        else if (resultText.contains("关")) {
            if (resultText.contains("一半") || resultText.contains("半")) { val = "50"; reply = "好的，已关一半"; }
            else if (resultText.contains("全")) { val = "0"; reply = "好的，已完全关闭"; }
            else { val = "0"; reply = "好的，已关闭"; }
        }
        else if (hasNum) { val = QString::number(qBound(0, valFromText, 100)); reply = "好的"; }
    }
    else if (type == "plug") {
        if (resultText.contains("开")) { prop = "power"; val = "1"; reply = "好的，已打开"; }
        else if (resultText.contains("关")) { prop = "power"; val = "0"; reply = "好的，已关闭"; }
        else if (resultText.contains("定时") || resultText.contains("时间")) {
            // 解析定时时长 - 支持中文数字和复合时间
            int minutes = 0;
            
            // 检测"半个"
            if (resultText.contains("半个小时") || resultText.contains("半小时") || resultText.contains("半个钟")) {
                minutes = 30;
            } else {
                // 提取所有阿拉伯数字
                static QRegularExpression numRe("(\\d+)");
                QRegularExpressionMatchIterator it = numRe.globalMatch(resultText);
                QList<int> numbers;
                while (it.hasNext()) {
                    QRegularExpressionMatch match = it.next();
                    int num = match.captured(1).toInt();
                    qDebug() << "[定时解析] 提取到数字:" << num;
                    // 过滤掉太大的数字（可能是识别错误）
                    if (num < 1000) {
                        numbers.append(num);
                    }
                }
                
                qDebug() << "[定时解析] 阿拉伯数字提取后:" << numbers << "原始文本:" << resultText;
                
                // 检测小时 - 优先检查中文数字"两"在"小时"前
                if (resultText.contains("小时") || resultText.contains("时")) {
                    // 先找中文数字"两"或"二"
                    int hourValue = -1;
                    if (resultText.contains("两个") || resultText.contains("二个")) {
                        hourValue = 2;
                    } else if (resultText.contains("三小时") || resultText.contains("三个小时")) {
                        hourValue = 3;
                    } else if (resultText.contains("四小时") || resultText.contains("四个小时")) {
                        hourValue = 4;
                    } else if (resultText.contains("五个小时")) {
                        hourValue = 5;
                    } else if (resultText.contains("六个小时")) {
                        hourValue = 6;
                    } else if (resultText.contains("七个小时")) {
                        hourValue = 7;
                    } else if (resultText.contains("八个小时")) {
                        hourValue = 8;
                    } else if (resultText.contains("九个小时")) {
                        hourValue = 9;
                    } else if (resultText.contains("十个小时")) {
                        hourValue = 10;
                    }
                    
                    // 如果没找到中文数字，尝试从阿拉伯数字中取第一个合理的值（<=8）
                    if (hourValue == -1 && !numbers.isEmpty() && numbers.first() <= 8) {
                        hourValue = numbers.first();
                        numbers.removeFirst();
                    }
                    
                    // 尝试找"XX小时"的阿拉伯数字（如2小时）
                    if (hourValue == -1) {
                        QRegularExpression hourRe("(\\d+)小时");
                        QRegularExpressionMatch match = hourRe.match(resultText);
                        if (match.hasMatch() && match.captured(1).toInt() <= 8) {
                            hourValue = match.captured(1).toInt();
                        }
                    }
                    
                    if (hourValue > 0) {
                        minutes += hourValue * 60;
                        qDebug() << "[定时解析] 小时=" << hourValue << " → " << hourValue * 60 << "分钟";
                    }
                }
                
                // 检测分钟 - 找"XX分"或"XX分钟"
                if (resultText.contains("分钟") || resultText.contains("分")) {
                    int minValue = -1;
                    
                    // 先从剩余的阿拉伯数字中取
                    if (!numbers.isEmpty() && numbers.first() < 100) {
                        minValue = numbers.first();
                        numbers.removeFirst();
                    }
                    
                    // 尝试找"XX分钟"的阿拉伯数字
                    if (minValue == -1) {
                        QRegularExpression minRe("(\\d+)分钟");
                        QRegularExpressionMatch match = minRe.match(resultText);
                        if (match.hasMatch()) {
                            minValue = match.captured(1).toInt();
                        }
                    }
                    
                    // 尝试找"XX分"（不带"钟"）
                    if (minValue == -1) {
                        QRegularExpression minRe2("(\\d+)分(?!钟)");
                        QRegularExpressionMatch match = minRe2.match(resultText);
                        if (match.hasMatch()) {
                            minValue = match.captured(1).toInt();
                        }
                    }
                    
                    // 处理"半个" = 30分钟
                    if (resultText.contains("半个")) {
                        minValue = 30;
                    }
                    
                    if (minValue > 0) {
                        minutes += minValue;
                        qDebug() << "[定时解析] 分钟=" << minValue;
                    } else if (resultText.contains("分") && minValue == -1) {
                        // 有"分"字但没数字，默认30分钟
                        minutes += 30;
                        qDebug() << "[定时解析] 默认30分钟";
                    }
                }
                
                // 如果只有数字没有单位
                if (minutes == 0 && !numbers.isEmpty()) {
                    minutes = numbers.first();
                }
                
                qDebug().noquote() << "[定时解析] numbers=" << numbers << "minutes=" << minutes;
            }
            
            // 如果还是没有，默认为60分钟
            if (minutes == 0) {
                minutes = 60;
            }

            if (minutes > 0) {
                mqttManager->setDeviceTimer(targetIndex, minutes);
                reply = QString("好的，已设置%1分钟定时").arg(minutes);
                qDebug().noquote() << "[小菜]" << reply;
            } else {
                qDebug().noquote() << "[小菜]未理解定时时长";
            }
        }
    }

    if (!prop.isEmpty() && !val.isEmpty()) {
        mqttManager->sendDeviceControl(targetIndex, prop, val.toInt());
        qDebug().noquote() << "[小菜]" << reply;
        return true;
    } else {
        qDebug().noquote() << "[小菜]未理解指令";
        return reply.startsWith("好的");
    }
}

void VoiceManager::onError(QAbstractSocket::SocketError error) {
    qDebug() << "WebSocket错误:" << error << m_webSocket->errorString();
    emit statusChanged("连接错误");
    if (m_isRealtimeMode) {
        closeRecognition();
        QTimer::singleShot(500, this, [this]() { startWakeWordListening(); });
    } else {
        closeRecognition("连接错误");
    }
}

QString VoiceManager::generateDate() {
    return QLocale(QLocale::English).toString(
        QDateTime::currentDateTimeUtc(),
        "ddd, dd MMM yyyy HH:mm:ss 'GMT'"
        );
}

QByteArray VoiceManager::generateAuthorization(const QString &date) const {
    const QString path = "/v2/iat";
    const QString host = "iat-api.xfyun.cn";
    const QString requestLine = QString("GET %1 HTTP/1.1").arg(path);

    const QString signatureOrigin = QString("host: %1\ndate: %2\n%3").arg(host, date, requestLine);
    const QByteArray hmac = QMessageAuthenticationCode::hash(
        signatureOrigin.toUtf8(),
        m_apiSecret.toUtf8(),
        QCryptographicHash::Sha256
        );
    const QString signature = hmac.toBase64();

    return QString("api_key=\"%1\", algorithm=\"hmac-sha256\", headers=\"host date request-line\", signature=\"%2\"")
        .arg(m_apiKey, signature).toUtf8();
}
