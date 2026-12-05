#include <QColor>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QTimer>
#include <QFileSystemWatcher>
#include <QProcessEnvironment>
#include <QUrl>
#include <QtWebEngineQuick/qtwebenginequickglobal.h>
#include <functional>

class Quattro : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList activity READ activity NOTIFY changed)
    Q_PROPERTY(QVariantList worlds READ worlds NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(bool sending READ sending NOTIFY changed)
    Q_PROPERTY(QString initialContext READ initialContext CONSTANT)
    Q_PROPERTY(QColor accent READ accent NOTIFY changed)
    Q_PROPERTY(QColor background READ background NOTIFY changed)
    Q_PROPERTY(QString origin READ origin CONSTANT)
    Q_PROPERTY(QString initialView READ initialView CONSTANT)

public:
    explicit Quattro(QString cli, QString context, QString view) : cli_(std::move(cli)), context_(std::move(context)), view_(std::move(view)) {
        // A theme switch replaces the files under current/, so the watch is on
        // the folders and is re-armed after each change rather than polled.
        connect(&themeWatch_, &QFileSystemWatcher::directoryChanged, this, &Quattro::updateTheme);
        connect(&themeWatch_, &QFileSystemWatcher::fileChanged, this, &Quattro::updateTheme);
        updateTheme();
    }

    QVariantList activity() const { return activity_; }
    QVariantList worlds() const { return worlds_; }
    QString message() const { return message_; }
    bool sending() const { return sending_; }
    QString initialContext() const { return context_; }
    QColor accent() const { return accent_; }
    QColor background() const { return background_; }
    QString origin() const { return QStringLiteral("http://127.0.0.1:3002"); }
    QString initialView() const { return view_; }

    Q_INVOKABLE bool isLocal(const QUrl &url) const {
        const QUrl local(origin());
        return url.scheme() == local.scheme() && url.host() == local.host() &&
            url.port() == local.port() && url.userInfo().isEmpty();
    }

    Q_INVOKABLE void refresh() {
        if (refreshing_) return;
        refreshing_ = true;
        call({"work", "list"}, {{"all", true}}, [this](const QJsonDocument &result, bool ok) {
            if (ok) activity_ = result.object().value("work").toArray().toVariantList();
            refreshing_ = false;
            emit changed();
        });
        if (!loadingWorlds_) {
            loadingWorlds_ = true;
            call({"world", "list"}, {}, [this](const QJsonDocument &result, bool ok) {
                loadingWorlds_ = false;
                if (!ok) return;
                worlds_.clear();
                for (const auto &value : result.array()) {
                    const auto world = value.toObject();
                    if (world.value("live").toBool()) worlds_.append(world.toVariantMap());
                }
                emit changed();
            });
        }
    }

    Q_INVOKABLE void open(const QString &target) {
        const QUrl url(target);
        const bool loopback = url.host() == "127.0.0.1" || url.host() == "localhost" || url.host() == "::1";
        if (url.isValid() && !url.host().isEmpty() && url.userInfo().isEmpty()
            && (url.scheme() == "https" || (url.scheme() == "http" && loopback))) {
            if (QDesktopServices::openUrl(url)) return;
        }
        setMessage(tr("Could not open this result."));
    }

    Q_INVOKABLE void handoff(const QString &task, const QString &scope, bool allowWrites, const QString &world) {
        const auto request = task.trimmed();
        if (request.isEmpty() || sending_) return;
        QString context;
        if (!scope.trimmed().isEmpty()) {
            const QFileInfo selected(QDir::cleanPath(scope.trimmed()));
            if (!selected.isAbsolute() || !selected.exists()) {
                setMessage(tr("Choose an existing absolute path, or clear the context."));
                return;
            }
            context = selected.canonicalFilePath();
        }
        const auto launcher = QStandardPaths::findExecutable("uwsm-app");
        const auto terminal = QStandardPaths::findExecutable("xdg-terminal-exec");
        const auto codex = QStandardPaths::findExecutable("codex");
        if (launcher.isEmpty() || terminal.isEmpty() || codex.isEmpty()) {
            setMessage(tr("Codex, uwsm-app and xdg-terminal-exec must be available on PATH."));
            return;
        }
        sending_ = true;
        setMessage(tr("Saving the handoff…"));
        QJsonObject report{{"title", request.simplified().left(90)}, {"status", "proposed"},
             {"detail", tr("Queued from Quattro. It becomes active when the Codex session reports that it started.")}};
        if (!world.isEmpty()) report.insert("worldId", world);
        call({"work", "report"}, report,
             [this, request, context, launcher, terminal, codex, allowWrites, world](const QJsonDocument &result, bool ok) {
            sending_ = false;
            if (!ok) { emit changed(); return; }
            const auto id = result.object().value("work").toObject().value("id").toString();
            if (id.isEmpty()) {
                setMessage(tr("PersonalOS did not return a work ID."));
                return;
            }
            const QFileInfo selected(context);
            const QString directory = context.isEmpty() ? QDir::homePath()
                : selected.isDir() ? context : selected.absolutePath();
            const QString scopeText = context.isEmpty() ? "No project context was shared. Ask before inspecting any project."
                : QStringLiteral("User-shared context path: %1. Work only within this scope and ask before expanding it.").arg(context);
            const QString worldContext = world.isEmpty() ? QString() : QStringLiteral("\nPersonalOS World: %1. Read its standing brief before making changes.").arg(world);
            const QString prompt = QStringLiteral(
                "This is a user-confirmed Avlio Quattro task.\n%1\n\nTask:\n%2\n\n"
                "Track work ID %3 on local PersonalOS. Use CLI %4 with work report --input - and JSON on stdin. "
                "Send status working when you start, needs_you if blocked on the person, and done only with the result and verification. "
                "Include a result URL and a rollback step when relevant. If you changed Omarchy, also record the change and its tested status in Omarchy Change Desk. "
                "If you could not finish, report failed with the reason.").arg(scopeText + worldContext, request, id, cli_);
            const QString sandbox = allowWrites && !context.isEmpty() && selected.isDir() ? "workspace-write" : "read-only";
            if (!QProcess::startDetached(launcher, {"--", terminal, "--dir=" + directory, codex, "--sandbox", sandbox, "--cd", directory, "--", prompt}, directory)) {
                setMessage(tr("The handoff was saved, but the terminal could not open."));
                refresh();
                return;
            }
            setMessage(tr("Codex launch requested. Activity updates when the agent reports back."));
            emit handedOff();
            refresh();
        });
    }

signals:
    void changed();
    void handedOff();
    void activateView(const QString &view, const QString &context);

private:
    using Reply = std::function<void(const QJsonDocument &, bool)>;
    void call(QStringList args, const QJsonObject &payload, Reply reply) {
        auto *process = new QProcess(this);
        auto *timer = new QTimer(process);
        timer->setSingleShot(true);
        connect(timer, &QTimer::timeout, process, [process] { process->kill(); });
        connect(process, &QProcess::started, process, [process, payload] {
            process->write(QJsonDocument(payload).toJson(QJsonDocument::Compact));
            process->closeWriteChannel();
        });
        connect(process, &QProcess::errorOccurred, this, [this, process, reply](QProcess::ProcessError error) {
            if (error != QProcess::FailedToStart) return;
            setMessage(tr("Cannot run the local Avlio CLI. Set AVLIO_QUATTRO_CLI to its executable path."));
            reply({}, false);
            process->deleteLater();
        });
        connect(process, &QProcess::finished, this, [this, process, timer, reply](int code, QProcess::ExitStatus status) {
            timer->stop();
            const auto doc = QJsonDocument::fromJson(process->readAllStandardOutput());
            const bool ok = status == QProcess::NormalExit && code == 0 && !doc.isNull();
            if (!ok) {
                auto error = doc.object().value("text").toString();
                if (error.isEmpty()) error = QString::fromUtf8(process->readAllStandardError()).trimmed();
                setMessage(error.isEmpty() ? tr("The local Avlio service did not answer.") : error.left(300));
            }
            reply(doc, ok);
            process->deleteLater();
        });
        args << "--input" << "-";
        auto environment = QProcessEnvironment::systemEnvironment();
        environment.insert("AVLIO_ORIGIN", origin());
        process->setProcessEnvironment(environment);
        process->start(cli_, args);
        timer->start(20000);
    }

    void setMessage(const QString &message) { message_ = message; emit changed(); }

    void updateTheme() {
        const auto current = qEnvironmentVariable("XDG_STATE_HOME", QDir::homePath() + "/.local/state") + "/omarchy/current";
        const auto colors = current + "/theme/colors.toml";
        for (const auto &path : {current, current + "/theme", colors})
            if (QFileInfo::exists(path) && !themeWatch_.files().contains(path) && !themeWatch_.directories().contains(path)) themeWatch_.addPath(path);
        QFile file(colors);
        QColor next("#c9e991"), ground("#191d1b");
        if (file.open(QIODevice::ReadOnly)) {
            for (const auto &line : QString::fromUtf8(file.readAll()).split(QChar(10))) {
                const auto key = line.section('=', 0, 0).trimmed();
                const auto value = line.section('=', 1).trimmed();
                const QColor parsed(value.mid(1, 7));
                if (!parsed.isValid()) continue;
                if (key == "accent") next = parsed;
                else if (key == "background") ground = parsed;
            }
        }
        if (next != accent_ || ground != background_) { accent_ = next; background_ = ground; emit changed(); }
    }

    QString cli_, context_, view_, message_;
    QVariantList activity_, worlds_;
    QColor accent_, background_;
    QFileSystemWatcher themeWatch_;
    bool sending_ = false, refreshing_ = false, loadingWorlds_ = false;
};

