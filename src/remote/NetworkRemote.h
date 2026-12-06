#pragma once
#include <QObject>
#include <QTcpServer>

class InputManager;
class AppCore;

class NetworkRemote : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString address READ address NOTIFY addressChanged)
    Q_PROPERTY(QString code READ code NOTIFY addressChanged)

public:
    explicit NetworkRemote(InputManager *inputManager, AppCore *appCore, QObject *parent = nullptr);
    QString address() const;
    QString code() const;
    Q_INVOKABLE void newCode();

    Q_INVOKABLE void startPairing();
    Q_INVOKABLE void stopPairing();

private:
    void onNewConnection();
    void setEnabled(bool enabled);
    void onAppSettingChanged(const QString &key, const QString &value);

    InputManager *m_inputManager;
    AppCore *m_appCore;
    QTcpServer m_server;
    QString m_token;

    QString m_pairingCode;     // empty = pairing closed
    int m_wrongTries = 0;

signals:
    void addressChanged();

};
