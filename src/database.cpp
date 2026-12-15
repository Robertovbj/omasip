#include "database.h"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QUuid>

Database::Database(const QString &dbPath, QObject *parent)
    : QObject(parent),
      m_connectionName(QStringLiteral("omasip_%1").arg(QUuid::createUuid().toString(QUuid::Id128))),
      m_path(dbPath) {
    if (m_path.isEmpty()) {
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        QDir().mkpath(dir);
        m_path = QDir(dir).filePath(QStringLiteral("omasip.db"));
    } else {
        QDir().mkpath(QFileInfo(m_path).absolutePath());
    }

    QSqlDatabase db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), m_connectionName);
    db.setDatabaseName(m_path);
    if (!db.open()) {
        m_lastError = db.lastError().text();
        return;
    }
    m_open = initSchema();
}

Database::~Database() {
    if (QSqlDatabase::contains(m_connectionName)) {
        {
            QSqlDatabase db = QSqlDatabase::database(m_connectionName, false);
            if (db.isOpen())
                db.close();
        }
        QSqlDatabase::removeDatabase(m_connectionName);
    }
}

bool Database::initSchema() {
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);

    const QStringList statements = {
        QStringLiteral("PRAGMA journal_mode=WAL"),
        QStringLiteral(
            "CREATE TABLE IF NOT EXISTS contacts ("
            "id INTEGER PRIMARY KEY AUTOINCREMENT, "
            "name TEXT NOT NULL, "
            "uri TEXT NOT NULL UNIQUE, "
            "extension TEXT NOT NULL DEFAULT '', "
            "notes TEXT NOT NULL DEFAULT '', "
            "favorite INTEGER NOT NULL DEFAULT 0, "
            "updated_at INTEGER NOT NULL)"),
        QStringLiteral(
            "CREATE TABLE IF NOT EXISTS call_history ("
            "id INTEGER PRIMARY KEY AUTOINCREMENT, "
            "account_id TEXT NOT NULL, "
            "remote_uri TEXT NOT NULL, "
            "remote_name TEXT NOT NULL, "
            "direction TEXT NOT NULL, "
            "status TEXT NOT NULL, "
            "video INTEGER NOT NULL DEFAULT 0, "
            "duration INTEGER NOT NULL DEFAULT 0, "
            "started_at INTEGER NOT NULL)"),
        QStringLiteral(
            "CREATE TABLE IF NOT EXISTS messages ("
            "id INTEGER PRIMARY KEY AUTOINCREMENT, "
            "account_id TEXT NOT NULL, "
            "peer_uri TEXT NOT NULL, "
            "peer_name TEXT NOT NULL, "
            "direction TEXT NOT NULL, "
            "body TEXT NOT NULL, "
            "delivered INTEGER NOT NULL DEFAULT 1, "
            "sent_at INTEGER NOT NULL)"),
        QStringLiteral("CREATE INDEX IF NOT EXISTS idx_calls_started ON call_history(started_at DESC)"),
        QStringLiteral("CREATE INDEX IF NOT EXISTS idx_messages_peer ON messages(peer_uri, sent_at ASC)")
    };

    for (const QString &sql : statements) {
        if (!q.exec(sql)) {
            m_lastError = q.lastError().text();
            return false;
        }
    }
    return true;
}

QString Database::normalizeUri(const QString &uri) {
    QString clean = uri.trimmed();
    const int lt = clean.indexOf('<');
    const int gt = clean.indexOf('>', lt + 1);
    if (lt >= 0 && gt > lt)
        clean = clean.mid(lt + 1, gt - lt - 1).trimmed();
    const int semi = clean.indexOf(';');
    if (semi > 0)
        clean = clean.left(semi);
    return clean;
}

QString Database::foldSearch(const QString &text) {
    const QString decomposed = text.normalized(QString::NormalizationForm_D);
    QString out;
    out.reserve(decomposed.size());
    for (const QChar c : decomposed) {
        if (c.category() != QChar::Mark_NonSpacing)
            out.append(c.toLower());
    }
    return out;
}

