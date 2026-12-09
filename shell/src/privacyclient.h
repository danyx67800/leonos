// Read-only bridge from the shell to the leon-privacy session service.
//
// The QML side never talks to D-Bus directly: it reads `available` and
// `accesses` and calls revoke/restore/clearHistory. If the service is not
// running, `available` is false and the UI says so; no fake rows.

#pragma once

#include <QObject>
#include <QVariantList>

class QDBusInterface;

class PrivacyClient : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(QVariantList accesses READ accesses NOTIFY changed)

public:
    explicit PrivacyClient(QObject *parent = nullptr);

    bool available() const { return m_available; }
    QVariantList accesses() const { return m_accesses; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void revoke(const QString &app, const QString &kind);
    Q_INVOKABLE void restore(const QString &app, const QString &kind);
    Q_INVOKABLE void clearHistory();

signals:
    void changed();
    void availableChanged();

private slots:
    void onChanged();
    void onServiceOwnerChanged(const QString &service, const QString &oldOwner,
                               const QString &newOwner);

private:
    void setAvailable(bool value);
    void reload();
    static QString whenText(qint64 timestamp);

    QDBusInterface *m_interface = nullptr;
    bool m_available = false;
    QVariantList m_accesses;
};
