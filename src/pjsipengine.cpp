#include "pjsipengine.h"

#include <QMetaObject>

#ifdef OMASIP_HAS_PJSIP
#include <pjsua2.hpp>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMutex>
#include <QProcess>
#include <QStandardPaths>
#include <algorithm>
#include <atomic>

namespace {

QString stateName(pjsip_inv_state state) {
    switch (state) {
    case PJSIP_INV_STATE_CALLING:
        return QStringLiteral("calling");
    case PJSIP_INV_STATE_INCOMING:
        return QStringLiteral("incoming");
    case PJSIP_INV_STATE_EARLY:
        return QStringLiteral("early");
    case PJSIP_INV_STATE_CONNECTING:
    case PJSIP_INV_STATE_CONFIRMED:
        return QStringLiteral("confirmed");
    case PJSIP_INV_STATE_DISCONNECTED:
    default:
        return QStringLiteral("disconnected");
    }
}

QString extractDisplayName(const QString &remoteInfo) {
    const int lt = remoteInfo.indexOf('<');
    if (lt > 0) {
        QString name = remoteInfo.left(lt).trimmed();
        if (name.startsWith('"') && name.endsWith('"') && name.size() >= 2)
            name = name.mid(1, name.size() - 2);
        if (!name.isEmpty())
            return name;
    }
    return remoteInfo;
}

bool isVirtualAlsaPlugin(const QString &name) {
    static const QStringList ignored = {
        QStringLiteral("null"),      QStringLiteral("lavrate"),   QStringLiteral("samplerate"),
        QStringLiteral("speexrate"), QStringLiteral("speex"),     QStringLiteral("upmix"),
        QStringLiteral("vdownmix"),  QStringLiteral("oss"),       QStringLiteral("jack"),
    };
    const QString lower = name.trimmed().toLower();
    if (ignored.contains(lower))
        return true;
    return lower.startsWith(QStringLiteral("surround"))
        || lower.startsWith(QStringLiteral("iec958"))
        || lower.startsWith(QStringLiteral("dmix"))
        || lower.startsWith(QStringLiteral("dsnoop"));
}

int devicePriority(const QString &name) {
    const QString lower = name.trimmed().toLower();
    if (lower == QStringLiteral("default"))
        return 0;
    if (lower == QStringLiteral("pipewire"))
        return 1;
    if (lower == QStringLiteral("pulse"))
        return 2;
    return 10;
}

class OmasipAccount;
class OmasipCall;
class OmasipLogWriter;

} // namespace

struct PjsipEngine::Impl {
    PjsipEngine *owner = nullptr;
    pj::Endpoint endpoint;
    bool initialized = false;
    int udpTransportId = -1;
    int tcpTransportId = -1;
    int tlsTransportId = -1;
    int captureDevId = PJMEDIA_AUD_DEFAULT_CAPTURE_DEV;
    int playbackDevId = PJMEDIA_AUD_DEFAULT_PLAYBACK_DEV;
    int videoDevId = PJMEDIA_VID_DEFAULT_CAPTURE_DEV;
    double inputVolume = 1.0;
    double outputVolume = 1.0;
    int noiseSuppression = 50;
    QHash<QString, std::shared_ptr<OmasipAccount>> accounts;
    QHash<int, std::shared_ptr<OmasipCall>> calls;
    QHash<int, bool> mutedCalls;
    QHash<int, bool> heldCalls;
    QHash<int, bool> videoCalls;
    QList<SipDevice> pulseInputs;
    QList<SipDevice> pulseOutputs;
    QString defaultPulseSource;
    QString defaultPulseSink;
    bool usingPulse = false;
    OmasipLogWriter *logWriter = nullptr; // Owned by pj::Endpoint once registered.

    void sortDefaultFirst(QList<SipDevice> &list, const QString &defaultName) {
        if (defaultName.isEmpty())
            return;
        for (int i = 1; i < list.size(); ++i) {
            if (list[i].id == defaultName) {
                list.move(i, 0);
                break;
            }
        }
    }

