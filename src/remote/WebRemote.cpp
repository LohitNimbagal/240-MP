#include "remote/WebRemote.h"
#include "input/InputManager.h"
#include <QRandomGenerator>
#include <QTcpSocket>

WebRemote::WebRemote(InputManager *inputManager, QObject *parent)
    : QObject(parent), m_inputManager(inputManager)
{
    m_token = QString::number(QRandomGenerator::system()->generate64(), 36);
    connect(&m_server, &QTcpServer::newConnection, this, &WebRemote::onNewConnection);
}

bool WebRemote::start(quint16 port) {
    if (!m_server.listen(QHostAddress::AnyIPv4, port))
        return false;
    qWarning("Remote: http://localhost:%d/%s/", port, qPrintable(m_token));
    return true;
}

void WebRemote::onNewConnection() {
    QTcpSocket *client = m_server.nextPendingConnection();

    connect(client, &QTcpSocket::readyRead, this, [this, client]() {
        QByteArray request = client->readAll();

        // "GET /<token>/up HTTP/1.1" split by spaces: the second piece is the path
        QString path = QString::fromUtf8(request).section(' ', 1, 1);
        QString prefix = "/" + m_token + "/";

        if (!path.startsWith(prefix)) {
            client->disconnectFromHost();   // wrong code: no reply
            return;
        }

        QString action = path.mid(prefix.size());
        m_inputManager->pressRemoteAction(action);

        QByteArray body = "ok";
        if (action.isEmpty()) {
            body = R"html(<!doctype html>
<meta name="viewport" content="width=device-width">
<button onclick="fetch('up')">Up</button>
<button onclick="fetch('down')">Down</button>
<button onclick="fetch('left')">Left</button>
<button onclick="fetch('right')">Right</button>
<button onclick="fetch('back')">Back</button>
<button onclick="fetch('select')">Select</button>
<button onclick="fetch('playpause')">Play / Pause</button>
)html";
        }

        client->write("HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nConnection: close\r\nContent-Length: "
                      + QByteArray::number(body.size()) + "\r\n\r\n" + body);
        client->disconnectFromHost();
    });
    connect(client, &QTcpSocket::disconnected, client, &QObject::deleteLater);
}
