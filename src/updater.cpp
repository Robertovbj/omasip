#include "updater.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#if QT_CONFIG(process)
#include <QProcess>
#endif
#include <QStandardPaths>
#include <QUrl>
#include <QVersionNumber>
#include <cstdio>
#include <memory>

#ifdef Q_OS_WIN
#include <windows.h>
#include <shellapi.h>
#endif

static const char *ReleaseApi = "https://api.github.com/repos/higorhgon/omasip/releases/latest";

static QString defaultSettingsFile() {
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    QDir().mkpath(dir);
    return QDir(dir).filePath(QStringLiteral("omasip.conf"));
}

static Updater::Kind detectKind() {
#ifdef Q_OS_WIN
    return QFile::exists(QCoreApplication::applicationDirPath() + "/unins000.exe")
               ? Updater::Kind::WindowsInstalled : Updater::Kind::WindowsPortable;
#elif defined(Q_OS_MACOS)
    return Updater::Kind::MacOS;
#elif defined(Q_OS_ANDROID)
    return Updater::Kind::Android;
#elif defined(Q_OS_LINUX)
    const QString image = qEnvironmentVariable("APPIMAGE");
    return !image.isEmpty() && QFileInfo(image).isFile() ? Updater::Kind::AppImage : Updater::Kind::None;
#else
    return Updater::Kind::None;
#endif
}

Updater::Updater(const QString &settingsFile, QObject *parent)
    : Updater(detectKind(), settingsFile.isEmpty() ? defaultSettingsFile() : settingsFile,
              ReleaseApi, QCoreApplication::applicationVersion(), parent) {
    start();
}

Updater::Updater(Kind kind, const QString &settingsFile, const QString &releaseApi, const QString &currentVersion,
                 QObject *parent)
    : QObject(parent),
      m_kind(kind),
      m_settings(settingsFile, QSettings::IniFormat),
      m_releaseApi(releaseApi),
      m_current(currentVersion.isEmpty() ? QStringLiteral("0.1.0") : currentVersion) {
    m_enabled = m_settings.value(QStringLiteral("updates/check"), true).toBool();
    m_daily.setInterval(24 * 60 * 60 * 1000);
    connect(&m_daily, &QTimer::timeout, this, &Updater::check);
}

void Updater::start() {
    if (!supported() || !m_enabled)
        return;
    QTimer::singleShot(15000, this, &Updater::check);
    m_daily.start();
}

void Updater::setEnabled(bool enabled) {
    if (enabled == m_enabled)
        return;
    m_enabled = enabled;
    m_settings.setValue(QStringLiteral("updates/check"), enabled);
    if (enabled) {
        check();
        m_daily.start();
    } else {
        m_daily.stop();
    }
    emit enabledChanged();
}

bool Updater::isNewer(const QString &tag, const QString &current) {
    QString version = tag.trimmed();
    if (version.startsWith(QLatin1Char('v')) || version.startsWith(QLatin1Char('V')))
        version.remove(0, 1);
    const QVersionNumber latest = QVersionNumber::fromString(version);
    return !latest.isNull() && latest > QVersionNumber::fromString(current);
}

QString Updater::listedHash(const QByteArray &sums, const QString &name) {
    for (const QByteArray &line : sums.split('\n')) {
        const QString text = QString::fromUtf8(line).trimmed();
        const int space = text.indexOf(QLatin1Char(' '));
        if (space != 64)
            continue;
        QString file = text.mid(space).trimmed();
        if (file.startsWith(QLatin1Char('*')))
            file.remove(0, 1);
        if (file == name)
            return text.left(64).toLower();
    }
    return {};
}

QString Updater::assetName() const {
    const QString version = m_latest;
    switch (m_kind) {
    case Kind::AppImage: return QStringLiteral("omasip-%1-x86_64.AppImage").arg(version);
    case Kind::WindowsInstalled: return QStringLiteral("omasip-%1-windows-x64-setup.exe").arg(version);
    case Kind::MacOS: return QStringLiteral("omasip-%1-macos-x64.dmg").arg(version);
    case Kind::Android: return QStringLiteral("omasip-%1-android-arm64.apk").arg(version);
    default: return {};
    }
}

