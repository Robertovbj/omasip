#include "tray.h"

#include <QCoreApplication>
#ifdef OMASIP_HAS_DBUS
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#endif

TrayIcon::TrayIcon(QObject *parent)
    : QObject(parent),
      m_serviceName(QStringLiteral("org.kde.StatusNotifierItem-%1-1").arg(QCoreApplication::applicationPid())) {
#ifdef OMASIP_HAS_DBUS
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;
    if (bus.registerService(m_serviceName)
        && bus.registerObject(QStringLiteral("/StatusNotifierItem"), this,
                              QDBusConnection::ExportAllProperties | QDBusConnection::ExportScriptableSlots
                                  | QDBusConnection::ExportAllSignals)) {
        m_registered = true;
        registerWithWatcher();
    }
#endif
}

TrayIcon::~TrayIcon() {
#ifdef OMASIP_HAS_DBUS
    if (!m_registered)
        return;
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.unregisterObject(QStringLiteral("/StatusNotifierItem"));
    bus.unregisterService(m_serviceName);
#endif
}

void TrayIcon::setStatusText(const QString &status, const QString &tooltip) {
    if (m_status != status) {
        m_status = status;
        emit NewStatus(m_status);
    }
    if (!tooltip.isEmpty() && m_title != tooltip) {
        m_title = tooltip;
        emit NewTitle();
    }
}

void TrayIcon::Activate(int, int) {
    emit activateRequested();
}

void TrayIcon::SecondaryActivate(int, int) {
    emit activateRequested();
}

void TrayIcon::ContextMenu(int, int) {
    emit activateRequested();
}

void TrayIcon::registerWithWatcher() {
#ifdef OMASIP_HAS_DBUS
    QDBusMessage call = QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.StatusNotifierWatcher"), QStringLiteral("/StatusNotifierWatcher"),
        QStringLiteral("org.kde.StatusNotifierWatcher"), QStringLiteral("RegisterStatusNotifierItem"));
    call << m_serviceName;
    QDBusConnection::sessionBus().asyncCall(call);
#endif
}
