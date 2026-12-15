#pragma once

#include <QList>
#include <QString>

#include "sipengine.h"

// Persists SIP account metadata atomically as JSON. Passwords are never
// written to disk; SecretStore keeps them in the system keyring.
class AccountStore {
public:
    explicit AccountStore(const QString &filePath = {});

    QList<SipAccountConfig> load() const;
    bool save(const QList<SipAccountConfig> &accounts, QString *error = nullptr) const;
    QString path() const { return m_path; }

private:
    QString m_path;
};