static QNetworkRequest apiRequest(const QUrl &url, const QString &version) {
    QNetworkRequest request(url);
    request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("Omasip/") + version);
    request.setRawHeader("Accept", "application/vnd.github+json");
    request.setTransferTimeout(60000);
    return request;
}

void Updater::check() {
    if (!supported() || !m_enabled)
        return;
    request();
}

void Updater::checkNow() {
    if (!supported() || m_state == QStringLiteral("downloading") || m_state == QStringLiteral("installing"))
        return;
    m_checkState = QStringLiteral("checking");
    m_checkError.clear();
    emit changed();
    request();
}

void Updater::request() {
    if (m_checking || m_state == QStringLiteral("downloading") || m_state == QStringLiteral("installing"))
        return;
    m_checking = m_network.get(apiRequest(QUrl(m_releaseApi), m_current));
    connect(m_checking, &QNetworkReply::finished, this, [this, reply = m_checking.data()] { received(reply); });
}

void Updater::received(QNetworkReply *reply) {
    reply->deleteLater();
    const bool asked = m_checkState == QStringLiteral("checking");
    if (reply->error() != QNetworkReply::NoError) {
        if (asked) {
            m_checkState = QStringLiteral("failed");
            m_checkError = reply->errorString();
            emit changed();
        }
        return;
    }
    const QJsonObject release = QJsonDocument::fromJson(reply->readAll()).object();
    const QString tag = release.value(QStringLiteral("tag_name")).toString();
    if (release.value(QStringLiteral("draft")).toBool()
        || release.value(QStringLiteral("prerelease")).toBool()
        || !isNewer(tag, m_current)) {
        if (asked) {
            m_checkState = QStringLiteral("current");
            emit changed();
        }
        return;
    }

    QString version = tag;
    if (version.startsWith(QLatin1Char('v')) || version.startsWith(QLatin1Char('V')))
        version.remove(0, 1);
    m_assets.clear();
    for (const QJsonValue &asset : release.value(QStringLiteral("assets")).toArray()) {
        const QJsonObject object = asset.toObject();
        m_assets.insert(object.value(QStringLiteral("name")).toString(),
                        object.value(QStringLiteral("browser_download_url")).toString());
    }
    m_pageUrl = release.value(QStringLiteral("html_url")).toString();
    m_dismissed = !asked && m_settings.value(QStringLiteral("updates/dismissed")).toString() == version;
    if (asked)
        m_checkState = QStringLiteral("found");
    if (version != m_latest || m_state == QStringLiteral("failed")) {
        m_latest = version;
        m_state = QStringLiteral("idle");
        m_error.clear();
    }
    emit changed();
}

void Updater::dismiss() {
    m_dismissed = true;
    m_settings.setValue(QStringLiteral("updates/dismissed"), m_latest);
    emit changed();
}

void Updater::fail(const QString &text) {
    m_state = QStringLiteral("failed");
    m_error = text;
    m_progress = 0;
    emit changed();
}

