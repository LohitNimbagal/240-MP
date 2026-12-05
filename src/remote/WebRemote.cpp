#include <QRandomGenerator>
#include <QTcpSocket>

#include "remote/WebRemote.h"
#include "input/InputManager.h"
#include "AppCore.h"

WebRemote::WebRemote(InputManager *inputManager, AppCore *appCore, QObject *parent)
    : QObject(parent), m_inputManager(inputManager), m_appCore(appCore)
{
    m_token = m_appCore->get_setting(QString(), "web_remote_token").toString();
    if (m_token.isEmpty()) {
        m_token = QString::number(QRandomGenerator::system()->generate64(), 36);
        m_appCore->save_setting(QString(), "web_remote_token", m_token);
    }

    connect(&m_server, &QTcpServer::newConnection, this, &WebRemote::onNewConnection);
    connect(appCore, &AppCore::appSettingChanged, this, &WebRemote::onAppSettingChanged);
    setEnabled(appCore->get_setting(QString(), "web_remote").toString() == "On");

}

QString WebRemote::address() const {
    if (!m_server.isListening())
        return QString();
    return "http://" + m_appCore->localIpAddress() + ":8765/" + m_token + "/";
}

void WebRemote::onAppSettingChanged(const QString &key, const QString &value) {
    if (key == "web_remote")
        setEnabled(value == "On");
}

void WebRemote::setEnabled(bool enabled) {
    if (!enabled) {
        m_server.close();
    } else if (!m_server.isListening()) {
        if (m_server.listen(QHostAddress::AnyIPv4, 8765))
            qWarning("Remote: http://localhost:8765/%s/", qPrintable(m_token));
        else
            qWarning("Remote: could not open port 8765");
    }

    emit addressChanged();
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
