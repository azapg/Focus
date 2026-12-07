#include "focus.h"
#include "session.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkReply>
#include <QNetworkProxy>
#include <QProcess>
#include <QSaveFile>
#include <algorithm>
#include <time.h>

namespace {
constexpr auto helper = "/usr/lib/focus/dns-lease";
constexpr auto lease = "/var/lib/focus-dns/lease";

qint64 bootMilliseconds()
{
    timespec ts{};
    if (clock_gettime(CLOCK_BOOTTIME, &ts) != 0)
        return 0;
    return qint64(ts.tv_sec) * 1000 + ts.tv_nsec / 1000000;
}

QJsonObject readObject(const QString &name, bool *ok = nullptr)
{
    QFile file(name);
    if (!file.exists()) {
        if (ok)
            *ok = true;
        return {};
    }
    const auto doc = file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()) : QJsonDocument();
    if (ok)
        *ok = doc.isObject();
    return doc.object();
}

bool writeObject(const QString &name, const QJsonObject &object)
{
    QSaveFile file(name);
    if (!file.open(QIODevice::WriteOnly))
        return false;
    const auto bytes = QJsonDocument(object).toJson(QJsonDocument::Compact);
    return file.write(bytes) == bytes.size() && file.commit();
}

QString readText(const QString &path)
{
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()).trimmed() : QString();
}

int totalSeconds(const QJsonObject &apps)
{
    qint64 total = 0;
    for (const auto value : apps)
        total += value.toInteger();
    return total / 1000;
}
}

Focus::Focus(const QString &dataDirectory, bool demo, QObject *parent)
    : QObject(parent), directory(dataDirectory), activityDay(today()), demo(demo)
{
    if (demo) {
        const auto start = now() - 18 * 60000;
        state["tracking"] = true;
        state["active"] = QJsonObject{{"title", "Draft the onboarding guide"}, {"doneWhen", "the first draft is sent"},
                                      {"start", start}, {"end", start + 45 * 60000}};
        state["intentions"] = QJsonArray{
            QJsonObject{{"title", "Review the support checklist"}, {"doneWhen", "the open questions are listed"},
                        {"start", start - 50 * 60000}, {"finished", start - 28 * 60000}, {"outcome", "done"}},
            QJsonObject{{"title", "Outline the welcome email"}, {"doneWhen", "the outline is shared"},
                        {"start", start - 25 * 60000}, {"finished", start - 9 * 60000}, {"outcome", "done"}}
        };
        activity = {{"Code", 52 * 60000}, {"Chromium", 21 * 60000}, {"Terminal", 14 * 60000}};
    } else {
        bool ok = false;
        state = readObject(directory + "/state.json", &ok);
        stateError = !ok;
        activity = readObject(directory + "/" + activityDay.toString(Qt::ISODate) + ".json", &ok);
        activityError = !ok;
        if (!QDir().mkpath(directory) || stateError || activityError)
            setError(tr("Focus couldn’t read its local data."));
        session = new Session(this);
        connect(session, &Session::appSampled, this, &Focus::sample);
        connect(session, &Session::presenceChanged, this, [this] {
            activeApp.clear();
            lastSample = 0;
            emit changed();
        });
        connect(session, &Session::availabilityChanged, this, [this] {
            activeApp.clear();
            emit changed();
        });
        network.setProxy(QNetworkProxy::NoProxy);
        network.setTransferTimeout(7000);
    }
    loadRecentTotals();
    connect(&timer, &QTimer::timeout, this, &Focus::tick);
    timer.start(1000);
    refreshDns();
}

Focus::~Focus()
{
    flushActivity();
}

QDate Focus::today() const { return QDate::currentDate(); }
qint64 Focus::now() const { return QDateTime::currentMSecsSinceEpoch(); }

QVariantMap Focus::intention() const
{
    return state.value("active").toObject().toVariantMap();
}

int Focus::intentionSeconds() const
{
    const auto end = state.value("active").toObject().value("end").toInteger();
    return qMax<qint64>(0, (end - now() + 999) / 1000);
}

