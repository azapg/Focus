#include "appearance.h"
#include "focus.h"

#include <QCommandLineParser>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLockFile>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QTimer>
#include <sys/stat.h>

int main(int argc, char *argv[])
{
    umask(0077);
    QGuiApplication app(argc, argv);
    app.setApplicationName("Focus");
    app.setDesktopFileName("focus");
    app.setQuitOnLastWindowClosed(false);
    app.setWindowIcon(QIcon(":/icon.svg"));
    QQuickStyle::setStyle("Material");

    QCommandLineParser parser;
    parser.setApplicationDescription("Focus for Omarchy");
    const QCommandLineOption demoOption("demo", "Open sample data without tracking or changing DNS.");
    const QCommandLineOption backgroundOption("background", "Start with the window closed.");
    parser.addOptions({demoOption, backgroundOption});
    parser.addHelpOption();
    parser.process(app);
    const bool demo = parser.isSet(demoOption);
    const bool background = !demo && parser.isSet(backgroundOption);

    const auto runtime = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    const auto endpoint = runtime + "/focus";
    QLockFile lock(endpoint + ".lock");
    lock.setStaleLockTime(0);
    if (!demo && !lock.tryLock()) {
        if (background)
            return 0;
        QLocalSocket peer;
        for (int attempt = 0; attempt < 3; ++attempt) {
            peer.connectToServer(endpoint);
            if (peer.waitForConnected(500)) {
                peer.write("open\n");
                peer.flush();
                if (peer.bytesToWrite())
                    peer.waitForBytesWritten(1000);
                return 0;
            }
            peer.abort();
        }
        qCritical("Focus is already running but could not receive the launcher request.");
        return 1;
    }

    QLocalServer server;
    if (!demo) {
        QLocalServer::removeServer(endpoint);
        server.setSocketOptions(QLocalServer::UserAccessOption);
        if (!server.listen(endpoint)) {
            qCritical("Focus could not open its launcher socket.");
            return 1;
        }
    }

    const auto directory = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    Focus focus(directory, demo);
    Appearance appearance(demo);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("focusState", &focus);
    engine.rootContext()->setContextProperty("appearance", &appearance);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    if (!window)
        return 1;

    auto show = [window] {
        window->show();
        window->raise();
        window->requestActivate();
    };
    QObject::connect(&server, &QLocalServer::newConnection, &app, [&server, show] {
        while (auto *peer = server.nextPendingConnection()) {
            // The socket is private to the desktop user and has one action.
            show();
            peer->disconnectFromServer();
            peer->deleteLater();
        }
    });
    if (!background)
        show();
    return app.exec();
}
