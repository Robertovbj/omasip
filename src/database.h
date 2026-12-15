#pragma once

#include <QObject>
#include <QSqlDatabase>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

// Local SQLite storage for contacts, call history, and SIP SIMPLE messages.
class Database : public QObject {
    Q_OBJECT

public:
    explicit Database(const QString &dbPath = {}, QObject *parent = nullptr);
    ~Database() override;

    bool isOpen() const { return m_open; }
    QString lastError() const { return m_lastError; }

    // Contacts
    int upsertContact(const QString &name, const QString &uri, const QString &extension = {},
                      const QString &notes = {}, bool favorite = false, int id = -1);
    bool deleteContact(int id);
    QVariantList contacts(const QString &search = {}) const;
    QString contactNameForUri(const QString &uri) const;

    // Call history
    int addCallRecord(const QString &accountId, const QString &remoteUri, const QString &remoteName,
                      const QString &direction, const QString &status, bool video, int durationSeconds,
                      qint64 startedAt = 0);
    QVariantList callHistory(const QString &search = {}, int limit = 200) const;
    bool clearCallHistory();

    // SIP SIMPLE messages
    int addMessage(const QString &accountId, const QString &peerUri, const QString &peerName,
                   const QString &direction, const QString &body, bool delivered = true, qint64 sentAt = 0);
    QVariantList conversations(const QString &search = {}) const;
    QVariantList messagesForPeer(const QString &peerUri, int limit = 200) const;
    bool clearConversation(const QString &peerUri);

    static QString normalizeUri(const QString &uri);
    static QString foldSearch(const QString &text);

private:
    bool initSchema();

    QString m_connectionName;
    QString m_path;
    bool m_open = false;
    QString m_lastError;
};