int main(int argc, char **argv) {
    QtWebEngineQuick::initialize();
    QGuiApplication app(argc, argv);
    app.setDesktopFileName("avlio-quattro");
    QQuickStyle::setStyle("Material");
    const auto args = app.arguments();
    const auto cli = qEnvironmentVariable("AVLIO_QUATTRO_CLI", QDir::homePath() + "/.local/bin/avlioctl");
    const int contextIndex = args.indexOf("--context");
    const int viewIndex = args.indexOf("--view");
    const auto view = args.value(viewIndex >= 0 ? viewIndex + 1 : -1);
    const auto context = args.value(contextIndex >= 0 ? contextIndex + 1 : -1);
    const auto socketPath = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + "/avlio-quattro.sock";
    QLocalSocket existing;
    existing.connectToServer(socketPath);
    if (existing.waitForConnected(250)) {
        existing.write(QJsonDocument(QJsonObject{{"view", view}, {"context", context}}).toJson(QJsonDocument::Compact) + char(10));
        existing.flush();
        existing.waitForBytesWritten(250);
        return 0;
    }
    if (existing.error() == QLocalSocket::ConnectionRefusedError) QLocalServer::removeServer(socketPath);
    Quattro backend(cli, context, view);
    QLocalServer server;
    server.setSocketOptions(QLocalServer::UserAccessOption);
    if (!server.listen(socketPath)) return 1;
    QObject::connect(&server, &QLocalServer::newConnection, &backend, [&] {
        while (auto *client = server.nextPendingConnection()) {
            auto receive = [client, &backend] {
                if (!client->canReadLine()) return;
                const auto message = QJsonDocument::fromJson(client->readLine()).object();
                emit backend.activateView(message.value("view").toString(), message.value("context").toString());
                client->disconnectFromServer();
            };
            QObject::connect(client, &QLocalSocket::readyRead, &backend, receive);
            QObject::connect(client, &QLocalSocket::disconnected, client, &QObject::deleteLater);
            receive();
        }
    });
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty()) return 1;
    return app.exec();
}

#include "main.moc"