    void probePulseDevices() {
        const QString pactl = QStandardPaths::findExecutable(QStringLiteral("pactl"));
        if (pactl.isEmpty())
            return;
        usingPulse = true;

        auto queryDefault = [this, pactl](const QString &cmd, bool isInput) {
            auto *proc = new QProcess(owner);
            QObject::connect(proc, &QProcess::finished, owner,
                             [this, proc, isInput](int code, QProcess::ExitStatus status) {
                                 const QString name = QString::fromUtf8(proc->readAllStandardOutput()).trimmed();
                                 proc->deleteLater();
                                 if (status != QProcess::NormalExit || code != 0 || name.isEmpty())
                                     return;
                                 if (isInput) {
                                     defaultPulseSource = name;
                                     sortDefaultFirst(pulseInputs, defaultPulseSource);
                                 } else {
                                     defaultPulseSink = name;
                                     sortDefaultFirst(pulseOutputs, defaultPulseSink);
                                 }
                                 emit owner->devicesChanged();
                             });
            proc->start(pactl, {cmd});
        };

        auto runPactl = [this, pactl](const QString &kind, bool isInput) {
            auto *proc = new QProcess(owner);
            QObject::connect(proc, &QProcess::finished, owner,
                             [this, proc, isInput](int code, QProcess::ExitStatus status) {
                                 const QByteArray raw = proc->readAllStandardOutput();
                                 proc->deleteLater();
                                 if (status != QProcess::NormalExit || code != 0)
                                     return;
                                 const QJsonDocument doc = QJsonDocument::fromJson(raw);
                                 if (!doc.isArray())
                                     return;

                                 QList<SipDevice> found;
                                 for (const QJsonValue &v : doc.array()) {
                                     const QJsonObject obj = v.toObject();
                                     const QString name = obj.value(QStringLiteral("name")).toString();
                                     if (name.isEmpty())
                                         continue;
                                     if (isInput && name.endsWith(QStringLiteral(".monitor")))
                                         continue;
                                     const QString desc = obj.value(QStringLiteral("description")).toString();
                                     found.append({name, desc.isEmpty() ? name : desc, isInput, !isInput, false});
                                 }
                                 if (isInput) {
                                     sortDefaultFirst(found, defaultPulseSource);
                                     pulseInputs = found;
                                 } else {
                                     sortDefaultFirst(found, defaultPulseSink);
                                     pulseOutputs = found;
                                 }
                                 emit owner->devicesChanged();
                             });
            proc->start(pactl, {QStringLiteral("--format=json"), QStringLiteral("list"), kind});
        };

        queryDefault(QStringLiteral("get-default-source"), true);
        queryDefault(QStringLiteral("get-default-sink"), false);
        runPactl(QStringLiteral("sources"), true);
        runPactl(QStringLiteral("sinks"), false);
    }

    int findAlsaGatewayDev(bool input) {
        int fallback = -1;
        try {
            const auto devs = endpoint.audDevManager().enumDev2();
            int bestPrio = 999;
            for (size_t i = 0; i < devs.size(); ++i) {
                const bool ok = input ? (devs[i].inputCount > 0) : (devs[i].outputCount > 0);
                if (!ok)
                    continue;
                const QString name = QString::fromStdString(devs[i].name);
                if (isVirtualAlsaPlugin(name))
                    continue;
                const int prio = devicePriority(name);
                if (prio < bestPrio) {
                    bestPrio = prio;
                    fallback = static_cast<int>(i);
                }
            }
        } catch (const pj::Error &) {
        }
        return fallback;
    }

    SipCallInfo snapshotCall(pj::Call &call, const QString &accountId, const QString &direction) const {
        SipCallInfo info;
        try {
            const pj::CallInfo ci = call.getInfo();
            info.callId = ci.id;
            info.accountId = accountId;
            info.remoteUri = QString::fromStdString(ci.remoteUri);
            info.remoteName = extractDisplayName(info.remoteUri);
            info.direction = direction;
            info.state = stateName(ci.state);
            info.muted = mutedCalls.value(ci.id, false);
            info.onHold = heldCalls.value(ci.id, false);
            info.videoEnabled = videoCalls.value(ci.id, false);
            info.durationSeconds = static_cast<int>(ci.connectDuration.sec);
            if (ci.lastStatusCode > 0)
                info.statusReason = QStringLiteral("%1 %2").arg(ci.lastStatusCode).arg(QString::fromStdString(ci.lastReason));
            else
                info.statusReason = QString::fromStdString(ci.lastReason);
        } catch (const pj::Error &) {
        }
        return info;
    }
};

namespace {

class OmasipLogWriter : public pj::LogWriter {
public:
    explicit OmasipLogWriter(PjsipEngine *owner) : m_owner(owner) {}
    void detach() { m_owner = nullptr; }

    void write(const pj::LogEntry &entry) override {
        const QString msg = QString::fromStdString(entry.msg).trimmed();
        PjsipEngine *owner = m_owner;
        if (msg.isEmpty() || !owner)
            return;
        QMetaObject::invokeMethod(
            owner, [owner, msg] { emit owner->sipLogLine(msg); }, Qt::QueuedConnection);
    }

private:
    std::atomic<PjsipEngine *> m_owner;
};

class OmasipCall : public pj::Call {
public:
    OmasipCall(pj::Account &acc, PjsipEngine::Impl *impl, QString accountId, QString direction,
               int callId = PJSUA_INVALID_ID)
        : pj::Call(acc, callId), m_impl(impl), m_accountId(std::move(accountId)), m_direction(std::move(direction)) {}

    void onCallState(pj::OnCallStateParam &) override {
        const SipCallInfo info = m_impl->snapshotCall(*this, m_accountId, m_direction);
        QMetaObject::invokeMethod(
            m_impl->owner,
            [impl = m_impl, info] {
                if (info.state == QStringLiteral("disconnected")) {
                    impl->calls.remove(info.callId);
                    impl->mutedCalls.remove(info.callId);
                    impl->heldCalls.remove(info.callId);
                    impl->videoCalls.remove(info.callId);
                }
                emit impl->owner->callStateChanged(info);
            },
            Qt::QueuedConnection);
    }