QVariantList Focus::intentionsToday() const
{
    QVariantList rows;
    const auto history = state.value("intentions").toArray();
    for (qsizetype i = history.size(); i > 0; --i) {
        const auto row = history.at(i - 1).toObject();
        if (QDateTime::fromMSecsSinceEpoch(row.value("finished").toInteger()).date() == today())
            rows.append(row.toVariantMap());
    }
    return rows;
}

void Focus::loadRecentTotals()
{
    recentTotals.clear();
    constexpr int demoMinutes[] = {47, 63, 39, 80, 22, 55};
    for (int offset = 6; offset > 0; --offset) {
        const auto day = activityDay.addDays(-offset);
        recentTotals[day] = demo ? demoMinutes[6 - offset] * 60
            : totalSeconds(readObject(directory + "/" + day.toString(Qt::ISODate) + ".json"));
    }
}

int Focus::activeSeconds() const { return totalSeconds(activity); }

QVariantList Focus::appsToday() const
{
    QVariantList apps;
    const int maxSeconds = activeSeconds();
    for (auto it = activity.begin(); it != activity.end(); ++it) {
        const auto seconds = it.value().toInteger() / 1000;
        if (seconds > 0)
            apps.append(QVariantMap{{"name", it.key()}, {"seconds", seconds}, {"share", double(seconds) / maxSeconds}});
    }
    std::sort(apps.begin(), apps.end(), [](const QVariant &a, const QVariant &b) {
        const auto first = a.toMap();
        const auto second = b.toMap();
        return first.value("seconds") == second.value("seconds")
            ? first.value("name").toString() < second.value("name").toString()
            : first.value("seconds").toInt() > second.value("seconds").toInt();
    });
    return apps;
}

QVariantList Focus::week() const
{
    QVariantList days;
    for (int offset = 6; offset >= 0; --offset) {
        const auto day = activityDay.addDays(-offset);
        const int seconds = offset ? recentTotals.value(day) : activeSeconds();
        days.append(QVariantMap{{"date", day}, {"seconds", seconds}});
    }
    return days;
}

QString Focus::trackingState() const
{
    if (!demo && !session->available())
        return "unavailable";
    if (activityError)
        return "error";
    if (!state.value("tracking").toBool())
        return "off";
    return !demo && session->away() ? "away" : "on";
}

bool Focus::saveState(const QJsonObject &next)
{
    if (!demo && (stateError || !writeObject(directory + "/state.json", next))) {
        setError(tr("Focus couldn’t save your changes."));
        return false;
    }
    const bool newHistory = state.value("intentions") != next.value("intentions") || state.value("pauses") != next.value("pauses");
    state = next;
    lastError.clear();
    if (newHistory)
        emit historyChanged();
    emit changed();
    return true;
}

bool Focus::startIntention(const QString &title, int minutes, const QString &doneWhen)
{
    if (!intention().isEmpty() || title.trimmed().isEmpty() || minutes < 1 || minutes > 240)
        return false;
    const auto start = now();
    auto next = state;
    next["active"] = QJsonObject{{"title", title.trimmed().left(140)}, {"doneWhen", doneWhen.trimmed().left(200)},
                                 {"start", start}, {"end", start + qint64(minutes) * 60000}};
    return saveState(next);
}

bool Focus::extendIntention()
{
    auto active = state.value("active").toObject();
    if (active.isEmpty())
        return false;
    active["end"] = qMax(now(), active.value("end").toInteger()) + 10 * 60000;
    auto next = state;
    next["active"] = active;
    return saveState(next);
}

bool Focus::endIntention(const QString &outcome)
{
    auto active = state.value("active").toObject();
    if (active.isEmpty() || !QStringList{"done", "partly", "no"}.contains(outcome))
        return false;
    auto next = state;
    auto history = next.value("intentions").toArray();
    active["finished"] = now();
    active["outcome"] = outcome;
    history.append(active);
    next["intentions"] = history;
    next.remove("active");
    return saveState(next);
}

void Focus::setTracking(bool enabled)
{
    if (enabled && trackingState() != "off")
        return;
    auto next = state;
    next["tracking"] = enabled;
    if (saveState(next)) {
        activeApp.clear();
        lastSample = 0;
        flushActivity();
    }
}

