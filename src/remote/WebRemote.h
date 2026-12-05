#pragma once
#include <QObject>
#include <QTcpServer>

class InputManager;
class AppCore;

class WebRemote : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString address READ address NOTIFY addressChanged)

public:
    explicit WebRemote(InputManager *inputManager, AppCore *appCore, QObject *parent = nullptr);
    QString address() const;
   


private:
    void onNewConnection();
    void setEnabled(bool enabled);
    void onAppSettingChanged(const QString &key, const QString &value);

    InputManager *m_inputManager;
    AppCore *m_appCore;
    QTcpServer m_server;
    QString m_token;

signals:
    void addressChanged();

};
