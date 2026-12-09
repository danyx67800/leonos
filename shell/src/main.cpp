// LeonOS shell — Phase 5.
//
// Loads the QML shell, registers the IBM Plex fonts from design/fonts, and
// can render a PNG screenshot without a display (offscreen platform + Qt
// Quick software backend). The privacy panel and Settings read the local
// leon-privacy service over the session bus. CI uses --screenshot (plus
// --theme, --scale and --state) for the design review; a real session uses
// the Wayland platform plugin once the compositor has a DRM backend.

#include "privacyclient.h"

#include <QCommandLineOption>
#include <QCommandLineParser>
#include <QCoreApplication>
#include <QDirIterator>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QUrl>
#include <QTimer>
#include <QVariantMap>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("leon-shell"));
    QCoreApplication::setApplicationVersion(QStringLiteral("0.1.0"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral(
        "LeonOS shell skeleton (Qt 6 / QML). No telemetry, no network access."));
    parser.addHelpOption();
    parser.addVersionOption();

    QCommandLineOption screenshotOption(
        {QStringLiteral("s"), QStringLiteral("screenshot")},
        QStringLiteral("Save a PNG of the window and exit."),
        QStringLiteral("path"));
    QCommandLineOption themeOption(
        {QStringLiteral("t"), QStringLiteral("theme")},
        QStringLiteral("Theme: light, dark or high-contrast."),
        QStringLiteral("name"), QStringLiteral("light"));
    QCommandLineOption fontsOption(
        {QStringLiteral("f"), QStringLiteral("fonts")},
        QStringLiteral("Directory with .ttf files to register (searched recursively)."),
        QStringLiteral("dir"), qEnvironmentVariable("LEONOS_FONT_DIR"));
    QCommandLineOption scaleOption(
        QStringLiteral("scale"),
        QStringLiteral("UI scale factor, 1.0 to 2.0 (1.5 = 150% text and layout)."),
        QStringLiteral("factor"), QStringLiteral("1.0"));
    QCommandLineOption stateOption(
        QStringLiteral("state"),
        QStringLiteral("Screenshot state: default, states (hover/focus/revoked) or settings (Privacy page)."),
        QStringLiteral("name"), QStringLiteral("default"));
    QCommandLineOption checkPrivacyOption(
        QStringLiteral("check-privacy"),
        QStringLiteral("Print the privacy service state and exit; code 0 needs live data."));

    parser.addOption(screenshotOption);
    parser.addOption(themeOption);
    parser.addOption(fontsOption);
    parser.addOption(scaleOption);
    parser.addOption(stateOption);
    parser.addOption(checkPrivacyOption);
    parser.process(app);

    bool scaleOk = false;
    const double scale = parser.value(scaleOption).toDouble(&scaleOk);
    if (!scaleOk || scale < 1.0 || scale > 2.0) {
        qWarning("invalid --scale: %s (expected 1.0 to 2.0)",
                 qPrintable(parser.value(scaleOption)));
        return 2;
    }
    const QString state = parser.value(stateOption);
    if (state != QStringLiteral("default") && state != QStringLiteral("states")
        && state != QStringLiteral("settings")) {
        qWarning("invalid --state: %s (expected default, states or settings)",
                 qPrintable(state));
        return 2;
    }

    const QString fontDir = parser.value(fontsOption);
    if (!fontDir.isEmpty()) {
        int loaded = 0;
        QDirIterator it(fontDir, {QStringLiteral("*.ttf")}, QDir::Files,
                        QDirIterator::Subdirectories);
        while (it.hasNext()) {
            if (QFontDatabase::addApplicationFont(it.next()) >= 0)
                ++loaded;
        }
        qInfo("fonts registered: %d from %s", loaded, qPrintable(fontDir));
    }

    PrivacyClient privacy;

    QQmlApplicationEngine engine;
    const QVariantMap startup{
        {QStringLiteral("theme"), parser.value(themeOption)},
        {QStringLiteral("scale"), scale},
        {QStringLiteral("state"), state},
        // Headless capture has no pointer: the shell turns pointer hover off
        // so screenshots show only real states, or explicit preview states.
        {QStringLiteral("headless"),
         QGuiApplication::platformName() == QStringLiteral("offscreen")}};
    engine.rootContext()->setContextProperty(QStringLiteral("Startup"), startup);
    engine.rootContext()->setContextProperty(QStringLiteral("Privacy"), &privacy);

    // Resource URL is fixed by RESOURCE_PREFIX in CMakeLists.txt, so it is
    // the same on Qt 6.4 and 6.5+ (loadFromModule only exists from 6.5).
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/LeonOSShell/qml/Main.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;

    if (parser.isSet(checkPrivacyOption)) {
        QTimer::singleShot(800, &app, [&privacy]() {
            const int count = privacy.accesses().size();
            qInfo("privacy probe: available=%s accesses=%d",
                  privacy.available() ? "true" : "false", count);
            QCoreApplication::exit(privacy.available() && count > 0 ? 0 : 1);
        });
    }

    const QString shotPath = parser.value(screenshotOption);
    if (!shotPath.isEmpty()) {
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        if (!window)
            return 2;
        // Two frames are not always enough under software rendering; 1.2 s
        // is stable in CI and costs nothing.
        QTimer::singleShot(1200, window, [window, shotPath]() {
            const QImage image = window->grabWindow();
            if (image.isNull() || !image.save(shotPath)) {
                qWarning("screenshot failed: %s", qPrintable(shotPath));
                QCoreApplication::exit(3);
                return;
            }
            qInfo("screenshot written: %s (%dx%d)", qPrintable(shotPath),
                  image.width(), image.height());
            QCoreApplication::quit();
        });
    }

    return app.exec();
}
