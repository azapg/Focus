#pragma once

#include <QDate>
#include <QJsonObject>
#include <QMap>
#include <QNetworkAccessManager>
#include <QObject>
#include <QVariantList>
#include <QTimer>

class Session;

class Focus : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap intention READ intention NOTIFY changed)
    Q_PROPERTY(int intentionSeconds READ intentionSeconds NOTIFY changed)
    Q_PROPERTY(QVariantList intentionsToday READ intentionsToday NOTIFY historyChanged)
    Q_PROPERTY(QVariantList appsToday READ appsToday NOTIFY activityChanged)
    Q_PROPERTY(QVariantList week READ week NOTIFY activityChanged)
    Q_PROPERTY(int activeSeconds READ activeSeconds NOTIFY activityChanged)
    Q_PROPERTY(QString trackingState READ trackingState NOTIFY changed)
    Q_PROPERTY(QString dnsState READ dnsState NOTIFY changed)
    Q_PROPERTY(bool dnsPending READ dnsPending NOTIFY changed)
    Q_PROPERTY(QVariantList pausesToday READ pausesToday NOTIFY historyChanged)
    Q_PROPERTY(int pauseSeconds READ pauseSeconds NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)

public:
    explicit Focus(const QString &dataDirectory, bool demo, QObject *parent = nullptr);
    ~Focus() override;
    QVariantMap intention() const;
    int intentionSeconds() const;
    QVariantList intentionsToday() const;
    QVariantList appsToday() const;
    QVariantList week() const;
    int activeSeconds() const;
    QString trackingState() const;
    QString dnsState() const { return protection; }
    bool dnsPending() const { return dnsBusy; }
    QVariantList pausesToday() const;
    int pauseSeconds() const { return pauseLeft; }
    QString error() const { return lastError; }

    Q_INVOKABLE bool startIntention(const QString &title, int minutes, const QString &doneWhen);
    Q_INVOKABLE bool extendIntention();
    Q_INVOKABLE bool endIntention(const QString &outcome);
    Q_INVOKABLE void setTracking(bool enabled);
    Q_INVOKABLE void refreshDns();
    Q_INVOKABLE void pauseDns(int minutes, const QString &reason);
    Q_INVOKABLE void resumeDns();

signals:
    void changed();
    void activityChanged();
    void historyChanged();

private:
    QDate today() const;
    qint64 now() const;
    void loadRecentTotals();
    bool saveState(const QJsonObject &next);
    void flushActivity();
    void sample(const QString &app);
    void tick();
    bool readLease();
    void runDns(const QStringList &arguments);
    void setError(const QString &message);
    void notify(const QString &summary);
    void recordPause(int minutes, const QString &reason);

    Session *session = nullptr;
    QString directory;
    QJsonObject state;
    QJsonObject activity;
    QMap<QDate, int> recentTotals;
    QString activeApp;
    qint64 lastSample = 0;
    qint64 lastFlush = 0;
    int pendingMinutes = 0;
    QString pendingReason;
    qint64 lastProbe = 0;
    qint64 notified = 0;
    qint64 demoPauseUntil = 0;
    QDate activityDay;
    QTimer timer;
    QNetworkAccessManager network;
    QString protection = "checking";
    QString lastError;
    int pauseLeft = 0;
    bool dirty = false;
    bool dnsBusy = false;
    bool probeBusy = false;
    bool hadLease = false;
    bool activityError = false;
    bool stateError = false;
    const bool demo;
};
