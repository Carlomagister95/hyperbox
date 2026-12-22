#include "traduzione.h"

#include <QtCore/QCoreApplication>
#include <QtCore/QLocale>
#include <QtCore/QSettings>
#include <QtCore/QTranslator>

void hyperbox_app_installa_traduzione(const QString &impostazioni, const std::uint8_t *qm, std::size_t lunghezza)
{
    const QSettings settings(impostazioni, QSettings::IniFormat);
    const QString lingua = settings.value(QStringLiteral("casa/lingua"), QStringLiteral("sistema")).toString();
    const bool italiano = lingua == QStringLiteral("it")
        || (lingua == QStringLiteral("sistema") && QLocale::system().language() == QLocale::Italian);
    if (!italiano)
        return;
    // Scelto a mano su un sistema in un'altra lingua: anche date e numeri in italiano.
    if (lingua == QStringLiteral("it"))
        QLocale::setDefault(QLocale(QLocale::Italian, QLocale::Italy));
    auto *traduttore = new QTranslator(QCoreApplication::instance());
    if (traduttore->load(qm, static_cast<int>(lunghezza)))
        QCoreApplication::installTranslator(traduttore);
    else
        delete traduttore;
}
