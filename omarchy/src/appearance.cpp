#include "appearance.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QRegularExpression>
#include <QTimer>

Appearance::Appearance(bool demo, QObject *parent) : QObject(parent)
{
    if (demo)
        return;
    connect(&watcher, &QFileSystemWatcher::fileChanged, this, &Appearance::reload);
    connect(&watcher, &QFileSystemWatcher::directoryChanged, this, &Appearance::reload);
    reload();
}

void Appearance::reload()
{
    const auto state = qEnvironmentVariable("XDG_STATE_HOME", QDir::homePath() + "/.local/state");
    const auto config = qEnvironmentVariable("XDG_CONFIG_HOME", QDir::homePath() + "/.config");
    const auto omarchy = state + "/omarchy";
    const auto theme = omarchy + "/current/theme/colors.toml";
    for (const auto &directory : {omarchy, omarchy + "/current", config + "/hypr"}) {
        if (QFile::exists(directory) && !watcher.directories().contains(directory))
            watcher.addPath(directory);
    }
    for (const auto &path : {theme, config + "/hypr/looknfeel.lua"}) {
        if (QFile::exists(path) && !watcher.files().contains(path))
            watcher.addPath(path);
    }

    QFile file(theme);
    if (file.open(QIODevice::ReadOnly)) {
        static const QRegularExpression pattern(R"re((?m)^\s*background\s*=\s*"(#[0-9a-fA-F]{6})")re");
        const QColor color(pattern.match(QString::fromUtf8(file.readAll())).captured(1));
        if (color.isValid()) {
            dark = qGray(color.rgb()) < 128;
            emit changed();
        }
    }

    if (qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE"))
        return;
    auto *process = new QProcess(this);
    connect(process, &QProcess::errorOccurred, process, &QObject::deleteLater);
    connect(process, &QProcess::finished, this, [this, process](int code) {
        const auto option = QJsonDocument::fromJson(process->readAllStandardOutput()).object();
        if (!code && option.value("int").isDouble()) {
            cornerRadius = qBound(0, option.value("int").toInt(), 16);
            emit changed();
        }
        process->deleteLater();
    });
    QTimer::singleShot(1500, process, [process] {
        if (process->state() != QProcess::NotRunning)
            process->kill();
    });
    process->start("/usr/bin/hyprctl", {"-j", "getoption", "decoration:rounding"});
}