    void onCallMediaState(pj::OnCallMediaStateParam &) override {
        try {
            const pj::CallInfo ci = getInfo();
            for (unsigned i = 0; i < ci.media.size(); ++i) {
                if (ci.media[i].type == PJMEDIA_TYPE_AUDIO
                    && (ci.media[i].status == PJSUA_CALL_MEDIA_ACTIVE
                        || ci.media[i].status == PJSUA_CALL_MEDIA_REMOTE_HOLD)) {
                    pj::AudioMedia audMed = getAudioMedia(static_cast<int>(i));
                    pj::AudDevManager &mgr = m_impl->endpoint.audDevManager();
                    audMed.startTransmit(mgr.getPlaybackDevMedia());
                    if (!m_impl->mutedCalls.value(ci.id, false))
                        mgr.getCaptureDevMedia().startTransmit(audMed);
                }
            }
        } catch (const pj::Error &) {
        }
    }

    QString accountId() const { return m_accountId; }
    QString direction() const { return m_direction; }

private:
    PjsipEngine::Impl *m_impl;
    QString m_accountId;
    QString m_direction;
};

class OmasipAccount : public pj::Account {
public:
    OmasipAccount(PjsipEngine::Impl *impl, QString accountId) : m_impl(impl), m_accountId(std::move(accountId)) {}

    void onRegState(pj::OnRegStateParam &prm) override {
        QString state = QStringLiteral("unregistered");
        if (prm.code >= 200 && prm.code < 300)
            state = prm.expiration > 0 ? QStringLiteral("registered") : QStringLiteral("unregistered");
        else if (prm.code >= 100 && prm.code < 200)
            state = QStringLiteral("registering");
        else
            state = QStringLiteral("failed");

        const QString reason = QStringLiteral("%1 %2").arg(prm.code).arg(QString::fromStdString(prm.reason));
        QMetaObject::invokeMethod(
            m_impl->owner,
            [owner = m_impl->owner, id = m_accountId, state, reason] {
                emit owner->registrationStateChanged(id, state, reason);
            },
            Qt::QueuedConnection);
    }

    void onIncomingCall(pj::OnIncomingCallParam &iprm) override {
        auto call = std::make_shared<OmasipCall>(*this, m_impl, m_accountId, QStringLiteral("incoming"), iprm.callId);
        const SipCallInfo info = m_impl->snapshotCall(*call, m_accountId, QStringLiteral("incoming"));
        QMetaObject::invokeMethod(
            m_impl->owner,
            [impl = m_impl, call, info] {
                impl->calls.insert(info.callId, call);
                emit impl->owner->incomingCall(info);
            },
            Qt::QueuedConnection);
    }

    void onInstantMessage(pj::OnInstantMessageParam &prm) override {
        const QString fromUri = QString::fromStdString(prm.fromUri);
        const QString fromName = extractDisplayName(fromUri);
        const QString body = QString::fromStdString(prm.msgBody);
        QMetaObject::invokeMethod(
            m_impl->owner,
            [owner = m_impl->owner, id = m_accountId, fromUri, fromName, body] {
                emit owner->messageReceived(id, fromUri, fromName, body);
            },
            Qt::QueuedConnection);
    }

    void onInstantMessageStatus(pj::OnInstantMessageStatusParam &prm) override {
        const QString target = QString::fromStdString(prm.toUri);
        const bool ok = prm.code >= 200 && prm.code < 300;
        const QString reason = QStringLiteral("%1 %2").arg(prm.code).arg(QString::fromStdString(prm.reason));
        QMetaObject::invokeMethod(
            m_impl->owner,
            [owner = m_impl->owner, id = m_accountId, target, ok, reason] {
                emit owner->messageStatusChanged(id, target, ok, reason);
            },
            Qt::QueuedConnection);
    }

private:
    PjsipEngine::Impl *m_impl;
    QString m_accountId;
};

} // namespace

PjsipEngine::PjsipEngine(QObject *parent) : SipEngine(parent), m_impl(std::make_unique<Impl>()) {
    m_impl->owner = this;
}

PjsipEngine::~PjsipEngine() {
    shutdown();
}

