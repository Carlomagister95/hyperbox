//! The tray item waits for the desktop's tray host: a bar that starts after Hyperbox at login, or
//! restarts, still gets the icon, and the app hears each change. A fake StatusNotifierWatcher on a
//! private bus. Its own test binary: the item finds its bus through the environment.
#![cfg(target_os = "linux")]

use std::io::{BufRead, BufReader, Write};
use std::process::{Child, Command, Stdio};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use hyperbox_desktop::linux::tray::{self, TrayIcon, TrayText};
use tokio::sync::mpsc;
use zbus::connection::Builder;

const WATCHER: &str = "org.kde.StatusNotifierWatcher";

/// A private bus with no service activation: the machine's own daemon is never asked.
struct Bus {
    daemon: Child,
    address: String,
    _config: tempfile::NamedTempFile,
}

impl Bus {
    fn start() -> Self {
        let mut config = tempfile::NamedTempFile::new().unwrap();
        config.write_all(br#"<busconfig>
          <type>session</type><listen>unix:tmpdir=/tmp</listen>
          <policy context="default"><allow own="*"/><allow send_destination="*"/><allow receive_sender="*"/></policy>
        </busconfig>"#).unwrap();
        let mut daemon = Command::new("dbus-daemon")
            .arg(format!("--config-file={}", config.path().display()))
            .args(["--nofork", "--print-address=1"])
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let mut address = String::new();
        BufReader::new(daemon.stdout.take().unwrap())
            .read_line(&mut address)
            .unwrap();
        Self {
            daemon,
            address: address.trim().to_owned(),
            _config: config,
        }
    }
}

impl Drop for Bus {
    fn drop(&mut self) {
        let _ = self.daemon.kill();
        let _ = self.daemon.wait();
    }
}

/// The items that registered with the watcher.
struct Watcher(Arc<Mutex<Vec<String>>>);

#[zbus::interface(name = "org.kde.StatusNotifierWatcher")]
impl Watcher {
    fn register_status_notifier_item(&self, service: String) {
        self.0.lock().unwrap().push(service);
    }
    #[zbus(property)]
    fn is_status_notifier_host_registered(&self) -> bool {
        true
    }
}

/// A bar that takes the watcher's name; dropping the connection is the bar quitting.
async fn bar(address: &str, items: Arc<Mutex<Vec<String>>>) -> zbus::Connection {
    Builder::address(address)
        .unwrap()
        .serve_at("/StatusNotifierWatcher", Watcher(items))
        .unwrap()
        .name(WATCHER)
        .unwrap()
        .build()
        .await
        .unwrap()
}

async fn next(shown: &mut mpsc::UnboundedReceiver<bool>) -> bool {
    tokio::time::timeout(Duration::from_secs(5), shown.recv())
        .await
        .expect("the tray reports whether it shows")
        .unwrap()
}

#[test]
fn the_item_registers_when_the_bar_starts_late_and_again_after_it_restarts() {
    let bus = Bus::start();
    // SAFETY: set before the runtime starts any thread; this binary has no other test.
    unsafe { std::env::set_var("DBUS_SESSION_BUS_ADDRESS", &bus.address) };
    let runtime = tokio::runtime::Runtime::new().unwrap();
    runtime.block_on(async {
        let text = TrayText {
            title: "Hyperbox".into(),
            open: "Open".into(),
            compose: "New message".into(),
            quit: "Quit".into(),
        };
        let (shown_tx, mut shown) = mpsc::unbounded_channel();
        let _tray = tray::start(
            text,
            TrayIcon::default(),
            |_| {},
            move |s| {
                let _ = shown_tx.send(s);
            },
        )
        .await
        .expect("the item starts with no bar");
        assert!(!next(&mut shown).await, "no bar yet: no icon");

        let items = Arc::new(Mutex::new(Vec::new()));
        let first = bar(&bus.address, items.clone()).await;
        assert!(next(&mut shown).await, "the bar started: the icon shows");
        tokio::time::timeout(Duration::from_secs(5), async {
            while items.lock().unwrap().is_empty() {
                tokio::time::sleep(Duration::from_millis(10)).await;
            }
        })
        .await
        .expect("the item registers with the late bar");

        drop(first);
        assert!(!next(&mut shown).await, "the bar quit: no icon");
        let _again = bar(&bus.address, items.clone()).await;
        assert!(next(&mut shown).await, "the bar is back: the icon shows");
        tokio::time::timeout(Duration::from_secs(5), async {
            while items.lock().unwrap().len() < 2 {
                tokio::time::sleep(Duration::from_millis(10)).await;
            }
        })
        .await
        .expect("the item registers again with the restarted bar");
    });
}
