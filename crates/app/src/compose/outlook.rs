//! Versione modificata (Carlomagister95/hyperbox, dicembre 2026; vedi CASA.md): risposte e
//! inoltri con l'intestazione di Microsoft Outlook in italiano, al posto di "On … wrote:" con la
//! barra a sinistra e di "Forwarded message":
//!
//! ```text
//! ________________________________
//! Da: Lina Haddad <lina@example.com>
//! Inviato: martedì 10 novembre 2026 09:41
//! A: me@example.com
//! Cc: omar@example.com
//! Oggetto: Flight change
//! ```
//!
//! Il messaggio originale segue l'intestazione senza rientro, come in Outlook.
//! Senza dipendenze dal resto del crate, così si prova da solo:
//! `rustc --edition 2021 --test crates/app/src/compose/outlook.rs && ./outlook`.

/// Lo stile di Outlook nelle versioni compilate; le prove del progetto originale (`cfg(test)`)
/// vedono ancora il suo formato, così restano valide senza cambiarle.
pub(crate) const ATTIVO: bool = !cfg!(test);

/// La riga che Outlook mette sopra l'intestazione nel testo semplice.
pub(crate) const RIGA: &str = "________________________________";

const GIORNI: [&str; 7] = [
    "lunedì",
    "martedì",
    "mercoledì",
    "giovedì",
    "venerdì",
    "sabato",
    "domenica",
];
const MESI: [&str; 12] = [
    "gennaio",
    "febbraio",
    "marzo",
    "aprile",
    "maggio",
    "giugno",
    "luglio",
    "agosto",
    "settembre",
    "ottobre",
    "novembre",
    "dicembre",
];

/// "martedì 10 novembre 2026 09:41": `secs` da UTC, `offset` in secondi dal fuso orario.
pub(crate) fn data(secs: i64, offset: i32) -> String {
    let local = secs + i64::from(offset);
    let days = local.div_euclid(86_400);
    let minutes = local.rem_euclid(86_400) / 60;
    let (y, m, d) = civile(days);
    // L'1/1/1970 era un giovedì: indice 3 con il lunedì a 0.
    let giorno = GIORNI[(days + 3).rem_euclid(7) as usize];
    format!(
        "{giorno} {d} {} {y} {:02}:{:02}",
        MESI[(m - 1) as usize],
        minutes / 60,
        minutes % 60
    )
}

/// Anno, mese (1 … 12) e giorno dei giorni dall'1/1/1970 (algoritmo di H. Hinnant).
fn civile(days: i64) -> (i64, i64, i64) {
    let z = days + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z.rem_euclid(146_097);
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    (yoe + era * 400 + i64::from(m <= 2), m, d)
}

/// Le righe dell'intestazione come (etichetta, valore); Cc solo se c'è.
pub(crate) fn righe(
    da: &str,
    inviato: &str,
    a: &[String],
    cc: &[String],
    oggetto: &str,
) -> Vec<(&'static str, String)> {
    let mut out = vec![("Da", da.to_string()), ("Inviato", inviato.to_string())];
    if !a.is_empty() {
        out.push(("A", a.join("; ")));
    }
    if !cc.is_empty() {
        out.push(("Cc", cc.join("; ")));
    }
    out.push(("Oggetto", oggetto.to_string()));
    out
}

