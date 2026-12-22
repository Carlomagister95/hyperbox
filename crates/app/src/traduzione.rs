//! Fork di casa (CASA.md): l'interfaccia in italiano. `i18n/hyperbox_it.qm` nasce da
//! `i18n/hyperbox_it.ts` con `lrelease`; la lingua si sceglie in Impostazioni › Generali.

#[cxx_qt::bridge]
mod ffi {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("traduzione.h");
        unsafe fn hyperbox_app_installa_traduzione(impostazioni: &QString, qm: *const u8, lunghezza: usize);
    }
}

static QM: &[u8] = include_bytes!("../i18n/hyperbox_it.qm");

/// Installa la traduzione scelta: va chiamata dopo che l'app esiste e prima di caricare il QML.
pub fn installa() {
    let file = cxx_qt_lib::QString::from(
        hyperbox_core::profile::settings_file().to_string_lossy().as_ref(),
    );
    // SAFETY: QM è statico, quindi resta valido per tutta la vita del traduttore.
    unsafe { ffi::hyperbox_app_installa_traduzione(&file, QM.as_ptr(), QM.len()) };
}
