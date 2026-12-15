#include "accountstore.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>

AccountStore::AccountStore(const QString &filePath) : m_path(filePath) {
    if (m_path.isEmpty()) {
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
        QDir().mkpath(dir);
        m_path = QDir(dir).filePath(QStringLiteral("accounts.json"));
    } else {
        QDir().mkpath(QFileInfo(m_path).absolutePath());
    }
}

QList<SipAccountConfig> AccountStore::load() const {
    QList<SipAccountConfig> accounts;
    QFile file(m_path);
    if (!file.open(QIODevice::ReadOnly))
        return accounts;

    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    if (!doc.isArray())
        return accounts;

    for (const QJsonValue &val : doc.array()) {
        const QJsonObject obj = val.toObject();
        SipAccountConfig cfg;
        cfg.id = obj.value(QStringLiteral("id")).toString();
        cfg.displayName = obj.value(QStringLiteral("displayName")).toString();
        cfg.username = obj.value(QStringLiteral("username")).toString();
        cfg.domain = obj.value(QStringLiteral("domain")).toString();
        cfg.transport = obj.value(QStringLiteral("transport")).toString(QStringLiteral("udp"));
        cfg.port = obj.value(QStringLiteral("port")).toInt(5060);
        cfg.outboundProxy = obj.value(QStringLiteral("outboundProxy")).toString();
        cfg.stunServer = obj.value(QStringLiteral("stunServer")).toString();
        cfg.srtp = obj.value(QStringLiteral("srtp")).toString(QStringLiteral("optional"));
        cfg.autoRegister = obj.value(QStringLiteral("autoRegister")).toBool(true);
        cfg.enabled = obj.value(QStringLiteral("enabled")).toBool(true);
        if (!cfg.id.isEmpty())
            accounts.append(cfg);
    }
    return accounts;
}

bool AccountStore::save(const QList<SipAccountConfig> &accounts, QString *error) const {
    QJsonArray array;
    for (const SipAccountConfig &cfg : accounts) {
        array.append(QJsonObject{
            {QStringLiteral("id"), cfg.id},
            {QStringLiteral("displayName"), cfg.displayName},
            {QStringLiteral("username"), cfg.username},
            {QStringLiteral("domain"), cfg.domain},
            {QStringLiteral("transport"), cfg.transport},
            {QStringLiteral("port"), cfg.port},
            {QStringLiteral("outboundProxy"), cfg.outboundProxy},
            {QStringLiteral("stunServer"), cfg.stunServer},
            {QStringLiteral("srtp"), cfg.srtp},
            {QStringLiteral("autoRegister"), cfg.autoRegister},
            {QStringLiteral("enabled"), cfg.enabled},
        });
    }

    QSaveFile file(m_path);
    file.setDirectWriteFallback(false);
    if (!file.open(QIODevice::WriteOnly)) {
        if (error)
            *error = file.errorString();
        return false;
    }
    const QByteArray data = QJsonDocument(array).toJson(QJsonDocument::Indented);
    if (file.write(data) != data.size() || !file.commit()) {
        if (error)
            *error = file.errorString();
        return false;
    }
    return true;
}
