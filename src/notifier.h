#pragma once

#include <QHash>
#include <QObject>
#include <QString>

// Desktop notifications through org.freedesktop.Notifications over D-Bus.
class Notifier : public QObject {
    Q_OBJECT

public:
    explicit Notifier(QObject *parent = nullptr);

    void notify(const QString &key, const QString &title, const QString &body, bool urgent = false);
    void close(const QString &key);

signals:
    void activated(const QString &key);

private slots:
    void onActionInvoked(uint id, const QString &action);

private:
    QHash<uint, QString> m_keys;
    QHash<QString, uint> m_ids;
};
