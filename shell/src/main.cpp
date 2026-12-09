// LeonOS shell — Phase 3 skeleton.
//
// Loads the QML shell, registers the IBM Plex fonts from design/fonts, and
// can render a PNG screenshot without a display (offscreen platform + Qt
// Quick software backend). CI uses --screenshot for the design review; a
// real session uses the Wayland platform plugin once the compositor has a
// DRM backend.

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

    parser.addOption(screenshotOption);
    parser.addOption(themeOption);
    parser.addOption(fontsOption);
    parser.process(app);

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

    QQmlApplicationEngine engine;
    const QVariantMap startup{{QStringLiteral("theme"), parser.value(themeOption)}};
    engine.rootContext()->setContextProperty(QStringLiteral("Startup"), startup);

    // loadFromModule exists from Qt 6.5; the arm64 runner images ship 6.4,
    // so fall back to the resource URL that qt_add_qml_module generates.
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
    engine.loadFromModule("LeonOSShell", "Main");
#else
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/LeonOSShell/qml/Main.qml")));
#endif
    if (engine.rootObjects().isEmpty())
        return 1;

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
