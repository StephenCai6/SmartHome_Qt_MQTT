#ifndef IFLYTEKWAKEENGINE_H
#define IFLYTEKWAKEENGINE_H

#include <QObject>
#include <QByteArray>
#include <QString>

class IflytekWakeEngine : public QObject
{
    Q_OBJECT

public:
    explicit IflytekWakeEngine(QObject *parent = nullptr);
    ~IflytekWakeEngine() override;

    void configure(const QString &appId,
                   const QString &apiKey,
                   const QString &apiSecret,
                   const QString &resourceDir,
                   const QString &keywordFilePath,
                   const QString &workDir);

    bool startListening();
    void stopListening();
    void feedAudio(const QByteArray &audioData);
    bool isReady() const;
    bool isListening() const;

signals:
    void wakeWordDetected(const QString &text);
    void engineError(const QString &message);

private:
    QString m_appId;
    QString m_apiKey;
    QString m_apiSecret;
    QString m_resourceDir;
    QString m_keywordFilePath;
    QString m_workDir;

    bool m_sdkInitialized = false;
    bool m_engineInitialized = false;
    bool m_keywordLoaded = false;
    bool m_sessionActive = false;
};

#endif
