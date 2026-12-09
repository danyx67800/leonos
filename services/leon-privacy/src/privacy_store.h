// Local privacy access log for LeonOS.
//
// One JSON file per user (0600), 7-day retention, 1000 entries maximum.
// Revocations are kept separate from the access history so "Clear history"
// does not silently re-allow an app. No network, no root.

#pragma once

#include <QByteArray>
#include <QList>
#include <QSet>
#include <QString>
#include <QStringList>
#include <QtGlobal>

#include <utility>

struct PrivacyAccess {
    QString app;
    QString kind;
    qint64 timestamp = 0;
};

class PrivacyStore
{
public:
    explicit PrivacyStore(QString path);

    bool load();
    bool record(const QString &app, const QString &kind, qint64 timestamp);
    bool revoke(const QString &app, const QString &kind);
    bool restore(const QString &app, const QString &kind);
    bool clearHistory();

    QByteArray json() const;
    QString path() const { return m_path; }
    int count() const { return m_accesses.size(); }

    static bool validApp(const QString &app);
    static bool validKind(const QString &kind);

private:
    bool save() const;
    void prune(qint64 now);
    static QString key(const QString &app, const QString &kind)
    {
        return app + QLatin1Char('\n') + kind;
    }

    QString m_path;
    QList<PrivacyAccess> m_accesses;
    QSet<QString> m_denied;
};
