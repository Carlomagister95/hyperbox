# Versione modificata di Hyperbox

Questa è una copia modificata di [Hyperbox](https://github.com/daedlock/hyperbox), il programma di
posta di Hossam (daedlock), distribuito con la licenza GNU GPL 3.0 o successive (vedi `LICENSE`).
Non è la versione ufficiale: per quella vedi https://hyperbox.email.

Modifiche (dicembre 2026, Carlomagister95):

- Risposte e inoltri usano l'intestazione di Microsoft Outlook in italiano (Da, Inviato, A, Cc,
  Oggetto, con la riga orizzontale) al posto di "On … wrote:" e "Forwarded message":
  `crates/app/src/compose/outlook.rs` e i punti che lo usano in `crates/app/src/compose.rs`.
  Le prove del progetto originale vedono ancora il formato originale (`outlook::ATTIVO`).
- Gli aggiornamenti arrivano da questa copia (`crates/app/src/updater.rs`).
- La release compila solo Linux e Windows; Mac, Discord, AUR, Homebrew, Scoop e winget sono spenti
  (`.github/workflows/release.yml`). `casa-test.yml` prova `outlook.rs`.

Le versioni di questa copia valgono 10 volte la patch della release ufficiale da cui partono
(0.1.76 → 0.1.760, poi 0.1.761 …), così non si confondono con quelle ufficiali.
