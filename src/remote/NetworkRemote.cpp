#include <QFile>
#include <QHash>
#include <QRandomGenerator>
#include <QTcpSocket>
#include <QTimer>

#include "remote/NetworkRemote.h"
#include "input/InputManager.h"
#include "AppCore.h"

NetworkRemote::NetworkRemote(InputManager *inputManager, AppCore *appCore, QObject *parent)
    : QObject(parent), m_inputManager(inputManager), m_appCore(appCore)
{
    m_token = m_appCore->get_setting(QString(), "network_remote_token").toString();
    if (m_token.isEmpty()) {
       newCode(); 
    }

    connect(&m_server, &QTcpServer::newConnection, this, &NetworkRemote::onNewConnection);
    connect(appCore, &AppCore::appSettingChanged, this, &NetworkRemote::onAppSettingChanged);
    setEnabled(appCore->get_setting(QString(), "network_remote").toString() == "On");

}

// "ip:port" for the TV screen, or why there is none. Empty while the remote is off.
QString NetworkRemote::address() const {
    if (!m_server.isListening())
        return QString();
    const QString ip = m_appCore->localIpAddress();
    return ip.isEmpty() ? QStringLiteral("No network") : ip + ":8765";
}

QString NetworkRemote::code() const {
    return m_server.isListening() ? m_pairingCode : QString();
}

void NetworkRemote::newCode() { 
    m_token = QString::number(QRandomGenerator::system()->generate64(), 36);
    m_appCore->save_setting(QString(), "network_remote_token", m_token);
    emit addressChanged();
}

void NetworkRemote::startPairing() {
    const QString letters = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
    m_pairingCode.clear();
    for (int i = 0; i < 6; ++i)
        m_pairingCode += letters[QRandomGenerator::system()->bounded(letters.size())];
    m_wrongTries = 0;
    emit addressChanged();
}

void NetworkRemote::stopPairing() {
    m_pairingCode.clear();
    emit addressChanged();
}

void NetworkRemote::onAppSettingChanged(const QString &key, const QString &value) {
    if (key == "network_remote")
        setEnabled(value == "On");
}

void NetworkRemote::setEnabled(bool enabled) {
    if (!enabled) {
        m_server.close();
    } else if (!m_server.isListening()) {
        if (m_server.listen(QHostAddress::AnyIPv4, 8765))
            qWarning("Remote: listening on port 8765");
        else
            qWarning("Remote: could not open port 8765");
    }

    emit addressChanged();
}

void NetworkRemote::onNewConnection() {
    QTcpSocket *client = m_server.nextPendingConnection();

    connect(client, &QTcpSocket::readyRead, this, [this, client]() {
        if (!client->canReadLine()) {
            if (client->bytesAvailable() > 4096)
                client->abort();            // far too long to be our request
            return;                         // wait for the rest of the line
        }

        // "GET /<code>/up HTTP/1.1" split by spaces: the second piece is the path
        const QString path = QString::fromUtf8(client->readLine(4096)).section(' ', 1, 1);
        client->readAll();                  // the headers are not needed

        QByteArray status = "200 OK";
        QByteArray body = "ok";
        QByteArray type = "text/html; charset=utf-8";

        // The only files served without the pairing code
        static const QHash<QString, QByteArray> publicFiles {
            { "/",                     "text/html; charset=utf-8" },
            { "/remote.css",           "text/css; charset=utf-8" },
            { "/remote.js",            "text/javascript; charset=utf-8" },
            { "/manifest.webmanifest", "application/manifest+json" },
            { "/icon-192.png",         "image/png" },
            { "/icon-512.png",         "image/png" },
        };

        if (publicFiles.contains(path)) {
            QFile file(":/networkremote" + (path == "/" ? QStringLiteral("/remote.html") : path));
            if (file.open(QIODevice::ReadOnly))
                body = file.readAll();
            type = publicFiles.value(path);
        } else if (path.startsWith("/pair/")) {
            // Trade the short code on the TV for the long token
            const QString guess = path.mid(6).toUpper();    // 6 = length of "/pair/"

            if (m_pairingCode.isEmpty()) {
                status = "403 Forbidden";                   // TV screen not open
                body = "closed";
            } else if (guess == m_pairingCode) {
                body = m_token.toUtf8();
                startPairing();                             // this code is used up
            } else {
                status = "401 Unauthorized";
                body = "wrong";
                if (++m_wrongTries >= 5)
                    startPairing();                         // new code, tries reset
            }
        } else if (path.count('/') != 2) {  // e.g. /favicon.ico
            status = "404 Not Found";
            body = "not found";
        } else if (path.section('/', 1, 1) != m_token) {
            status = "401 Unauthorized";
            body = "wrong code";
        } else {
            // "ping" is not an action, so it only confirms the code
            m_inputManager->pressRemoteAction(path.section('/', 2, 2));
        }

        client->write("HTTP/1.1 " + status
                      + "\r\nContent-Type: " + type + "\r\nConnection: close\r\nContent-Length: "
                      + QByteArray::number(body.size()) + "\r\n\r\n" + body);
        client->disconnectFromHost();
    });
    connect(client, &QTcpSocket::disconnected, client, &QObject::deleteLater);
    // Drop connections that never finish a request
    QTimer::singleShot(5000, client, [client]() { client->abort(); });
}
