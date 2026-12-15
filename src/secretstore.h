#pragma once

#include <QObject>
#include <QString>
#include <functional>

// Keeps SIP account passwords in the system credential store via secret-tool.
// Operations complete asynchronously so unlocking the keyring never blocks UI.
class SecretStore : public QObject {
    Q_OBJECT

public:
    using LookupDone = std::function<void(const QString &password, const QString &error)>;
    using Done = std::function<void(const QString &error)>;

    explicit SecretStore(QObject *parent = nullptr, const QString &secretTool = {});

    virtual void lookup(const QString &accountId, LookupDone done);
    virtual void store(const QString &accountId, const QString &password, Done done);
    virtual void clear(const QString &accountId, Done done);

private:
    void run(const QStringList &arguments, const QByteArray &input,
             std::function<void(int exitCode, const QByteArray &out, const QString &error)> done);

    QString m_secretTool;
};