bool PjsipEngine::initialize(QString *error) {
    if (m_impl->initialized)
        return true;
    try {
        m_impl->endpoint.libCreate();
        pj::EpConfig epCfg;
        const bool debugSip = qEnvironmentVariableIntValue("OMASIP_SIP_DEBUG") > 0;
        epCfg.logConfig.level = 4;
        epCfg.logConfig.consoleLevel = debugSip ? 4 : 0;
        m_impl->logWriter = new OmasipLogWriter(this);
        epCfg.logConfig.writer = m_impl->logWriter;
        epCfg.uaConfig.userAgent = "Omasip/0.1";
        epCfg.medConfig.ecOptions = PJMEDIA_ECHO_SPEEX | PJMEDIA_ECHO_USE_NOISE_SUPPRESSOR;
        epCfg.medConfig.ecTailLen = 100;
        m_impl->endpoint.libInit(epCfg);
        // Never silently switch UDP INVITEs > 1300 bytes to TCP when the
        // account is configured for UDP; PBXs that only open UDP 5060 drop TCP
        // SYNs and cause 408 Request Timeout on outgoing calls.
        pjsip_cfg()->endpt.disable_tcp_switch = PJ_TRUE;

        pj::TransportConfig udpCfg;
        udpCfg.port = 0;
        m_impl->udpTransportId = m_impl->endpoint.transportCreate(PJSIP_TRANSPORT_UDP, udpCfg);

        pj::TransportConfig tcpCfg;
        tcpCfg.port = 0;
        m_impl->tcpTransportId = m_impl->endpoint.transportCreate(PJSIP_TRANSPORT_TCP, tcpCfg);

        try {
            pj::TransportConfig tlsCfg;
            tlsCfg.port = 0;
            m_impl->tlsTransportId = m_impl->endpoint.transportCreate(PJSIP_TRANSPORT_TLS, tlsCfg);
        } catch (const pj::Error &) {
            m_impl->tlsTransportId = -1;
        }

        m_impl->endpoint.libStart();
        m_impl->initialized = true;

        // Default to PCMU, PCMA, G.729, GSM so outgoing UDP INVITE packets stay
        // compact and compatible with Asterisk/PJSIP PBXs; users can customize
        // the exact set and order in Preferences > Codecs.
        try {
            const auto codecs = m_impl->endpoint.codecEnum2();
            for (const auto &c : codecs) {
                const QString id = QString::fromStdString(c.codecId);
                int prio = 0;
                if (id.startsWith(QStringLiteral("PCMA/8000"), Qt::CaseInsensitive))
                    prio = 220;
                else if (id.startsWith(QStringLiteral("PCMU/8000"), Qt::CaseInsensitive))
                    prio = 215;
                else if (id.startsWith(QStringLiteral("G729/8000"), Qt::CaseInsensitive))
                    prio = 210;
                else if (id.startsWith(QStringLiteral("GSM/8000"), Qt::CaseInsensitive))
                    prio = 205;
                m_impl->endpoint.codecSetPriority(c.codecId, static_cast<pj_uint8_t>(prio));
            }
        } catch (const pj::Error &) {
        }

        // Route PJSIP's ALSA layer through PipeWire/default, and enumerate real
        // PipeWire/PulseAudio devices (Bluetooth headsets, USB mics, HDMI, etc.).
        const int inDev = m_impl->findAlsaGatewayDev(true);
        const int outDev = m_impl->findAlsaGatewayDev(false);
        if (inDev >= 0) {
            m_impl->captureDevId = inDev;
            try { m_impl->endpoint.audDevManager().setCaptureDev(inDev); } catch (const pj::Error &) {}
        }
        if (outDev >= 0) {
            m_impl->playbackDevId = outDev;
            try { m_impl->endpoint.audDevManager().setPlaybackDev(outDev); } catch (const pj::Error &) {}
        }
        m_impl->probePulseDevices();

        return true;
    } catch (const pj::Error &e) {
        if (error)
            *error = QString::fromStdString(e.info());
        return false;
    }
}

void PjsipEngine::shutdown() {
    if (!m_impl || !m_impl->initialized)
        return;
    if (m_impl->logWriter) {
        m_impl->logWriter->detach();
        m_impl->logWriter = nullptr;
    }
    try {
        m_impl->calls.clear();
        m_impl->accounts.clear();
        m_impl->endpoint.libDestroy();
    } catch (const pj::Error &) {
    }
    m_impl->initialized = false;
}

bool PjsipEngine::isRealEngine() const {
    return true;
}

QString PjsipEngine::engineName() const {
    return QStringLiteral("PJSIP %1").arg(QString::fromStdString(pj::Endpoint::instance().libVersion().full));
}

