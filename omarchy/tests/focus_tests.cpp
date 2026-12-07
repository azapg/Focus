#include "focus.h"

#include <QDir>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QtTest>

class FocusTests : public QObject {
    Q_OBJECT

private slots:
    void intentionSurvivesRestart()
    {
        QTemporaryDir directory;
        QVERIFY(directory.isValid());
        {
            Focus focus(directory.path(), false);
            QVERIFY(!focus.startIntention("   ", 45, {}));
            QVERIFY(!focus.startIntention("Draft the guide", 241, {}));
            QVERIFY(focus.startIntention("  Draft the guide  ", 45, "send the draft"));
            QVERIFY(!focus.startIntention("Another task", 10, {}));
        }
        {
            Focus focus(directory.path(), false);
            QCOMPARE(focus.intention().value("title").toString(), "Draft the guide");
            QCOMPARE(focus.intention().value("doneWhen").toString(), "send the draft");
            const auto left = focus.intentionSeconds();
            QVERIFY(focus.extendIntention());
            QVERIFY(focus.intentionSeconds() >= left + 599);
            QVERIFY(focus.endIntention("partly"));
        }
        Focus focus(directory.path(), false);
        QVERIFY(focus.intention().isEmpty());
        QCOMPARE(focus.intentionsToday().size(), 1);
        QCOMPARE(focus.intentionsToday().constFirst().toMap().value("outcome").toString(), "partly");
    }

    void windowFlow()
    {
        QTest::failOnWarning(QRegularExpression("qrc:/"));
        QTemporaryDir directory;
        Focus focus(directory.path(), true);
        QQuickStyle::setStyle("Basic");
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("focusState", &focus);
        engine.load(QUrl("qrc:/Main.qml"));
        QCOMPARE(engine.rootObjects().size(), 1);
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        QVERIFY(window);
        window->show();
        QVERIFY(QTest::qWaitForWindowExposed(window));

        const auto item = [window](const char *name) {
            return window->findChild<QQuickItem *>(QString::fromLatin1(name));
        };
        const auto click = [window](QQuickItem *control) {
            QVERIFY(control);
            QVERIFY(control->isVisible());
            const auto center = QPointF(control->width(), control->height()) / 2;
            const auto point = control->mapToScene(center).toPoint();
            QVERIFY(QRect(QPoint(), window->size()).contains(point));
            QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, point);
        };
        const QString output = qEnvironmentVariable("FOCUS_CAPTURE_DIR");
        const auto capture = [window, output](const QString &name) {
            if (output.isEmpty())
                return;
            QVERIFY(QDir().mkpath(output));
            QTest::qWait(250);
            const auto image = window->grabWindow();
            QVERIFY(!image.isNull());
            QVERIFY(image.save(output + "/" + name + ".png"));
        };

        auto *intent = item("intentionTitle");
        auto *activity = item("screenTimeCard");
        auto *dns = item("dnsStatus");
        QCOMPARE(window->color(), QColor("#000000"));
        QTRY_VERIFY(dns->mapToScene({}).x() > activity->mapToScene({}).x());
        QTRY_VERIFY(qAbs(dns->mapToScene({}).y() - activity->mapToScene({}).y()) < 55);
        capture("wide");

        window->resize(360, 680);
        QTRY_VERIFY(dns->mapToScene({}).y() > activity->mapToScene({}).y() + activity->height());
        capture("compact");

        click(item("weekTab"));
        QTRY_VERIFY(!intent->isVisible());
        QCOMPARE(item("weekTotal")->property("text").toString(), "6h 33m total");
        capture("week");
        click(item("todayTab"));
        QTRY_VERIFY(intent->isVisible());
        click(item("weekTab"));
        QTRY_VERIFY(!intent->isVisible());
        click(item("dockDns"));
        QTRY_VERIFY(intent->isVisible());
        QTRY_VERIFY(dns->mapToScene({}).y() < window->height() - 60);

        QCOMPARE(focus.dnsState(), "protected");
        focus.pauseDns(5, {});
        QCOMPARE(focus.dnsState(), "protected");
        auto *reason = item("pauseReason");
        // Repeater delegates are visual children. Locate the 5-minute choice in that tree.
        const auto findVisual = [](auto &&find, QQuickItem *parent, const QString &name) -> QQuickItem * {
            if (parent->objectName() == name)
                return parent;
            for (auto *child : parent->childItems()) {
                if (auto *found = find(find, child, name))
                    return found;
            }
            return nullptr;
        };
        click(findVisual(findVisual, window->contentItem(), "pauseFor5"));
        QTRY_VERIFY(reason->hasActiveFocus());
        QVERIFY(!item("confirmPause")->isEnabled());
        reason->setProperty("text", "Read a reference");
        click(item("confirmPause"));
        QCOMPARE(focus.dnsState(), "paused");
        capture("paused");
        click(item("resumeDns"));
        QTRY_COMPARE(focus.dnsState(), "protected");
        QCOMPARE(focus.pausesToday().size(), 1);

        QVERIFY(focus.endIntention("done"));
        QTest::keyClick(window, Qt::Key_N, Qt::ControlModifier);
        auto *input = item("intentionInput");
        QTRY_VERIFY(input->hasActiveFocus());
        input->setProperty("text", "Revise the guide");
        auto *start = item("startIntention");
        QTRY_VERIFY(start->isEnabled());
        QTRY_VERIFY(start->mapToScene({}).y() > input->mapToScene({}).y() + input->height());
        click(start);
        QTRY_COMPARE(focus.intention().value("title").toString(), "Revise the guide");
        QVERIFY(QDir(directory.path()).isEmpty());

        window->resize(250, 550);
        auto *dockDns = item("dockDns");
        QTRY_VERIFY(dockDns->mapToScene({}).x() + dockDns->width() <= window->width());
        capture("minimum");
    }
};

QTEST_MAIN(FocusTests)
#include "focus_tests.moc"
