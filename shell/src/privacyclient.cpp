#include "privacyclient.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDateTime>
#include <QDebug>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QVariantMap>

namespace {
const QString kService = QStringLiteral("org.leonos.Privacy");
const QString kPath = QStringLiteral("/org/leonos/Privacy");
const QString kInterface = QStringLiteral("org.leonos.Privacy");
}

PrivacyClient::PrivacyClient(QObject *parent)
    : QObject(parent)
{
    m_interface = new QDBusInterface(kService, kPath, kInterface,
                                     QDBusConnection::sessionBus(), this);
    m_interface->setTimeout(2000);

    QDBusConnection::sessionBus().connect(kService, kPath, kInterface,
        QStringLiteral("Changed"), this, SLOT(onChanged()));

    if (auto *busInterface = QDBusConnection::sessionBus().interface()) {
        connect(busInterface, &QDBusConnectionInterface::serviceOwnerChanged,
                this, &PrivacyClient::onServiceOwnerChanged);
    }

    refresh();
}

void PrivacyClient::refresh()
{
    if (!m_interface->isValid()) {
        setAvailable(false);
        return;
    }

    const QDBusReply<QString> reply = m_interface->call(QStringLiteral("ListAccesses"));
    if (!reply.isValid()) {
        if (m_available)
            qInfo("leon-shell: privacy service not reachable (%s)",
                  qPrintable(reply.error().message()));
        setAvailable(false);
        if (!m_accesses.isEmpty()) {
            m_accesses.clear();
            emit changed();
        }
        return;
    }

    setAvailable(true);

    QVariantList list;
    const QJsonObject root =
        QJsonDocument::fromJson(reply.value().toUtf8()).object();
    const QJsonArray accesses = root.value(QStringLiteral("accesses")).toArray();
    for (const QJsonValue &value : accesses) {
        const QJsonObject entry = value.toObject();
        QVariantMap access;
        access.insert(QStringLiteral("app"),
                      entry.value(QStringLiteral("app")).toString());
        access.insert(QStringLiteral("kind"),
                      entry.value(QStringLiteral("kind")).toString());
        access.insert(QStringLiteral("when"),
                      whenText(static_cast<qint64>(
                          entry.value(QStringLiteral("timestamp")).toDouble())));
        access.insert(QStringLiteral("allowed"),
                      entry.value(QStringLiteral("allowed")).toBool(true));
        list.append(access);
    }
    m_accesses = list;
    emit changed();
}

void PrivacyClient::revoke(const QString &app, const QString &kind)
{
    if (!m_available)
        return;
    const QDBusMessage reply =
        m_interface->call(QStringLiteral("Revoke"), app, kind);
    if (reply.type() == QDBusMessage::ErrorMessage)
        qWarning("leon-shell: revoke failed: %s", qPrintable(reply.errorMessage()));
    reload();
}

void PrivacyClient::restore(const QString &app, const QString &kind)
{
    if (!m_available)
        return;
    const QDBusMessage reply =
        m_interface->call(QStringLiteral("Restore"), app, kind);
    if (reply.type() == QDBusMessage::ErrorMessage)
        qWarning("leon-shell: restore failed: %s", qPrintable(reply.errorMessage()));
    reload();
}

void PrivacyClient::clearHistory()
{
    if (!m_available)
        return;
    const QDBusMessage reply = m_interface->call(QStringLiteral("ClearHistory"));
    if (reply.type() == QDBusMessage::ErrorMessage)
        qWarning("leon-shell: clear history failed: %s",
                 qPrintable(reply.errorMessage()));
    reload();
}

void PrivacyClient::onChanged()
{
    reload();
}

void PrivacyClient::onServiceOwnerChanged(const QString &service,
                                          const QString &,
                                          const QString &)
{
    if (service == kService)
        refresh();
}

void PrivacyClient::reload()
{
    refresh();
}

void PrivacyClient::setAvailable(bool value)
{
    if (m_available == value)
        return;
    m_available = value;
    emit availableChanged();
}

QString PrivacyClient::whenText(qint64 timestamp)
{
    const QDateTime dateTime = QDateTime::fromSecsSinceEpoch(timestamp);
    const QDate today = QDate::currentDate();
    if (dateTime.date() == today)
        return QStringLiteral("Today, ") + dateTime.toString(QStringLiteral("HH:mm"));
    if (dateTime.date() == today.addDays(-1))
        return QStringLiteral("Yesterday, ")
               + dateTime.toString(QStringLiteral("HH:mm"));
    return QLocale(QLocale::English).toString(dateTime.date(), QStringLiteral("MMM d"))
           + QStringLiteral(", ") + dateTime.toString(QStringLiteral("HH:mm"));
}
