#include "privacy_store.h"

#include <QDateTime>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>

#include <algorithm>

namespace {
constexpr qint64 kRetentionSeconds = 7 * 24 * 60 * 60;
constexpr qint64 kFutureToleranceSeconds = 5 * 60;
constexpr int kMaxEntries = 1000;

const QStringList &allowedKinds()
{
    static const QStringList kinds = {
        QStringLiteral("camera"),
        QStringLiteral("microphone"),
        QStringLiteral("location"),
        QStringLiteral("files"),
    };
    return kinds;
}
} // namespace

PrivacyStore::PrivacyStore(QString path)
    : m_path(std::move(path))
{
}

bool PrivacyStore::validApp(const QString &app)
{
    if (app.isEmpty() || app.size() > 64 || app != app.trimmed())
        return false;
    for (const QChar &ch : app) {
        if (!ch.isPrint() || ch == QLatin1Char('\n') || ch == QLatin1Char('\r'))
            return false;
    }
    return true;
}

bool PrivacyStore::validKind(const QString &kind)
{
    return allowedKinds().contains(kind);
}

bool PrivacyStore::load()
{
    QFile file(m_path);
    if (!file.exists())
        return true;
    if (!file.open(QIODevice::ReadOnly)) {
        qWarning() << "leon-privacy: cannot read state" << m_path;
        return false;
    }

    QJsonParseError error{};
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError || !doc.isObject()) {
        qWarning() << "leon-privacy: invalid state file" << m_path
                   << error.errorString();
        return false;
    }

    const QJsonObject root = doc.object();
    m_accesses.clear();
    m_denied.clear();

    const QJsonArray denied = root.value(QStringLiteral("denied")).toArray();
    for (const QJsonValue &value : denied) {
        const QJsonObject entry = value.toObject();
        const QString app = entry.value(QStringLiteral("app")).toString();
        const QString kind = entry.value(QStringLiteral("kind")).toString();
        if (validApp(app) && validKind(kind))
            m_denied.insert(key(app, kind));
    }

    const QJsonArray accesses = root.value(QStringLiteral("accesses")).toArray();
    for (const QJsonValue &value : accesses) {
        const QJsonObject entry = value.toObject();
        const QString app = entry.value(QStringLiteral("app")).toString();
        const QString kind = entry.value(QStringLiteral("kind")).toString();
        const qint64 timestamp =
            static_cast<qint64>(entry.value(QStringLiteral("timestamp")).toDouble());
        if (!validApp(app) || !validKind(kind) || timestamp <= 0)
            continue;
        m_accesses.append(PrivacyAccess{app, kind, timestamp});
    }

    std::sort(m_accesses.begin(), m_accesses.end(),
              [](const PrivacyAccess &a, const PrivacyAccess &b) {
                  return a.timestamp > b.timestamp;
              });
    prune(QDateTime::currentSecsSinceEpoch());
    return true;
}

bool PrivacyStore::record(const QString &app, const QString &kind, qint64 timestamp)
{
    if (!validApp(app) || !validKind(kind))
        return false;

    const qint64 now = QDateTime::currentSecsSinceEpoch();
    if (timestamp <= 0 || timestamp < now - kRetentionSeconds
        || timestamp > now + kFutureToleranceSeconds) {
        return false;
    }

    m_accesses.append(PrivacyAccess{app, kind, timestamp});
    // Sort by timestamp: events can arrive out of order (tests, imports).
    std::sort(m_accesses.begin(), m_accesses.end(),
              [](const PrivacyAccess &a, const PrivacyAccess &b) {
                  return a.timestamp > b.timestamp;
              });
    prune(now);
    return save();
}

bool PrivacyStore::revoke(const QString &app, const QString &kind)
{
    if (!validApp(app) || !validKind(kind))
        return false;
    m_denied.insert(key(app, kind));
    return save();
}

bool PrivacyStore::restore(const QString &app, const QString &kind)
{
    if (!validApp(app) || !validKind(kind))
        return false;
    m_denied.remove(key(app, kind));
    return save();
}

bool PrivacyStore::clearHistory()
{
    m_accesses.clear();
    return save();
}

void PrivacyStore::prune(qint64 now)
{
    const qint64 cutoff = now - kRetentionSeconds;
    m_accesses.erase(std::remove_if(m_accesses.begin(), m_accesses.end(),
                                    [cutoff](const PrivacyAccess &access) {
                                        return access.timestamp < cutoff;
                                    }),
                     m_accesses.end());
    while (m_accesses.size() > kMaxEntries)
        m_accesses.removeLast();
}

QByteArray PrivacyStore::json() const
{
    const qint64 cutoff = QDateTime::currentSecsSinceEpoch() - kRetentionSeconds;
    QJsonArray accesses;
    for (const PrivacyAccess &access : m_accesses) {
        if (access.timestamp < cutoff)
            continue;
        const QJsonObject entry{
            {QStringLiteral("app"), access.app},
            {QStringLiteral("kind"), access.kind},
            {QStringLiteral("timestamp"), static_cast<double>(access.timestamp)},
            {QStringLiteral("allowed"), !m_denied.contains(key(access.app, access.kind))},
        };
        accesses.append(entry);
    }
    const QJsonObject root{
        {QStringLiteral("version"), 1},
        {QStringLiteral("accesses"), accesses},
    };
    return QJsonDocument(root).toJson(QJsonDocument::Compact);
}

bool PrivacyStore::save() const
{
    const QFileInfo info(m_path);
    const QString directory = info.absolutePath();
    if (!QDir().mkpath(directory)) {
        qWarning() << "leon-privacy: cannot create state directory" << directory;
        return false;
    }
    QFile::setPermissions(directory, QFileDevice::ReadOwner | QFileDevice::WriteOwner
                                       | QFileDevice::ExeOwner);

    QJsonArray denied;
    for (const QString &keyValue : m_denied) {
        const int separator = keyValue.indexOf(QLatin1Char('\n'));
        const QJsonObject entry{
            {QStringLiteral("app"), keyValue.left(separator)},
            {QStringLiteral("kind"), keyValue.mid(separator + 1)},
        };
        denied.append(entry);
    }

    QJsonArray accesses;
    for (const PrivacyAccess &access : m_accesses) {
        const QJsonObject entry{
            {QStringLiteral("app"), access.app},
            {QStringLiteral("kind"), access.kind},
            {QStringLiteral("timestamp"), static_cast<double>(access.timestamp)},
        };
        accesses.append(entry);
    }

    const QJsonObject root{
        {QStringLiteral("version"), 1},
        {QStringLiteral("accesses"), accesses},
        {QStringLiteral("denied"), denied},
    };

    QSaveFile file(m_path);
    if (!file.open(QIODevice::WriteOnly)) {
        qWarning() << "leon-privacy: cannot write state" << m_path;
        return false;
    }
    file.write(QJsonDocument(root).toJson(QJsonDocument::Compact));
    if (!file.commit()) {
        qWarning() << "leon-privacy: cannot commit state" << m_path;
        return false;
    }
    return QFile::setPermissions(m_path, QFileDevice::ReadOwner
                                            | QFileDevice::WriteOwner);
}
