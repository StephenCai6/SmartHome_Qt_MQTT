// #ifndef VOICEMANAGER_H
// #define VOICEMANAGER_H

// #include <QObject>
// #include <QWebSocket>
// #include <QAudioSource>
// #include <QAudioFormat>
// #include <QIODevice>
// #include <QTimer>

// class MqttManager;

// class VoiceManager : public QObject {
//     Q_OBJECT

// public:
//     explicit VoiceManager(MqttManager *mqtt, QObject *parent = nullptr);
//     Q_INVOKABLE void startRecognition();
//     Q_INVOKABLE void stopRecognition();

// signals:
//     void textRecognized(const QString &text);
//     void statusChanged(const QString &status);

// private slots:
//     void onConnected();
//     void handleAudioData();
//     void onTextMessageReceived(const QString &message);
//     void onError(QAbstractSocket::SocketError error);

// private:
//     QWebSocket *m_webSocket;
//     QAudioSource *m_audioSource;
//     QIODevice *m_audioDevice;
//     QTimer *m_silenceTimer;

//     QByteArray generateAuthorization();
//     QString generateDate();

//     MqttManager *mqttManager;
// };
// #endif

#ifndef VOICEMANAGER_H
#define VOICEMANAGER_H

#include <QObject>
#include <QWebSocket>
#include <QAudioSource>
#include <QAudioFormat>
#include <QIODevice>
#include <QTimer>

class MqttManager;

class VoiceManager : public QObject {
    Q_OBJECT
    // 绑定到 QML，这样 QML 就能用 voiceManager.isAwake 自动变色
    Q_PROPERTY(bool isAwake READ isAwake NOTIFY awakeChanged)

public:
    explicit VoiceManager(MqttManager *mqtt, QObject *parent = nullptr);
    Q_INVOKABLE void startRecognition();
    Q_INVOKABLE void stopRecognition();

    bool isAwake() const { return m_isAwake; }

signals:
    void textRecognized(const QString &text);
    void statusChanged(const QString &status);
    void awakeChanged();      // 唤醒状态改变信号
    void wakeUpTriggered();   // 专门触发 UI 动画的信号

private slots:
    void onConnected();
    void handleAudioData();
    void onTextMessageReceived(const QString &message);
    void onError(QAbstractSocket::SocketError error);

private:
    QWebSocket *m_webSocket;
    QAudioSource *m_audioSource;
    QIODevice *m_audioDevice;
    QTimer *m_silenceTimer;   // 你定义的静音/超时计时器

    bool m_isAwake = false;   // 唤醒锁
    MqttManager *mqttManager;

    // 鉴权相关函数
    QByteArray generateAuthorization();
    QString generateDate();   // 对应你 cpp 里的实现
};

#endif