int Database::upsertContact(const QString &name, const QString &uri, const QString &extension,
                            const QString &notes, bool favorite, int id) {
    if (!m_open)
        return -1;
    const QString cleanUri = normalizeUri(uri);
    const QString cleanName = name.trimmed().isEmpty() ? cleanUri : name.trimmed();
    if (cleanUri.isEmpty())
        return -1;

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    const qint64 now = QDateTime::currentSecsSinceEpoch();

    if (id > 0) {
        q.prepare(QStringLiteral(
            "UPDATE contacts SET name=?, uri=?, extension=?, notes=?, favorite=?, updated_at=? WHERE id=?"));
        q.addBindValue(cleanName);
        q.addBindValue(cleanUri);
        q.addBindValue(extension.trimmed());
        q.addBindValue(notes.trimmed());
        q.addBindValue(favorite ? 1 : 0);
        q.addBindValue(now);
        q.addBindValue(id);
        if (!q.exec()) {
            m_lastError = q.lastError().text();
            return -1;
        }
        return id;
    }

    q.prepare(QStringLiteral(
        "INSERT INTO contacts(name, uri, extension, notes, favorite, updated_at) "
        "VALUES(?, ?, ?, ?, ?, ?) "
        "ON CONFLICT(uri) DO UPDATE SET name=excluded.name, extension=excluded.extension, "
        "notes=excluded.notes, favorite=excluded.favorite, updated_at=excluded.updated_at"));
    q.addBindValue(cleanName);
    q.addBindValue(cleanUri);
    q.addBindValue(extension.trimmed());
    q.addBindValue(notes.trimmed());
    q.addBindValue(favorite ? 1 : 0);
    q.addBindValue(now);
    if (!q.exec()) {
        m_lastError = q.lastError().text();
        return -1;
    }

    QSqlQuery idQuery(db);
    idQuery.prepare(QStringLiteral("SELECT id FROM contacts WHERE uri=?"));
    idQuery.addBindValue(cleanUri);
    if (idQuery.exec() && idQuery.next())
        return idQuery.value(0).toInt();
    return q.lastInsertId().toInt();
}

bool Database::deleteContact(int id) {
    if (!m_open)
        return false;
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.prepare(QStringLiteral("DELETE FROM contacts WHERE id=?"));
    q.addBindValue(id);
    return q.exec();
}

QVariantList Database::contacts(const QString &search) const {
    QVariantList result;
    if (!m_open)
        return result;

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.exec(QStringLiteral(
        "SELECT id, name, uri, extension, notes, favorite, updated_at "
        "FROM contacts ORDER BY favorite DESC, LOWER(name) ASC"));

    const QString needle = foldSearch(search.trimmed());
    while (q.next()) {
        const QString name = q.value(1).toString();
        const QString uri = q.value(2).toString();
        const QString ext = q.value(3).toString();
        const QString notes = q.value(4).toString();
        if (!needle.isEmpty()) {
            const QString hay = foldSearch(name + ' ' + uri + ' ' + ext + ' ' + notes);
            if (!hay.contains(needle))
                continue;
        }
        result.append(QVariantMap{
            {QStringLiteral("id"), q.value(0).toInt()},
            {QStringLiteral("name"), name},
            {QStringLiteral("uri"), uri},
            {QStringLiteral("extension"), ext},
            {QStringLiteral("notes"), notes},
            {QStringLiteral("favorite"), q.value(5).toInt() != 0},
            {QStringLiteral("updatedAt"), q.value(6).toLongLong()},
        });
    }
    return result;
}

QString Database::contactNameForUri(const QString &uri) const {
    if (!m_open)
        return {};
    const QString clean = normalizeUri(uri);
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.prepare(QStringLiteral("SELECT name FROM contacts WHERE uri=? OR extension=? LIMIT 1"));
    q.addBindValue(clean);
    q.addBindValue(clean);
    if (q.exec() && q.next())
        return q.value(0).toString();
    return {};
}

int Database::addCallRecord(const QString &accountId, const QString &remoteUri, const QString &remoteName,
                            const QString &direction, const QString &status, bool video, int durationSeconds,
                            qint64 startedAt) {
    if (!m_open)
        return -1;
    const QString cleanUri = normalizeUri(remoteUri);
    const QString resolvedName = !remoteName.trimmed().isEmpty() ? remoteName.trimmed() : cleanUri;
    const qint64 ts = startedAt > 0 ? startedAt : QDateTime::currentSecsSinceEpoch();

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.prepare(QStringLiteral(
        "INSERT INTO call_history(account_id, remote_uri, remote_name, direction, status, video, duration, started_at) "
        "VALUES(?, ?, ?, ?, ?, ?, ?, ?)"));
    q.addBindValue(accountId);
    q.addBindValue(cleanUri);
    q.addBindValue(resolvedName);
    q.addBindValue(direction);
    q.addBindValue(status);
    q.addBindValue(video ? 1 : 0);
    q.addBindValue(qMax(0, durationSeconds));
    q.addBindValue(ts);
    if (!q.exec()) {
        m_lastError = q.lastError().text();
        return -1;
    }
    return q.lastInsertId().toInt();
}

