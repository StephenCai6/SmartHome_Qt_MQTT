#ifndef VOICEMANAGER_H
#define VOICEMANAGER_H

#include <QObject>
#include <QWebSocket>
#include <QAudioSource>
#include <QAudioFormat>
#include <QIODevice>
#include <QTimer>

class MqttManager;
class IflytekWakeEngine;

class VoiceManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool isAwake READ isAwake NOTIFY awakeChanged)
    Q_PROPERTY(bool isListening READ isListening NOTIFY listeningChanged)
    Q_PROPERTY(bool realtimeMode READ realtimeMode NOTIFY realtimeModeChanged)

public:
    explicit VoiceManager(MqttManager *mqtt, QObject *parent = nullptr);
    Q_INVOKABLE void startRecognition();
    Q_INVOKABLE void stopRecognition();
    Q_INVOKABLE void startRealtimeMode();
    Q_INVOKABLE void stopRealtimeMode();

    bool isAwake() const { return m_isAwake; }
    bool isListening() const { return m_isListening; }
    bool realtimeMode() const { return m_isRealtimeMode; }

signals:
    void textRecognized(const QString &text);
    void statusChanged(const QString &status);
    void awakeChanged();
    void listeningChanged();
    void realtimeModeChanged();

private slots:
    void onConnected();
    void handleAudioData();
    void onTextMessageReceived(const QString &message);
    void onError(QAbstractSocket::SocketError error);
    void onSilenceTimeout();
    void onWakeWordDetected(const QString &text);
    void onWakeWordError(const QString &message);

private:
    QWebSocket *m_webSocket;
    QAudioSource *m_audioSource;
    QIODevice *m_audioDevice;
    QTimer *m_silenceTimer;
    IflytekWakeEngine *m_wakeEngine;

bool m_isAwake = false;
    bool m_isListening = false;
    bool m_isRealtimeMode = false;
    bool m_waitingForWakeWord = false;
    bool m_wakeUpDetected = false;
    bool m_useRtasr = false;
    bool m_manualSessionActive = false;
    MqttManager *mqttManager;
    QString m_lastHandledText;
    qint64 m_lastHandledAtMs = 0;

    QString m_apiKey;
    QString m_apiSecret;
    QString m_appId;
    QString m_rtasrApiKey;

    void openRecognition(bool useRealtimeEngine);
    void closeRecognition(const QString &status = QString());
    void startWakeWordListening();
    void stopWakeWordListening();
    void setAwakeState(bool awake);
    QString extractIatText(const QJsonObject &root, bool *isFinal) const;
    QString extractRtasrText(const QJsonObject &root) const;
    QString stripWakeWords(QString text) const;
    bool processDeviceCommand(const QString &resultText);
    QByteArray generateAuthorization(const QString &date) const;
    QString generateDate();
};

#endif