/// L'intestazione nel testo semplice e nell'editor: la riga, poi "Etichetta: valore".
pub(crate) fn testo(righe: &[(&'static str, String)]) -> Vec<String> {
    std::iter::once(RIGA.to_string())
        .chain(righe.iter().map(|(etichetta, valore)| format!("{etichetta}: {valore}")))
        .collect()
}

/// L'intestazione nell'HTML inviato, come la scrive Outlook: una riga orizzontale e le
/// etichette in grassetto. `escape` è quello del composer (i valori contengono `<` e `>`).
pub(crate) fn html(righe: &[(&'static str, String)], escape: impl Fn(&str) -> String) -> String {
    let corpo: Vec<String> = righe
        .iter()
        .map(|(etichetta, valore)| format!("<b>{etichetta}:</b> {}", escape(valore)))
        .collect();
    format!(
        "<div id=\"divRplyFwdMsg\" dir=\"ltr\" style=\"border:none;\
         border-top:solid #E1E1E1 1.0pt;padding:3.0pt 0 0 0\"><font face=\"Calibri, sans-serif\" \
         style=\"font-size:11pt\" color=\"#000000\">{}</font><div>&nbsp;</div></div>",
        corpo.join("<br>")
    )
}

/// Le proprietà che la regola di un paragrafo può portare nella citazione.
const PROPRIETA: [&str; 7] = [
    "margin", "margin-top", "margin-right", "margin-bottom", "margin-left", "font-size", "font-family",
];

/// Margini e carattere che i fogli di stile di `html` danno a `selettore` (`p.MsoNormal` di
/// Outlook, `p` di Outlook sul web), da scrivere nell'attributo `style`: la citazione perde i
/// fogli di stile, e senza questa regola ogni paragrafo prende il margine predefinito.
pub(crate) fn stile_paragrafi(html: &str, selettore: &str) -> Option<String> {
    // Solo ASCII minuscolo: le posizioni restano quelle di `html`.
    let minuscolo = html.to_ascii_lowercase();
    let mut trovate: Vec<String> = Vec::new();
    let mut da = 0;
    while let Some(inizio) = minuscolo[da..].find("<style").map(|i| da + i) {
        let Some(aperto) = minuscolo[inizio..].find('>').map(|i| inizio + i + 1) else {
            break;
        };
        let fine = minuscolo[aperto..]
            .find("</style")
            .map_or(html.len(), |i| aperto + i);
        for (selettori, corpo) in regole(&senza_commenti(&html[aperto..fine])) {
            if selettori.split(',').any(|s| s.trim().eq_ignore_ascii_case(selettore)) {
                trovate.extend(corpo.split(';').filter_map(dichiarazione));
            }
        }
        da = fine;
    }
    (!trovate.is_empty()).then(|| trovate.join(";"))
}

/// `css` senza commenti e senza i segni `<!--` e `-->` che Outlook mette attorno alle regole.
fn senza_commenti(css: &str) -> String {
    let css = css.replace("<!--", " ").replace("-->", " ");
    let mut out = String::new();
    let mut resto = css.as_str();
    while let Some((prima, dopo)) = resto.split_once("/*") {
        out.push_str(prima);
        resto = dopo.split_once("*/").map_or("", |(_, coda)| coda);
    }
    out + resto
}

/// Le regole semplici di `css`, (selettori, corpo); quelle con la @ e il loro contenuto no.
fn regole(css: &str) -> Vec<(String, String)> {
    let mut out = Vec::new();
    let (mut selettori, mut corpo, mut livello) = (String::new(), String::new(), 0_usize);
    for c in css.chars() {
        match c {
            '{' => livello += 1,
            '}' => {
                livello = livello.saturating_sub(1);
                if livello == 0 {
                    let regola = (std::mem::take(&mut selettori), std::mem::take(&mut corpo));
                    if !regola.0.trim_start().starts_with('@') {
                        out.push(regola);
                    }
                }
            }
            ';' if livello == 0 => selettori.clear(),
            _ if livello == 0 => selettori.push(c),
            _ => corpo.push(c),
        }
    }
    out
}

/// Una dichiarazione che può andare nella citazione, o niente.
fn dichiarazione(css: &str) -> Option<String> {
    let (nome, valore) = css.split_once(':')?;
    let (nome, valore) = (nome.trim().to_ascii_lowercase(), valore.trim());
    let innocuo = valore.chars().all(|c| {
        c.is_alphanumeric() || matches!(c, ' ' | '.' | ',' | '-' | '%' | '"' | '\'')
    });
    (PROPRIETA.contains(&nome.as_str()) && innocuo && !valore.is_empty())
        .then(|| format!("{nome}:{}", valore.replace('"', "'")))
}

/// I prefissi di risposta e inoltro dei programmi di posta più usati, anche in altre lingue.
const PREFISSI: [&str; 12] = [
    "re", "r", "fwd", "fw", "i", "aw", "wg", "sv", "vs", "tr", "antw", "rif",
];

/// L'oggetto come lo scrive Outlook in italiano: un solo `prefisso` (`R:` o `I:`) al posto di
/// tutti quelli che l'oggetto ha già ("Re: R: prova" → "R: prova").
pub(crate) fn oggetto(oggetto: &str, prefisso: &str) -> String {
    let mut resto = oggetto.trim();
    while let Some((testa, coda)) = resto.split_once(':') {
        if !PREFISSI.iter().any(|p| testa.trim().eq_ignore_ascii_case(p)) {
            break;
        }
        resto = coda.trim_start();
    }
    format!("{prefisso} {resto}").trim_end().to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn esc(s: &str) -> String {
        s.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;")
    }

    #[test]
    fn i_paragrafi_citati_tengono_margini_e_carattere() {
        let word = "<html><head><style><!--\r\n/* Font Definitions */\r\n@font-face\r\n\t{font-family:Calibri;}\r\n\
            /* Style Definitions */\r\np.MsoNormal, li.MsoNormal, div.MsoNormal\r\n\t{margin:0cm;\r\n\t\
            font-size:11.0pt;\r\n\tfont-family:\"Calibri\",sans-serif;\r\n\tposition:fixed;}\r\n--></style></head>";
        assert_eq!(
            stile_paragrafi(word, "p.MsoNormal").as_deref(),
            Some("margin:0cm;font-size:11.0pt;font-family:'Calibri',sans-serif")
        );
        assert_eq!(stile_paragrafi(word, "p"), None);
        let web = "<STYLE type=\"text/css\"> P {margin-top:0;margin-bottom:0;} </STYLE>";
        assert_eq!(stile_paragrafi(web, "p").as_deref(), Some("margin-top:0;margin-bottom:0"));
        let schermo = "<style>@media print { p { margin:0 } } a{margin:1px}</style>";
        assert_eq!(stile_paragrafi(schermo, "p"), None);
        assert_eq!(stile_paragrafi("<style>p{margin:expression(1)}</style>", "p"), None);
        assert_eq!(stile_paragrafi("<style", "p"), None);
        assert_eq!(stile_paragrafi("<style>p{margin:0", "p"), None);
        assert_eq!(stile_paragrafi("perché è così", "p"), None);
    }

    #[test]
    fn l_oggetto_ha_un_solo_prefisso_italiano() {
        assert_eq!(oggetto("prova", "R:"), "R: prova");
        assert_eq!(oggetto("R: prova", "R:"), "R: prova");
        assert_eq!(oggetto("Re: R: prova", "R:"), "R: prova");
        assert_eq!(oggetto("RE : I: prova", "R:"), "R: prova");
        assert_eq!(oggetto("R: prova", "I:"), "I: prova");
        assert_eq!(oggetto("Pratica: 12", "R:"), "R: Pratica: 12");
        assert_eq!(oggetto("Riunione: ore 9", "I:"), "I: Riunione: ore 9");
        assert_eq!(oggetto("  ", "R:"), "R:");
    }

    #[test]
    fn la_data_e_in_italiano_con_il_giorno_giusto() {
        // 2026-11-10 08:41 UTC: martedì; in Italia (+1 h) le 09:41.
        assert_eq!(data(1_794_300_060, 3_600), "martedì 10 novembre 2026 09:41");
        // 1970-01-01 00:00 UTC: giovedì.
        assert_eq!(data(0, 0), "giovedì 1 gennaio 1970 00:00");
        // 2026-12-22 14:00 UTC, +1 h: martedì 22 dicembre 15:00.
        assert_eq!(data(1_797_948_000, 3_600), "martedì 22 dicembre 2026 15:00");
        // Il fuso porta al giorno dopo: 2026-12-31 23:30 UTC, +1 h = venerdì 1 gennaio 2027.
        assert_eq!(data(1_798_759_800, 3_600), "venerdì 1 gennaio 2027 00:30");
    }

    #[test]
    fn le_righe_seguono_outlook_e_cc_solo_se_c_e() {
        let a = vec!["me@example.com".to_string()];
        let senza = righe("Lina <lina@example.com>", "ieri", &a, &[], "Volo");
        assert_eq!(
            testo(&senza),
            vec![
                RIGA.to_string(),
                "Da: Lina <lina@example.com>".into(),
                "Inviato: ieri".into(),
                "A: me@example.com".into(),
                "Oggetto: Volo".into(),
            ]
        );
        let cc = vec!["omar@example.com".to_string(), "sam@example.com".to_string()];
        let con = righe("Lina", "ieri", &a, &cc, "Volo");
        assert_eq!(con[3], ("Cc", "omar@example.com; sam@example.com".to_string()));
    }

    #[test]
    fn l_html_ha_la_riga_e_le_etichette_in_grassetto() {
        let r = righe("Lina <lina@example.com>", "ieri", &[], &[], "a < b");
        let h = html(&r, esc);
        assert!(h.contains("border-top:solid #E1E1E1 1.0pt"), "{h}");
        assert!(
            h.contains("<b>Da:</b> Lina &lt;lina@example.com&gt;<br><b>Inviato:</b> ieri"),
            "{h}"
        );
        assert!(h.contains("<b>Oggetto:</b> a &lt; b</font>"), "{h}");
        assert!(!h.contains("<b>A:</b>"), "senza destinatari niente riga A: {h}");
        assert!(!h.contains("blockquote"));
    }
}
