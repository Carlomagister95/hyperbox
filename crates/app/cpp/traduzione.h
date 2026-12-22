#pragma once
// Fork di casa (CASA.md): carica la traduzione italiana dell'interfaccia.
#include <cstddef>
#include <cstdint>

class QString;
// Legge "casa/lingua" dal file delle impostazioni ("sistema", "en", "it") e, se la lingua è
// l'italiano, installa la traduzione `qm` (dati statici: QTranslator non li copia).
void hyperbox_app_installa_traduzione(const QString &impostazioni, const std::uint8_t *qm, std::size_t lunghezza);
