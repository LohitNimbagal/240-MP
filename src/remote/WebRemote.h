#pragma once
#include <QObject>
#include <QTcpServer>

class InputManager;

class WebRemote : public QObject {
    Q_OBJECT

public:
    explicit WebRemote(InputManager *inputManager, QObject *parent = nullptr);
    bool start(quint16 port);

private:
    void onNewConnection();

    InputManager *m_inputManager;
    QTcpServer m_server;
    QString m_token;
};
