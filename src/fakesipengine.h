#pragma once

#include <QHash>

#include "sipengine.h"

// Deterministic in-memory SIP engine used by tests and as a safe fallback
// when libpjproject is not linked into the binary.
class FakeSipEngine : public SipEngine {
    Q_OBJECT

public:
    explicit FakeSipEngine(QObject *parent = nullptr);

    bool initialize(QString *error = nullptr) override;
    void shutdown() override;
    bool isRealEngine() const override { return false; }
    QString engineName() const override { return QStringLiteral("Simulated"); }

    void registerAccount(const SipAccountConfig &config) override;
    void unregisterAccount(const QString &accountId) override;

    int makeCall(const QString &accountId, const QString &targetUri, bool withVideo) override;
    void answerCall(int callId, bool withVideo) override;
    void hangupCall(int callId) override;
    void setMuted(int callId, bool muted) override;
    void setHold(int callId, bool hold) override;
    void sendDtmf(int callId, const QString &digits) override;
    void blindTransfer(int callId, const QString &targetUri) override;
    void attendedTransfer(int callId, int targetCallId) override;
    void setVideoEnabled(int callId, bool enabled) override;

    void sendMessage(const QString &accountId, const QString &targetUri, const QString &body) override;

    QList<SipDevice> audioInputDevices() const override;
    QList<SipDevice> audioOutputDevices() const override;
    QList<SipDevice> videoCaptureDevices() const override;
    void setAudioInputDevice(const QString &deviceId) override;
    void setAudioOutputDevice(const QString &deviceId) override;
    void setVideoCaptureDevice(const QString &deviceId) override;
    void refreshDevices() override;

    QList<SipCodec> audioCodecs() const override;
    void setCodecPriority(const QString &codecId, int priority) override;

    // Helpers for tests to simulate remote events deterministically.
    int simulateIncomingCall(const QString &accountId, const QString &fromUri, const QString &fromName, bool withVideo = false);
    void simulateRemoteAnswer(int callId);
    void simulateRemoteHangup(int callId, const QString &reason = QStringLiteral("Normal clearing"));
    void simulateIncomingMessage(const QString &accountId, const QString &fromUri, const QString &fromName, const QString &body);

    QString lastDtmf() const { return m_lastDtmf; }
    QString lastTransferTarget() const { return m_lastTransferTarget; }
    QString selectedInputDevice() const { return m_inputDevice; }
    QString selectedOutputDevice() const { return m_outputDevice; }
    QString selectedVideoDevice() const { return m_videoDevice; }

private:
    int m_nextCallId = 1;
    QHash<QString, SipAccountConfig> m_accounts;
    QHash<int, SipCallInfo> m_calls;
    QString m_lastDtmf;
    QString m_lastTransferTarget;
    QString m_inputDevice = QStringLiteral("default-in");
    QString m_outputDevice = QStringLiteral("default-out");
    QString m_videoDevice = QStringLiteral("default-cam");
    QList<SipCodec> m_codecs;
};
