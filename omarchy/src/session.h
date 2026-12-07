#pragma once

#include <QObject>

class QLocalSocket;
class QSocketNotifier;
class QJsonObject;
struct wl_display;
struct wl_registry;
struct wl_seat;
struct ext_idle_notifier_v1;
struct ext_idle_notification_v1;
struct hyprland_lock_notifier_v1;
struct hyprland_lock_notification_v1;

class Session : public QObject {
    Q_OBJECT

public:
    explicit Session(QObject *parent = nullptr);
    ~Session() override;
    bool available() const;
    bool away() const;
    void sample();

signals:
    void windowSampled(const QJsonObject &window);
    void availabilityChanged();
    void presenceChanged();
    void sleepChanged(bool sleeping);

private slots:
    void reportSleep(bool sleeping);

private:
    void dispatch();
    static void global(void *data, wl_registry *registry, unsigned name, const char *interface, unsigned version);
    static void removed(void *data, wl_registry *registry, unsigned name);
    static void idle(void *data, ext_idle_notification_v1 *);
    static void resumed(void *data, ext_idle_notification_v1 *);
    static void locked(void *data, hyprland_lock_notification_v1 *);
    static void unlocked(void *data, hyprland_lock_notification_v1 *);
    static void setPresence(Session *session, bool &field, bool value);

    wl_display *display = nullptr;
    wl_registry *registry = nullptr;
    wl_seat *seat = nullptr;
    ext_idle_notifier_v1 *idleManager = nullptr;
    ext_idle_notification_v1 *idleNotification = nullptr;
    hyprland_lock_notifier_v1 *lockManager = nullptr;
    hyprland_lock_notification_v1 *lockNotification = nullptr;
    QSocketNotifier *notifier = nullptr;
    QLocalSocket *request = nullptr;
    QString socketPath;
    bool idleNow = false;
    bool lockedNow = false;
};