void Focus::flushActivity()
{
    if (demo || !dirty)
        return;
    if (writeObject(directory + "/" + activityDay.toString(Qt::ISODate) + ".json", activity)) {
        dirty = false;
        activityError = false;
    } else {
        activityError = true;
        setError(tr("Focus couldn’t save today’s screen time."));
    }
}

void Focus::sample(const QString &app)
{
    const auto clock = bootMilliseconds();
    const auto delta = clock - lastSample;
    if (!app.isEmpty() && activeApp == app && delta > 0 && delta <= 2500
            && activityDay == today() && state.value("tracking").toBool()) {
        activity[app] = activity.value(app).toInteger() + delta;
        dirty = true;
        emit activityChanged();
    }
    activeApp = app;
    lastSample = clock;
}

void Focus::tick()
{
    if (!demo) {
        const auto day = today();
        if (day != activityDay) {
            flushActivity();
            if (!dirty) {
                activityDay = day;
                bool ok = false;
                activity = readObject(directory + "/" + day.toString(Qt::ISODate) + ".json", &ok);
                activityError = !ok;
                loadRecentTotals();
                emit activityChanged();
                emit historyChanged();
            }
            activeApp.clear();
        }
        if (state.value("tracking").toBool()) {
            if (bootMilliseconds() - lastFlush >= 10000) {
                lastFlush = bootMilliseconds();
                flushActivity();
            }
            if (!activityError)
                session->sample();
        }
    }
    const auto end = state.value("active").toObject().value("end").toInteger();
    if (end > 0 && end <= now() && end != notified) {
        notified = end;
        notify(tr("Time’s up. How did your intention go?"));
    }

    const bool hadPause = hadLease;
    hadLease = readLease();
    if (!dnsBusy && !hadLease && (hadPause || (now() - lastProbe > 60000)))
        refreshDns();
    emit changed();
}

bool Focus::readLease()
{
    if (demo) {
        pauseLeft = qMax<qint64>(0, (demoPauseUntil - now() + 999) / 1000);
        protection = pauseLeft > 0 ? "paused" : "protected";
        return pauseLeft > 0;
    }
    if (!QFileInfo::exists(lease)) {
        pauseLeft = 0;
        return false;
    }
    const auto fields = readText(lease).simplified().split(' ');
    const auto boot = readText("/proc/sys/kernel/random/boot_id");
    const bool active = fields.size() == 3 && fields[0] == boot && fields[2] == "paused";
    pauseLeft = active ? qMax<qint64>(0, fields[1].toLongLong() - bootMilliseconds() / 1000) : 0;
    protection = pauseLeft ? "paused" : "restoring";
    return true;
}

void Focus::refreshDns()
{
    if (dnsBusy || probeBusy)
        return;
    hadLease = readLease();
    lastProbe = now();
    if (demo || hadLease) {
        emit changed();
        return;
    }
    if (!QFileInfo::exists("/usr/bin/nextdns") && !QFileInfo::exists("/usr/local/bin/nextdns")) {
        protection = "setup";
        emit changed();
        return;
    }
    probeBusy = true;
    protection = "checking";
    emit changed();
    auto *service = new QProcess(this);
    connect(service, &QProcess::errorOccurred, this, [this, service](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            probeBusy = false;
            protection = "unverified";
            emit changed();
            service->deleteLater();
        }
    });
    connect(service, &QProcess::finished, this, [this, service](int code, QProcess::ExitStatus status) {
        service->deleteLater();
        const QString result = QString::fromUtf8(service->readAllStandardOutput()).trimmed();
        if (status != QProcess::NormalExit || (code && result != "inactive" && result != "failed")) {
            probeBusy = false;
            protection = "unverified";
            emit changed();
            return;
        }
        if (code != 0 || result != "active") {
            probeBusy = false;
            protection = "unverified";
            emit changed();
            return;
        }

        QNetworkRequest request(QUrl("https://test.nextdns.io/"));
        request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
        auto *reply = network.get(request);
        connect(reply, &QNetworkReply::finished, this, [this, reply] {
            probeBusy = false;
            reply->deleteLater();
            if (!readLease()) {
                const auto report = QJsonDocument::fromJson(reply->readAll()).object();
                if (reply->error() != QNetworkReply::NoError)
                    protection = "unverified";
                else
                    protection = report.value("status").toString() == "ok"
                            && report.value("protocol").toString().compare("DOH", Qt::CaseInsensitive) == 0
                            && !report.value("profile").toString().isEmpty() ? "protected" : "unverified";
            }
            emit changed();
        });
    });
    QTimer::singleShot(3000, service, [service] {
        if (service->state() != QProcess::NotRunning)
            service->kill();
    });
    service->start("/usr/bin/systemctl", {"is-active", "nextdns.service"});
}

