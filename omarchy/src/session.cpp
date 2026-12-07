#include "session.h"

#include "ext-idle-notify-v1-client.h"
#include "hyprland-lock-notify-v1-client.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QDBusConnection>
#include <QLocalSocket>
#include <QSocketNotifier>
#include <QTimer>
#include <cstring>

Session::Session(QObject *parent) : QObject(parent)
{
    const auto runtime = qEnvironmentVariable("XDG_RUNTIME_DIR");
    const auto signature = qEnvironmentVariable("HYPRLAND_INSTANCE_SIGNATURE");
    if (runtime.isEmpty() || signature.isEmpty())
        return;

    socketPath = runtime + "/hypr/" + signature + "/.socket.sock";
    display = wl_display_connect(nullptr);
    if (!display)
        return;

    static const wl_registry_listener registryListener{global, removed};
    registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registryListener, this);
    if (wl_display_roundtrip(display) < 0 || !seat || !lockManager || !idleManager)
        return;

    static const ext_idle_notification_v1_listener idleListener{idle, resumed};
    idleNotification = ext_idle_notifier_v1_get_input_idle_notification(idleManager, 120000, seat);
    ext_idle_notification_v1_add_listener(idleNotification, &idleListener, this);

    static const hyprland_lock_notification_v1_listener lockListener{locked, unlocked};
    lockNotification = hyprland_lock_notifier_v1_get_lock_notification(lockManager);
    hyprland_lock_notification_v1_add_listener(lockNotification, &lockListener, this);

    if (wl_display_roundtrip(display) < 0)
        return;
    notifier = new QSocketNotifier(wl_display_get_fd(display), QSocketNotifier::Read, this);
    connect(notifier, &QSocketNotifier::activated, this, &Session::dispatch);
    QDBusConnection::systemBus().connect("org.freedesktop.login1", "/org/freedesktop/login1",
        "org.freedesktop.login1.Manager", "PrepareForSleep", this, SLOT(reportSleep(bool)));
}

Session::~Session()
{
    if (notifier)
        notifier->setEnabled(false);
    if (lockNotification)
        hyprland_lock_notification_v1_destroy(lockNotification);
    if (idleNotification)
        ext_idle_notification_v1_destroy(idleNotification);
    if (lockManager)
        hyprland_lock_notifier_v1_destroy(lockManager);
    if (idleManager)
        ext_idle_notifier_v1_destroy(idleManager);
    if (seat)
        wl_seat_destroy(seat);
    if (registry)
        wl_registry_destroy(registry);
    if (display)
        wl_display_disconnect(display);
}

bool Session::away() const { return idleNow || lockedNow; }
bool Session::available() const { return notifier && notifier->isEnabled(); }

void Session::sample()
{
    if (!available() || away() || request)
        return;

    request = new QLocalSocket(this);
    auto *socket = request;
    auto finish = [this, socket](const QJsonObject &window) {
        if (request != socket)
            return;
        request = nullptr;
        socket->disconnect(this);
        socket->abort();
        socket->deleteLater();
        const auto safe = available() && !away() ? window : QJsonObject{};
        emit windowSampled(safe);
    };

    connect(socket, &QLocalSocket::connected, socket, [socket] { socket->write("j/activewindow"); });
    connect(socket, &QLocalSocket::disconnected, this, [socket, finish] {
        const auto data = QJsonDocument::fromJson(socket->readAll()).object();
        finish(data);
    });
    connect(socket, &QLocalSocket::errorOccurred, this, [finish](QLocalSocket::LocalSocketError error) {
        if (error != QLocalSocket::PeerClosedError)
            finish({});
    });
    QTimer::singleShot(800, socket, [finish] { finish({}); });
    socket->connectToServer(socketPath);
}

void Session::dispatch()
{
    if (wl_display_dispatch(display) >= 0)
        return;
    notifier->setEnabled(false);
    emit availabilityChanged();
}

void Session::reportSleep(bool sleeping) { emit sleepChanged(sleeping); }

void Session::global(void *data, wl_registry *registry, unsigned name, const char *interface, unsigned version)
{
    auto *session = static_cast<Session *>(data);
    if (!session->seat && std::strcmp(interface, wl_seat_interface.name) == 0)
        session->seat = static_cast<wl_seat *>(wl_registry_bind(registry, name, &wl_seat_interface, 1));
    if (version >= 2 && std::strcmp(interface, ext_idle_notifier_v1_interface.name) == 0)
        session->idleManager = static_cast<ext_idle_notifier_v1 *>(wl_registry_bind(registry, name, &ext_idle_notifier_v1_interface, 2));
    if (std::strcmp(interface, hyprland_lock_notifier_v1_interface.name) == 0)
        session->lockManager = static_cast<hyprland_lock_notifier_v1 *>(wl_registry_bind(registry, name, &hyprland_lock_notifier_v1_interface, 1));
}

void Session::removed(void *, wl_registry *, unsigned) {}

void Session::setPresence(Session *session, bool &field, bool value)
{
    if (field == value)
        return;
    field = value;
    emit session->presenceChanged();
}

void Session::idle(void *data, ext_idle_notification_v1 *)
{
    auto *s = static_cast<Session *>(data);
    setPresence(s, s->idleNow, true);
}

void Session::resumed(void *data, ext_idle_notification_v1 *)
{
    auto *s = static_cast<Session *>(data);
    setPresence(s, s->idleNow, false);
}

void Session::locked(void *data, hyprland_lock_notification_v1 *)
{
    auto *s = static_cast<Session *>(data);
    setPresence(s, s->lockedNow, true);
}

void Session::unlocked(void *data, hyprland_lock_notification_v1 *)
{
    auto *s = static_cast<Session *>(data);
    setPresence(s, s->lockedNow, false);
}
