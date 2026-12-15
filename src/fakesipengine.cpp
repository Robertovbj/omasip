#include "fakesipengine.h"

FakeSipEngine::FakeSipEngine(QObject *parent) : SipEngine(parent) {
    m_codecs = {
        {QStringLiteral("PCMA/8000/1"), 220, true},
        {QStringLiteral("PCMU/8000/1"), 215, true},
        {QStringLiteral("G729/8000/1"), 210, true},
        {QStringLiteral("GSM/8000/1"), 205, true},
        {QStringLiteral("opus/48000/2"), 0, false},
        {QStringLiteral("G722/16000/1"), 0, false},
    };
}

bool FakeSipEngine::initialize(QString *) {
    return true;
}

void FakeSipEngine::shutdown() {
    m_calls.clear();
    m_accounts.clear();
}

void FakeSipEngine::registerAccount(const SipAccountConfig &config) {
    m_accounts.insert(config.id, config);
    if (config.username.isEmpty() || config.domain.isEmpty()) {
        emit registrationStateChanged(config.id, QStringLiteral("failed"), QStringLiteral("Missing SIP URI"));
        return;
    }
    emit registrationStateChanged(config.id, QStringLiteral("registered"), QStringLiteral("200 OK"));
}

void FakeSipEngine::unregisterAccount(const QString &accountId) {
    m_accounts.remove(accountId);
    emit registrationStateChanged(accountId, QStringLiteral("unregistered"), QString());
}

int FakeSipEngine::makeCall(const QString &accountId, const QString &targetUri, bool withVideo) {
    SipCallInfo info;
    info.callId = m_nextCallId++;
    info.accountId = accountId;
    info.remoteUri = targetUri;
    info.remoteName = targetUri;
    info.direction = QStringLiteral("outgoing");
    info.state = QStringLiteral("calling");
    info.videoEnabled = withVideo;
    m_calls.insert(info.callId, info);
    emit callStateChanged(info);
    return info.callId;
}

void FakeSipEngine::answerCall(int callId, bool withVideo) {
    if (!m_calls.contains(callId))
        return;
    SipCallInfo &info = m_calls[callId];
    info.state = QStringLiteral("confirmed");
    info.videoEnabled = withVideo;
    info.remoteVideoActive = withVideo;
    emit callStateChanged(info);
}

void FakeSipEngine::hangupCall(int callId) {
    if (!m_calls.contains(callId))
        return;
    SipCallInfo info = m_calls.take(callId);
    info.state = QStringLiteral("disconnected");
    info.statusReason = QStringLiteral("Normal clearing");
    emit callStateChanged(info);
}

void FakeSipEngine::setMuted(int callId, bool muted) {
    if (!m_calls.contains(callId))
        return;
    m_calls[callId].muted = muted;
    emit callStateChanged(m_calls[callId]);
}

void FakeSipEngine::setHold(int callId, bool hold) {
    if (!m_calls.contains(callId))
        return;
    m_calls[callId].onHold = hold;
    emit callStateChanged(m_calls[callId]);
}

void FakeSipEngine::sendDtmf(int callId, const QString &digits) {
    if (!m_calls.contains(callId))
        return;
    m_lastDtmf += digits;
}

void FakeSipEngine::blindTransfer(int callId, const QString &targetUri) {
    if (!m_calls.contains(callId))
        return;
    m_lastTransferTarget = targetUri;
    SipCallInfo info = m_calls.take(callId);
    info.state = QStringLiteral("disconnected");
    info.statusReason = QStringLiteral("Transferred");
    emit callStateChanged(info);
}

void FakeSipEngine::attendedTransfer(int callId, int targetCallId) {
    if (!m_calls.contains(callId) || !m_calls.contains(targetCallId))
        return;
    m_lastTransferTarget = m_calls.value(targetCallId).remoteUri;
    SipCallInfo info = m_calls.take(callId);
    info.state = QStringLiteral("disconnected");
    info.statusReason = QStringLiteral("Transferred");
    emit callStateChanged(info);
}

void FakeSipEngine::setVideoEnabled(int callId, bool enabled) {
    if (!m_calls.contains(callId))
        return;
    m_calls[callId].videoEnabled = enabled;
    emit callStateChanged(m_calls[callId]);
}

void FakeSipEngine::sendMessage(const QString &accountId, const QString &targetUri, const QString &body) {
    Q_UNUSED(body);
    emit messageStatusChanged(accountId, targetUri, true, QStringLiteral("200 OK"));
}

QList<SipDevice> FakeSipEngine::audioInputDevices() const {
    return {
        {QStringLiteral("default-in"), QStringLiteral("System Default Microphone"), true, false, false},
        {QStringLiteral("usb-mic"), QStringLiteral("USB Headset Microphone"), true, false, false},
    };
}

QList<SipDevice> FakeSipEngine::audioOutputDevices() const {
    return {
        {QStringLiteral("default-out"), QStringLiteral("System Default Speaker"), false, true, false},
        {QStringLiteral("usb-out"), QStringLiteral("USB Headset Output"), false, true, false},
    };
}

QList<SipDevice> FakeSipEngine::videoCaptureDevices() const {
    return {
        {QStringLiteral("default-cam"), QStringLiteral("Integrated Webcam"), false, false, true},
    };
}

void FakeSipEngine::setAudioInputDevice(const QString &deviceId) {
    m_inputDevice = deviceId;
}

void FakeSipEngine::setAudioOutputDevice(const QString &deviceId) {
    m_outputDevice = deviceId;
}

void FakeSipEngine::setVideoCaptureDevice(const QString &deviceId) {
    m_videoDevice = deviceId;
}

void FakeSipEngine::refreshDevices() {
    emit devicesChanged();
}

QList<SipCodec> FakeSipEngine::audioCodecs() const {
    return m_codecs;
}

void FakeSipEngine::setCodecPriority(const QString &codecId, int priority) {
    for (SipCodec &c : m_codecs) {
        if (c.id == codecId) {
            c.priority = priority;
            c.enabled = priority > 0;
            break;
        }
    }
}

int FakeSipEngine::simulateIncomingCall(const QString &accountId, const QString &fromUri, const QString &fromName,
                                        bool withVideo) {
    SipCallInfo info;
    info.callId = m_nextCallId++;
    info.accountId = accountId;
    info.remoteUri = fromUri;
    info.remoteName = fromName.isEmpty() ? fromUri : fromName;
    info.direction = QStringLiteral("incoming");
    info.state = QStringLiteral("incoming");
    info.videoEnabled = withVideo;
    info.remoteVideoActive = withVideo;
    m_calls.insert(info.callId, info);
    emit incomingCall(info);
    return info.callId;
}

void FakeSipEngine::simulateRemoteAnswer(int callId) {
    if (!m_calls.contains(callId))
        return;
    m_calls[callId].state = QStringLiteral("confirmed");
    emit callStateChanged(m_calls[callId]);
}

void FakeSipEngine::simulateRemoteHangup(int callId, const QString &reason) {
    if (!m_calls.contains(callId))
        return;
    SipCallInfo info = m_calls.take(callId);
    info.state = QStringLiteral("disconnected");
    info.statusReason = reason;
    emit callStateChanged(info);
}

void FakeSipEngine::simulateIncomingMessage(const QString &accountId, const QString &fromUri, const QString &fromName,
                                            const QString &body) {
    emit messageReceived(accountId, fromUri, fromName, body);
}
