#include "notifier.h"

#ifdef OMASIP_HAS_DBUS
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDir>
#include <QFileInfo>
#include <QVariantMap>

namespace {

constexpr const char *Service = "org.freedesktop.Notifications";
constexpr const char *Path = "/org/freedesktop/Notifications";

QString appIcon() {
    const QString appDir = qEnvironmentVariable("APPDIR");
    if (!appDir.isEmpty()) {
        const QString file = QDir(appDir).filePath(QStringLiteral("usr/share/icons/hicolor/scalable/apps/omasip.svg"));
        if (QFileInfo::exists(file))
            return file;
    }
    return QStringLiteral("omasip");
}

} // namespace

Notifier::Notifier(QObject *parent) : QObject(parent) {
    QDBusConnection::sessionBus().connect(Service, Path, Service, QStringLiteral("ActionInvoked"), this,
                                          SLOT(onActionInvoked(uint, QString)));
}

void Notifier::notify(const QString &key, const QString &title, const QString &body, bool urgent) {
    QVariantMap hints{{QStringLiteral("desktop-entry"), QStringLiteral("omasip")}};
    if (urgent)
        hints.insert(QStringLiteral("urgency"), static_cast<uchar>(2));

    QDBusMessage call = QDBusMessage::createMethodCall(Service, Path, Service, QStringLiteral("Notify"));
    call << QStringLiteral("Omasip") << m_ids.value(key, 0u) << appIcon() << title << body
         << QStringList{QStringLiteral("default"), tr("Open")} << hints << (urgent ? 0 : -1);

    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, key](QDBusPendingCallWatcher *w) {
        QDBusPendingReply<uint> reply = *w;
        w->deleteLater();
        if (reply.isError())
            return;
        m_ids.insert(key, reply.value());
        m_keys.insert(reply.value(), key);
    });
}

void Notifier::close(const QString &key) {
    const uint id = m_ids.take(key);
    if (id == 0)
        return;
    m_keys.remove(id);
    QDBusMessage call = QDBusMessage::createMethodCall(Service, Path, Service, QStringLiteral("CloseNotification"));
    call << id;
    QDBusConnection::sessionBus().asyncCall(call);
}
#else
Notifier::Notifier(QObject *parent) : QObject(parent) {}
void Notifier::notify(const QString &, const QString &, const QString &, bool) {}
void Notifier::close(const QString &) {}
#endif

void Notifier::onActionInvoked(uint id, const QString &) {
    if (m_keys.contains(id))
        emit activated(m_keys.value(id));
}
