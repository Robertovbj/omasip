#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QPointer>
#include <QSettings>
#include <QTimer>
#include <QVariantMap>

class QNetworkReply;

// Checks GitHub releases for newer Omasip versions on builds not managed by a
// package manager: AppImage replaces itself atomically, the Windows installer
// runs quietly with /relaunch=1, and portable/macOS/Android builds open the
// release page. Every download is verified against SHA256SUMS before use.
class Updater : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool supported READ supported CONSTANT)
    Q_PROPERTY(bool canInstall READ canInstall CONSTANT)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(QString latestVersion READ latestVersion NOTIFY changed)
    Q_PROPERTY(bool available READ available NOTIFY changed)
    // idle, downloading, installing or failed.
    Q_PROPERTY(QString state READ state NOTIFY changed)
    Q_PROPERTY(qreal progress READ progress NOTIFY changed)
    Q_PROPERTY(QString errorText READ errorText NOTIFY changed)
    // "", checking, current, found or failed.
    Q_PROPERTY(QString checkState READ checkState NOTIFY changed)
    Q_PROPERTY(QString checkError READ checkError NOTIFY changed)
    Q_PROPERTY(QString currentVersion READ currentVersion CONSTANT)

public:
    enum class Kind { None, AppImage, WindowsInstalled, WindowsPortable, MacOS, Android };

    explicit Updater(const QString &settingsFile = {}, QObject *parent = nullptr);
    Updater(Kind kind, const QString &settingsFile, const QString &releaseApi, const QString &currentVersion,
            QObject *parent = nullptr);

    bool supported() const { return m_kind != Kind::None; }
    bool canInstall() const { return m_kind == Kind::AppImage || m_kind == Kind::WindowsInstalled; }
    bool enabled() const { return m_enabled; }
    void setEnabled(bool enabled);
    QString latestVersion() const { return m_latest; }
    bool available() const { return !m_latest.isEmpty() && !m_dismissed; }
    QString state() const { return m_state; }
    qreal progress() const { return m_progress; }
    QString errorText() const { return m_error; }
    QString checkState() const { return m_checkState; }
    QString checkError() const { return m_checkError; }
    QString currentVersion() const { return m_current; }

    static bool isNewer(const QString &tag, const QString &current);
    static QString listedHash(const QByteArray &sums, const QString &name);

    Q_INVOKABLE void check();
    Q_INVOKABLE void checkNow();
    Q_INVOKABLE void update();
    Q_INVOKABLE void dismiss();

signals:
    void enabledChanged();
    void changed();
    void restartRequested();

private:
    void start();
    void request();
    void received(QNetworkReply *reply);
    void fail(const QString &text);
    void install(const QString &file);
    QString assetName() const;

    Kind m_kind;
    QSettings m_settings;
    QString m_releaseApi;
    QString m_current;
    bool m_enabled = true;
    QString m_latest;
    QString m_pageUrl;
    QVariantMap m_assets;
    bool m_dismissed = false;
    QString m_state = QStringLiteral("idle");
    qreal m_progress = 0;
    QString m_error;
    QString m_checkState;
    QString m_checkError;
    QNetworkAccessManager m_network;
    QPointer<QNetworkReply> m_checking;
    QTimer m_daily;
};
