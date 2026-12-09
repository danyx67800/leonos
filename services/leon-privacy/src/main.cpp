// leon-privacy — per-user privacy access log for LeonOS.
//
// Session-bus service: org.leonos.Privacy on /org/leonos/Privacy.
// Methods: Record, Revoke, Restore, ClearHistory, ListAccesses (JSON).
// Signal: Changed. State: XDG state dir, file 0600, 7-day retention.
// No network, no root.

#include "privacy_store.h"

#include <QCommandLineParser>
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDir>

class PrivacyService : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.leonos.Privacy")

public:
    explicit PrivacyService(PrivacyStore *store, QObject *parent = nullptr)
        : QObject(parent)
        , m_store(store)
    {
    }

public slots:
    bool Record(const QString &app, const QString &kind, qulonglong timestamp)
    {
        const bool stored =
            m_store->record(app, kind, static_cast<qint64>(timestamp));
        if (stored)
            emit Changed();
        return stored;
    }

    bool Revoke(const QString &app, const QString &kind)
    {
        const bool changed = m_store->revoke(app, kind);
        if (changed)
            emit Changed();
        return changed;
    }

    bool Restore(const QString &app, const QString &kind)
    {
        const bool changed = m_store->restore(app, kind);
        if (changed)
            emit Changed();
        return changed;
    }

    bool ClearHistory()
    {
        const bool cleared = m_store->clearHistory();
        if (cleared)
            emit Changed();
        return cleared;
    }

    QString ListAccesses() const { return QString::fromUtf8(m_store->json()); }

signals:
    void Changed();

private:
    PrivacyStore *m_store;
};

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("leon-privacy"));
    QCoreApplication::setApplicationVersion(QStringLiteral("0.1.0"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral(
        "LeonOS privacy service: local access log over the session bus. "
        "No network access."));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.process(app);

    QString statePath = qEnvironmentVariable("LEONOS_PRIVACY_STATE");
    if (statePath.isEmpty()) {
        QString base = qEnvironmentVariable("XDG_STATE_HOME");
        if (base.isEmpty())
            base = QDir::homePath() + QStringLiteral("/.local/state");
        statePath = base + QStringLiteral("/leonos/privacy.json");
    }

    PrivacyStore store(statePath);
    if (!store.load()) {
        qWarning("leon-privacy: starting with an empty state (%s)",
                 qPrintable(statePath));
    }

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        qCritical("leon-privacy: no session bus (DBUS_SESSION_BUS_ADDRESS)");
        return 1;
    }

    PrivacyService service(&store);
    const auto flags = QDBusConnection::ExportAllSlots
                       | QDBusConnection::ExportAllSignals;
    if (!bus.registerObject(QStringLiteral("/org/leonos/Privacy"), &service,
                            flags)) {
        qCritical("leon-privacy: cannot register /org/leonos/Privacy");
        return 1;
    }
    if (!bus.registerService(QStringLiteral("org.leonos.Privacy"))) {
        qCritical("leon-privacy: cannot own org.leonos.Privacy");
        return 1;
    }

    qInfo("leon-privacy: ready (state %s)", qPrintable(statePath));
    return app.exec();
}

#include "main.moc"