void PjsipEngine::registerAccount(const SipAccountConfig &config) {
    if (!m_impl->initialized)
        return;
    unregisterAccount(config.id);
    try {
        pj::AccountConfig acfg;
        QString uri = QStringLiteral("sip:%1@%2").arg(config.username, config.domain);
        if (!config.displayName.isEmpty())
            uri = QStringLiteral("\"%1\" <%2>").arg(config.displayName, uri);
        acfg.idUri = uri.toStdString();

        QString regUri = QStringLiteral("sip:%1").arg(config.domain);
        if (config.port > 0 && config.port != 5060)
            regUri += QStringLiteral(":%1").arg(config.port);
        if (config.transport == QStringLiteral("tcp"))
            regUri += QStringLiteral(";transport=tcp");
        else if (config.transport == QStringLiteral("tls"))
            regUri += QStringLiteral(";transport=tls");
        acfg.regConfig.registrarUri = regUri.toStdString();

        if (!config.outboundProxy.isEmpty())
            acfg.sipConfig.proxies.push_back(config.outboundProxy.toStdString());

        if (config.transport == QStringLiteral("tcp") && m_impl->tcpTransportId >= 0)
            acfg.sipConfig.transportId = m_impl->tcpTransportId;
        else if (config.transport == QStringLiteral("tls") && m_impl->tlsTransportId >= 0)
            acfg.sipConfig.transportId = m_impl->tlsTransportId;
        else if (m_impl->udpTransportId >= 0)
            acfg.sipConfig.transportId = m_impl->udpTransportId;

        acfg.regConfig.firstRetryIntervalSec = 5;
        acfg.regConfig.retryIntervalSec = 30;
        acfg.natConfig.contactRewriteUse = 1;
        acfg.natConfig.viaRewriteUse = 1;
        acfg.natConfig.sdpNatRewriteUse = 1;
        acfg.natConfig.udpKaIntervalSec = 15;
        acfg.natConfig.udpKaData = "\r\n";

        pj::AuthCredInfo cred("digest", "*", config.username.toStdString(), 0, config.password.toStdString());
        acfg.sipConfig.authCreds.push_back(cred);

        if (config.srtp == QStringLiteral("mandatory"))
            acfg.mediaConfig.srtpUse = PJMEDIA_SRTP_MANDATORY;
        else if (config.srtp == QStringLiteral("disabled"))
            acfg.mediaConfig.srtpUse = PJMEDIA_SRTP_DISABLED;
        else
            acfg.mediaConfig.srtpUse = PJMEDIA_SRTP_OPTIONAL;
        // Allow SRTP over UDP/TCP signaling too; PJSIP's default (1) rejects
        // non-TLS calls with PJSIP_ESESSIONINSECURE when SRTP is optional/mandatory.
        acfg.mediaConfig.srtpSecureSignaling = 0;

        acfg.videoConfig.autoShowIncoming = true;
        acfg.videoConfig.autoTransmitOutgoing = false;

        auto acc = std::make_shared<OmasipAccount>(m_impl.get(), config.id);
        acc->create(acfg);
        m_impl->accounts.insert(config.id, acc);
        emit registrationStateChanged(config.id, QStringLiteral("registering"), QString());
    } catch (const pj::Error &e) {
        emit registrationStateChanged(config.id, QStringLiteral("failed"), QString::fromStdString(e.info()));
    }
}

void PjsipEngine::unregisterAccount(const QString &accountId) {
    auto acc = m_impl->accounts.take(accountId);
    if (acc) {
        try {
            acc->setRegistration(false);
        } catch (const pj::Error &) {
        }
    }
    emit registrationStateChanged(accountId, QStringLiteral("unregistered"), QString());
}

int PjsipEngine::makeCall(const QString &accountId, const QString &targetUri, bool withVideo) {
    auto acc = m_impl->accounts.value(accountId);
    if (!acc) {
        emit engineError(QStringLiteral("SIP account is not registered."));
        return -1;
    }
    try {
        // Ensure a valid audio device is active before placing the call; if the
        // machine has no capture mic, fall back to null sound device so the SIP
        // INVITE still goes through instead of aborting.
        try {
            pj::AudDevManager &mgr = m_impl->endpoint.audDevManager();
            if (m_impl->captureDevId >= 0)
                mgr.setCaptureDev(m_impl->captureDevId);
            if (m_impl->playbackDevId >= 0)
                mgr.setPlaybackDev(m_impl->playbackDevId);
        } catch (const pj::Error &) {
            try {
                m_impl->endpoint.audDevManager().setNullDev();
            } catch (const pj::Error &) {
            }
        }

        auto call = std::make_shared<OmasipCall>(*acc, m_impl.get(), accountId, QStringLiteral("outgoing"));
        pj::CallOpParam prm(true);
        prm.opt.audioCount = 1;
        prm.opt.videoCount = withVideo ? 1 : 0;
        call->makeCall(targetUri.toStdString(), prm);
        const int id = call->getId();
        m_impl->calls.insert(id, call);
        m_impl->videoCalls.insert(id, withVideo);
        emit callStateChanged(m_impl->snapshotCall(*call, accountId, QStringLiteral("outgoing")));
        return id;
    } catch (const pj::Error &e) {
        emit engineError(QString::fromStdString(e.info()));
        return -1;
    }
}

