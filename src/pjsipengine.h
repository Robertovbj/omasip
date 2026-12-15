#pragma once

#include <memory>

#include "sipengine.h"

// Live SIP engine backed by PJSIP (pjsua2) when libpjproject is linked at
// build time. When built without libpjproject, initialize() reports the
// missing dependency cleanly so the UI can inform the user.
class PjsipEngine : public SipEngine {
    Q_OBJECT

public:
    explicit PjsipEngine(QObject *parent = nullptr);
    ~PjsipEngine() override;

    bool initialize(QString *error = nullptr) override;
    void shutdown() override;
    bool isRealEngine() const override;
    QString engineName() const override;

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
    void setInputVolume(double volume) override;
    void setOutputVolume(double volume) override;
    void setNoiseSuppression(int levelPercent) override;

public:
    struct Impl;

private:
    std::unique_ptr<Impl> m_impl;
};
