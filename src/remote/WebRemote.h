#pragma once
#include <QObject>
#include <QTcpServer>

class InputManager;
class AppCore;

class WebRemote : public QObject {
    Q_OBJECT

public:
    explicit WebRemote(InputManager *inputManager, AppCore *appCore, QObject *parent = nullptr);
   


private:
    void onNewConnection();
    void setEnabled(bool enabled);
    void onAppSettingChanged(const QString &key, const QString &value);

    InputManager *m_inputManager;
    QTcpServer m_server;
    QString m_token;
};
