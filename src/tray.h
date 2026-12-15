#pragma once

#include <QObject>
#include <QString>

// Minimal StatusNotifierItem over D-Bus so Omasip integrates with Waybar and
// Omarchy's top bar without pulling in QtWidgets.
class TrayIcon : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.StatusNotifierItem")
    Q_PROPERTY(QString Category READ category)
    Q_PROPERTY(QString Id READ id)
    Q_PROPERTY(QString Title READ title)
    Q_PROPERTY(QString Status READ status)
    Q_PROPERTY(QString IconName READ iconName)
    Q_PROPERTY(bool ItemIsMenu READ itemIsMenu)

public:
    explicit TrayIcon(QObject *parent = nullptr);
    ~TrayIcon() override;

    void setStatusText(const QString &status, const QString &tooltip);

    QString category() const { return QStringLiteral("Communications"); }
    QString id() const { return QStringLiteral("omasip"); }
    QString title() const { return m_title; }
    QString status() const { return m_status; }
    QString iconName() const { return QStringLiteral("omasip"); }
    bool itemIsMenu() const { return false; }

public slots:
    Q_SCRIPTABLE void Activate(int x, int y);
    Q_SCRIPTABLE void SecondaryActivate(int x, int y);
    Q_SCRIPTABLE void ContextMenu(int x, int y);

signals:
    void activateRequested();
    void NewTitle();
    void NewStatus(const QString &status);

private:
    void registerWithWatcher();

    QString m_serviceName;
    QString m_title = QStringLiteral("Omasip");
    QString m_status = QStringLiteral("Active");
    bool m_registered = false;
};