QVariantList Database::callHistory(const QString &search, int limit) const {
    QVariantList result;
    if (!m_open)
        return result;

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.prepare(QStringLiteral(
        "SELECT id, account_id, remote_uri, remote_name, direction, status, video, duration, started_at "
        "FROM call_history ORDER BY started_at DESC, id DESC LIMIT ?"));
    q.addBindValue(limit);
    if (!q.exec())
        return result;

    const QString needle = foldSearch(search.trimmed());
    while (q.next()) {
        const QString uri = q.value(2).toString();
        const QString savedName = q.value(3).toString();
        const QString contactName = contactNameForUri(uri);
        const QString displayName = contactName.isEmpty() ? savedName : contactName;
        if (!needle.isEmpty()) {
            const QString hay = foldSearch(displayName + ' ' + uri);
            if (!hay.contains(needle))
                continue;
        }
        result.append(QVariantMap{
            {QStringLiteral("id"), q.value(0).toInt()},
            {QStringLiteral("accountId"), q.value(1).toString()},
            {QStringLiteral("remoteUri"), uri},
            {QStringLiteral("remoteName"), displayName},
            {QStringLiteral("direction"), q.value(4).toString()},
            {QStringLiteral("status"), q.value(5).toString()},
            {QStringLiteral("video"), q.value(6).toInt() != 0},
            {QStringLiteral("duration"), q.value(7).toInt()},
            {QStringLiteral("startedAt"), q.value(8).toLongLong()},
        });
    }
    return result;
}

bool Database::clearCallHistory() {
    if (!m_open)
        return false;
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    return q.exec(QStringLiteral("DELETE FROM call_history"));
}

int Database::addMessage(const QString &accountId, const QString &peerUri, const QString &peerName,
                         const QString &direction, const QString &body, bool delivered, qint64 sentAt) {
    if (!m_open)
        return -1;
    const QString cleanUri = normalizeUri(peerUri);
    const QString resolvedName = !peerName.trimmed().isEmpty() ? peerName.trimmed() : cleanUri;
    const qint64 ts = sentAt > 0 ? sentAt : QDateTime::currentSecsSinceEpoch();

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.prepare(QStringLiteral(
        "INSERT INTO messages(account_id, peer_uri, peer_name, direction, body, delivered, sent_at) "
        "VALUES(?, ?, ?, ?, ?, ?, ?)"));
    q.addBindValue(accountId);
    q.addBindValue(cleanUri);
    q.addBindValue(resolvedName);
    q.addBindValue(direction);
    q.addBindValue(body);
    q.addBindValue(delivered ? 1 : 0);
    q.addBindValue(ts);
    if (!q.exec()) {
        m_lastError = q.lastError().text();
        return -1;
    }
    return q.lastInsertId().toInt();
}

QVariantList Database::conversations(const QString &search) const {
    QVariantList result;
    if (!m_open)
        return result;

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.exec(QStringLiteral(
        "SELECT m.peer_uri, m.peer_name, m.body, m.direction, m.sent_at "
        "FROM messages m "
        "INNER JOIN (SELECT peer_uri, MAX(id) AS max_id FROM messages GROUP BY peer_uri) latest "
        "ON m.id = latest.max_id "
        "ORDER BY m.sent_at DESC, m.id DESC"));

    const QString needle = foldSearch(search.trimmed());
    while (q.next()) {
        const QString uri = q.value(0).toString();
        const QString contactName = contactNameForUri(uri);
        const QString displayName = contactName.isEmpty() ? q.value(1).toString() : contactName;
        const QString body = q.value(2).toString();
        if (!needle.isEmpty()) {
            const QString hay = foldSearch(displayName + ' ' + uri + ' ' + body);
            if (!hay.contains(needle))
                continue;
        }
        result.append(QVariantMap{
            {QStringLiteral("peerUri"), uri},
            {QStringLiteral("peerName"), displayName},
            {QStringLiteral("lastBody"), body},
            {QStringLiteral("direction"), q.value(3).toString()},
            {QStringLiteral("sentAt"), q.value(4).toLongLong()},
        });
    }
    return result;
}

QVariantList Database::messagesForPeer(const QString &peerUri, int limit) const {
    QVariantList result;
    if (!m_open)
        return result;
    const QString cleanUri = normalizeUri(peerUri);

    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.prepare(QStringLiteral(
        "SELECT id, account_id, peer_uri, peer_name, direction, body, delivered, sent_at "
        "FROM messages WHERE peer_uri=? ORDER BY sent_at ASC, id ASC LIMIT ?"));
    q.addBindValue(cleanUri);
    q.addBindValue(limit);
    if (!q.exec())
        return result;

    while (q.next()) {
        result.append(QVariantMap{
            {QStringLiteral("id"), q.value(0).toInt()},
            {QStringLiteral("accountId"), q.value(1).toString()},
            {QStringLiteral("peerUri"), q.value(2).toString()},
            {QStringLiteral("peerName"), q.value(3).toString()},
            {QStringLiteral("direction"), q.value(4).toString()},
            {QStringLiteral("body"), q.value(5).toString()},
            {QStringLiteral("delivered"), q.value(6).toInt() != 0},
            {QStringLiteral("sentAt"), q.value(7).toLongLong()},
        });
    }
    return result;
}

bool Database::clearConversation(const QString &peerUri) {
    if (!m_open)
        return false;
    QSqlDatabase db = QSqlDatabase::database(m_connectionName);
    QSqlQuery q(db);
    q.prepare(QStringLiteral("DELETE FROM messages WHERE peer_uri=?"));
    q.addBindValue(normalizeUri(peerUri));
    return q.exec();
}
