// LNKS Engine: shared state and the control pipe used by LNKS CONSOLE. See include/lnks.h.
#include "lnks.h"
#include "qmlmainwindow.h"

#include <QJsonDocument>
#include <QLocalServer>
#include <QLocalSocket>
#include <QStringList>

#include <cstdio>

namespace
{
	bool active = false;
	QString start_mode;
	QString pipe;
	QString start_look;

	float look_clamp(int index, double v)
	{
		const double lo = index == Lnks::LookCount - 1 ? 0.0 : -1.0; // sharp is the only one that starts at 0
		if (!(v == v)) // not a number
			return 0.0f;
		return static_cast<float>(v < lo ? lo : (v > 1.0 ? 1.0 : v));
	}
}

const char *const Lnks::LookNames[Lnks::LookCount] = {"bright", "contrast", "sat", "vib", "shadow", "warm", "r", "g", "b", "sharp"};

void Lnks::ParseLook(const QString &spec, float out[LookCount])
{
	for (int i = 0; i < LookCount; i++)
		out[i] = 0.0f;
	const QStringList parts = spec.split(',', Qt::SkipEmptyParts);
	for (const QString &part : parts) {
		const int eq = part.indexOf('=');
		if (eq <= 0)
			continue;
		const QString name = part.left(eq).trimmed();
		bool ok = false;
		const double v = part.mid(eq + 1).trimmed().toDouble(&ok);
		if (!ok)
			continue;
		for (int i = 0; i < LookCount; i++)
			if (name == QLatin1String(LookNames[i]))
				out[i] = look_clamp(i, v);
	}
}

void Lnks::ParseLook(const QJsonObject &values, float out[LookCount])
{
	for (int i = 0; i < LookCount; i++)
		out[i] = look_clamp(i, values.value(QLatin1String(LookNames[i])).toDouble(0.0));
}

QString Lnks::StartLook() { return start_look; }
void Lnks::SetStartLook(const QString &spec) { start_look = spec; }

bool Lnks::Active() { return active; }
void Lnks::SetActive(bool a) { active = a; }
QString Lnks::StartMode() { return start_mode; }
void Lnks::SetStartMode(const QString &mode) { start_mode = mode; }
QString Lnks::Pipe() { return pipe; }
void Lnks::SetPipe(const QString &name) { pipe = name; }

int Lnks::FillModeIndex(const QString &mode)
{
	if (mode == "smartfill") return 0;
	if (mode == "memory") return 1;
	if (mode == "ambient") return 2;
	if (mode == "panorama") return 3;
	return -1;
}

void Lnks::Event(const QString &name, const QJsonObject &extra)
{
	QJsonObject o = extra;
	o.insert("event", name);
	// LNKS shows these texts itself, so the original engine name never reaches the screen
	QByteArray line = "LNKS_EVENT " + QJsonDocument(o).toJson(QJsonDocument::Compact) + "\n";
	line.replace("chiaki-ng", "LNKS Engine");
	fwrite(line.constData(), 1, static_cast<size_t>(line.size()), stdout);
	fflush(stdout);
}

Lnks::ControlServer::ControlServer(const QString &name, QmlMainWindow *window)
	: QObject(window), server(new QLocalServer(this)), window(window)
{
	server->setSocketOptions(QLocalServer::UserAccessOption);
	QLocalServer::removeServer(name);
	if (!server->listen(name)) {
		Event("control_pipe_failed", {{"error", server->errorString()}});
		return;
	}
	connect(server, &QLocalServer::newConnection, this, [this]() {
		while (QLocalSocket *socket = server->nextPendingConnection()) {
			connect(socket, &QLocalSocket::disconnected, socket, &QObject::deleteLater);
			connect(socket, &QLocalSocket::readyRead, this, [this, socket]() {
				while (socket->canReadLine())
					handle(socket, socket->readLine().trimmed());
			});
		}
	});
}

void Lnks::ControlServer::handle(QLocalSocket *socket, const QByteArray &line)
{
	if (line.isEmpty())
		return;
	QJsonObject reply;
	const QJsonDocument doc = QJsonDocument::fromJson(line);
	if (!doc.isObject())
		reply = {{"ok", false}, {"error", "Not a JSON object."}};
	else
		reply = window->lnksControl(doc.object().value("cmd").toString(), doc.object().value("value"));
	socket->write(QJsonDocument(reply).toJson(QJsonDocument::Compact) + "\n");
	socket->flush();
}