void Updater::update() {
    if (m_latest.isEmpty() || m_state == QStringLiteral("downloading") || m_state == QStringLiteral("installing"))
        return;
    const QString name = assetName();
    if (!canInstall() || !m_assets.contains(name) || !m_assets.contains(QStringLiteral("SHA256SUMS"))) {
        if (!m_pageUrl.isEmpty())
            QDesktopServices::openUrl(QUrl(m_pageUrl));
        return;
    }

    QString target;
    if (m_kind == Kind::AppImage) {
        target = qEnvironmentVariable("APPIMAGE") + QStringLiteral(".new");
    } else {
        const QString folder = QDir::temp().filePath(QStringLiteral("omasip-update"));
        QDir().mkpath(folder);
        target = QDir(folder).filePath(name);
    }

    m_state = QStringLiteral("downloading");
    m_progress = 0;
    m_error.clear();
    emit changed();

    QNetworkReply *sums = m_network.get(
        apiRequest(QUrl(m_assets.value(QStringLiteral("SHA256SUMS")).toString()), m_current));
    connect(sums, &QNetworkReply::finished, this, [this, sums, name, target] {
        sums->deleteLater();
        const QString expected = listedHash(sums->readAll(), name);
        if (sums->error() != QNetworkReply::NoError || expected.isEmpty())
            return fail(tr("Couldn't download the list of checksums."));

        auto file = std::make_shared<QFile>(target);
        if (!file->open(QIODevice::WriteOnly | QIODevice::Truncate))
            return fail(tr("Couldn't write %1.").arg(QDir::toNativeSeparators(target)));
        auto hash = std::make_shared<QCryptographicHash>(QCryptographicHash::Sha256);
        QNetworkRequest req = apiRequest(QUrl(m_assets.value(name).toString()), m_current);
        req.setRawHeader("Accept", "application/octet-stream");
        req.setTransferTimeout(120000);
        QNetworkReply *download = m_network.get(req);
        connect(download, &QNetworkReply::readyRead, this, [download, file, hash] {
            const QByteArray chunk = download->readAll();
            hash->addData(chunk);
            file->write(chunk);
        });
        connect(download, &QNetworkReply::downloadProgress, this, [this](qint64 received, qint64 total) {
            if (total > 0) {
                m_progress = qreal(received) / qreal(total);
                emit changed();
            }
        });
        connect(download, &QNetworkReply::finished, this, [this, download, file, hash, expected, target] {
            download->deleteLater();
            const QByteArray rest = download->readAll();
            hash->addData(rest);
            file->write(rest);
            const bool written = file->flush() && file->error() == QFile::NoError;
            file->close();
            if (download->error() != QNetworkReply::NoError || !written) {
                QFile::remove(target);
                return fail(tr("The download didn't finish."));
            }
            if (QString::fromLatin1(hash->result().toHex()) != expected) {
                QFile::remove(target);
                return fail(tr("The download doesn't match its checksum, so it was discarded."));
            }
            install(target);
        });
    });
}

void Updater::install(const QString &file) {
    m_state = QStringLiteral("installing");
    emit changed();
    const QString pid = QString::number(QCoreApplication::applicationPid());

    if (m_kind == Kind::AppImage) {
        const QString image = qEnvironmentVariable("APPIMAGE");
        QFile::setPermissions(file, QFile::permissions(image) | QFile::ExeOwner | QFile::ReadOwner);
        if (std::rename(QFile::encodeName(file).constData(), QFile::encodeName(image).constData()) != 0) {
            QFile::remove(file);
            return fail(tr("Couldn't replace %1.").arg(image));
        }
#if QT_CONFIG(process)
        QProcess::startDetached(QStringLiteral("/bin/sh"),
                                {QStringLiteral("-c"),
                                 QStringLiteral("while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec \"$2\""),
                                 QStringLiteral("sh"), pid, image});
#endif
        emit restartRequested();
        return;
    }

#ifdef Q_OS_WIN
    const QString perUser = QDir::fromNativeSeparators(qEnvironmentVariable("LOCALAPPDATA"));
    const bool forUser = !perUser.isEmpty()
        && QCoreApplication::applicationDirPath().startsWith(perUser, Qt::CaseInsensitive);
    const QString parameters = QStringLiteral("/SILENT /SUPPRESSMSGBOXES /NORESTART /relaunch=1 %1")
                                   .arg(forUser ? QStringLiteral("/CURRENTUSER") : QStringLiteral("/ALLUSERS"));
    const std::wstring path = QDir::toNativeSeparators(file).toStdWString();
    const std::wstring arguments = parameters.toStdWString();
    const auto result = reinterpret_cast<INT_PTR>(
        ShellExecuteW(nullptr, L"open", path.c_str(), arguments.c_str(), nullptr, SW_SHOWNORMAL));
    if (result <= 32)
        return fail(tr("Couldn't start the installer."));
    emit restartRequested();
#else
    Q_UNUSED(pid)
#endif
}
