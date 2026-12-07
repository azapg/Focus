#include "session.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>
#include <cstdio>
#include <ctime>

static void writeFrame(const QJsonObject &data)
{
    const auto frame = QJsonDocument(data).toJson(QJsonDocument::Compact);
    std::fwrite(frame.constData(), 1, frame.size(), stdout);
    std::fputc('\n', stdout);
    std::fflush(stdout);
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    Session session;
    if (!session.available()) {
        std::fputs("Focus: the compositor does not expose verified idle and lock events.\n", stderr);
        return 1;
    }

    auto send = [&session](const QJsonObject &window) {
        writeFrame(QJsonObject{
            {"available", session.available()}, {"away", session.away()},
            {"class", window.value("class").toString().left(128)},
            {"pid", window.value("pid")},
            {"title", window.value("title").toString().left(512)}
        });
    };

    QTimer timer;
    QObject::connect(&timer, &QTimer::timeout, &session, [&] {
        if (!session.available() || session.away())
            send({});
        else
            session.sample();
    });
    QObject::connect(&session, &Session::windowSampled, &app, send);
    QObject::connect(&session, &Session::presenceChanged, &session, [&] {
        if (session.away())
            send({});
        else
            session.sample();
    });
    QObject::connect(&session, &Session::availabilityChanged, &app, &QCoreApplication::quit);
    QObject::connect(&session, &Session::sleepChanged, &app, [](bool sleeping) {
        timespec boot{};
        if (clock_gettime(CLOCK_BOOTTIME, &boot) == 0) {
            writeFrame(QJsonObject{{"sleeping", sleeping}, {"wall_ms", QDateTime::currentMSecsSinceEpoch()},
                {"boot_ms", qint64(boot.tv_sec) * 1000 + boot.tv_nsec / 1000000}});
        }
    });
    timer.start(750);
    session.sample();
    return app.exec();
}
