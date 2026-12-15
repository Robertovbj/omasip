#include "secretstore.h"

#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>

SecretStore::SecretStore(QObject *parent, const QString &secretTool)
    : QObject(parent),
      m_secretTool(secretTool.isEmpty() ? QStandardPaths::findExecutable(QStringLiteral("secret-tool")) : secretTool) {}

void SecretStore::lookup(const QString &accountId, LookupDone done) {
    run({QStringLiteral("lookup"), QStringLiteral("service"), QStringLiteral("omasip"),
         QStringLiteral("account"), accountId},
        {}, [done](int code, const QByteArray &out, const QString &error) {
            if (!error.isEmpty())
                done({}, error);
            else
                done(code == 0 ? QString::fromUtf8(out) : QString(), {});
        });
}

void SecretStore::store(const QString &accountId, const QString &password, Done done) {
    run({QStringLiteral("store"), QStringLiteral("--label"), tr("Omasip password for %1").arg(accountId),
         QStringLiteral("service"), QStringLiteral("omasip"), QStringLiteral("account"), accountId},
        password.toUtf8(), [done](int code, const QByteArray &, const QString &error) {
            done(!error.isEmpty() ? error : code == 0 ? QString() : tr("The keyring refused to save the password."));
        });
}

void SecretStore::clear(const QString &accountId, Done done) {
    run({QStringLiteral("clear"), QStringLiteral("service"), QStringLiteral("omasip"),
         QStringLiteral("account"), accountId},
        {}, [done](int, const QByteArray &, const QString &error) { done(error); });
}

void SecretStore::run(const QStringList &arguments, const QByteArray &input,
                      std::function<void(int, const QByteArray &, const QString &)> done) {
    if (m_secretTool.isEmpty() || !QFileInfo(m_secretTool).isExecutable()) {
        done(-1, {}, tr("secret-tool is missing, so passwords cannot be stored in the keyring."));
        return;
    }

    auto *process = new QProcess(this);
    connect(process, &QProcess::errorOccurred, this, [process, done](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart)
            return;
        done(-1, {}, tr("Couldn't start secret-tool: %1").arg(process->errorString()));
        process->deleteLater();
    });
    connect(process, &QProcess::finished, this, [process, done](int code, QProcess::ExitStatus status) {
        const QString error = status == QProcess::NormalExit ? QString() : tr("secret-tool stopped unexpectedly.");
        done(code, process->readAllStandardOutput(), error);
        process->deleteLater();
    });
    process->start(m_secretTool, arguments);
    if (!input.isEmpty())
        process->write(input);
    process->closeWriteChannel();
}
