# Versione modificata di Hyperbox

Questa è una copia modificata di [Hyperbox](https://github.com/daedlock/hyperbox), il programma di
posta di Hossam (daedlock), distribuito con la licenza GNU GPL 3.0 o successive (vedi `LICENSE`).
Non è la versione ufficiale: per quella vedi https://hyperbox.email.

Modifiche (dicembre 2026, Carlomagister95):

- Risposte e inoltri usano l'intestazione di Microsoft Outlook in italiano (Da, Inviato, A, Cc,
  Oggetto, con la riga orizzontale) al posto di "On … wrote:" e "Forwarded message":
  `crates/app/src/compose/outlook.rs` e i punti che lo usano in `crates/app/src/compose.rs`.
  L'oggetto prende un solo prefisso, "R:" o "I:", al posto di quelli che ha già ("Re: R: prova").
  I paragrafi citati tengono margini e carattere del foglio di stile di Outlook (`compose/html_quote.rs`).
  Le prove del progetto originale vedono ancora il formato originale (`outlook::ATTIVO`).
- Interfaccia in italiano, a scelta in Impostazioni › Generali › Lingua (Sistema, English,
  Italiano; vale dal riavvio). Le traduzioni sono in `crates/app/i18n/hyperbox_it.ts`;
  `hyperbox_it.qm` si rifà con `lrelease` ed entra nel programma con `crates/app/src/traduzione.rs`
  e `crates/app/cpp/traduzione.cpp`. Il QML del progetto originale non cambia: usa già `qsTr()`.
  Dopo un aggiornamento dall'originale: `lupdate` sulle cartelle `qml` aggiunge i testi nuovi
  (da tradurre) e tiene quelli vecchi. `lupdate` 6.8 non legge `Format.qml`, `ThreadFold.qml` e
  `BookingList.qml` (usano `long` e `short` come nomi): i loro testi si estraggono da copie con
  quei nomi cambiati.
- Gli aggiornamenti arrivano da questa copia (`crates/app/src/updater.rs`).
- La release compila solo Linux e Windows; Mac, Discord, AUR, Homebrew, Scoop e winget sono spenti
  (`.github/workflows/release.yml`). `casa-test.yml` prova `outlook.rs`.

Le versioni di questa copia valgono 10 volte la patch della release ufficiale da cui partono
(0.1.76 → 0.1.760, poi 0.1.761 …), così non si confondono con quelle ufficiali.
