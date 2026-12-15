#pragma once

#include <QList>
#include <QObject>
#include <QString>

struct SipAccountConfig {
    QString id;
    QString displayName;
    QString username;
    QString domain;
    QString password;
    QString transport = QStringLiteral("udp"); // udp, tcp, tls
    int port = 5060;
    QString outboundProxy;
    QString stunServer;
    QString srtp = QStringLiteral("optional"); // disabled, optional, mandatory
    bool autoRegister = true;
    bool enabled = true;

    QString aor() const {
        if (username.isEmpty() || domain.isEmpty())
            return {};
        return QStringLiteral("sip:%1@%2").arg(username, domain);
    }
};

struct SipCallInfo {
    int callId = -1;
    QString accountId;
    QString remoteUri;
    QString remoteName;
    QString direction; // incoming, outgoing
    QString state;     // incoming, calling, early, confirmed, disconnected
    bool muted = false;
    bool onHold = false;
    bool videoEnabled = false;
    bool remoteVideoActive = false;
    int durationSeconds = 0;
    QString statusReason;
};

struct SipDevice {
    QString id;
    QString name;
    bool isInput = false;
    bool isOutput = false;
    bool isVideo = false;
};

struct SipCodec {
    QString id;
    int priority = 0;
    bool enabled = false;
};

// Abstract SIP stack boundary so the real PJSIP engine and the deterministic
// test engine share one contract.
class SipEngine : public QObject {
    Q_OBJECT

public:
    explicit SipEngine(QObject *parent = nullptr) : QObject(parent) {}
    ~SipEngine() override = default;

    virtual bool initialize(QString *error = nullptr) = 0;
    virtual void shutdown() = 0;
    virtual bool isRealEngine() const = 0;
    virtual QString engineName() const = 0;

    virtual void registerAccount(const SipAccountConfig &config) = 0;
    virtual void unregisterAccount(const QString &accountId) = 0;

    virtual int makeCall(const QString &accountId, const QString &targetUri, bool withVideo) = 0;
    virtual void answerCall(int callId, bool withVideo) = 0;
    virtual void hangupCall(int callId) = 0;
    virtual void setMuted(int callId, bool muted) = 0;
    virtual void setHold(int callId, bool hold) = 0;
    virtual void sendDtmf(int callId, const QString &digits) = 0;
    virtual void blindTransfer(int callId, const QString &targetUri) = 0;
    virtual void attendedTransfer(int callId, int targetCallId) = 0;
    virtual void setVideoEnabled(int callId, bool enabled) = 0;

    virtual void sendMessage(const QString &accountId, const QString &targetUri, const QString &body) = 0;

    virtual QList<SipDevice> audioInputDevices() const = 0;
    virtual QList<SipDevice> audioOutputDevices() const = 0;
    virtual QList<SipDevice> videoCaptureDevices() const = 0;
    virtual void setAudioInputDevice(const QString &deviceId) = 0;
    virtual void setAudioOutputDevice(const QString &deviceId) = 0;
    virtual void setVideoCaptureDevice(const QString &deviceId) = 0;
    virtual void refreshDevices() = 0;

    virtual QList<SipCodec> audioCodecs() const = 0;
    virtual void setCodecPriority(const QString &codecId, int priority) = 0;

    virtual void setInputVolume(double volume) { Q_UNUSED(volume); }
    virtual void setOutputVolume(double volume) { Q_UNUSED(volume); }
    virtual void setNoiseSuppression(int levelPercent) { Q_UNUSED(levelPercent); }

signals:
    void registrationStateChanged(const QString &accountId, const QString &state, const QString &statusText);
    void incomingCall(const SipCallInfo &call);
    void callStateChanged(const SipCallInfo &call);
    void messageReceived(const QString &accountId, const QString &fromUri, const QString &fromName, const QString &body);
    void messageStatusChanged(const QString &accountId, const QString &targetUri, bool delivered, const QString &reason);
    void devicesChanged();
    void engineError(const QString &message);
    void sipLogLine(const QString &line);
};
