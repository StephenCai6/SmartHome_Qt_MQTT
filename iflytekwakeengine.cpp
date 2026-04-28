#include "iflytekwakeengine.h"

#include <QDebug>

IflytekWakeEngine::IflytekWakeEngine(QObject *parent)
    : QObject(parent)
{
}

IflytekWakeEngine::~IflytekWakeEngine()
{
}

void IflytekWakeEngine::configure(const QString &appId,
                                  const QString &apiKey,
                                  const QString &apiSecret,
                                  const QString &resourceDir,
                                  const QString &keywordFilePath,
                                  const QString &workDir)
{
    m_appId = appId;
    m_apiKey = apiKey;
    m_apiSecret = apiSecret;
    m_resourceDir = resourceDir;
    m_keywordFilePath = keywordFilePath;
    m_workDir = workDir;
}

bool IflytekWakeEngine::startListening()
{
    qDebug().noquote() << "[唤醒] 本地唤醒 SDK 已临时禁用";
    emit engineError(QStringLiteral("本地唤醒 SDK 已临时注释，稍后再恢复"));
    return false;
}

void IflytekWakeEngine::stopListening()
{
    m_sessionActive = false;
}

void IflytekWakeEngine::feedAudio(const QByteArray &audioData)
{
    Q_UNUSED(audioData)
}

bool IflytekWakeEngine::isReady() const
{
    return false;
}

bool IflytekWakeEngine::isListening() const
{
    return m_sessionActive;
}