void Focus::pauseDns(int minutes, const QString &reason)
{
    if (protection != "protected" || !QList<int>{1, 5, 10, 30}.contains(minutes) || reason.trimmed().isEmpty())
        return;
    if (demo) {
        demoPauseUntil = now() + minutes * 60000;
        recordPause(minutes, reason);
        refreshDns();
        return;
    }
    if (dnsBusy)
        return;
    pendingReason = reason.trimmed().left(200);
    pendingMinutes = minutes;
    runDns({"pause", QString::number(minutes)});
}

void Focus::resumeDns()
{
    if (protection != "paused" && protection != "restoring")
        return;
    if (demo) {
        demoPauseUntil = 0;
        refreshDns();
        return;
    }
    runDns({"resume"});
}

void Focus::runDns(const QStringList &arguments)
{
    if (dnsBusy)
        return;
    if (!QFileInfo::exists(helper)) {
        pendingMinutes = 0;
        pendingReason.clear();
        setError(tr("Install the Focus package to use timed DNS pauses."));
        return;
    }
    dnsBusy = true;
    lastError.clear();
    emit changed();
    auto *process = new QProcess(this);
    connect(process, &QProcess::errorOccurred, this, [this, process](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            dnsBusy = false;
            pendingMinutes = 0;
            pendingReason.clear();
            setError(tr("Focus couldn’t open the administrator prompt."));
            process->deleteLater();
        }
    });
    connect(process, &QProcess::finished, this, [this, process](int code, QProcess::ExitStatus status) {
        dnsBusy = false;
        const auto message = QString::fromUtf8(process->readAllStandardError()).trimmed();
        process->deleteLater();
        if (status != QProcess::NormalExit || code != 0) {
            if (code == 126 || code == 127)
                setError(tr("DNS change wasn’t authorized."));
            else {
                qWarning("DNS lease command failed: %s", qPrintable(message));
                setError(tr("Focus couldn’t change DNS. Check the NextDNS service and try again."));
            }
        }
        if (code == 0 && status == QProcess::NormalExit && pendingMinutes > 0)
            recordPause(pendingMinutes, pendingReason);
        pendingMinutes = 0;
        pendingReason.clear();
        refreshDns();
    });
    process->start("/usr/bin/pkexec", QStringList{helper} + arguments);
}

void Focus::setError(const QString &message)
{
    lastError = message;
    emit changed();
}

void Focus::notify(const QString &summary)
{
    if (!demo)
        QProcess::startDetached("/usr/bin/notify-send", {"--app-name=Focus", "--icon=focus", summary});
}

QVariantList Focus::pausesToday() const
{
    QVariantList rows;
    const auto history = state.value("pauses").toArray();
    for (qsizetype i = history.size(); i > 0; --i) {
        const auto row = history.at(i - 1).toObject();
        if (QDateTime::fromMSecsSinceEpoch(row.value("start").toInteger()).date() == today())
            rows.append(row.toVariantMap());
    }
    return rows;
}

void Focus::recordPause(int minutes, const QString &reason)
{
    auto next = state;
    auto history = state.value("pauses").toArray();
    history.append(QJsonObject{{"start", now()}, {"reason", reason.trimmed().left(200)}, {"minutes", minutes}});
    next["pauses"] = history;
    saveState(next);
}
