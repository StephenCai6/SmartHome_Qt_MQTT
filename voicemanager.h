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
    Q_PROPERTY(bool isAwake READ isAwake NOTIFY awakeChanged)

public:
    explicit VoiceManager(MqttManager *mqtt, QObject *parent = nullptr);
    Q_INVOKABLE void startRecognition();
    Q_INVOKABLE void stopRecognition();

    bool isAwake() const { return m_isAwake; }

signals:
    void textRecognized(const QString &text);
    void statusChanged(const QString &status);
    void awakeChanged();

private slots:
    void onConnected();
    void handleAudioData();
    void onTextMessageReceived(const QString &message);
    void onError(QAbstractSocket::SocketError error);
    void onSilenceTimeout();

private:
    QWebSocket *m_webSocket;
    QAudioSource *m_audioSource;
    QIODevice *m_audioDevice;
    QTimer *m_silenceTimer;

    bool m_isAwake = false;
    bool m_isListening = false;
    MqttManager *mqttManager;

    QString m_apiKey;
    QString m_apiSecret;
    QString m_appId;

    QByteArray generateAuthorization();
    QString generateDate();
};

#endif