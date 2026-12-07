#pragma once

#include <QColor>
#include <QFileSystemWatcher>
#include <QObject>

class Appearance : public QObject {
    Q_OBJECT
    Q_PROPERTY(QColor background READ background NOTIFY changed)
    Q_PROPERTY(QColor foreground READ foreground NOTIFY changed)
    Q_PROPERTY(int radius READ radius NOTIFY changed)

public:
    explicit Appearance(bool demo, QObject *parent = nullptr);
    QColor background() const { return dark ? QColor("#141414") : QColor("#f7f7f7"); }
    QColor foreground() const { return dark ? QColor("#f5f5f5") : QColor("#171717"); }
    int radius() const { return cornerRadius; }

signals:
    void changed();

private:
    void reload();
    QFileSystemWatcher watcher;
    bool dark = true;
    int cornerRadius = 0;
};
