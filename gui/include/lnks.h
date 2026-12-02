// LNKS Engine: state shared by the stream window and backend when LNKS CONSOLE starts the engine,
// and the local control channel LNKS uses during a stream.
#ifndef LNKS_H
#define LNKS_H

#include <QJsonObject>
#include <QObject>
#include <QString>

class QLocalServer;
class QLocalSocket;
class QmlMainWindow;

namespace Lnks
{
	// True when LNKS started the engine for a stream (an LNKS picture flag or --control-pipe was given).
	// In this mode the engine never shows its own menus or dialogs; it reports events on stdout instead.
	bool Active();
	void SetActive(bool active);

	// Picture mode names used on the command line and the control pipe.
	// smartfill, memory, ambient, panorama map to fill shader modes 0..3; original, zoom and stretch are the stock modes.
	int FillModeIndex(const QString &mode); // -1 when the mode is not a fill mode
	QString StartMode();
	void SetStartMode(const QString &mode);
	QString Pipe();
	void SetPipe(const QString &name);

	// Looks: the colour grade LNKS CONSOLE asks for. Names and ranges match shaders/LNKS_Look.glsl
	// (bright, contrast, sat, vib, shadow, warm, r, g, b from -1 to 1, sharp from 0 to 1; 0 leaves the picture alone).
	constexpr int LookCount = 10;
	extern const char *const LookNames[LookCount];
	// "bright=0.1,contrast=0.2" (the --look option) into values; names it does not know are ignored.
	void ParseLook(const QString &spec, float out[LookCount]);
	void ParseLook(const QJsonObject &values, float out[LookCount]);
	QString StartLook();
	void SetStartLook(const QString &spec);

	// One line on stdout: LNKS_EVENT {"event":...}. LNKS reads these from the engine's output.
	void Event(const QString &name, const QJsonObject &extra = {});

	class ControlServer : public QObject
	{
		Q_OBJECT
	public:
		ControlServer(const QString &name, QmlMainWindow *window);
	private:
		void handle(QLocalSocket *socket, const QByteArray &line);
		QLocalServer *server;
		QmlMainWindow *window;
	};
}

#endif // LNKS_H