void PjsipEngine::answerCall(int callId, bool withVideo) {
    auto call = m_impl->calls.value(callId);
    if (!call)
        return;
    try {
        pj::CallOpParam prm;
        prm.statusCode = PJSIP_SC_OK;
        prm.opt.audioCount = 1;
        prm.opt.videoCount = withVideo ? 1 : 0;
        m_impl->videoCalls.insert(callId, withVideo);
        call->answer(prm);
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::hangupCall(int callId) {
    auto call = m_impl->calls.value(callId);
    if (!call)
        return;
    try {
        pj::CallOpParam prm;
        call->hangup(prm);
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::setMuted(int callId, bool muted) {
    auto call = m_impl->calls.value(callId);
    if (!call)
        return;
    m_impl->mutedCalls.insert(callId, muted);
    try {
        const pj::CallInfo ci = call->getInfo();
        pj::AudDevManager &mgr = m_impl->endpoint.audDevManager();
        for (unsigned i = 0; i < ci.media.size(); ++i) {
            if (ci.media[i].type == PJMEDIA_TYPE_AUDIO && ci.media[i].status == PJSUA_CALL_MEDIA_ACTIVE) {
                pj::AudioMedia audMed = call->getAudioMedia(static_cast<int>(i));
                if (muted)
                    mgr.getCaptureDevMedia().stopTransmit(audMed);
                else
                    mgr.getCaptureDevMedia().startTransmit(audMed);
            }
        }
    } catch (const pj::Error &) {
    }
    emit callStateChanged(m_impl->snapshotCall(*call, call->accountId(), call->direction()));
}

void PjsipEngine::setHold(int callId, bool hold) {
    auto call = m_impl->calls.value(callId);
    if (!call)
        return;
    m_impl->heldCalls.insert(callId, hold);
    try {
        pj::CallOpParam prm(true);
        if (hold)
            call->setHold(prm);
        else {
            prm.opt.flag = PJSUA_CALL_UNHOLD;
            call->reinvite(prm);
        }
    } catch (const pj::Error &) {
    }
    emit callStateChanged(m_impl->snapshotCall(*call, call->accountId(), call->direction()));
}

void PjsipEngine::sendDtmf(int callId, const QString &digits) {
    auto call = m_impl->calls.value(callId);
    if (!call)
        return;
    try {
        call->dialDtmf(digits.toStdString());
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::blindTransfer(int callId, const QString &targetUri) {
    auto call = m_impl->calls.value(callId);
    if (!call)
        return;
    try {
        pj::CallOpParam prm;
        call->xfer(targetUri.toStdString(), prm);
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::attendedTransfer(int callId, int targetCallId) {
    auto call = m_impl->calls.value(callId);
    auto target = m_impl->calls.value(targetCallId);
    if (!call || !target)
        return;
    try {
        pj::CallOpParam prm;
        call->xferReplaces(*target, prm);
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::setVideoEnabled(int callId, bool enabled) {
    auto call = m_impl->calls.value(callId);
    if (!call)
        return;
    m_impl->videoCalls.insert(callId, enabled);
    try {
        pj::CallVidSetStreamParam prm;
        call->vidSetStream(enabled ? PJSUA_CALL_VID_STRM_START_TRANSMIT : PJSUA_CALL_VID_STRM_STOP_TRANSMIT, prm);
    } catch (const pj::Error &) {
    }
    emit callStateChanged(m_impl->snapshotCall(*call, call->accountId(), call->direction()));
}

void PjsipEngine::sendMessage(const QString &accountId, const QString &targetUri, const QString &body) {
    auto acc = m_impl->accounts.value(accountId);
    if (!acc)
        return;
    try {
        pj::BuddyConfig bcfg;
        bcfg.uri = targetUri.toStdString();
        bcfg.subscribe = false;
        pj::Buddy buddy;
        buddy.create(*acc, bcfg);
        pj::SendInstantMessageParam prm;
        prm.content = body.toStdString();
        buddy.sendInstantMessage(prm);
    } catch (const pj::Error &e) {
        emit messageStatusChanged(accountId, targetUri, false, QString::fromStdString(e.info()));
    }
}

QList<SipDevice> PjsipEngine::audioInputDevices() const {
    if (m_impl->usingPulse)
        return m_impl->pulseInputs;
    QList<SipDevice> list;
    if (!m_impl->initialized)
        return list;
    try {
        const auto devs = m_impl->endpoint.audDevManager().enumDev2();
        for (size_t i = 0; i < devs.size(); ++i) {
            if (devs[i].inputCount > 0) {
                const QString name = QString::fromStdString(devs[i].name);
                if (!isVirtualAlsaPlugin(name))
                    list.append({QString::number(i), name, true, false, false});
            }
        }
        std::stable_sort(list.begin(), list.end(), [](const SipDevice &a, const SipDevice &b) {
            return devicePriority(a.name) < devicePriority(b.name);
        });
    } catch (const pj::Error &) {
    }
    return list;
}

QList<SipDevice> PjsipEngine::audioOutputDevices() const {
    if (m_impl->usingPulse)
        return m_impl->pulseOutputs;
    QList<SipDevice> list;
    if (!m_impl->initialized)
        return list;
    try {
        const auto devs = m_impl->endpoint.audDevManager().enumDev2();
        for (size_t i = 0; i < devs.size(); ++i) {
            if (devs[i].outputCount > 0) {
                const QString name = QString::fromStdString(devs[i].name);
                if (!isVirtualAlsaPlugin(name))
                    list.append({QString::number(i), name, false, true, false});
            }
        }
        std::stable_sort(list.begin(), list.end(), [](const SipDevice &a, const SipDevice &b) {
            return devicePriority(a.name) < devicePriority(b.name);
        });
    } catch (const pj::Error &) {
    }
    return list;
}

QList<SipDevice> PjsipEngine::videoCaptureDevices() const {
    QList<SipDevice> list;
    if (!m_impl->initialized)
        return list;
    try {
        const auto devs = m_impl->endpoint.vidDevManager().enumDev2();
        for (const auto &dev : devs) {
            if (dev.dir & PJMEDIA_DIR_CAPTURE) {
                const QString name = QString::fromStdString(dev.name);
                if (name.contains(QStringLiteral("Colorbar"), Qt::CaseInsensitive)
                    || name.compare(QStringLiteral("Null"), Qt::CaseInsensitive) == 0) {
                    continue;
                }
                list.append({QString::number(dev.id), name, false, false, true});
            }
        }
    } catch (const pj::Error &) {
    }
    return list;
}

void PjsipEngine::setAudioInputDevice(const QString &deviceId) {
    if (!m_impl->initialized)
        return;
    if (m_impl->usingPulse) {
        qputenv("PULSE_SOURCE", deviceId.toUtf8());
        const QString pactl = QStandardPaths::findExecutable(QStringLiteral("pactl"));
        if (!pactl.isEmpty() && !deviceId.isEmpty())
            QProcess::startDetached(pactl, {QStringLiteral("set-default-source"), deviceId});
        return;
    }
    bool ok = false;
    const int id = deviceId.toInt(&ok);
    if (!ok)
        return;
    m_impl->captureDevId = id;
    try {
        m_impl->endpoint.audDevManager().setCaptureDev(id);
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::setAudioOutputDevice(const QString &deviceId) {
    if (!m_impl->initialized)
        return;
    if (m_impl->usingPulse) {
        qputenv("PULSE_SINK", deviceId.toUtf8());
        const QString pactl = QStandardPaths::findExecutable(QStringLiteral("pactl"));
        if (!pactl.isEmpty() && !deviceId.isEmpty())
            QProcess::startDetached(pactl, {QStringLiteral("set-default-sink"), deviceId});
        return;
    }
    bool ok = false;
    const int id = deviceId.toInt(&ok);
    if (!ok)
        return;
    m_impl->playbackDevId = id;
    try {
        m_impl->endpoint.audDevManager().setPlaybackDev(id);
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::setVideoCaptureDevice(const QString &deviceId) {
    bool ok = false;
    const int id = deviceId.toInt(&ok);
    if (ok)
        m_impl->videoDevId = id;
}

void PjsipEngine::refreshDevices() {
    if (!m_impl->initialized)
        return;
    try {
        m_impl->endpoint.audDevManager().refreshDevs();
        m_impl->endpoint.vidDevManager().refreshDevs();
    } catch (const pj::Error &) {
    }
    m_impl->probePulseDevices();
    emit devicesChanged();
}

QList<SipCodec> PjsipEngine::audioCodecs() const {
    QList<SipCodec> list;
    if (!m_impl->initialized)
        return list;
    try {
        const auto codecs = m_impl->endpoint.codecEnum2();
        for (const auto &c : codecs)
            list.append({QString::fromStdString(c.codecId), static_cast<int>(c.priority), c.priority > 0});
    } catch (const pj::Error &) {
    }
    return list;
}

void PjsipEngine::setCodecPriority(const QString &codecId, int priority) {
    if (!m_impl->initialized)
        return;
    try {
        m_impl->endpoint.codecSetPriority(codecId.toStdString(),
                                          static_cast<pj_uint8_t>(qBound(0, priority, 255)));
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::setInputVolume(double volume) {
    m_impl->inputVolume = qBound(0.0, volume, 1.5);
    if (!m_impl->initialized)
        return;
    try {
        m_impl->endpoint.audDevManager().getCaptureDevMedia().adjustTxLevel(static_cast<float>(m_impl->inputVolume));
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::setOutputVolume(double volume) {
    m_impl->outputVolume = qBound(0.0, volume, 1.5);
    if (!m_impl->initialized)
        return;
    try {
        m_impl->endpoint.audDevManager().getPlaybackDevMedia().adjustRxLevel(static_cast<float>(m_impl->outputVolume));
    } catch (const pj::Error &) {
    }
}

void PjsipEngine::setNoiseSuppression(int levelPercent) {
    m_impl->noiseSuppression = qBound(0, levelPercent, 100);
    if (!m_impl->initialized)
        return;
    try {
        // Scale Speex echo/noise suppressor tail length with the slider (0 disables).
        const unsigned tail = m_impl->noiseSuppression == 0 ? 0u : static_cast<unsigned>(40 + m_impl->noiseSuppression * 2);
        const unsigned opts = m_impl->noiseSuppression == 0
            ? 0u
            : static_cast<unsigned>(PJMEDIA_ECHO_SPEEX | PJMEDIA_ECHO_USE_NOISE_SUPPRESSOR
                                    | (m_impl->noiseSuppression >= 65 ? PJMEDIA_ECHO_AGGRESSIVENESS_AGGRESSIVE
                                                                      : PJMEDIA_ECHO_AGGRESSIVENESS_DEFAULT));
        m_impl->endpoint.audDevManager().setEcOptions(tail, opts);
    } catch (const pj::Error &) {
    }
}

#else

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>

struct PjsipEngine::Impl {
    PjsipEngine *owner = nullptr;
    QList<SipDevice> inputs;
    QList<SipDevice> outputs;
    QList<SipDevice> videos;
    QString selectedInput;
    QString selectedOutput;
    QString selectedVideo;

    void probeVideoDevices() {
        QList<SipDevice> found;
        QSet<QString> seenNames;
        QDir v4l(QStringLiteral("/sys/class/video4linux"));
        for (const QString &entry : v4l.entryList({QStringLiteral("video*")}, QDir::Dirs, QDir::Name)) {
            QFile nameFile(v4l.filePath(entry + QStringLiteral("/name")));
            if (!nameFile.open(QIODevice::ReadOnly))
                continue;
            const QString label = QString::fromUtf8(nameFile.readAll()).trimmed();
            if (label.isEmpty() || seenNames.contains(label))
                continue;
            seenNames.insert(label);
            found.append({QStringLiteral("/dev/") + entry, label, false, false, true});
        }
        videos = found;
    }

    void probePulseDevices() {
        const QString pactl = QStandardPaths::findExecutable(QStringLiteral("pactl"));
        if (pactl.isEmpty())
            return;

        auto runPactl = [this, pactl](const QString &kind, bool isInput) {
            auto *proc = new QProcess(owner);
            QObject::connect(proc, &QProcess::finished, owner, [this, proc, isInput](int code, QProcess::ExitStatus status) {
                const QByteArray raw = proc->readAllStandardOutput();
                proc->deleteLater();
                if (status != QProcess::NormalExit || code != 0)
                    return;
                const QJsonDocument doc = QJsonDocument::fromJson(raw);
                if (!doc.isArray())
                    return;

                QList<SipDevice> found;
                for (const QJsonValue &v : doc.array()) {
                    const QJsonObject obj = v.toObject();
                    const QString name = obj.value(QStringLiteral("name")).toString();
                    if (name.isEmpty())
                        continue;
                    if (isInput && name.endsWith(QStringLiteral(".monitor")))
                        continue;
                    const QString desc = obj.value(QStringLiteral("description")).toString();
                    found.append({name, desc.isEmpty() ? name : desc, isInput, !isInput, false});
                }
                if (isInput)
                    inputs = found;
                else
                    outputs = found;
                emit owner->devicesChanged();
            });
            proc->start(pactl, {QStringLiteral("--format=json"), QStringLiteral("list"), kind});
        };

        runPactl(QStringLiteral("sources"), true);
        runPactl(QStringLiteral("sinks"), false);
    }
};

PjsipEngine::PjsipEngine(QObject *parent) : SipEngine(parent), m_impl(std::make_unique<Impl>()) {
    m_impl->owner = this;
}

PjsipEngine::~PjsipEngine() = default;

bool PjsipEngine::initialize(QString *error) {
    refreshDevices();
    if (error)
        *error = QStringLiteral("libpjproject is not installed; rebuild with pjproject to place live SIP calls.");
    return false;
}

void PjsipEngine::shutdown() {}
bool PjsipEngine::isRealEngine() const { return false; }
QString PjsipEngine::engineName() const { return QStringLiteral("PJSIP (not linked)"); }
void PjsipEngine::registerAccount(const SipAccountConfig &) {}
void PjsipEngine::unregisterAccount(const QString &) {}
int PjsipEngine::makeCall(const QString &, const QString &, bool) { return -1; }
void PjsipEngine::answerCall(int, bool) {}
void PjsipEngine::hangupCall(int) {}
void PjsipEngine::setMuted(int, bool) {}
void PjsipEngine::setHold(int, bool) {}
void PjsipEngine::sendDtmf(int, const QString &) {}
void PjsipEngine::blindTransfer(int, const QString &) {}
void PjsipEngine::attendedTransfer(int, int) {}
void PjsipEngine::setVideoEnabled(int, bool) {}
void PjsipEngine::sendMessage(const QString &, const QString &, const QString &) {}
QList<SipDevice> PjsipEngine::audioInputDevices() const { return m_impl->inputs; }
QList<SipDevice> PjsipEngine::audioOutputDevices() const { return m_impl->outputs; }
QList<SipDevice> PjsipEngine::videoCaptureDevices() const { return m_impl->videos; }
void PjsipEngine::setAudioInputDevice(const QString &deviceId) { m_impl->selectedInput = deviceId; }
void PjsipEngine::setAudioOutputDevice(const QString &deviceId) { m_impl->selectedOutput = deviceId; }
void PjsipEngine::setVideoCaptureDevice(const QString &deviceId) { m_impl->selectedVideo = deviceId; }
void PjsipEngine::refreshDevices() {
    m_impl->probeVideoDevices();
    m_impl->probePulseDevices();
    emit devicesChanged();
}

QList<SipCodec> PjsipEngine::audioCodecs() const { return {}; }
void PjsipEngine::setCodecPriority(const QString &, int) {}
void PjsipEngine::setInputVolume(double) {}
void PjsipEngine::setOutputVolume(double) {}
void PjsipEngine::setNoiseSuppression(int) {}

#endif
